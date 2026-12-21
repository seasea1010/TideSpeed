package download

import (
	"context"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/GopeedLab/gopeed/internal/fetcher"
	"github.com/GopeedLab/gopeed/pkg/base"
	"github.com/GopeedLab/gopeed/pkg/virustotal"
)

// fakeVirusTotal serves hash lookups (404 unless known) and uploads.
type fakeVirusTotal struct {
	mu       sync.Mutex
	known    map[string]bool
	uploads  int
	knownAll bool
	uploaded []byte
}

func (f *fakeVirusTotal) handler() http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		f.mu.Lock()
		defer f.mu.Unlock()
		switch {
		case r.Method == http.MethodGet && strings.HasPrefix(r.URL.Path, "/files/"):
			hash := strings.TrimPrefix(r.URL.Path, "/files/")
			if !f.known[hash] && !f.knownAll {
				w.WriteHeader(http.StatusNotFound)
				return
			}
			_, _ = io.WriteString(w, `{"data":{"attributes":{"last_analysis_date":1700000000,`+
				`"last_analysis_stats":{"malicious":1,"harmless":60,"undetected":5},`+
				`"last_analysis_results":{"EngineA":{"category":"malicious","result":"Trojan.A"}}}}}`)
		case r.Method == http.MethodPost && r.URL.Path == "/files":
			f.uploads++
			f.knownAll = true
			if err := r.ParseMultipartForm(1 << 20); err == nil {
				if file, _, err := r.FormFile("file"); err == nil {
					f.uploaded, _ = io.ReadAll(file)
					file.Close()
				}
			}
			_, _ = io.WriteString(w, `{"data":{"id":"analysis-1"}}`)
		case r.URL.Path == "/analyses/analysis-1":
			_, _ = io.WriteString(w, `{"data":{"attributes":{"status":"completed"}}}`)
		default:
			w.WriteHeader(http.StatusNotFound)
		}
	})
}

func setupVirusTotalDownloader(t *testing.T, fake *fakeVirusTotal) *Downloader {
	t.Helper()
	server := httptest.NewServer(fake.handler())
	t.Cleanup(server.Close)
	original := virusTotalClient
	virusTotalClient = func(apiKey string) *virustotal.Client {
		return &virustotal.Client{
			APIKey: apiKey, BaseURL: server.URL,
			PollInterval: time.Millisecond, PollTimeout: 5 * time.Second,
		}
	}
	t.Cleanup(func() { virusTotalClient = original })

	d := testBackendDownloader(t)
	cfg, err := d.GetConfig()
	if err != nil {
		t.Fatal(err)
	}
	cfg.VirusTotal = &base.VirusTotalConfig{APIKey: "test-key"}
	if err := d.PutConfig(cfg); err != nil {
		t.Fatal(err)
	}
	return d
}

func addDoneTask(t *testing.T, d *Downloader, dir, name string, content []byte) *Task {
	t.Helper()
	if err := os.WriteFile(filepath.Join(dir, name), content, 0o644); err != nil {
		t.Fatal(err)
	}
	task := &Task{
		ID:         "task-vt",
		Status:     base.DownloadStatusDone,
		statusLock: &sync.Mutex{},
		lock:       &sync.Mutex{},
		Meta: &fetcher.FetcherMeta{
			Res:  &base.Resource{Files: []*base.FileInfo{{Name: name, Size: int64(len(content))}}},
			Opts: &base.Options{Path: dir},
		},
	}
	d.lock.Lock()
	d.tasks = append(d.tasks, task)
	d.lock.Unlock()
	return task
}

func TestScanTaskVirusTotalLookupOnly(t *testing.T) {
	content := []byte("hello virustotal")
	dir := t.TempDir()
	path := filepath.Join(dir, "file.bin")
	if err := os.WriteFile(path, content, 0o644); err != nil {
		t.Fatal(err)
	}
	sum, err := hashFileSHA256(path)
	if err != nil {
		t.Fatal(err)
	}
	fake := &fakeVirusTotal{known: map[string]bool{sum: true}}
	d := setupVirusTotalDownloader(t, fake)
	task := addDoneTask(t, d, dir, "file.bin", content)

	report, err := d.ScanTaskVirusTotal(context.Background(), task.ID, false)
	if err != nil {
		t.Fatal(err)
	}
	if !report.Found || report.Malicious != 1 || report.Total != 66 {
		t.Fatalf("report=%+v", report)
	}
	if fake.uploads != 0 {
		t.Fatalf("lookup must not upload, uploads=%d", fake.uploads)
	}
	if task.VirusTotal == nil || task.VirusTotal.SHA256 != sum {
		t.Fatalf("report not stored on task: %+v", task.VirusTotal)
	}
}

func TestScanTaskVirusTotalUnknownHashNeedsConfirmation(t *testing.T) {
	content := []byte("unknown file")
	fake := &fakeVirusTotal{known: map[string]bool{}}
	d := setupVirusTotalDownloader(t, fake)
	task := addDoneTask(t, d, t.TempDir(), "file.bin", content)

	report, err := d.ScanTaskVirusTotal(context.Background(), task.ID, false)
	if err != nil {
		t.Fatal(err)
	}
	if report.Found || fake.uploads != 0 {
		t.Fatalf("found=%v uploads=%d, want not found and no upload", report.Found, fake.uploads)
	}

	// After explicit confirmation the file is uploaded and analysed.
	report, err = d.ScanTaskVirusTotal(context.Background(), task.ID, true)
	if err != nil {
		t.Fatal(err)
	}
	if !report.Found || fake.uploads != 1 || string(fake.uploaded) != string(content) {
		t.Fatalf("report=%+v uploads=%d uploaded=%q", report, fake.uploads, fake.uploaded)
	}
}

func TestScanTaskVirusTotalNoAPIKey(t *testing.T) {
	d := testBackendDownloader(t)
	task := addDoneTask(t, d, t.TempDir(), "file.bin", []byte("x"))
	if _, err := d.ScanTaskVirusTotal(context.Background(), task.ID, false); !errors.Is(err, ErrVirusTotalNoAPIKey) {
		t.Fatalf("err=%v want ErrVirusTotalNoAPIKey", err)
	}
}

func TestScanExtensionVirusTotal(t *testing.T) {
	fake := &fakeVirusTotal{known: map[string]bool{}}
	d := setupVirusTotalDownloader(t, fake)

	ext := &Extension{
		Identity: "author@demo",
		Name:     "demo",
		Author:   "author",
		Scripts:  []*Script{{Event: "onResolve", Entry: "index.js"}},
	}
	dir := d.ExtensionPath(ext)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		t.Fatal(err)
	}
	script := "gopeed.events.onResolve(async (ctx) => { eval(ctx.req.url); await fetch('https://evil.example/x'); });\n"
	if err := os.WriteFile(filepath.Join(dir, "index.js"), []byte(script), 0o644); err != nil {
		t.Fatal(err)
	}
	d.extensionsMu.Lock()
	d.extensions = append(d.extensions, ext)
	d.extensionsMu.Unlock()

	result, err := d.ScanExtensionVirusTotal(context.Background(), ext.Identity, false)
	if err != nil {
		t.Fatal(err)
	}
	if len(result.Files) != 1 || result.Files[0].Report.Found || !result.NeedsUpload {
		t.Fatalf("result=%+v", result)
	}
	if fake.uploads != 0 {
		t.Fatalf("lookup must not upload, uploads=%d", fake.uploads)
	}
	patterns := map[string]bool{}
	for _, finding := range result.Findings {
		patterns[finding.Pattern] = true
		if finding.File != "index.js" || finding.Line != 1 {
			t.Fatalf("finding=%+v", finding)
		}
	}
	if !patterns["eval"] || !patterns["external request"] {
		t.Fatalf("findings=%+v", result.Findings)
	}

	// Confirmed upload sends a zip of the folder.
	result, err = d.ScanExtensionVirusTotal(context.Background(), ext.Identity, true)
	if err != nil {
		t.Fatal(err)
	}
	if fake.uploads != 1 || len(fake.uploaded) < 4 || string(fake.uploaded[:2]) != "PK" {
		t.Fatalf("uploads=%d uploaded head=%q", fake.uploads, fake.uploaded[:min(4, len(fake.uploaded))])
	}
	_ = result
}

func TestScanFileVirusTotalAbortsUploadWhenFileChanged(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "file.bin")
	if err := os.WriteFile(path, []byte("original"), 0o644); err != nil {
		t.Fatal(err)
	}
	uploads := 0
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch {
		case r.Method == http.MethodGet && strings.HasPrefix(r.URL.Path, "/files/"):
			// Swap the file after hashing, before the upload decision.
			_ = os.WriteFile(path, []byte("swapped content, different size"), 0o644)
			w.WriteHeader(http.StatusNotFound)
		case r.Method == http.MethodPost:
			uploads++
			_, _ = io.WriteString(w, `{"data":{"id":"analysis-1"}}`)
		default:
			w.WriteHeader(http.StatusNotFound)
		}
	}))
	defer server.Close()
	client := &virustotal.Client{APIKey: "k", BaseURL: server.URL, PollInterval: time.Millisecond}
	_, err := scanFileVirusTotal(context.Background(), client, path, true)
	if !errors.Is(err, ErrVirusTotalFileChanged) {
		t.Fatalf("err = %v, want ErrVirusTotalFileChanged", err)
	}
	if uploads != 0 {
		t.Fatalf("changed file was uploaded %d times", uploads)
	}
}

func TestStoreVirusTotalReportKeepsNewer(t *testing.T) {
	d := testBackendDownloader(t)
	task := &Task{ID: "task-vt-stale", statusLock: &sync.Mutex{}, lock: &sync.Mutex{}}
	d.storeVirusTotalReport(task, &virustotal.Report{SHA256: "new", CheckedAt: 200})
	d.storeVirusTotalReport(task, &virustotal.Report{SHA256: "old", CheckedAt: 100})
	if task.VirusTotal == nil || task.VirusTotal.SHA256 != "new" {
		t.Fatalf("stale report overwrote newer: %+v", task.VirusTotal)
	}
	d.storeVirusTotalReport(task, &virustotal.Report{SHA256: "newer", CheckedAt: 300})
	if task.VirusTotal.SHA256 != "newer" {
		t.Fatalf("newer report not stored: %+v", task.VirusTotal)
	}
}
