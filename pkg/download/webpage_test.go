package download

import (
	"archive/zip"
	"context"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// testWebpageFetcher talks to an httptest server on loopback, so the
// public-only SSRF guard is replaced by the scheme check only. The
// guard itself is covered by TestValidatePublicURLBlocksPrivateTargets
// and TestWebpageSSRFGuardBlocksLoopbackPage.
func testWebpageFetcher() *webpageFetcher {
	return &webpageFetcher{client: &http.Client{}}
}

func runWebpageJobForTest(t *testing.T, request *WebpageRequest, fetcher *webpageFetcher) *WebpageJob {
	t.Helper()
	options, err := request.resolveOptions()
	if err != nil {
		t.Fatal(err)
	}
	job := &WebpageJob{
		ID:      "test",
		URL:     request.URL,
		Status:  WebpageStatusRunning,
		Dir:     request.Dir,
		Failed:  []WebpageFailure{},
		name:    request.Name,
		options: options,
	}
	runWebpageJob(context.Background(), job, fetcher)
	return job.snapshot()
}

func readWebpageZip(t *testing.T, zipPath string) map[string]string {
	t.Helper()
	reader, err := zip.OpenReader(zipPath)
	if err != nil {
		t.Fatal(err)
	}
	defer reader.Close()
	entries := map[string]string{}
	for _, entry := range reader.File {
		file, err := entry.Open()
		if err != nil {
			t.Fatal(err)
		}
		body, err := io.ReadAll(file)
		file.Close()
		if err != nil {
			t.Fatal(err)
		}
		entries[entry.Name] = string(body)
	}
	return entries
}

func webpageTestServer(t *testing.T) *httptest.Server {
	t.Helper()
	mux := http.NewServeMux()
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		_, _ = w.Write([]byte(`<!DOCTYPE html><html><head><title>My Page</title>
<meta property="og:site_name" content="Example Site">
<link rel="stylesheet" href="/style.css">
<script src="/app.js"></script>
<style>.hero { background: url(/inline.png); }</style>
</head><body>
<img src="/img/logo.png" srcset="/img/logo.png 1x, /img/logo@2x.png 2x">
<img src="data:image/png;base64,iVBORw0KGgo=">
<img src="/missing.png">
<a href="/other">other page</a>
<a href="#frag">fragment</a>
</body></html>`))
	})
	mux.HandleFunc("/style.css", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/css")
		_, _ = w.Write([]byte("@import \"/theme.css\";\nbody { background: url('/img/bg.png'); }"))
	})
	mux.HandleFunc("/theme.css", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/css")
		_, _ = w.Write([]byte(".t { color: red; background: url(/img/deep.png); }"))
	})
	for _, assetPath := range []string{"/app.js", "/inline.png", "/img/logo.png", "/img/logo@2x.png", "/img/bg.png", "/img/deep.png"} {
		mux.HandleFunc(assetPath, func(w http.ResponseWriter, r *http.Request) {
			_, _ = w.Write([]byte("asset:" + r.URL.Path))
		})
	}
	mux.HandleFunc("/missing.png", func(w http.ResponseWriter, r *http.Request) {
		http.NotFound(w, r)
	})
	server := httptest.NewServer(mux)
	t.Cleanup(server.Close)
	return server
}

func TestWebpageDownloadSavesZipWithResources(t *testing.T) {
	server := webpageTestServer(t)
	dir := t.TempDir()
	job := runWebpageJobForTest(t, &WebpageRequest{URL: server.URL + "/", Dir: dir}, testWebpageFetcher())
	if job.Status != WebpageStatusDone {
		t.Fatalf("status = %q, error = %q", job.Status, job.Error)
	}
	// style.css, app.js, inline.png, logo, logo@2x, missing, theme.css, bg.png
	// (deep.png is two levels down through an imported stylesheet and is
	// not downloaded).
	if job.Total != 8 || job.Completed != 7 {
		t.Fatalf("total/completed = %d/%d, failed = %+v", job.Total, job.Completed, job.Failed)
	}
	if len(job.Failed) != 1 || !strings.HasSuffix(job.Failed[0].URL, "/missing.png") ||
		!strings.Contains(job.Failed[0].Reason, "404") {
		t.Fatalf("failed = %+v", job.Failed)
	}
	zipPath := filepath.Join(dir, "Example Site_Full_save.zip")
	if job.Dir != zipPath || job.File != zipPath {
		t.Fatalf("dir/file = %q/%q, want %q", job.Dir, job.File, zipPath)
	}
	entries := readWebpageZip(t, zipPath)
	html := entries["index.html"]
	for _, want := range []string{
		`href="assets/style.css"`,
		`src="assets/app.js"`,
		`url("assets/inline.png")`,
		`src="assets/logo.png"`,
		`assets/logo@2x.png 2x`,
		`href="` + server.URL + `/other"`,
		`src="` + server.URL + `/missing.png"`, // failed: absolute fallback
		`src="data:image/png;base64,iVBORw0KGgo="`,
	} {
		if !strings.Contains(html, want) {
			t.Errorf("index.html missing %q\n%s", want, html)
		}
	}
	if css := entries["assets/style.css"]; !strings.Contains(css, `@import "theme.css"`) ||
		!strings.Contains(css, `url("bg.png")`) {
		t.Errorf("style.css not rewritten: %s", css)
	}
	if theme := entries["assets/theme.css"]; !strings.Contains(theme, server.URL+"/img/deep.png") {
		t.Errorf("imported css reference should stay absolute: %s", theme)
	}
	if _, ok := entries["assets/deep.png"]; ok {
		t.Errorf("deep.png should not be downloaded")
	}
	// Nothing but the zip is left in the download directory.
	dirEntries, err := os.ReadDir(dir)
	if err != nil || len(dirEntries) != 1 {
		t.Fatalf("download dir entries = %v, %v", dirEntries, err)
	}
}

func TestWebpageHTMLOnlyMode(t *testing.T) {
	server := webpageTestServer(t)
	dir := t.TempDir()
	job := runWebpageJobForTest(t, &WebpageRequest{URL: server.URL + "/", Dir: dir, Mode: WebpageModeHTML}, testWebpageFetcher())
	if job.Status != WebpageStatusDone {
		t.Fatalf("status = %q, error = %q", job.Status, job.Error)
	}
	if job.Total != 0 || job.Completed != 0 || len(job.Failed) != 0 {
		t.Fatalf("job = %+v", job)
	}
	entries := readWebpageZip(t, filepath.Join(dir, "Example Site_HTML_only.zip"))
	if len(entries) != 1 {
		t.Fatalf("entries = %v", entries)
	}
	if !strings.Contains(entries["index.html"], `href="`+server.URL+`/style.css"`) {
		t.Errorf("references should stay absolute:\n%s", entries["index.html"])
	}
}

func TestWebpageExcludeCategoriesAndExternalHosts(t *testing.T) {
	external := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = w.Write([]byte("external"))
	}))
	defer external.Close()
	mux := http.NewServeMux()
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html")
		_, _ = w.Write([]byte(`<html><head><title>Page</title>
<link rel="stylesheet" href="/style.css"><script src="/app.js"></script></head>
<body><img src="/logo.png"><img src="` + external.URL + `/ext.png">
<iframe src="/frame.html"></iframe></body></html>`))
	})
	for _, assetPath := range []string{"/style.css", "/app.js", "/logo.png", "/frame.html"} {
		mux.HandleFunc(assetPath, func(w http.ResponseWriter, r *http.Request) {
			_, _ = w.Write([]byte("asset"))
		})
	}
	server := httptest.NewServer(mux)
	defer server.Close()

	dir := t.TempDir()
	job := runWebpageJobForTest(t, &WebpageRequest{
		URL:            server.URL + "/",
		Dir:            dir,
		Exclude:        []string{WebpageCategoryImages, WebpageCategoryFrames},
		SameDomainOnly: true,
	}, testWebpageFetcher())
	if job.Status != WebpageStatusDone {
		t.Fatalf("status = %q, error = %q", job.Status, job.Error)
	}
	// Only style.css and app.js are fetched; images, the frame and the
	// external image are excluded without counting as failures.
	if job.Total != 2 || job.Completed != 2 || len(job.Failed) != 0 {
		t.Fatalf("job = %+v", job)
	}
	entries := readWebpageZip(t, filepath.Join(dir, "Page_Full_save.zip"))
	if _, ok := entries["assets/logo.png"]; ok {
		t.Errorf("excluded image was downloaded")
	}
	if !strings.Contains(entries["index.html"], `src="`+server.URL+`/logo.png"`) {
		t.Errorf("excluded reference should stay absolute:\n%s", entries["index.html"])
	}
}

func TestWebpageZipNameFallsBackToHostAndNumbersCollisions(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html")
		_, _ = w.Write([]byte("<html><body>hi</body></html>"))
	}))
	defer server.Close()

	dir := t.TempDir()
	host := "127.0.0.1" // hostname without the test server's port
	existing := filepath.Join(dir, host+"_Full_save.zip")
	if err := os.WriteFile(existing, []byte("keep"), 0o644); err != nil {
		t.Fatal(err)
	}
	job := runWebpageJobForTest(t, &WebpageRequest{URL: server.URL, Dir: dir}, testWebpageFetcher())
	if job.Status != WebpageStatusDone {
		t.Fatalf("status = %q, error = %q", job.Status, job.Error)
	}
	if job.File != filepath.Join(dir, host+"_Full_save (2).zip") {
		t.Fatalf("file = %q", job.File)
	}
	if data, err := os.ReadFile(existing); err != nil || string(data) != "keep" {
		t.Fatalf("existing zip changed: %q, %v", data, err)
	}
}

func TestWebpageNameCannotEscapeDownloadDir(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html")
		_, _ = w.Write([]byte("<html><body>hi</body></html>"))
	}))
	defer server.Close()

	dir := t.TempDir()
	job := runWebpageJobForTest(t, &WebpageRequest{URL: server.URL, Dir: dir, Name: "../../evil"}, testWebpageFetcher())
	if job.Status != WebpageStatusDone {
		t.Fatalf("status = %q, error = %q", job.Status, job.Error)
	}
	if filepath.Dir(job.File) != dir {
		t.Fatalf("zip escaped download dir: %q", job.File)
	}
	if _, err := os.Stat(filepath.Join(filepath.Dir(dir), "evil_Full_save.zip")); !os.IsNotExist(err) {
		t.Fatalf("traversal zip created outside: %v", err)
	}
}

func TestWebpageSymlinkedZipNameIsNotFollowed(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html")
		_, _ = w.Write([]byte("<html><head><title>Page</title></head><body>hi</body></html>"))
	}))
	defer server.Close()

	dir := t.TempDir()
	outside := filepath.Join(t.TempDir(), "outside.zip")
	if err := os.Symlink(outside, filepath.Join(dir, "Page_Full_save.zip")); err != nil {
		t.Skipf("symlink unavailable: %v", err)
	}
	job := runWebpageJobForTest(t, &WebpageRequest{URL: server.URL, Dir: dir}, testWebpageFetcher())
	if job.Status != WebpageStatusDone {
		t.Fatalf("status = %q, error = %q", job.Status, job.Error)
	}
	if job.File != filepath.Join(dir, "Page_Full_save (2).zip") {
		t.Fatalf("file = %q", job.File)
	}
	if _, err := os.Stat(outside); !os.IsNotExist(err) {
		t.Fatalf("symlink target was written to: %v", err)
	}
}

func TestWebpageRequestOptionValidation(t *testing.T) {
	if _, err := (&WebpageRequest{Mode: "everything"}).resolveOptions(); err == nil {
		t.Error("unknown mode accepted")
	}
	if _, err := (&WebpageRequest{Exclude: []string{"videos"}}).resolveOptions(); err == nil {
		t.Error("unknown exclude category accepted")
	}
	options, err := (&WebpageRequest{Concurrency: 1, MaxResources: 99999}).resolveOptions()
	if err != nil {
		t.Fatal(err)
	}
	if options.concurrency != 2 {
		t.Errorf("concurrency = %d, want clamped to 2 (always parallel)", options.concurrency)
	}
	if options.maxResources != webpageHardMaxResources {
		t.Errorf("maxResources = %d, want hard cap", options.maxResources)
	}
}

func TestValidatePublicURLBlocksPrivateTargets(t *testing.T) {
	blocked := []string{
		"http://127.0.0.1/admin",
		"http://10.0.0.5/",
		"http://192.168.1.1/",
		"http://172.16.0.1/",
		"http://[::1]/",
		"http://169.254.169.254/latest/meta-data/",
		"http://0.0.0.0/",
		"file:///etc/passwd",
		"ftp://example.com/file",
		"http://user:pass@example.com/",
		"javascript:alert(1)",
	}
	for _, raw := range blocked {
		if err := validatePublicURL(context.Background(), raw); err == nil {
			t.Errorf("validatePublicURL(%q) = nil, want blocked", raw)
		}
	}
	for _, raw := range []string{"file:///etc/passwd", "ftp://example.com/file", "http://user:pass@example.com/", "javascript:alert(1)"} {
		if err := validateWebpageURL(raw); err == nil {
			t.Errorf("validateWebpageURL(%q) = nil, want rejected", raw)
		}
	}
}

func TestWebpageSSRFGuardBlocksLoopbackPage(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html")
		_, _ = w.Write([]byte("<html><body>secret</body></html>"))
	}))
	defer server.Close()

	dir := t.TempDir()
	fetcher := &webpageFetcher{client: &http.Client{}, validate: validatePublicURL}
	job := runWebpageJobForTest(t, &WebpageRequest{URL: server.URL, Dir: dir}, fetcher)
	if job.Status != WebpageStatusError {
		t.Fatalf("status = %q, want error", job.Status)
	}
	entries, err := os.ReadDir(dir)
	if err != nil || len(entries) != 0 {
		t.Fatalf("files written for blocked page: %v, %v", entries, err)
	}
}

func TestWebpageNonHTMLIsAnError(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/pdf")
		_, _ = w.Write([]byte("%PDF-1.7 not html"))
	}))
	defer server.Close()

	job := runWebpageJobForTest(t, &WebpageRequest{URL: server.URL, Dir: t.TempDir()}, testWebpageFetcher())
	if job.Status != WebpageStatusError || !strings.Contains(job.Error, "application/pdf") {
		t.Fatalf("job = %+v", job)
	}
}

func TestParseSrcsetKeepsDataURIWhole(t *testing.T) {
	candidates := parseSrcset("data:image/png;base64,AAAA 1x, /a.png 2x, /b.png")
	if len(candidates) != 3 {
		t.Fatalf("candidates = %+v", candidates)
	}
	if candidates[0].url != "data:image/png;base64,AAAA" || candidates[0].descriptor != "1x" {
		t.Fatalf("data candidate = %+v", candidates[0])
	}
	if candidates[1].url != "/a.png" || candidates[2].url != "/b.png" {
		t.Fatalf("candidates = %+v", candidates)
	}
	// Commas inside a URL (image CDN transforms) stay intact.
	candidates = parseSrcset("/img,w_100.png 1x, /img,w_200.png, /c.png 2x")
	if len(candidates) != 3 || candidates[0].url != "/img,w_100.png" ||
		candidates[1].url != "/img,w_200.png" || candidates[1].descriptor != "" ||
		candidates[2].url != "/c.png" || candidates[2].descriptor != "2x" {
		t.Fatalf("candidates = %+v", candidates)
	}
}

func TestWebpageExcludedResourcesDoNotEatTheCap(t *testing.T) {
	mux := http.NewServeMux()
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html")
		_, _ = w.Write([]byte(`<html><head><title>Page</title></head><body>
<img src="/1.png"><img src="/2.png"><img src="/3.png">
<script src="/app.js"></script></body></html>`))
	})
	for _, assetPath := range []string{"/1.png", "/2.png", "/3.png", "/app.js"} {
		mux.HandleFunc(assetPath, func(w http.ResponseWriter, r *http.Request) {
			_, _ = w.Write([]byte("asset"))
		})
	}
	server := httptest.NewServer(mux)
	defer server.Close()

	job := runWebpageJobForTest(t, &WebpageRequest{
		URL:          server.URL + "/",
		Dir:          t.TempDir(),
		Exclude:      []string{WebpageCategoryImages},
		MaxResources: 1,
	}, testWebpageFetcher())
	if job.Status != WebpageStatusDone || job.Total != 1 || job.Completed != 1 || len(job.Failed) != 0 {
		t.Fatalf("job = %+v", job)
	}
}

func TestWebpageTotalLimitHoldsUnderParallelDownloads(t *testing.T) {
	mux := http.NewServeMux()
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html")
		body := "<html><head><title>Page</title></head><body>"
		for i := 0; i < 8; i++ {
			body += `<img src="/img` + string(rune('0'+i)) + `.png">`
		}
		_, _ = w.Write([]byte(body + "</body></html>"))
	})
	for i := 0; i < 8; i++ {
		mux.HandleFunc("/img"+string(rune('0'+i))+".png", func(w http.ResponseWriter, r *http.Request) {
			// No Content-Length: the budget must be accounted while streaming.
			w.(http.Flusher).Flush()
			_, _ = w.Write(make([]byte, 1024))
		})
	}
	server := httptest.NewServer(mux)
	defer server.Close()

	dir := t.TempDir()
	job := runWebpageJobForTest(t, &WebpageRequest{
		URL:           server.URL + "/",
		Dir:           dir,
		MaxTotalBytes: 3072,
		Concurrency:   8,
	}, testWebpageFetcher())
	if job.Status != WebpageStatusDone {
		t.Fatalf("status = %q, error = %q", job.Status, job.Error)
	}
	if job.Completed != 3 || len(job.Failed) != 5 {
		t.Fatalf("completed/failed = %d/%d (%+v)", job.Completed, len(job.Failed), job.Failed)
	}
	for _, failure := range job.Failed {
		if !strings.Contains(failure.Reason, "total size limit") {
			t.Errorf("failure reason = %q", failure.Reason)
		}
	}
	entries := readWebpageZip(t, job.File)
	saved := 0
	for name := range entries {
		if strings.HasPrefix(name, "assets/") {
			saved++
		}
	}
	if saved != 3 {
		t.Errorf("saved assets = %d, want 3", saved)
	}
}
