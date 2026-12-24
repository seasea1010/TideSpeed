package api

import (
	"encoding/json"
	"net/http"
	"testing"
	"time"

	"github.com/GopeedLab/gopeed/pkg/download"
	restmodel "github.com/GopeedLab/gopeed/pkg/rest/model"
)

func TestWebpageJobEndpoints(t *testing.T) {
	d := download.NewDownloader(&download.DownloaderConfig{StorageDir: t.TempDir()})
	if err := d.Setup(); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		if err := d.Close(); err != nil {
			t.Error(err)
		}
	})
	service, err := NewService(d)
	if err != nil {
		t.Fatal(err)
	}

	// Invalid requests are rejected synchronously with an error envelope.
	for _, body := range []string{
		`{"url":"file:///etc/passwd"}`,
		`{"url":"https://example.com/","mode":"everything"}`,
		`{"url":"https://example.com/","exclude":["videos"]}`,
		`{}`,
	} {
		status, response := service.JSON(http.MethodPost, "/api/v1/webpage", nil, []byte(body), nil)
		var result restmodel.Result[any]
		if err := json.Unmarshal(response, &result); err != nil {
			t.Fatal(err)
		}
		if status != http.StatusOK || result.Code == restmodel.CodeOk {
			t.Errorf("POST %s = status %d code %d, want error envelope", body, status, result.Code)
		}
	}

	// Unknown job id is a 404.
	status, _ := service.JSON(http.MethodGet, "/api/v1/webpage/no-such-job", nil, nil, nil)
	if status != http.StatusNotFound {
		t.Errorf("GET unknown job status = %d, want 404", status)
	}

	// A loopback page starts a job that then fails the SSRF guard, and
	// the failure is visible through the poll endpoint.
	dir := t.TempDir()
	created := serviceTestRequest[map[string]any](t, service, http.MethodPost, "/api/v1/webpage",
		map[string]any{"url": "http://127.0.0.1:9/secret", "dir": dir})
	id, _ := created["id"].(string)
	if id == "" {
		t.Fatalf("created = %v", created)
	}
	deadline := time.Now().Add(10 * time.Second)
	for {
		job := serviceTestRequest[*download.WebpageJob](t, service, http.MethodGet, "/api/v1/webpage/"+id, nil)
		if job.Status == download.WebpageStatusError {
			if job.Error == "" {
				t.Fatal("error job without a reason")
			}
			break
		}
		if job.Status != download.WebpageStatusRunning {
			t.Fatalf("unexpected job status %q", job.Status)
		}
		if time.Now().After(deadline) {
			t.Fatal("job did not finish")
		}
		time.Sleep(50 * time.Millisecond)
	}
}
