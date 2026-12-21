package download

import (
	"fmt"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"runtime"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/GopeedLab/gopeed/internal/fetcher"
	"github.com/GopeedLab/gopeed/pkg/base"
)

func testDownloader(t *testing.T, store *base.DownloaderStoreConfig) *Downloader {
	t.Helper()
	if store == nil {
		store = &base.DownloaderStoreConfig{}
	}
	return NewDownloader(&DownloaderConfig{
		StorageDir: t.TempDir(), TempDir: t.TempDir(),
		DownloaderStoreConfig: store,
	})
}

func ruleTask(url, name, dir string) *Task {
	task := NewTask()
	task.Protocol = "http"
	task.Meta = &fetcher.FetcherMeta{
		Req:  &base.Request{URL: url},
		Res:  &base.Resource{Size: 500, Files: []*base.FileInfo{{Name: name, Size: 500}}},
		Opts: &base.Options{Path: dir},
	}
	return task
}

// A rule must not overwrite a manually chosen directory or an explicitly
// set connection count.
func TestRulesRespectExplicitChoices(t *testing.T) {
	d := testDownloader(t, &base.DownloaderStoreConfig{
		DownloadDir: "/downloads",
		Rules: []*base.DownloadRule{
			{Name: "r", Enabled: true, Extensions: []string{"zip"},
				Action: base.DownloadRuleAction{Path: "/rule-dir", Connections: 8}},
		},
	})
	task := ruleTask("https://example.com/a.zip", "a.zip", "/manual")
	task.Meta.Opts.SkipAutoCategorize = true
	task.Meta.Opts.Extra = map[string]any{"connections": 3}
	d.applyDownloadRules(task)
	if task.Meta.Opts.Path != "/manual" {
		t.Fatalf("explicit dir overwritten: %s", task.Meta.Opts.Path)
	}
	if extra := task.Meta.Opts.Extra.(map[string]any); extra["connections"] != 3 {
		t.Fatalf("explicit connections overwritten: %#v", extra)
	}
}

// A rule naming a missing category falls through to later rules.
func TestRuleUnknownCategoryFallsThrough(t *testing.T) {
	d := testDownloader(t, &base.DownloaderStoreConfig{
		DownloadDir: "/downloads",
		Rules: []*base.DownloadRule{
			{Name: "broken", Enabled: true, Extensions: []string{"zip"},
				Action: base.DownloadRuleAction{Category: "Nope", StartPaused: true}},
			{Name: "fallback", Enabled: true, Extensions: []string{"zip"},
				Action: base.DownloadRuleAction{Path: "/fallback"}},
		},
	})
	task := ruleTask("https://example.com/a.zip", "a.zip", "/downloads")
	if paused := d.applyDownloadRules(task); paused {
		t.Fatal("broken rule applied (paused)")
	}
	if task.Meta.Opts.Path != "/fallback" {
		t.Fatalf("later rule not applied: %s", task.Meta.Opts.Path)
	}
}

// A rule directory outside the white list or outside the group must not
// wedge the task; the default/group directory stays.
func TestRuleDirWhitelistAndGroup(t *testing.T) {
	d := testDownloader(t, &base.DownloaderStoreConfig{
		DownloadDir: "/downloads",
		Rules: []*base.DownloadRule{
			{Name: "r", Enabled: true, Extensions: []string{"zip"},
				Action: base.DownloadRuleAction{Path: "/elsewhere"}},
		},
	})
	d.cfg.WhiteDownloadDirs = []string{"/downloads"}
	task := ruleTask("https://example.com/a.zip", "a.zip", "/downloads")
	d.applyDownloadRules(task)
	if task.Meta.Opts.Path != "/downloads" {
		t.Fatalf("non-whitelisted rule dir applied: %s", task.Meta.Opts.Path)
	}

	d2 := testDownloader(t, &base.DownloaderStoreConfig{
		DownloadDir: "/downloads",
		Rules: []*base.DownloadRule{
			{Name: "r", Enabled: true, Extensions: []string{"zip"},
				Action: base.DownloadRuleAction{Path: "/outside"}},
		},
	})
	group := &TaskGroup{ID: "g1", Path: "/downloads/group"}
	d2.groups[group.ID] = group
	gtask := ruleTask("https://example.com/a.zip", "a.zip", group.Path)
	gtask.ParentID = group.ID
	gtask.Meta.Opts.SkipAutoCategorize = true
	d2.applyDownloadRules(gtask)
	if gtask.Meta.Opts.Path != group.Path {
		t.Fatalf("rule dir outside group applied: %s", gtask.Meta.Opts.Path)
	}
	// Inside the group is fine.
	d2.cfg.Rules[0].Action.Path = filepath.Join(group.Path, "sub")
	gtask2 := ruleTask("https://example.com/a.zip", "a.zip", group.Path)
	gtask2.ParentID = group.ID
	gtask2.Meta.Opts.SkipAutoCategorize = true
	d2.applyDownloadRules(gtask2)
	if gtask2.Meta.Opts.Path != filepath.Join(group.Path, "sub") {
		t.Fatalf("rule dir inside group not applied: %s", gtask2.Meta.Opts.Path)
	}
}

// Duplicate detection follows rule routing and custom names.
func TestFindDuplicatesRuleDirAndCustomName(t *testing.T) {
	d := testDownloader(t, &base.DownloaderStoreConfig{
		DownloadDir: "/downloads",
		Rules: []*base.DownloadRule{
			{Name: "r", Enabled: true, Extensions: []string{"zip"},
				Action: base.DownloadRuleAction{Path: "/rule-dir"}},
		},
	})
	existing := ruleTask("https://other.example/a.zip", "a.zip", "/rule-dir")
	existing.Meta.Opts.Name = "renamed.zip"
	existing.Status = base.DownloadStatusDone
	d.tasks = []*Task{existing}

	req := &base.Request{URL: "https://example.com/a.zip"}
	res := &base.Resource{Files: []*base.FileInfo{{Name: "a.zip"}}}
	dir := d.duplicateCheckDir(req, res, "")
	if dir != "/rule-dir" {
		t.Fatalf("duplicate check dir = %q, want rule dir", dir)
	}
	warnings := d.findDuplicates(req, res, dir)
	if len(warnings) != 1 || warnings[0].Reason != "path" {
		t.Fatalf("duplicate via rule dir + custom name not found: %+v", warnings)
	}
}

func TestGetTasksReturnsCopy(t *testing.T) {
	d := testDownloader(t, nil)
	d.tasks = []*Task{NewTask()}
	got := d.GetTasks()
	got[0] = nil
	if d.tasks[0] == nil {
		t.Fatal("GetTasks exposed the internal slice")
	}
	got = d.GetTasksByFilter(nil)
	got[0] = nil
	if d.tasks[0] == nil {
		t.Fatal("GetTasksByFilter exposed the internal slice")
	}
}

// A panicking extraction job must not kill the queue worker.
func TestExtractionQueueSurvivesPanic(t *testing.T) {
	q := NewExtractionQueue()
	q.Start()
	defer q.Stop()
	q.EnqueueAndWait(NewExtractionJob("boom", func() { panic("boom") }))
	ran := make(chan struct{})
	q.EnqueueAndWait(NewExtractionJob("after", func() { close(ran) }))
	select {
	case <-ran:
	default:
		t.Fatal("job after panic did not run")
	}
}

// Multi-part post chains wait for the extraction finish signal.
func TestMultipartPostCallbacksWaitForFinish(t *testing.T) {
	d := testDownloader(t, nil)
	var ran atomic.Int32
	cb := func() { ran.Add(1) }
	d.registerMultipartPostCallback("/x/archive.7z", cb)
	d.registerMultipartPostCallback("/x/archive.7z", cb)
	d.beginMultipartExtraction("/x/archive.7z")
	time.Sleep(50 * time.Millisecond)
	if ran.Load() != 0 {
		t.Fatal("post chain ran before extraction finished")
	}
	d.finishMultipartExtraction("/x/archive.7z")
	deadline := time.Now().Add(2 * time.Second)
	for ran.Load() != 2 && time.Now().Before(deadline) {
		time.Sleep(10 * time.Millisecond)
	}
	if ran.Load() != 2 {
		t.Fatalf("post chains ran %d times, want 2", ran.Load())
	}
}

func TestPostDownloadTargetGuards(t *testing.T) {
	cases := []*Task{
		nil,
		{},
		{Meta: &fetcher.FetcherMeta{}},
		{Meta: &fetcher.FetcherMeta{Res: &base.Resource{}}},
		{Meta: &fetcher.FetcherMeta{Res: &base.Resource{Files: []*base.FileInfo{nil}}, Opts: &base.Options{Path: "/d"}}},
		{Meta: &fetcher.FetcherMeta{Res: &base.Resource{Name: "folder"}}}, // Opts nil
	}
	for i, task := range cases {
		if target, _ := postDownloadTarget(task); target != "" {
			t.Errorf("case %d: target %q, want empty", i, target)
		}
	}
}

func TestLimitedBufferCapsOutput(t *testing.T) {
	b := &limitedBuffer{limit: 10}
	n, err := b.Write([]byte(strings.Repeat("x", 100)))
	if err != nil || n != 100 {
		t.Fatalf("write = %d, %v", n, err)
	}
	if len(b.String()) != 10 {
		t.Fatalf("buffer kept %d bytes, want 10", len(b.String()))
	}
}

func TestDefenderScanSignature(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("windows runs a real scan")
	}
	threat, err := defenderScan("/nonexistent/file.zip")
	if threat || err != nil {
		t.Fatalf("non-windows scan = %v, %v", threat, err)
	}
}

// Mirror state parked for one file must be discarded when the task URL
// was patched to a different file.
func TestMirrorStateDiscardedOnURLChange(t *testing.T) {
	d := testDownloader(t, &base.DownloaderStoreConfig{})
	task := ruleTask("https://example.com/other.zip", "other.zip", "/downloads")
	initTask(task)
	task.Status = base.DownloadStatusRunning
	task.Meta.Res.Size = 100 << 20
	task.Progress.Speed = 100 * 1024
	d.tasks = []*Task{task}
	d.mirrorStates = map[string]*mirrorSwitchState{
		task.ID: {
			originalURL: "https://github.com/a/b/releases/download/v1/a.zip",
			candidates: []string{
				"https://github.com/a/b/releases/download/v1/a.zip",
				"https://mirror.example/a.zip",
			},
			nextIndex: 1,
			slowSince: time.Now().Add(-time.Hour),
		},
	}
	d.mirrorMonitorTask(task, time.Now())
	if _, ok := d.mirrorStates[task.ID]; ok {
		t.Fatal("stale mirror state kept after URL change")
	}
	if task.Meta.Req.URL != "https://example.com/other.zip" {
		t.Fatalf("task URL patched to stale candidate: %s", task.Meta.Req.URL)
	}
}

// An HTML interstitial (login page) must not produce a resume warning,
// and a showing warning is only consumed by an explicit acknowledge.
func TestResumeCheckLoginPageAndAck(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Header().Set("ETag", `"login"`)
		w.Header().Set("Content-Length", "1234")
		w.WriteHeader(http.StatusOK)
		fmt.Fprint(w, "<html>login</html>")
	}))
	defer server.Close()

	d := testDownloader(t, nil)
	task := NewTask()
	task.Protocol = "http"
	task.Meta = &fetcher.FetcherMeta{
		Req: &base.Request{URL: server.URL + "/a.bin"},
		Res: &base.Resource{Size: 1000, Files: []*base.FileInfo{{Name: "a.bin", Size: 1000}}},
	}
	task.Progress.Downloaded = 400
	task.ResumeValidator = `"v1"`
	if warning := d.checkResumeIntegrity(task); warning != "" {
		t.Fatalf("login page produced warning: %s", warning)
	}

	// Showing warning: automatic start re-reports, explicit ack consumes.
	task.ResumeWarning = "remote file changed"
	if warning := d.checkResumeIntegrity(task); warning == "" {
		t.Fatal("warning consumed without explicit continue")
	}
	markResumeAcknowledged([]*Task{task})
	if warning := d.checkResumeIntegrity(task); warning != "" || task.ResumeWarning != "" {
		t.Fatal("explicit acknowledge did not consume warning")
	}
}
