package download

import (
	"time"

	"github.com/GopeedLab/gopeed/pkg/base"
	"golang.org/x/time/rate"
)

// Bandwidth scheduling: a manual global limit plus optional weekly
// time-window rules. Priority is fixed and documented on
// base.BandwidthConfig: a matching schedule rule wins over the manual
// limit, and a matching rule with LimitKBps 0 means unlimited even when
// a manual limit is set. The effective limit is recomputed on config
// change and once a minute, then pushed into the shared limiter every
// fetcher charges its reads to (BitTorrent gets the same cap through
// its client's rate.Limiter; the two buckets are separate, so BT plus
// HTTP together can reach roughly twice the cap in the worst case).

const bandwidthTickInterval = time.Minute

// maxBandwidthLimitKBps bounds a configured cap so converting it to
// bytes per second cannot overflow int64 and wrap into unlimited.
const maxBandwidthLimitKBps = 1 << 40

// clampBandwidthLimitKBps keeps 0 as unlimited, clamps a negative value
// (a configuration error, e.g. typed into the rule dialog) to the
// smallest positive cap instead of silently becoming unlimited, and
// clamps huge values to maxBandwidthLimitKBps.
func clampBandwidthLimitKBps(kbps int64) int64 {
	switch {
	case kbps < 0:
		return 1
	case kbps > maxBandwidthLimitKBps:
		return maxBandwidthLimitKBps
	default:
		return kbps
	}
}

// effectiveBandwidthLimitKBps resolves the cap in KiB/s at time t.
// 0 means unlimited.
func effectiveBandwidthLimitKBps(cfg *base.BandwidthConfig, t time.Time) int64 {
	if cfg == nil {
		return 0
	}
	if cfg.ScheduleEnabled {
		for _, rule := range cfg.Rules {
			if bandwidthRuleMatches(rule, t) {
				return clampBandwidthLimitKBps(rule.LimitKBps)
			}
		}
	}
	return clampBandwidthLimitKBps(cfg.ManualLimitKBps)
}

func bandwidthRuleMatches(rule base.BandwidthRule, t time.Time) bool {
	start := clampMinute(rule.StartMinute)
	end := clampMinute(rule.EndMinute)
	if start == end {
		// An empty window never matches. It is not a 24-hour rule; the
		// settings dialog rejects start == end for the same reason.
		return false
	}
	minute := t.Hour()*60 + t.Minute()
	dayMatches := func(day time.Weekday) bool {
		if len(rule.Days) == 0 {
			return true
		}
		for _, d := range rule.Days {
			if d == int(day) {
				return true
			}
		}
		return false
	}
	if end > start {
		return dayMatches(t.Weekday()) && minute >= start && minute < end
	}
	// Wraps past midnight: the evening part belongs to the listed day,
	// the early-morning part to the day after a listed day.
	if minute >= start {
		return dayMatches(t.Weekday())
	}
	if minute < end {
		return dayMatches(t.AddDate(0, 0, -1).Weekday())
	}
	return false
}

func clampMinute(m int) int {
	if m < 0 {
		return 0
	}
	if m > 24*60 {
		return 24 * 60
	}
	return m
}

// applyBandwidthLimit pushes the currently effective limit into the
// shared limiters. Safe to call any time, including before Setup.
func (d *Downloader) applyBandwidthLimit() {
	cfg, err := d.GetConfig()
	var bw *base.BandwidthConfig
	if err == nil && cfg != nil {
		bw = cfg.Bandwidth
	}
	kbps := effectiveBandwidthLimitKBps(bw, time.Now())
	// kbps is clamped to 1<<40, so this cannot overflow.
	bytesPerSecond := kbps * 1024
	if d.bandwidth != nil {
		d.bandwidth.SetLimit(bytesPerSecond)
	}
	if d.btRateLimiter != nil {
		if bytesPerSecond <= 0 {
			d.btRateLimiter.SetLimit(rate.Inf)
		} else {
			d.btRateLimiter.SetLimit(rate.Limit(bytesPerSecond))
			// Keep the burst in step with the cap in both directions:
			// one second of credit, at least 64 KiB so a very low cap
			// still lets piece blocks through, at most 1 MiB. Leaving a
			// stale large burst after lowering the cap would let BT
			// blow through the new limit in one go.
			burst := int(min(max(bytesPerSecond, 64*1024), 1<<20))
			if burst != d.btRateLimiter.Burst() {
				d.btRateLimiter.SetBurst(burst)
			}
		}
	}
}

// currentBandwidthLimitKBps is the cap currently in force, 0 = unlimited.
func (d *Downloader) currentBandwidthLimitKBps() int64 {
	if d.bandwidth == nil {
		return 0
	}
	return d.bandwidth.Limit() / 1024
}

func (d *Downloader) startBandwidthScheduler() {
	d.applyBandwidthLimit()
	go func() {
		ticker := time.NewTicker(bandwidthTickInterval)
		defer ticker.Stop()
		for {
			select {
			case <-d.backgroundCtx.Done():
				return
			case <-ticker.C:
				d.applyBandwidthLimit()
			}
		}
	}()
}
