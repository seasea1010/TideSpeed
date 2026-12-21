package bandwidth

import (
	"context"
	"strings"
	"testing"
	"time"
)

func TestLimiterUnlimited(t *testing.T) {
	l := NewLimiter()
	start := time.Now()
	l.Wait(10 * 1024 * 1024)
	if time.Since(start) > 100*time.Millisecond {
		t.Fatal("unlimited limiter blocked")
	}
}

func TestLimiterCapsRate(t *testing.T) {
	l := NewLimiter()
	l.SetLimit(100 * 1024) // 100 KiB/s, burst = 100 KiB
	start := time.Now()
	// First burst passes immediately, the next 100 KiB takes ~1s.
	l.Wait(100 * 1024)
	if time.Since(start) > 200*time.Millisecond {
		t.Fatal("burst should pass immediately")
	}
	l.Wait(100 * 1024)
	elapsed := time.Since(start)
	if elapsed < 800*time.Millisecond || elapsed > 2*time.Second {
		t.Fatalf("expected ~1s for second burst, got %v", elapsed)
	}
}

func TestLimiterRaiseReleasesWaiter(t *testing.T) {
	l := NewLimiter()
	l.SetLimit(1024)  // 1 KiB/s
	l.Wait(64 * 1024) // drain the minimum burst
	done := make(chan struct{})
	go func() {
		l.Wait(64 * 1024)
		close(done)
	}()
	time.Sleep(150 * time.Millisecond)
	l.SetLimit(0) // unlimited: waiter must notice within a slice
	select {
	case <-done:
	case <-time.After(2 * time.Second):
		t.Fatal("waiter not released after limit removal")
	}
}

func TestLimiterReader(t *testing.T) {
	l := NewLimiter()
	l.SetLimit(0)
	r := l.Reader(strings.NewReader("hello"))
	buf := make([]byte, 5)
	n, err := r.Read(buf)
	if n != 5 || err != nil || string(buf) != "hello" {
		t.Fatalf("read = %d, %v, %q", n, err, buf)
	}
	var nilLimiter *Limiter
	nilLimiter.Wait(100)
	if nilLimiter.Reader(strings.NewReader("x")) == nil {
		t.Fatal("nil limiter reader")
	}
}

func TestLimiterWaitContextCancel(t *testing.T) {
	l := NewLimiter()
	l.SetLimit(1024) // 1 KiB/s
	l.Wait(64 * 1024)
	ctx, cancel := context.WithCancel(context.Background())
	done := make(chan error, 1)
	go func() { done <- l.WaitContext(ctx, 64*1024) }()
	time.Sleep(150 * time.Millisecond)
	cancel()
	select {
	case err := <-done:
		if err == nil {
			t.Fatal("cancelled wait returned nil")
		}
	case <-time.After(2 * time.Second):
		t.Fatal("wait not cancelled promptly")
	}
}

func TestLimiterClampsNegativeAndHuge(t *testing.T) {
	l := NewLimiter()
	l.SetLimit(-5)
	if l.Limit() != 1 {
		t.Fatalf("negative limit = %d, want clamped to 1 (not unlimited)", l.Limit())
	}
	l.SetLimit(1 << 62)
	if l.Limit() != MaxRate {
		t.Fatalf("huge limit = %d, want clamped to MaxRate %d", l.Limit(), MaxRate)
	}
	l.SetLimit(0)
	if l.Limit() != 0 {
		t.Fatalf("zero limit = %d, want unlimited", l.Limit())
	}
}
