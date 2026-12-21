package download

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/GopeedLab/gopeed/internal/fetcher"
	"github.com/GopeedLab/gopeed/pkg/base"
)

func TestSanitizeTaskNames(t *testing.T) {
	meta := &fetcher.FetcherMeta{
		Opts: &base.Options{Name: "../../evil.txt", Path: "/downloads"},
		Res: &base.Resource{
			Name: "..\\..\\folder",
			Files: []*base.FileInfo{
				{Name: "/etc/passwd", Path: "../../outside"},
				{Name: "..", Path: "sub/dir"},
				{Name: "normal.zip", Path: "a/../b"},
			},
		},
	}
	sanitizeTaskNames(meta)
	if meta.Opts.Name != "evil.txt" {
		t.Fatalf("opts name = %q", meta.Opts.Name)
	}
	if meta.Res.Name != "folder" {
		t.Fatalf("res name = %q", meta.Res.Name)
	}
	if meta.Res.Files[0].Name != "passwd" || meta.Res.Files[0].Path != "" {
		t.Fatalf("file0 = %+v", meta.Res.Files[0])
	}
	if meta.Res.Files[1].Name != "download" || meta.Res.Files[1].Path != "sub/dir" {
		t.Fatalf("file1 = %+v", meta.Res.Files[1])
	}
	if meta.Res.Files[2].Path != "" {
		t.Fatalf("file2 path = %q", meta.Res.Files[2].Path)
	}

	traversalOnly := &fetcher.FetcherMeta{
		Opts: &base.Options{Name: "../.."},
		Res:  &base.Resource{Name: "../..", Files: []*base.FileInfo{{Name: "x"}}},
	}
	sanitizeTaskNames(traversalOnly)
	if traversalOnly.Opts.Name != "" || traversalOnly.Res.Name != "download" {
		t.Fatalf("traversal only = %+v / %+v", traversalOnly.Opts, traversalOnly.Res)
	}
}

func forceDeleteTask(dir string, res *base.Resource, optsName string) *Task {
	task := NewTask()
	task.Meta = &fetcher.FetcherMeta{
		Req:  &base.Request{URL: "https://example.com/x"},
		Opts: &base.Options{Path: dir, Name: optsName},
		Res:  res,
	}
	return task
}

func TestValidatedForceDeleteTarget(t *testing.T) {
	dir := t.TempDir()
	downloadDir := filepath.Join(dir, "downloads")
	if err := os.MkdirAll(filepath.Join(downloadDir, "folder"), 0o755); err != nil {
		t.Fatal(err)
	}

	// Normal folder task inside the download directory.
	task := forceDeleteTask(downloadDir, &base.Resource{
		Name:  "folder",
		Files: []*base.FileInfo{{Name: "a.txt"}},
	}, "")
	target, isDir, err := validatedForceDeleteTarget(task)
	if err != nil || !isDir || target != filepath.Join(downloadDir, "folder") {
		t.Fatalf("folder target = %q %v %v", target, isDir, err)
	}

	// Crafted rename escaping the download directory.
	task = forceDeleteTask(downloadDir, &base.Resource{
		Name:  "folder",
		Files: []*base.FileInfo{{Name: "a.txt"}},
	}, "../..")
	if _, _, err := validatedForceDeleteTarget(task); err == nil {
		t.Fatal("expected refusal for opts.name traversal")
	}

	// Crafted resource name escaping.
	task = forceDeleteTask(downloadDir, &base.Resource{
		Name:  "../outside",
		Files: []*base.FileInfo{{Name: "a.txt"}},
	}, "")
	if _, _, err := validatedForceDeleteTarget(task); err == nil {
		t.Fatal("expected refusal for res.name traversal")
	}

	// Single file with traversing subdirectory.
	task = forceDeleteTask(downloadDir, &base.Resource{
		Files: []*base.FileInfo{{Name: "a.txt", Path: "../../outside"}},
	}, "")
	if _, _, err := validatedForceDeleteTarget(task); err == nil {
		t.Fatal("expected refusal for file.path traversal")
	}

	// Single file inside a subdirectory is fine.
	task = forceDeleteTask(downloadDir, &base.Resource{
		Files: []*base.FileInfo{{Name: "a.txt", Path: "sub"}},
	}, "")
	if _, isDir, err := validatedForceDeleteTarget(task); err != nil || isDir {
		t.Fatalf("single file target: isDir=%v err=%v", isDir, err)
	}

	// The download directory itself is never a target.
	task = forceDeleteTask(downloadDir, &base.Resource{
		Name:  ".",
		Files: []*base.FileInfo{{Name: "a.txt"}},
	}, "")
	if _, _, err := validatedForceDeleteTarget(task); err == nil {
		t.Fatal("expected refusal for download directory itself")
	}

	// Empty download directory proves nothing.
	task = forceDeleteTask("", &base.Resource{
		Name:  "folder",
		Files: []*base.FileInfo{{Name: "a.txt"}},
	}, "")
	if _, _, err := validatedForceDeleteTarget(task); err == nil {
		t.Fatal("expected refusal for empty download directory")
	}
}

func TestValidatedForceDeleteTargetSymlinkEscape(t *testing.T) {
	dir := t.TempDir()
	downloadDir := filepath.Join(dir, "downloads")
	outside := filepath.Join(dir, "outside")
	if err := os.MkdirAll(downloadDir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(outside, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(outside, filepath.Join(downloadDir, "folder")); err != nil {
		t.Skipf("symlink unavailable: %v", err)
	}
	task := forceDeleteTask(downloadDir, &base.Resource{
		Name:  "folder",
		Files: []*base.FileInfo{{Name: "a.txt"}},
	}, "")
	if _, _, err := validatedForceDeleteTarget(task); err == nil {
		t.Fatal("expected refusal for symlinked folder pointing outside")
	}
}

func TestSanitizeTaskForWebhook(t *testing.T) {
	task := NewTask()
	task.Meta = &fetcher.FetcherMeta{
		Req: &base.Request{
			URL:    "https://user:pass@example.com/file.zip?token=abc&keep=1",
			RawURL: "https://user:pass@example.com/file.zip",
			Extra: map[string]any{
				"header": map[string]any{
					"Cookie":        "session=secret",
					"Authorization": "Bearer secret",
					"X-Custom":      "ok",
				},
				"method": "GET",
			},
			Proxy: &base.RequestProxy{Mode: base.RequestProxyModeCustom, Host: "127.0.0.1:8080", Usr: "u", Pwd: "proxysecret"},
		},
		Opts: &base.Options{
			Path:  "/downloads",
			Extra: map[string]any{"apiKey": "secret", "connections": float64(4)},
		},
		Res: &base.Resource{Files: []*base.FileInfo{{Name: "file.zip"}}},
	}
	cleaned := sanitizeTaskForWebhook(task.clone())
	raw := cleaned.Meta.Req.URL + cleaned.Meta.Req.RawURL
	if strings.Contains(raw, "pass") || strings.Contains(raw, "token=abc") || !strings.Contains(cleaned.Meta.Req.URL, "keep=1") {
		t.Fatalf("url not sanitized: %q", cleaned.Meta.Req.URL)
	}
	if cleaned.Meta.Req.Proxy.Pwd != "" {
		t.Fatal("proxy password leaked")
	}
	extra := cleaned.Meta.Req.Extra.(map[string]any)
	header := extra["header"].(map[string]any)
	if _, ok := header["Cookie"]; ok {
		t.Fatal("cookie leaked")
	}
	if _, ok := header["Authorization"]; ok {
		t.Fatal("authorization leaked")
	}
	if header["X-Custom"] != "ok" || extra["method"] != "GET" {
		t.Fatalf("harmless fields dropped: %+v", extra)
	}
	optsExtra := cleaned.Meta.Opts.Extra.(map[string]any)
	if _, ok := optsExtra["apiKey"]; ok {
		t.Fatal("apiKey leaked")
	}
	if optsExtra["connections"] != float64(4) {
		t.Fatalf("connections dropped: %+v", optsExtra)
	}
}
