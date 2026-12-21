package download

import (
	"testing"
	"time"

	"github.com/GopeedLab/gopeed/pkg/base"
)

func TestEffectiveBandwidthLimit(t *testing.T) {
	// 2026-12-21 is a Monday.
	monday := func(hour, minute int) time.Time {
		return time.Date(2026, 12, 21, hour, minute, 0, 0, time.Local)
	}
	saturday := func(hour, minute int) time.Time {
		return time.Date(2026, 12, 26, hour, minute, 0, 0, time.Local)
	}
	cfg := &base.BandwidthConfig{
		ManualLimitKBps: 1024,
		ScheduleEnabled: true,
		Rules: []base.BandwidthRule{
			{Days: []int{1, 2, 3, 4, 5}, StartMinute: 9 * 60, EndMinute: 18 * 60, LimitKBps: 5120},
			{StartMinute: 0, EndMinute: 7 * 60, LimitKBps: 0}, // night: unlimited
			{Days: []int{5}, StartMinute: 22 * 60, EndMinute: 2 * 60, LimitKBps: 100},
		},
	}
	cases := []struct {
		name string
		at   time.Time
		want int64
	}{
		{"weekday work hours rule wins", monday(10, 0), 5120},
		{"weekday evening falls back to manual", monday(20, 0), 1024},
		{"night rule unlimited overrides manual", monday(3, 0), 0},
		{"saturday work hours no weekday rule", saturday(10, 0), 1024},
		{"friday late wrap rule", time.Date(2026, 12, 25, 23, 0, 0, 0, time.Local), 100},
		{"saturday early wrap from friday", saturday(1, 0), 0}, // night rule listed first wins
	}
	for _, c := range cases {
		if got := effectiveBandwidthLimitKBps(cfg, c.at); got != c.want {
			t.Errorf("%s: got %d, want %d", c.name, got, c.want)
		}
	}

	cfg.ScheduleEnabled = false
	if got := effectiveBandwidthLimitKBps(cfg, monday(10, 0)); got != 1024 {
		t.Errorf("schedule disabled: got %d, want manual 1024", got)
	}
	if got := effectiveBandwidthLimitKBps(nil, monday(10, 0)); got != 0 {
		t.Errorf("nil config: got %d, want 0", got)
	}
	// Wrap rule alone: early hours of the day after a listed day match.
	wrap := &base.BandwidthConfig{
		ScheduleEnabled: true,
		Rules:           []base.BandwidthRule{{Days: []int{5}, StartMinute: 22 * 60, EndMinute: 2 * 60, LimitKBps: 100}},
	}
	if got := effectiveBandwidthLimitKBps(wrap, saturday(1, 0)); got != 100 {
		t.Errorf("wrap early saturday: got %d, want 100", got)
	}
	if got := effectiveBandwidthLimitKBps(wrap, monday(1, 0)); got != 0 {
		t.Errorf("wrap early monday: got %d, want 0", got)
	}
}

func TestMirrorSwitchDecision(t *testing.T) {
	now := time.Date(2026, 12, 21, 12, 0, 0, 0, time.Local)
	slow := int64(100 * 1024)
	remaining := int64(500 * 1024 * 1024)

	if sw, since := mirrorSwitchDecision(slow, remaining, time.Time{}, now); sw || since != now {
		t.Fatalf("first slow sample: switch=%v since=%v", sw, since)
	}
	if sw, _ := mirrorSwitchDecision(slow, remaining, now.Add(-time.Minute), now); sw {
		t.Fatal("switched before sustain period")
	}
	if sw, _ := mirrorSwitchDecision(slow, remaining, now.Add(-2*time.Minute), now); !sw {
		t.Fatal("did not switch after sustain period")
	}
	if sw, since := mirrorSwitchDecision(10*1024*1024, remaining, now.Add(-time.Hour), now); sw || !since.IsZero() {
		t.Fatal("fast download must reset slow tracking")
	}
	if sw, _ := mirrorSwitchDecision(slow, 1024, now.Add(-time.Hour), now); sw {
		t.Fatal("nearly done download must not switch")
	}
	if sw, _ := mirrorSwitchDecision(0, remaining, now.Add(-time.Hour), now); sw {
		t.Fatal("stalled (0 speed) download must not switch")
	}
}

func TestIsGithubResourceURL(t *testing.T) {
	if !isGithubResourceURL("https://github.com/owner/repo/releases/download/v1/app.zip") {
		t.Fatal("github release URL not recognized")
	}
	if !isGithubResourceURL("https://raw.githubusercontent.com/owner/repo/main/file.bin") {
		t.Fatal("raw URL not recognized")
	}
	if isGithubResourceURL("https://example.com/file.zip") {
		t.Fatal("non-github URL recognized")
	}
	if isGithubResourceURL("http://github.com/owner/repo/releases/download/v1/app.zip") {
		t.Fatal("http URL recognized")
	}
}

func TestBandwidthLimitClampAndEmptyWindow(t *testing.T) {
	at := time.Date(2026, 12, 21, 10, 0, 0, 0, time.Local)
	if got := effectiveBandwidthLimitKBps(&base.BandwidthConfig{ManualLimitKBps: -100}, at); got != 1 {
		t.Errorf("negative manual limit = %d, want clamped to 1, not unlimited", got)
	}
	if got := effectiveBandwidthLimitKBps(&base.BandwidthConfig{ManualLimitKBps: 1 << 62}, at); got != maxBandwidthLimitKBps {
		t.Errorf("huge manual limit = %d, want clamped to %d", got, maxBandwidthLimitKBps)
	}
	// Start == end is an empty window: it never matches, at any time.
	empty := &base.BandwidthConfig{
		ManualLimitKBps: 1024,
		ScheduleEnabled: true,
		Rules:           []base.BandwidthRule{{StartMinute: 600, EndMinute: 600, LimitKBps: 0}},
	}
	for _, hour := range []int{0, 10, 23} {
		if got := effectiveBandwidthLimitKBps(empty, time.Date(2026, 12, 21, hour, 0, 0, 0, time.Local)); got != 1024 {
			t.Errorf("empty window at %d:00 = %d, want manual 1024", hour, got)
		}
	}
	// A negative rule limit clamps instead of becoming unlimited.
	neg := &base.BandwidthConfig{
		ScheduleEnabled: true,
		Rules:           []base.BandwidthRule{{StartMinute: 0, EndMinute: 24 * 60, LimitKBps: -1}},
	}
	if got := effectiveBandwidthLimitKBps(neg, at); got != 1 {
		t.Errorf("negative rule limit = %d, want clamped to 1", got)
	}
}
