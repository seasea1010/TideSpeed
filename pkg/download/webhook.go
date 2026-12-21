package download

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/GopeedLab/gopeed/internal/fetcher"
	"github.com/GopeedLab/gopeed/pkg/base"
	"github.com/GopeedLab/gopeed/pkg/util"
)

const (
	webhookTimeout = 10 * time.Second
)

// WebhookEvent represents the type of webhook event
type WebhookEvent string

const (
	WebhookEventDownloadDone  WebhookEvent = "DOWNLOAD_DONE"
	WebhookEventDownloadError WebhookEvent = "DOWNLOAD_ERROR"
	WebhookEventDownloadPause WebhookEvent = "DOWNLOAD_PAUSE"
)

// WebhookData is the data sent to webhook URLs
type WebhookData struct {
	Event   WebhookEvent    `json:"event"`
	Time    int64           `json:"time"` // Unix timestamp in milliseconds
	Payload *WebhookPayload `json:"payload"`
}

// WebhookPayload contains the task data
type WebhookPayload struct {
	Task *Task `json:"task"`
}

// getWebhookUrls extracts webhook URLs from config
// Supports both new webhook config format and legacy extra field for backward compatibility
func (d *Downloader) getWebhookUrls() []string {
	// GetConfig clones under configLock; reading
	// d.cfg.DownloaderStoreConfig directly races with PutConfig
	// swapping the pointer.
	cfg, err := d.GetConfig()
	if err != nil || cfg == nil {
		return nil
	}

	// Try new webhook config first
	if cfg.Webhook != nil && cfg.Webhook.Enable && len(cfg.Webhook.URLs) > 0 {
		urls := make([]string, 0, len(cfg.Webhook.URLs))
		for _, url := range cfg.Webhook.URLs {
			if url != "" {
				urls = append(urls, url)
			}
		}
		if len(urls) > 0 {
			return urls
		}
	}

	// Fall back to legacy extra field for backward compatibility
	if cfg.Extra == nil {
		return nil
	}

	webhookUrls, ok := cfg.Extra["webhookUrls"]
	if !ok {
		return nil
	}

	// Try direct string slice first
	if urlsStr, ok := webhookUrls.([]string); ok {
		if len(urlsStr) == 0 {
			return nil
		}
		return urlsStr
	}

	// Convert []interface{} to []string
	if urlsInterface, ok := webhookUrls.([]any); ok {
		if len(urlsInterface) == 0 {
			return nil
		}
		urls := make([]string, 0, len(urlsInterface))
		for _, urlInterface := range urlsInterface {
			if url, ok := urlInterface.(string); ok && url != "" {
				urls = append(urls, url)
			}
		}
		if len(urls) == 0 {
			return nil
		}
		return urls
	}

	return nil
}

// sendWebhookToUrl sends webhook data to a single URL
// Returns the HTTP status code and any error that occurred
func (d *Downloader) sendWebhookToUrl(url string, data *WebhookData) (int, error) {
	if url == "" {
		return 0, fmt.Errorf("webhook URL is empty")
	}

	jsonData, err := json.Marshal(data)
	if err != nil {
		return 0, err
	}

	client := &http.Client{
		Timeout: webhookTimeout,
	}

	req, err := http.NewRequest(http.MethodPost, url, bytes.NewBuffer(jsonData))
	if err != nil {
		return 0, err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("User-Agent", "Tidespeed-Webhook/1.0")

	resp, err := client.Do(req)
	if err != nil {
		return 0, err
	}
	defer resp.Body.Close()

	return resp.StatusCode, nil
}

// triggerWebhooks sends webhook notifications to all configured URLs
func (d *Downloader) triggerWebhooks(event WebhookEvent, task *Task, err error) {
	urls := d.getWebhookUrls()
	if len(urls) == 0 {
		return
	}

	data := &WebhookData{
		Event: event,
		Time:  time.Now().UnixMilli(),
		Payload: &WebhookPayload{
			Task: sanitizeTaskForWebhook(task.clone()),
		},
	}

	go d.sendWebhooks(urls, data)
}

// sanitizeTaskForWebhook strips credentials from a task clone before it
// leaves the machine: request headers (Cookie, Authorization, API keys),
// the per-request proxy password, URL userinfo and secret-looking query
// parameters, and any secret-shaped keys nested in request/options
// extras. Webhook receivers get the task's identity and progress, never
// the secrets it was downloaded with.
func sanitizeTaskForWebhook(task *Task) *Task {
	if task == nil || task.Meta == nil {
		return task
	}
	if req := task.Meta.Req; req != nil {
		req.URL = stripURLSecrets(req.URL)
		req.RawURL = stripURLSecrets(req.RawURL)
		req.Extra = sanitizeWebhookValue(req.Extra)
		if req.Proxy != nil {
			req.Proxy.Pwd = ""
		}
	}
	if opts := task.Meta.Opts; opts != nil {
		opts.Extra = sanitizeWebhookValue(opts.Extra)
	}
	return task
}

// stripURLSecrets removes userinfo and secret-looking query parameters
// from a URL. Unparseable values are returned unchanged only when they
// contain no "@" userinfo marker; otherwise they are masked wholesale.
func stripURLSecrets(raw string) string {
	if raw == "" {
		return raw
	}
	parsed, err := url.Parse(raw)
	if err != nil || parsed.Host == "" {
		if strings.Contains(raw, "@") {
			return util.RedactSecrets(raw)
		}
		return raw
	}
	parsed.User = nil
	if parsed.RawQuery != "" {
		query := parsed.Query()
		for key := range query {
			if isSecretKey(key) {
				query.Del(key)
			}
		}
		parsed.RawQuery = query.Encode()
	}
	return parsed.String()
}

// isSecretKey reports whether a map/query key names a credential.
func isSecretKey(key string) bool {
	normalized := strings.ToLower(strings.ReplaceAll(strings.ReplaceAll(key, "-", ""), "_", ""))
	switch normalized {
	case "cookie", "setcookie", "authorization", "proxyauthorization",
		"xapikey", "apikey", "xapitoken", "apitoken", "accesstoken",
		"refreshtoken", "authtoken", "token", "password", "passwd", "pwd",
		"secret", "sessionid", "privatekey", "credential", "credentials":
		return true
	}
	return strings.HasSuffix(normalized, "token") || strings.HasSuffix(normalized, "password")
}

// sanitizeWebhookValue deep-copies maps/slices, dropping secret keys at
// any depth. Header maps are the main target: {"header": {"Cookie": …}}
// loses the Cookie entry while keeping harmless headers.
func sanitizeWebhookValue(value any) any {
	switch typed := value.(type) {
	case map[string]any:
		cleaned := make(map[string]any, len(typed))
		for key, item := range typed {
			if isSecretKey(key) {
				continue
			}
			cleaned[key] = sanitizeWebhookValue(item)
		}
		return cleaned
	case map[string]string:
		cleaned := make(map[string]string, len(typed))
		for key, item := range typed {
			if isSecretKey(key) {
				continue
			}
			cleaned[key] = item
		}
		return cleaned
	case []any:
		cleaned := make([]any, len(typed))
		for i, item := range typed {
			cleaned[i] = sanitizeWebhookValue(item)
		}
		return cleaned
	case nil, string, bool, float64, float32, int, int64, json.Number:
		return value
	default:
		// Typed structs (a protocol's ReqExtra) hide their header map
		// from the cases above; go through JSON so secret keys are
		// still found and dropped.
		raw, err := json.Marshal(value)
		if err != nil {
			return nil
		}
		var decoded any
		if err := json.Unmarshal(raw, &decoded); err != nil {
			return nil
		}
		return sanitizeWebhookValue(decoded)
	}
}

func (d *Downloader) sendWebhooks(urls []string, data *WebhookData) {
	for _, url := range urls {
		if url == "" {
			continue
		}
		go func(webhookUrl string) {
			statusCode, err := d.sendWebhookToUrl(webhookUrl, data)
			if err != nil {
				d.Logger.Warn().Err(err).Str("url", util.RedactURL(webhookUrl)).Msg("webhook: failed to send request")
				return
			}
			if statusCode >= 200 && statusCode < 300 {
				d.Logger.Debug().Str("url", util.RedactURL(webhookUrl)).Int("status", statusCode).Msg("webhook: sent successfully")
			} else {
				d.Logger.Warn().Str("url", util.RedactURL(webhookUrl)).Int("status", statusCode).Msg("webhook: received non-success status")
			}
		}(url)
	}
}

// SendTestWebhook sends a test webhook with a simulated payload
// Returns error if any webhook URL does not respond with HTTP 200
func (d *Downloader) SendTestWebhook() error {
	urls := d.getWebhookUrls()
	if len(urls) == 0 {
		return nil
	}

	for _, url := range urls {
		if url == "" {
			continue
		}
		if err := d.TestWebhookUrl(url); err != nil {
			return err
		}
	}

	return nil
}

// TestWebhookUrl tests a single webhook URL with a simulated payload
// Returns error if the URL does not respond with HTTP 200
func (d *Downloader) TestWebhookUrl(url string) error {
	// Create a simulated test task with minimal required fields
	testTask := NewTask()
	testTask.Protocol = "http"
	testTask.Status = base.DownloadStatusDone
	testTask.Meta = &fetcher.FetcherMeta{
		Req: &base.Request{
			URL: "https://example.com/test-file.zip",
		},
		Opts: &base.Options{
			Name: "test-file.zip",
			Path: "/downloads",
		},
		Res: &base.Resource{
			Size: 1024 * 1024 * 100, // 100MB
			Files: []*base.FileInfo{
				{Name: "test-file.zip", Size: 1024 * 1024 * 100},
			},
		},
	}

	// Create test data
	testData := &WebhookData{
		Event: WebhookEventDownloadDone,
		Time:  time.Now().UnixMilli(),
		Payload: &WebhookPayload{
			Task: testTask,
		},
	}

	statusCode, err := d.sendWebhookToUrl(url, testData)
	if err != nil {
		return err
	}

	if statusCode != http.StatusOK {
		return fmt.Errorf("webhook test failed: %s returned status %d", url, statusCode)
	}

	return nil
}
