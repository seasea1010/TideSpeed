package download

import (
	"context"
	"crypto/tls"
	"fmt"
	"mime"
	"net"
	"net/http"
	"net/http/cookiejar"
	"net/url"
	"path"
	"strings"
	"time"

	"github.com/GopeedLab/gopeed/internal/httpclient"
	httprotocol "github.com/GopeedLab/gopeed/internal/protocol/http"
	"github.com/GopeedLab/gopeed/pkg/base"
	fhttp "github.com/GopeedLab/gopeed/pkg/protocol/http"
)

// resumeValidatorSource is implemented by fetchers that know the strong
// validator (ETag / Last-Modified) of the remote file.
type resumeValidatorSource interface {
	ResumeValidator() string
}

// captureResumeValidator records the fetcher's current validator on the
// task so a later resume can compare against it.
func captureResumeValidator(task *Task) {
	if source, ok := task.fetcher.(resumeValidatorSource); ok {
		if validator := source.ResumeValidator(); validator != "" {
			task.ResumeValidator = validator
		}
	}
}

// markResumeAcknowledged records that the user explicitly continued these
// tasks, so a showing ResumeWarning may be consumed by the start that
// follows. Automatic starts never call this.
func markResumeAcknowledged(tasks []*Task) {
	for _, task := range tasks {
		if task != nil && task.ResumeWarning != "" {
			task.resumeAck = true
		}
	}
}

// resumeProbeNeeded reports whether checkResumeIntegrity would actually
// probe the network for this task. The start handler uses it to drop
// task.lock around the probe only when there is one.
func resumeProbeNeeded(task *Task) bool {
	if task.Protocol != "http" || task.Meta == nil || task.Meta.Req == nil || task.Meta.Res == nil {
		return false
	}
	if task.NeedsPreparation || task.Progress == nil || task.Progress.Downloaded <= 0 {
		return false
	}
	return task.ResumeWarning == "" || task.resumeAck
}

// checkResumeIntegrity verifies, for a partially downloaded HTTP task that
// is about to resume, that the remote file still has the size and validator
// recorded when it last ran. It returns a warning string when the file
// changed; the caller then leaves the task paused with its partial file
// untouched. Only an explicit continue (resumeAck) acknowledges a showing
// warning; an automatic start re-reports it and stays paused. Any probe
// failure is not a warning: the normal resume path (including its file
// length verification) decides.
func (d *Downloader) checkResumeIntegrity(task *Task) string {
	if task.Protocol != "http" || task.Meta == nil || task.Meta.Req == nil || task.Meta.Res == nil {
		return ""
	}
	if task.NeedsPreparation || task.Progress == nil || task.Progress.Downloaded <= 0 {
		return ""
	}
	if task.ResumeWarning != "" {
		if !task.resumeAck {
			return task.ResumeWarning
		}
		// The user explicitly continued this task after seeing the warning.
		task.resumeAck = false
		task.ResumeWarning = ""
		return ""
	}
	size, validator, err := d.probeRemoteFile(task)
	if err != nil {
		d.Logger.Debug().Err(err).Msgf("resume integrity probe failed, task id: %s", task.ID)
		return ""
	}
	if size > 0 && task.Meta.Res.Size > 0 && size != task.Meta.Res.Size {
		return fmt.Sprintf("remote file size changed: was %d bytes, now %d bytes", task.Meta.Res.Size, size)
	}
	if validator != "" && task.ResumeValidator != "" && validator != task.ResumeValidator {
		return "remote file changed (ETag/Last-Modified differs from the partial download)"
	}
	return ""
}

// probeProxy resolves the proxy handler the same way the HTTP fetcher
// does: per-request proxy first, then the global setting.
func (d *Downloader) probeProxy(req *base.Request) func(*http.Request) (*url.URL, error) {
	if req.Proxy != nil {
		switch req.Proxy.Mode {
		case base.RequestProxyModeNone:
			return nil
		case base.RequestProxyModeCustom:
			return req.Proxy.ToHandler()
		}
	}
	if cfg, err := d.GetConfig(); err == nil && cfg != nil {
		return cfg.Proxy.ToHandler()
	}
	return nil
}

// probeRemoteFile issues a HEAD request and returns the content length and
// the strong validator. A weak ETag is ignored, matching the If-Range
// handling of the HTTP fetcher. The request goes through the same proxy,
// TLS, user-agent and browser-impersonation settings as the download
// itself, so a probe is not answered differently from the real fetch.
func (d *Downloader) probeRemoteFile(task *Task) (int64, string, error) {
	req := task.Meta.Req
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	httpReq, err := http.NewRequestWithContext(ctx, http.MethodHead, req.URL, nil)
	if err != nil {
		return 0, "", err
	}
	if extra, ok := req.Extra.(*fhttp.ReqExtra); ok && extra != nil {
		for k, v := range extra.Header {
			httpReq.Header.Set(k, v)
		}
	}
	if httpReq.Header.Get(base.HttpHeaderUserAgent) == "" {
		httpConfig := struct {
			UserAgent string `json:"userAgent"`
		}{UserAgent: httprotocol.DefaultUserAgent}
		d.getProtocolConfig("http", &httpConfig)
		if ua := strings.TrimSpace(httpConfig.UserAgent); ua != "" {
			httpReq.Header.Set(base.HttpHeaderUserAgent, ua)
		}
	}
	if host := httpReq.Header.Get(base.HttpHeaderHost); host != "" {
		httpReq.Host = host
	}
	jar, _ := cookiejar.New(nil)
	client, err := httpclient.NewClient(httpclient.Options{
		Client: httpclient.ClientOptions{Jar: jar},
		Transport: httpclient.TransportOptions{
			DialContext:         (&net.Dialer{Timeout: 10 * time.Second}).DialContext,
			Proxy:               d.probeProxy(req),
			TLSClientConfig:     &tls.Config{InsecureSkipVerify: req.SkipVerifyCert},
			TLSHandshakeTimeout: 10 * time.Second,
		},
		Impersonation: httpclient.ImpersonationOptions{Mode: httpclient.ImpersonationAuto},
	})
	if err != nil {
		return 0, "", err
	}
	resp, err := client.Do(httpReq)
	if err != nil {
		return 0, "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return 0, "", fmt.Errorf("HEAD %s: %s", req.URL, resp.Status)
	}
	if looksLikeLoginPage(task, resp) {
		// A login/consent page answered instead of the file (expired
		// cookie, bot wall): its size and ETag say nothing about the
		// file, so the probe is inconclusive rather than a warning.
		return 0, "", fmt.Errorf("HEAD %s: answered with an HTML page, probe inconclusive", req.URL)
	}
	validator := strings.TrimSpace(resp.Header.Get(base.HttpHeaderETag))
	if strings.HasPrefix(validator, "W/") {
		validator = ""
	}
	if validator == "" {
		validator = strings.TrimSpace(resp.Header.Get(base.HttpHeaderLastModified))
	}
	return resp.ContentLength, validator, nil
}

// looksLikeLoginPage reports whether the probe response is an HTML page
// while the task's file is not HTML, which means some interstitial page
// answered in place of the file.
func looksLikeLoginPage(task *Task, resp *http.Response) bool {
	mediaType, _, err := mime.ParseMediaType(resp.Header.Get("Content-Type"))
	if err != nil || mediaType != "text/html" {
		return false
	}
	name := ""
	if task.Meta.Res != nil {
		if len(task.Meta.Res.Files) > 0 && task.Meta.Res.Files[0] != nil {
			name = task.Meta.Res.Files[0].Name
		} else {
			name = task.Meta.Res.Name
		}
	}
	if name == "" {
		if u, err := url.Parse(task.Meta.Req.URL); err == nil {
			name = path.Base(u.Path)
		}
	}
	ext := strings.ToLower(path.Ext(name))
	return ext != ".html" && ext != ".htm" && ext != ".xhtml"
}
