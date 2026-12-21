package download

import (
	"net/url"
	"strings"
	"time"

	"github.com/GopeedLab/gopeed/pkg/base"
)

// Slow-download mirror switching. The GitHub mirror candidates already
// existed for resource fetches (extension/update downloads), but a
// download task itself never used them. This monitor watches running
// HTTP tasks whose URL is a GitHub resource; when one stays slow with a
// long way to go, it pauses the task, patches the URL to the next
// mirror candidate and resumes, so Range requests continue from the
// bytes already on disk. Each candidate is tried at most once per task
// run of the monitor, and switching is skipped while a bandwidth limit
// at or below the slow threshold is in force (that slowness is
// self-inflicted).

const (
	mirrorMonitorInterval   = 30 * time.Second
	mirrorSlowSpeedBytes    = 512 * 1024 // below this counts as slow
	mirrorSlowSustain       = 90 * time.Second
	mirrorMinRemainingBytes = 20 * 1024 * 1024
	mirrorMinETA            = 30 * time.Minute
)

type mirrorSwitchState struct {
	originalURL string
	candidates  []string
	nextIndex   int // next candidate to try; 0 is the original URL
	slowSince   time.Time
}

func isGithubResourceURL(raw string) bool {
	u, err := url.Parse(raw)
	if err != nil || u.Scheme != "https" {
		return false
	}
	host := strings.ToLower(u.Host)
	return host == "github.com" || host == "raw.githubusercontent.com"
}

// mirrorSwitchDecision is the pure part of the monitor, split out for
// tests. It reports whether the task has been slow long enough to
// switch now.
func mirrorSwitchDecision(speed, remaining int64, slowSince, now time.Time) (switchNow bool, newSlowSince time.Time) {
	if remaining < mirrorMinRemainingBytes || speed <= 0 || speed >= mirrorSlowSpeedBytes {
		return false, time.Time{}
	}
	if remaining/speed < int64(mirrorMinETA/time.Second) {
		return false, time.Time{}
	}
	if slowSince.IsZero() {
		return false, now
	}
	if now.Sub(slowSince) >= mirrorSlowSustain {
		return true, slowSince
	}
	return false, slowSince
}

func (d *Downloader) startMirrorMonitor() {
	go func() {
		ticker := time.NewTicker(mirrorMonitorInterval)
		defer ticker.Stop()
		for {
			select {
			case <-d.backgroundCtx.Done():
				return
			case now := <-ticker.C:
				d.mirrorMonitorTick(now)
			}
		}
	}()
}

func (d *Downloader) mirrorMonitorTick(now time.Time) {
	cfg, err := d.GetConfig()
	if err != nil || cfg == nil || !cfg.GithubMirror.AutoSwitchSlowEnabled() {
		return
	}
	if limit := d.currentBandwidthLimitKBps(); limit > 0 && limit*1024 <= mirrorSlowSpeedBytes {
		return
	}
	d.lock.Lock()
	tasks := append([]*Task(nil), d.tasks...)
	d.lock.Unlock()

	seen := make(map[string]bool, len(tasks))
	for _, task := range tasks {
		seen[task.ID] = true
		d.mirrorMonitorTask(task, now)
	}
	// Drop state for tasks that no longer exist.
	d.mirrorStatesMu.Lock()
	for id := range d.mirrorStates {
		if !seen[id] {
			delete(d.mirrorStates, id)
		}
	}
	d.mirrorStatesMu.Unlock()
}

func (d *Downloader) mirrorMonitorTask(task *Task, now time.Time) {
	if d.taskStatus(task) != base.DownloadStatusRunning || task.Meta == nil || task.Meta.Req == nil {
		return
	}
	if task.Protocol != "http" {
		return
	}
	task.statusLock.Lock()
	speed := int64(0)
	downloaded := int64(0)
	if task.Progress != nil {
		speed = task.Progress.Speed
		downloaded = task.Progress.Downloaded
	}
	task.statusLock.Unlock()
	size := int64(0)
	if task.Meta.Res != nil {
		size = task.Meta.Res.Size
	}
	remaining := size - downloaded
	if size <= 0 {
		return
	}

	d.mirrorStatesMu.Lock()
	state := d.mirrorStates[task.ID]
	if state != nil {
		// The task URL changed outside the monitor (user patched it to a
		// different file): the parked candidates belong to the old file
		// and must never be patched onto this one. Discard and rebuild.
		expected := ""
		if state.nextIndex >= 1 && state.nextIndex-1 < len(state.candidates) {
			expected = state.candidates[state.nextIndex-1]
		}
		if task.Meta.Req.URL != expected {
			delete(d.mirrorStates, task.ID)
			state = nil
		}
	}
	if state == nil {
		if !isGithubResourceURL(task.Meta.Req.URL) {
			d.mirrorStatesMu.Unlock()
			return
		}
		candidates, err := d.GetMirrorCandidates("github", task.Meta.Req.URL)
		if err != nil || len(candidates) < 2 {
			d.mirrorStatesMu.Unlock()
			return
		}
		state = &mirrorSwitchState{
			originalURL: task.Meta.Req.URL,
			candidates:  candidates,
			nextIndex:   1,
		}
		if d.mirrorStates == nil {
			d.mirrorStates = make(map[string]*mirrorSwitchState)
		}
		d.mirrorStates[task.ID] = state
	}
	switchNow, slowSince := mirrorSwitchDecision(speed, remaining, state.slowSince, now)
	state.slowSince = slowSince
	if !switchNow || state.nextIndex >= len(state.candidates) {
		d.mirrorStatesMu.Unlock()
		return
	}
	nextURL := state.candidates[state.nextIndex]
	state.nextIndex++
	state.slowSince = time.Time{}
	d.mirrorStatesMu.Unlock()

	d.Logger.Info().Str("from", task.Meta.Req.URL).Str("to", nextURL).
		Int64("speed", speed).Msgf("mirror: slow GitHub download, switching mirror, task id: %s", task.ID)
	if err := d.Pause(&TaskFilter{IDs: []string{task.ID}}); err != nil {
		d.Logger.Warn().Err(err).Msgf("mirror: pause before switch failed, task id: %s", task.ID)
		return
	}
	if err := d.Patch(task.ID, &base.Request{URL: nextURL}, nil); err != nil {
		d.Logger.Warn().Err(err).Msgf("mirror: patch URL failed, task id: %s", task.ID)
		// Resume on the old URL rather than leaving the task paused.
		_ = d.Continue(&TaskFilter{IDs: []string{task.ID}})
		return
	}
	// A mirror serves the same bytes under a different ETag/Last-Modified;
	// the recorded validator belongs to the previous origin and would
	// make the resume check stop this very switch with a warning. Drop
	// it (the size check still applies) and let the next start capture
	// the mirror's validator.
	task.ResumeValidator = ""
	task.ResumeWarning = ""
	task.resumeAck = false
	if err := d.Continue(&TaskFilter{IDs: []string{task.ID}}); err != nil {
		d.Logger.Warn().Err(err).Msgf("mirror: resume after switch failed, task id: %s", task.ID)
	}
}
