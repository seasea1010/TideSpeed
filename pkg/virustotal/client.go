// Package virustotal is a minimal VirusTotal API v3 client used for
// hash lookups and, only after explicit user confirmation, file uploads.
//
// The API key is sent in the x-apikey header and is never included in
// error messages or logs by this package.
package virustotal

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime/multipart"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"time"
)

const (
	DefaultBaseURL = "https://www.virustotal.com/api/v3"
	// DirectUploadLimit is the largest file VirusTotal accepts on the
	// plain POST /files endpoint; bigger files need an upload URL first.
	DirectUploadLimit = 32 << 20 // 32 MiB
	maxResponseBytes  = 4 << 20
)

var (
	ErrNoAPIKey     = errors.New("virustotal: api key is not configured")
	ErrNotFound     = errors.New("virustotal: file not found")
	ErrRateLimited  = errors.New("virustotal: rate limit exceeded")
	ErrUnauthorized = errors.New("virustotal: api key was rejected")
)

// Detection is one engine verdict worth showing to the user.
type Detection struct {
	Engine string `json:"engine"`
	Result string `json:"result"`
}

// Report is the user-facing summary of a VirusTotal file report. It is
// also what gets stored on a task after an automatic lookup.
type Report struct {
	SHA256           string      `json:"sha256"`
	Found            bool        `json:"found"`
	Malicious        int         `json:"malicious"`
	Suspicious       int         `json:"suspicious"`
	Harmless         int         `json:"harmless"`
	Undetected       int         `json:"undetected"`
	Total            int         `json:"total"`
	Detections       []Detection `json:"detections,omitempty"`
	LastAnalysisDate int64       `json:"lastAnalysisDate,omitempty"` // unix seconds
	MeaningfulName   string      `json:"meaningfulName,omitempty"`
	Permalink        string      `json:"permalink,omitempty"`
	CheckedAt        int64       `json:"checkedAt,omitempty"` // unix seconds, local check time
}

// Detected reports whether any engine flagged the file.
func (r *Report) Detected() int {
	if r == nil {
		return 0
	}
	return r.Malicious + r.Suspicious
}

type Client struct {
	APIKey     string
	BaseURL    string
	HTTPClient *http.Client
	// PollInterval and PollTimeout bound UploadAndWait. Zero values use
	// defaults; tests shrink them.
	PollInterval time.Duration
	PollTimeout  time.Duration
}

func NewClient(apiKey string) *Client {
	return &Client{APIKey: strings.TrimSpace(apiKey), BaseURL: DefaultBaseURL}
}

func (c *Client) httpClient() *http.Client {
	if c.HTTPClient != nil {
		return c.HTTPClient
	}
	return &http.Client{Timeout: 60 * time.Second}
}

// uploadHTTPClient is used only for the file upload POST. A large file
// on a slow uplink legitimately takes far longer than the 60s budget
// that suits the JSON calls, so the upload gets its own generous
// timeout; ctx cancellation still applies.
func (c *Client) uploadHTTPClient() *http.Client {
	if c.HTTPClient != nil {
		return c.HTTPClient
	}
	return &http.Client{Timeout: 30 * time.Minute}
}

// validateUploadURL checks a server-provided upload URL before the API
// key and the file are sent to it. With the default base URL the target
// must be https on virustotal.com or a subdomain; with a custom base
// URL (tests, proxies) it must stay on that same scheme and host.
func (c *Client) validateUploadURL(raw string) error {
	u, err := url.Parse(raw)
	if err != nil || u.Host == "" || u.User != nil {
		return errors.New("virustotal: invalid upload url")
	}
	base, err := url.Parse(c.baseURL())
	if err != nil {
		return errors.New("virustotal: invalid base url")
	}
	if strings.EqualFold(base.Host, "www.virustotal.com") {
		host := strings.ToLower(u.Hostname())
		if u.Scheme != "https" || (host != "virustotal.com" && !strings.HasSuffix(host, ".virustotal.com")) {
			return errors.New("virustotal: upload url host is not virustotal.com")
		}
		return nil
	}
	if u.Scheme != base.Scheme || !strings.EqualFold(u.Host, base.Host) {
		return errors.New("virustotal: upload url does not match the api host")
	}
	return nil
}

func (c *Client) baseURL() string {
	if strings.TrimSpace(c.BaseURL) == "" {
		return DefaultBaseURL
	}
	return strings.TrimRight(c.BaseURL, "/")
}

// LookupHash queries the report for a SHA-256 hash. It never uploads
// anything. A hash VirusTotal has never seen yields ErrNotFound.
func (c *Client) LookupHash(ctx context.Context, sha256 string) (*Report, error) {
	if c.APIKey == "" {
		return nil, ErrNoAPIKey
	}
	sha256 = strings.ToLower(strings.TrimSpace(sha256))
	var payload fileResponse
	status, err := c.doJSON(ctx, http.MethodGet, c.baseURL()+"/files/"+sha256, nil, "", &payload)
	if err != nil {
		return nil, err
	}
	if status == http.StatusNotFound {
		return nil, ErrNotFound
	}
	if err := statusError(status); err != nil {
		return nil, err
	}
	return payload.toReport(sha256), nil
}

// UploadFile uploads the file for analysis and returns the analysis id.
// Callers must only invoke this after the user explicitly agreed to
// share the file with VirusTotal.
func (c *Client) UploadFile(ctx context.Context, path string) (string, error) {
	if c.APIKey == "" {
		return "", ErrNoAPIKey
	}
	info, err := os.Stat(path)
	if err != nil {
		return "", err
	}
	uploadURL := c.baseURL() + "/files"
	if info.Size() > DirectUploadLimit {
		var payload struct {
			Data string `json:"data"`
		}
		status, err := c.doJSON(ctx, http.MethodGet, c.baseURL()+"/files/upload_url", nil, "", &payload)
		if err != nil {
			return "", err
		}
		if err := statusError(status); err != nil {
			return "", err
		}
		if payload.Data == "" {
			return "", errors.New("virustotal: empty upload url")
		}
		if err := c.validateUploadURL(payload.Data); err != nil {
			return "", err
		}
		uploadURL = payload.Data
	}

	file, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer file.Close()

	// Stream the multipart body through a pipe so large files are not
	// buffered in memory.
	reader, writer := io.Pipe()
	multipartWriter := multipart.NewWriter(writer)
	go func() {
		part, err := multipartWriter.CreateFormFile("file", filepath.Base(path))
		if err == nil {
			_, err = io.Copy(part, file)
		}
		if err == nil {
			err = multipartWriter.Close()
		}
		_ = writer.CloseWithError(err)
	}()

	var payload struct {
		Data struct {
			ID string `json:"id"`
		} `json:"data"`
	}
	status, err := c.doJSONWithClient(ctx, c.uploadHTTPClient(), http.MethodPost, uploadURL, reader, multipartWriter.FormDataContentType(), &payload)
	if err != nil {
		return "", err
	}
	if err := statusError(status); err != nil {
		return "", err
	}
	if payload.Data.ID == "" {
		return "", errors.New("virustotal: empty analysis id")
	}
	return payload.Data.ID, nil
}

// UploadAndWait uploads the file and polls the analysis until it
// completes, then returns the report for sha256.
func (c *Client) UploadAndWait(ctx context.Context, path, sha256 string) (*Report, error) {
	analysisID, err := c.UploadFile(ctx, path)
	if err != nil {
		return nil, err
	}
	interval := c.PollInterval
	if interval <= 0 {
		interval = 15 * time.Second
	}
	timeout := c.PollTimeout
	if timeout <= 0 {
		timeout = 10 * time.Minute
	}
	deadline := time.Now().Add(timeout)
	for {
		done, err := c.analysisCompleted(ctx, analysisID)
		if err != nil {
			return nil, err
		}
		if done {
			return c.LookupHash(ctx, sha256)
		}
		if time.Now().After(deadline) {
			return nil, errors.New("virustotal: analysis did not finish in time")
		}
		select {
		case <-ctx.Done():
			return nil, ctx.Err()
		case <-time.After(interval):
		}
	}
}

func (c *Client) analysisCompleted(ctx context.Context, analysisID string) (bool, error) {
	var payload struct {
		Data struct {
			Attributes struct {
				Status string `json:"status"`
			} `json:"attributes"`
		} `json:"data"`
	}
	status, err := c.doJSON(ctx, http.MethodGet, c.baseURL()+"/analyses/"+analysisID, nil, "", &payload)
	if err != nil {
		return false, err
	}
	if err := statusError(status); err != nil {
		return false, err
	}
	return payload.Data.Attributes.Status == "completed", nil
}

func statusError(status int) error {
	switch {
	case status >= 200 && status < 300:
		return nil
	case status == http.StatusTooManyRequests:
		return ErrRateLimited
	case status == http.StatusUnauthorized || status == http.StatusForbidden:
		return ErrUnauthorized
	case status == http.StatusNotFound:
		return ErrNotFound
	default:
		return fmt.Errorf("virustotal: request failed with status %d", status)
	}
}

// doJSON performs one API request. The response body is only decoded on
// success; error bodies are discarded so nothing unexpected (and never
// the API key, which only travels in the request header) leaks into
// errors or logs.
func (c *Client) doJSON(ctx context.Context, method, url string, body io.Reader, contentType string, out any) (int, error) {
	return c.doJSONWithClient(ctx, c.httpClient(), method, url, body, contentType, out)
}

func (c *Client) doJSONWithClient(ctx context.Context, client *http.Client, method, url string, body io.Reader, contentType string, out any) (int, error) {
	req, err := http.NewRequestWithContext(ctx, method, url, body)
	if err != nil {
		return 0, err
	}
	req.Header.Set("x-apikey", c.APIKey)
	req.Header.Set("Accept", "application/json")
	if contentType != "" {
		req.Header.Set("Content-Type", contentType)
	}
	resp, err := client.Do(req)
	if err != nil {
		return 0, err
	}
	defer resp.Body.Close()
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, maxResponseBytes))
		return resp.StatusCode, nil
	}
	data, err := io.ReadAll(io.LimitReader(resp.Body, maxResponseBytes))
	if err != nil {
		return resp.StatusCode, err
	}
	if out != nil && len(bytes.TrimSpace(data)) > 0 {
		if err := json.Unmarshal(data, out); err != nil {
			return resp.StatusCode, fmt.Errorf("virustotal: decode response: %w", err)
		}
	}
	return resp.StatusCode, nil
}

type fileResponse struct {
	Data struct {
		ID         string `json:"id"`
		Attributes struct {
			MeaningfulName    string `json:"meaningful_name"`
			LastAnalysisDate  int64  `json:"last_analysis_date"`
			LastAnalysisStats struct {
				Malicious        int `json:"malicious"`
				Suspicious       int `json:"suspicious"`
				Harmless         int `json:"harmless"`
				Undetected       int `json:"undetected"`
				Timeout          int `json:"timeout"`
				Failure          int `json:"failure"`
				TypeUnsupported  int `json:"type-unsupported"`
				ConfirmedTimeout int `json:"confirmed-timeout"`
			} `json:"last_analysis_stats"`
			LastAnalysisResults map[string]struct {
				Category string `json:"category"`
				Result   string `json:"result"`
			} `json:"last_analysis_results"`
		} `json:"attributes"`
	} `json:"data"`
}

func (r *fileResponse) toReport(sha256 string) *Report {
	stats := r.Data.Attributes.LastAnalysisStats
	report := &Report{
		SHA256:           sha256,
		Found:            true,
		Malicious:        stats.Malicious,
		Suspicious:       stats.Suspicious,
		Harmless:         stats.Harmless,
		Undetected:       stats.Undetected,
		LastAnalysisDate: r.Data.Attributes.LastAnalysisDate,
		MeaningfulName:   r.Data.Attributes.MeaningfulName,
		Permalink:        "https://www.virustotal.com/gui/file/" + sha256,
		CheckedAt:        time.Now().Unix(),
	}
	report.Total = stats.Malicious + stats.Suspicious + stats.Harmless + stats.Undetected +
		stats.Timeout + stats.Failure + stats.TypeUnsupported + stats.ConfirmedTimeout
	for engine, result := range r.Data.Attributes.LastAnalysisResults {
		if result.Category == "malicious" || result.Category == "suspicious" {
			name := result.Result
			if name == "" {
				name = result.Category
			}
			report.Detections = append(report.Detections, Detection{Engine: engine, Result: name})
		}
	}
	sort.Slice(report.Detections, func(i, j int) bool {
		return report.Detections[i].Engine < report.Detections[j].Engine
	})
	if len(report.Detections) > 10 {
		report.Detections = report.Detections[:10]
	}
	return report
}
