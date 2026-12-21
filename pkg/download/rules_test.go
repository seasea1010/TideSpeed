package download

import (
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/GopeedLab/gopeed/internal/fetcher"
	"github.com/GopeedLab/gopeed/pkg/base"
)

func TestMatchDownloadRule(t *testing.T) {
	candidate := ruleCandidate{name: "Setup.EXE", host: "api.github.com", size: 200 << 20, protocol: "http"}
	cases := []struct {
		name string
		rule *base.DownloadRule
		want bool
	}{
		{"extension", &base.DownloadRule{Enabled: true, Extensions: []string{"exe", "msi"}}, true},
		{"extension miss", &base.DownloadRule{Enabled: true, Extensions: []string{"zip"}}, false},
		{"name contains", &base.DownloadRule{Enabled: true, NameContains: "setup"}, true},
		{"parent host", &base.DownloadRule{Enabled: true, Host: "github.com"}, true},
		{"host miss", &base.DownloadRule{Enabled: true, Host: "example.com"}, false},
		{"size range", &base.DownloadRule{Enabled: true, MinSize: 100 << 20, MaxSize: 300 << 20}, true},
		{"size too small", &base.DownloadRule{Enabled: true, MinSize: 300 << 20}, false},
		{"protocol", &base.DownloadRule{Enabled: true, Protocol: "http"}, true},
		{"protocol miss", &base.DownloadRule{Enabled: true, Protocol: "bt"}, false},
		{"disabled", &base.DownloadRule{Enabled: false}, false},
		{"no conditions", &base.DownloadRule{Enabled: true}, true},
		{"all conditions", &base.DownloadRule{Enabled: true, Extensions: []string{".exe"}, Host: "api.github.com", MinSize: 1}, true},
	}
	for _, tc := range cases {
		if got := matchDownloadRule(tc.rule, candidate); got != tc.want {
			t.Errorf("%s: got %v, want %v", tc.name, got, tc.want)
		}
	}
	// Unknown size must not satisfy a size condition.
	unknown := ruleCandidate{name: "a.zip", protocol: "http"}
	if matchDownloadRule(&base.DownloadRule{Enabled: true, MaxSize: 1024}, unknown) {
		t.Error("unknown size matched MaxSize")
	}
}

func TestApplyDownloadRules(t *testing.T) {
	d := NewDownloader(&DownloaderConfig{StorageDir: t.TempDir(), TempDir: t.TempDir(), DownloaderStoreConfig: &base.DownloaderStoreConfig{
		DownloadDir: "/downloads",
		Categories:  []*base.DownloadCategory{{Name: "Games", Path: "/games"}},
		Rules: []*base.DownloadRule{
			{Name: "big zip", Enabled: true, Extensions: []string{"zip"}, MinSize: 100,
				Action: base.DownloadRuleAction{Category: "Games", Connections: 8, StartPaused: true,
					Labels: map[string]string{"kind": "game"}}},
			{Name: "fallback", Enabled: true, Action: base.DownloadRuleAction{Path: "/other"}},
		},
	}})
	task := NewTask()
	task.Protocol = "http"
	task.Meta = &fetcher.FetcherMeta{
		Req:  &base.Request{URL: "https://example.com/game.zip"},
		Res:  &base.Resource{Size: 500, Files: []*base.FileInfo{{Name: "game.zip", Size: 500}}},
		Opts: &base.Options{Path: "/downloads"},
	}
	if paused := d.applyDownloadRules(task); !paused {
		t.Fatal("expected startPaused")
	}
	if task.Meta.Opts.Path != "/games" || !task.Meta.Opts.SkipAutoCategorize {
		t.Fatalf("category routing not applied: %+v", task.Meta.Opts)
	}
	if extra, ok := task.Meta.Opts.Extra.(map[string]any); !ok || extra["connections"] != 8 {
		t.Fatalf("connections not applied: %#v", task.Meta.Opts.Extra)
	}
	if task.Meta.Req.Labels["kind"] != "game" {
		t.Fatalf("label not applied: %v", task.Meta.Req.Labels)
	}

	// No rules configured: nothing changes.
	d2 := NewDownloader(&DownloaderConfig{StorageDir: t.TempDir(), TempDir: t.TempDir(), DownloaderStoreConfig: &base.DownloaderStoreConfig{}})
	task2 := NewTask()
	task2.Meta = &fetcher.FetcherMeta{Req: &base.Request{URL: "https://example.com/a.zip"}, Opts: &base.Options{Path: "/x"}}
	if d2.applyDownloadRules(task2) || task2.Meta.Opts.Path != "/x" {
		t.Fatal("no-rule config changed the task")
	}
}

func TestFindDuplicates(t *testing.T) {
	existing := NewTask()
	existing.Meta = &fetcher.FetcherMeta{
		Req:  &base.Request{URL: "https://Example.com:443/files/a.zip#frag"},
		Res:  &base.Resource{Files: []*base.FileInfo{{Name: "a.zip"}}},
		Opts: &base.Options{Path: "/downloads"},
	}
	existing.Status = base.DownloadStatusDone
	d := NewDownloader(&DownloaderConfig{StorageDir: t.TempDir(), TempDir: t.TempDir(), DownloaderStoreConfig: &base.DownloaderStoreConfig{}})
	d.tasks = []*Task{existing}

	res := &base.Resource{Files: []*base.FileInfo{{Name: "a.zip"}}}
	warnings := d.findDuplicates(&base.Request{URL: "https://example.com/files/a.zip"}, res, "/downloads")
	if len(warnings) != 1 || warnings[0].Reason != "url" || warnings[0].TaskID != existing.ID {
		t.Fatalf("url duplicate not found: %+v", warnings)
	}
	warnings = d.findDuplicates(&base.Request{URL: "https://other.example/a.zip"}, res, "/downloads")
	if len(warnings) != 1 || warnings[0].Reason != "path" {
		t.Fatalf("path duplicate not found: %+v", warnings)
	}
	warnings = d.findDuplicates(&base.Request{URL: "https://other.example/b.zip"},
		&base.Resource{Files: []*base.FileInfo{{Name: "b.zip"}}}, "/downloads")
	if len(warnings) != 0 {
		t.Fatalf("false duplicate: %+v", warnings)
	}
}

func TestCheckResumeIntegrity(t *testing.T) {
	var size int64 = 1000
	etag := `"v1"`
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("ETag", etag)
		w.Header().Set("Content-Length", fmt.Sprint(size))
		w.WriteHeader(http.StatusOK)
	}))
	defer server.Close()

	d := NewDownloader(&DownloaderConfig{StorageDir: t.TempDir(), TempDir: t.TempDir(), DownloaderStoreConfig: &base.DownloaderStoreConfig{}})
	newTask := func() *Task {
		task := NewTask()
		task.Protocol = "http"
		task.Meta = &fetcher.FetcherMeta{
			Req: &base.Request{URL: server.URL + "/a.bin"},
			Res: &base.Resource{Size: 1000, Files: []*base.FileInfo{{Name: "a.bin", Size: 1000}}},
		}
		task.Progress.Downloaded = 400
		task.ResumeValidator = `"v1"`
		return task
	}
	if warning := d.checkResumeIntegrity(newTask()); warning != "" {
		t.Fatalf("unchanged file warned: %s", warning)
	}
	etag = `"v2"`
	if warning := d.checkResumeIntegrity(newTask()); warning == "" {
		t.Fatal("changed ETag did not warn")
	}
	etag = `"v1"`
	size = 2000
	if warning := d.checkResumeIntegrity(newTask()); warning == "" {
		t.Fatal("changed size did not warn")
	}
	// A showing warning blocks automatic starts; only an explicit
	// continue (markResumeAcknowledged) consumes it.
	acknowledged := newTask()
	acknowledged.ResumeWarning = "remote file changed"
	if warning := d.checkResumeIntegrity(acknowledged); warning == "" {
		t.Fatal("warning consumed by automatic start")
	}
	markResumeAcknowledged([]*Task{acknowledged})
	if warning := d.checkResumeIntegrity(acknowledged); warning != "" || acknowledged.ResumeWarning != "" {
		t.Fatal("acknowledged warning still blocks resume")
	}
	// Nothing downloaded yet: no probe, no warning.
	fresh := newTask()
	fresh.Progress.Downloaded = 0
	if warning := d.checkResumeIntegrity(fresh); warning != "" {
		t.Fatal("fresh task warned")
	}
}
