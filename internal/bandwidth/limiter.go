// Package bandwidth provides the global download rate limiter shared by
// every fetcher. A single token bucket caps the combined throughput of
// all tasks; the limit can be changed at any time (the bandwidth
// scheduler does so when a time-of-day rule starts or ends) and waiters
// notice the change within one sleep slice instead of being stuck with
// a reservation made under the old limit.
package bandwidth

import (
	"context"
	"io"
	"sync"
	"time"
)

// MaxRate is the largest cap SetLimit accepts, in bytes per second.
// Larger values (including ones produced by overflowing arithmetic in
// callers) clamp to it instead of wrapping around to unlimited.
const MaxRate = 1 << 50

// Limiter is a token bucket. The zero value is unlimited.
type Limiter struct {
	mu            sync.Mutex
	rate          int64 // bytes per second, 0 = unlimited
	tokens        float64
	last          time.Time
	now           func() time.Time
	sleep         func(time.Duration)
	sleepInjected bool
}

func NewLimiter() *Limiter {
	return &Limiter{now: time.Now, sleep: time.Sleep}
}

// SetLimit sets the cap in bytes per second. Zero means unlimited; a
// negative value is a configuration error and clamps to the smallest
// positive cap rather than silently becoming unlimited, and values
// above MaxRate clamp to MaxRate. Raising the limit refills the bucket
// proportionally so waiters are released promptly; lowering it drops
// any burst credit above one second of the new rate.
func (l *Limiter) SetLimit(bytesPerSecond int64) {
	if bytesPerSecond < 0 {
		bytesPerSecond = 1
	}
	if bytesPerSecond > MaxRate {
		bytesPerSecond = MaxRate
	}
	l.mu.Lock()
	defer l.mu.Unlock()
	l.refillLocked(l.now())
	wasUnlimited := l.rate <= 0
	l.rate = bytesPerSecond
	if wasUnlimited && l.rate > 0 {
		// Start with a full bucket so enabling a limit does not stall
		// reads that were already flowing.
		l.tokens = l.burstLocked()
	}
	if burst := l.burstLocked(); l.tokens > burst {
		l.tokens = burst
	}
}

// Limit returns the current cap in bytes per second, 0 = unlimited.
func (l *Limiter) Limit() int64 {
	l.mu.Lock()
	defer l.mu.Unlock()
	return l.rate
}

func (l *Limiter) burstLocked() float64 {
	if l.rate <= 0 {
		return 0
	}
	// One second of credit, but at least one typical read buffer so a
	// very low limit still lets reads complete in reasonable slices.
	if l.rate < 64*1024 {
		return 64 * 1024
	}
	return float64(l.rate)
}

func (l *Limiter) refillLocked(now time.Time) {
	if l.last.IsZero() {
		l.last = now
		return
	}
	elapsed := now.Sub(l.last).Seconds()
	l.last = now
	if l.rate <= 0 || elapsed <= 0 {
		return
	}
	l.tokens += elapsed * float64(l.rate)
	if burst := l.burstLocked(); l.tokens > burst {
		l.tokens = burst
	}
}

// Wait blocks until n bytes may pass under the current limit. It sleeps
// in short slices so a limit change (or removal) takes effect quickly.
// Callers pass bytes they have just read; delaying the return applies
// backpressure to the next read without holding any protocol locks.
func (l *Limiter) Wait(n int) {
	_ = l.WaitContext(context.Background(), n)
}

// WaitContext is Wait with cancellation: when ctx ends (the task is
// paused or deleted) it returns ctx.Err() promptly instead of sleeping
// out a long deficit at a very low limit, which used to block Pause and
// Close for as long as the debt took to repay. Bytes already charged
// stay charged; the caller is abandoning the read anyway.
func (l *Limiter) WaitContext(ctx context.Context, n int) error {
	if l == nil || n <= 0 {
		return nil
	}
	if ctx == nil {
		ctx = context.Background()
	}
	remaining := float64(n)
	for remaining > 0 {
		if err := ctx.Err(); err != nil {
			return err
		}
		l.mu.Lock()
		if l.rate <= 0 {
			l.mu.Unlock()
			return nil
		}
		l.refillLocked(l.now())
		if l.tokens >= remaining {
			l.tokens -= remaining
			l.mu.Unlock()
			return nil
		}
		// Spend what is available and wait for the rest. Tokens may go
		// negative only through this path when a single read exceeds the
		// burst; the debt is repaid by later refills.
		deficit := remaining - l.tokens
		l.tokens = 0
		wait := time.Duration(deficit / float64(l.rate) * float64(time.Second))
		l.mu.Unlock()
		if wait > 100*time.Millisecond {
			wait = 100 * time.Millisecond
		}
		if err := l.sleepContext(ctx, wait); err != nil {
			return err
		}
		remaining = deficit
	}
	return nil
}

func (l *Limiter) sleepContext(ctx context.Context, wait time.Duration) error {
	if wait <= 0 {
		return ctx.Err()
	}
	// Tests may inject sleep to control time; a real timer is what makes
	// cancellation interrupt promptly in production.
	if l.sleepInjected {
		l.sleep(wait)
		return ctx.Err()
	}
	timer := time.NewTimer(wait)
	defer timer.Stop()
	select {
	case <-ctx.Done():
		return ctx.Err()
	case <-timer.C:
		return nil
	}
}

// Reader wraps r so every read is charged to the limiter before it
// returns. The underlying read itself is never delayed, so read
// deadlines and stall timers wrapped inside keep measuring the network,
// not the limiter.
func (l *Limiter) Reader(r io.Reader) io.Reader {
	return l.ReaderContext(context.Background(), r)
}

// ReaderContext is Reader whose limiter waits end when ctx does, so a
// paused task does not stay parked inside Read at a low limit.
func (l *Limiter) ReaderContext(ctx context.Context, r io.Reader) io.Reader {
	if l == nil {
		return r
	}
	if ctx == nil {
		ctx = context.Background()
	}
	return &limitedReader{r: r, limiter: l, ctx: ctx}
}

type limitedReader struct {
	r       io.Reader
	limiter *Limiter
	ctx     context.Context
}

func (lr *limitedReader) Read(p []byte) (int, error) {
	n, err := lr.r.Read(p)
	if n > 0 {
		if waitErr := lr.limiter.WaitContext(lr.ctx, n); waitErr != nil && err == nil {
			err = waitErr
		}
	}
	return n, err
}
