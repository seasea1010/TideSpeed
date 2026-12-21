package hls

import (
	"os"
	"path/filepath"
	"testing"

	"github.com/GopeedLab/gopeed/pkg/base"
)

func TestResolveStagingDirRejectsCraftedState(t *testing.T) {
	dir := t.TempDir()
	downloadDir := filepath.Join(dir, "downloads")
	outside := filepath.Join(dir, "outside")
	for _, d := range []string{downloadDir, outside} {
		if err := os.MkdirAll(d, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	keep := filepath.Join(outside, "keep.txt")
	if err := os.WriteFile(keep, []byte("keep"), 0o644); err != nil {
		t.Fatal(err)
	}

	f := newTestFetcher(t, testConfig())
	f.Meta().Opts = &base.Options{Path: downloadDir}
	// Hand-crafted persisted state pointing at an unrelated directory.
	f.state = &fetcherState{StagingID: "abc123", StagingDir: outside}

	f.mu.Lock()
	resolved := f.resolveStagingDirLocked()
	f.mu.Unlock()
	want := filepath.Join(downloadDir, tempDirPrefix+"abc123")
	if resolved != want {
		t.Fatalf("resolved = %q, want %q", resolved, want)
	}
	if _, err := os.Stat(keep); err != nil {
		t.Fatalf("outside file was touched: %v", err)
	}

	// dropPlan must not remove the crafted directory either.
	f.state = &fetcherState{StagingID: "abc123", StagingDir: outside}
	f.mu.Lock()
	f.dropPlanLocked()
	f.mu.Unlock()
	if _, err := os.Stat(keep); err != nil {
		t.Fatalf("dropPlan removed outside file: %v", err)
	}

	// A staging ID with path separators is replaced, not followed.
	f.state = &fetcherState{StagingID: "../../outside", StagingDir: outside}
	f.mu.Lock()
	resolved = f.resolveStagingDirLocked()
	f.mu.Unlock()
	if filepath.Dir(resolved) != downloadDir {
		t.Fatalf("crafted ID resolved outside download dir: %q", resolved)
	}
	if _, err := os.Stat(keep); err != nil {
		t.Fatalf("outside file was touched: %v", err)
	}
}
