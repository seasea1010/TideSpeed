package download

import (
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

func TestRunPostDownloadCommand(t *testing.T) {
	dir := t.TempDir()
	out := filepath.Join(dir, "out.txt")
	task := &Task{ID: "task-1"}
	target := filepath.Join(dir, "file.zip")
	var command string
	if runtime.GOOS == "windows" {
		command = `echo %TIDESPEED_TASK_ID% %TIDESPEED_TASK_PATH% > "` + out + `"`
	} else {
		command = `printf '%s %s' "$TIDESPEED_TASK_ID" "$TIDESPEED_TASK_PATH" > "` + out + `"`
	}
	if err := runPostDownloadCommand(command, task, target); err != nil {
		t.Fatalf("command failed: %v", err)
	}
	data, err := os.ReadFile(out)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(data), "task-1") || !strings.Contains(string(data), "file.zip") {
		t.Fatalf("env not passed: %q", data)
	}
}

func TestDefenderScanSkipsNonWindows(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("windows runs a real scan")
	}
	if threat, err := defenderScan("/nonexistent/file.zip"); threat || err != nil {
		t.Fatalf("non-windows scan should skip, got %v", err)
	}
}
