package download

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"sort"
	"strings"
	"time"

	"github.com/GopeedLab/gopeed/pkg/base"
)

// Post-download chain: after a task completes (and after automatic
// extraction, when that ran), optionally scan with Windows Defender,
// open the folder, and run a custom command. Every step is best-effort:
// failures are logged and never change the task's done status. The
// older ScriptConfig scripts run separately and are unaffected.

const (
	defenderScanTimeout = 30 * time.Minute
	postCommandTimeout  = 10 * time.Minute
)

// preparePostDownloadChain returns the chain for a finished task as a
// callback, or nil when nothing is configured. The caller decides when
// to run it: immediately, or after extraction finishes. The chain runs
// in its own goroutine, never on the extraction queue worker, so a long
// Defender scan or command cannot block later extractions.
func (d *Downloader) preparePostDownloadChain(task *Task) func() {
	cfg, err := d.GetConfig()
	if err != nil || cfg == nil || cfg.PostDownload == nil {
		return nil
	}
	post := cfg.PostDownload
	if !post.DefenderScan && !post.OpenFolder && strings.TrimSpace(post.Command) == "" {
		return nil
	}
	target, isDir := postDownloadTarget(task)
	if target == "" {
		return nil
	}
	return func() {
		defer func() {
			if recovered := recover(); recovered != nil {
				d.Logger.Error().Msgf("post-download: chain panicked, task id: %s, %v", task.ID, recovered)
			}
		}()
		d.executePostDownloadChain(task, post, target, isDir)
	}
}

// multipartPostState holds post-download callbacks of multi-part archive
// parts until the (single) extraction of the whole archive finished.
type multipartPostState struct {
	callbacks []func()
	done      bool
}

// registerMultipartPostCallback parks a part's post-download chain until
// the archive extraction completes.
func (d *Downloader) registerMultipartPostCallback(baseName string, callback func()) {
	if callback == nil {
		return
	}
	d.multipartPostMu.Lock()
	if d.multipartPost == nil {
		d.multipartPost = make(map[string]*multipartPostState)
	}
	state := d.multipartPost[baseName]
	if state == nil {
		state = &multipartPostState{}
		d.multipartPost[baseName] = state
	}
	// Always park, even when a previous extraction of the same archive
	// finished: this part may be a re-download whose own extraction has
	// not run yet. The claim holder's finish releases the callbacks.
	state.callbacks = append(state.callbacks, callback)
	d.multipartPostMu.Unlock()
}

// beginMultipartExtraction resets the completion flag when a task claims
// the extraction, keeping callbacks parked by earlier parts. This makes
// a re-download of the same archive wait for its own extraction again.
func (d *Downloader) beginMultipartExtraction(baseName string) {
	d.multipartPostMu.Lock()
	defer d.multipartPostMu.Unlock()
	if d.multipartPost == nil {
		d.multipartPost = make(map[string]*multipartPostState)
	}
	state := d.multipartPost[baseName]
	if state == nil {
		state = &multipartPostState{}
		d.multipartPost[baseName] = state
	}
	state.done = false
}

// finishMultipartExtraction releases every parked post-download chain
// after the archive extraction ended (successfully or not).
func (d *Downloader) finishMultipartExtraction(baseName string) {
	d.multipartPostMu.Lock()
	state := d.multipartPost[baseName]
	var callbacks []func()
	if state != nil {
		state.done = true
		callbacks = state.callbacks
		state.callbacks = nil
	}
	d.multipartPostMu.Unlock()
	for _, callback := range callbacks {
		go callback()
	}
}

func postDownloadTarget(task *Task) (string, bool) {
	if task == nil || task.Meta == nil || task.Meta.Res == nil || task.Meta.Opts == nil {
		return "", false
	}
	if task.Meta.Res.Name != "" {
		return task.Meta.FolderPath(), true
	}
	if len(task.Meta.Res.Files) == 0 || task.Meta.Res.Files[0] == nil {
		return "", false
	}
	return task.Meta.SingleFilepath(), false
}

func (d *Downloader) executePostDownloadChain(task *Task, post *base.PostDownloadConfig, target string, isDir bool) {
	if post.DefenderScan {
		if _, err := os.Stat(target); err == nil {
			threat, err := defenderScan(target)
			switch {
			case threat:
				// Never open or run anything from a file Defender
				// flagged; the rest of the chain stops here.
				d.Logger.Warn().Str("path", target).Msgf("post-download: defender reported a threat, skipping open/command, task id: %s", task.ID)
				return
			case err != nil:
				d.Logger.Warn().Err(err).Str("path", target).Msgf("post-download: defender scan failed, task id: %s", task.ID)
			default:
				d.Logger.Info().Str("path", target).Msgf("post-download: defender scan clean, task id: %s", task.ID)
			}
		} else {
			d.Logger.Debug().Str("path", target).Msgf("post-download: scan target gone (extracted and deleted?), skipping, task id: %s", task.ID)
		}
	}
	if post.OpenFolder {
		if err := openInFileManager(target, isDir); err != nil {
			d.Logger.Warn().Err(err).Str("path", target).Msgf("post-download: open folder failed, task id: %s", task.ID)
		}
	}
	if command := strings.TrimSpace(post.Command); command != "" {
		if err := runPostDownloadCommand(command, task, target); err != nil {
			d.Logger.Warn().Err(err).Msgf("post-download: command failed, task id: %s", task.ID)
		}
	}
}

// errDefenderThreat marks a scan that found a threat, as opposed to a
// scan that merely failed to run.
var errDefenderThreat = errors.New("defender reported a threat")

// limitedBuffer keeps at most limit bytes of command output, so a noisy
// command cannot grow memory without bound while it runs.
type limitedBuffer struct {
	buf   bytes.Buffer
	limit int
}

func (b *limitedBuffer) Write(p []byte) (int, error) {
	if room := b.limit - b.buf.Len(); room > 0 {
		if len(p) > room {
			b.buf.Write(p[:room])
		} else {
			b.buf.Write(p)
		}
	}
	return len(p), nil
}

func (b *limitedBuffer) String() string { return b.buf.String() }

const postCommandOutputLimit = 64 * 1024

// runCapped runs cmd capturing combined output up to the cap.
func runCapped(cmd *exec.Cmd) (string, error) {
	out := &limitedBuffer{limit: postCommandOutputLimit}
	cmd.Stdout = out
	cmd.Stderr = out
	err := cmd.Run()
	return out.String(), err
}

// defenderScan runs a custom Windows Defender scan of one file or
// folder. threat reports exit code 2 (a threat was found, and
// Defender's own remediation applies); other failures are plain errors.
// Non-Windows platforms skip.
func defenderScan(target string) (threat bool, err error) {
	if runtime.GOOS != "windows" {
		return false, nil
	}
	mpCmdRun := findMpCmdRun()
	if mpCmdRun == "" {
		return false, fmt.Errorf("MpCmdRun.exe not found")
	}
	ctx, cancel := context.WithTimeout(context.Background(), defenderScanTimeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, mpCmdRun, "-Scan", "-ScanType", "3", "-File", target)
	out, err := runCapped(cmd)
	if err != nil {
		if exitErr, ok := err.(*exec.ExitError); ok && exitErr.ExitCode() == 2 {
			return true, fmt.Errorf("%w in %s", errDefenderThreat, target)
		}
		return false, fmt.Errorf("MpCmdRun failed: %w: %s", err, truncateLog(out, 512))
	}
	return false, nil
}

// findMpCmdRun locates MpCmdRun.exe, preferring the newest platform
// directory under ProgramData and falling back to Program Files.
func findMpCmdRun() string {
	programData := os.Getenv("ProgramData")
	if programData != "" {
		pattern := filepath.Join(programData, "Microsoft", "Windows Defender", "Platform", "*", "MpCmdRun.exe")
		if matches, err := filepath.Glob(pattern); err == nil && len(matches) > 0 {
			sort.Strings(matches)
			return matches[len(matches)-1]
		}
	}
	for _, env := range []string{"ProgramFiles", "ProgramW6432"} {
		if dir := os.Getenv(env); dir != "" {
			candidate := filepath.Join(dir, "Windows Defender", "MpCmdRun.exe")
			if _, err := os.Stat(candidate); err == nil {
				return candidate
			}
		}
	}
	return ""
}

func openInFileManager(target string, isDir bool) error {
	dir := target
	if !isDir {
		dir = filepath.Dir(target)
	}
	var cmd *exec.Cmd
	switch runtime.GOOS {
	case "windows":
		if !isDir {
			if _, err := os.Stat(target); err == nil {
				// explorer returns exit code 1 even on success.
				_ = exec.Command("explorer", "/select,"+target).Start()
				return nil
			}
		}
		cmd = exec.Command("explorer", dir)
	case "darwin":
		if !isDir {
			if _, err := os.Stat(target); err == nil {
				cmd = exec.Command("open", "-R", target)
				break
			}
		}
		cmd = exec.Command("open", dir)
	default:
		cmd = exec.Command("xdg-open", dir)
	}
	if cmd == nil {
		return nil
	}
	return cmd.Start()
}

func runPostDownloadCommand(command string, task *Task, target string) error {
	ctx, cancel := context.WithTimeout(context.Background(), postCommandTimeout)
	defer cancel()
	var cmd *exec.Cmd
	if runtime.GOOS == "windows" {
		cmd = exec.CommandContext(ctx, "cmd", "/C", command)
	} else {
		cmd = exec.CommandContext(ctx, "sh", "-c", command)
	}
	cmd.Env = append(os.Environ(),
		"TIDESPEED_EVENT=DOWNLOAD_DONE",
		fmt.Sprintf("TIDESPEED_TASK_ID=%s", task.ID),
		fmt.Sprintf("TIDESPEED_TASK_NAME=%s", task.Name()),
		fmt.Sprintf("TIDESPEED_TASK_PATH=%s", target),
		"GOPEED_EVENT=DOWNLOAD_DONE",
		fmt.Sprintf("GOPEED_TASK_ID=%s", task.ID),
		fmt.Sprintf("GOPEED_TASK_NAME=%s", task.Name()),
		fmt.Sprintf("GOPEED_TASK_PATH=%s", target),
	)
	out, err := runCapped(cmd)
	if err != nil {
		return fmt.Errorf("%w: %s", err, truncateLog(out, 512))
	}
	return nil
}

func truncateLog(s string, max int) string {
	s = strings.TrimSpace(s)
	if len(s) > max {
		return s[:max] + "..."
	}
	return s
}
