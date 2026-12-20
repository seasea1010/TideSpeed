package rest

import (
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/GopeedLab/gopeed/pkg/rest/model"
)

func TestLoginLimiterLocksAfterFailures(t *testing.T) {
	now := time.Date(2026, time.August, 30, 12, 0, 0, 0, time.UTC)
	limiter := newLoginLimiter()
	limiter.now = func() time.Time { return now }

	for i := 1; i < loginMaxFailures; i++ {
		if _, locked := limiter.recordFailure("192.0.2.1"); locked {
			t.Fatalf("locked after %d failures, want lock at %d", i, loginMaxFailures)
		}
	}
	retryAfter, locked := limiter.recordFailure("192.0.2.1")
	if !locked || retryAfter != loginLockoutBase {
		t.Fatalf("lockout = %v, %v; want %v, true", retryAfter, locked, loginLockoutBase)
	}
	if _, locked := limiter.retryAfter("192.0.2.1"); !locked {
		t.Fatal("client should be locked out")
	}
	// Other clients are unaffected.
	if _, locked := limiter.retryAfter("192.0.2.2"); locked {
		t.Fatal("unrelated client must not be locked out")
	}

	// After the lockout, the next lockout doubles.
	now = now.Add(loginLockoutBase + time.Second)
	if _, locked := limiter.retryAfter("192.0.2.1"); locked {
		t.Fatal("lockout should have expired")
	}
	for i := 0; i < loginMaxFailures; i++ {
		retryAfter, locked = limiter.recordFailure("192.0.2.1")
	}
	if !locked || retryAfter != 2*loginLockoutBase {
		t.Fatalf("second lockout = %v, %v; want %v, true", retryAfter, locked, 2*loginLockoutBase)
	}

	// A successful login clears the record entirely.
	limiter.recordSuccess("192.0.2.1")
	if _, locked := limiter.retryAfter("192.0.2.1"); locked {
		t.Fatal("success must clear the lockout")
	}
	if _, locked := limiter.recordFailure("192.0.2.1"); locked {
		t.Fatal("failure count must restart after success")
	}
}

func TestLoginLimiterWindowResets(t *testing.T) {
	now := time.Date(2026, time.August, 30, 12, 0, 0, 0, time.UTC)
	limiter := newLoginLimiter()
	limiter.now = func() time.Time { return now }

	for i := 0; i < loginMaxFailures-1; i++ {
		limiter.recordFailure("192.0.2.1")
	}
	// Failures older than the window no longer count towards a lockout.
	now = now.Add(loginFailureWindow + time.Second)
	if _, locked := limiter.recordFailure("192.0.2.1"); locked {
		t.Fatal("stale failures must not trigger a lockout")
	}
}

func TestWebSessionIdleExpiryAndLogout(t *testing.T) {
	now := time.Date(2026, time.August, 30, 12, 0, 0, 0, time.UTC)
	store := newWebSessionStore()
	store.now = func() time.Time { return now }

	sessionID, _, err := store.create()
	if err != nil {
		t.Fatal(err)
	}
	// Active use keeps the session alive past the idle limit.
	now = now.Add(webAuthSessionIdleTTL - time.Hour)
	if !store.valid(sessionID) {
		t.Fatal("session should still be valid before the idle limit")
	}
	now = now.Add(webAuthSessionIdleTTL - time.Hour)
	if !store.valid(sessionID) {
		t.Fatal("recent use should extend the idle deadline")
	}
	// Idling past the limit expires it even within the absolute TTL.
	now = now.Add(webAuthSessionIdleTTL + time.Second)
	if store.valid(sessionID) {
		t.Fatal("idle session should expire")
	}

	// Logout invalidates immediately.
	now = time.Date(2026, time.August, 30, 12, 0, 0, 0, time.UTC)
	sessionID, _, err = store.create()
	if err != nil {
		t.Fatal(err)
	}
	store.delete(sessionID)
	if store.valid(sessionID) {
		t.Fatal("deleted session must not be valid")
	}
	store.delete("")
	store.delete("never-existed")
}

func TestWebSessionStoreCap(t *testing.T) {
	store := newWebSessionStore()
	now := time.Date(2026, time.August, 30, 12, 0, 0, 0, time.UTC)
	store.now = func() time.Time {
		now = now.Add(time.Second)
		return now
	}
	ids := make([]string, 0, maxWebSessions+1)
	for i := 0; i < maxWebSessions+1; i++ {
		sessionID, _, err := store.create()
		if err != nil {
			t.Fatal(err)
		}
		ids = append(ids, sessionID)
	}
	if len(store.sessions) != maxWebSessions {
		t.Fatalf("sessions = %d, want capped at %d", len(store.sessions), maxWebSessions)
	}
	if store.valid(ids[0]) {
		t.Fatal("oldest session should have been evicted")
	}
	if !store.valid(ids[len(ids)-1]) {
		t.Fatal("newest session should be valid")
	}
}

func TestWebAuthCredentialsMatch(t *testing.T) {
	want := &model.WebAuth{Username: "admin", Password: "correct horse"}
	if !webAuthCredentialsMatch(&model.WebAuth{Username: "admin", Password: "correct horse"}, want) {
		t.Fatal("matching credentials rejected")
	}
	for _, got := range []*model.WebAuth{
		{Username: "admin", Password: "wrong"},
		{Username: "root", Password: "correct horse"},
		{Username: "", Password: ""},
		nil,
	} {
		if webAuthCredentialsMatch(got, want) {
			t.Fatalf("credentials %+v must not match", got)
		}
	}
	if webAuthCredentialsMatch(want, nil) {
		t.Fatal("nil expected credentials must not match")
	}
}

func TestClientAddress(t *testing.T) {
	req := httptest.NewRequest(http.MethodPost, "http://placeholder/api/web/login", nil)
	req.RemoteAddr = "192.0.2.10:54321"
	// A spoofed forwarding header must not change the identity.
	req.Header.Set("X-Forwarded-For", "198.51.100.99")
	if got := clientAddress(req); got != "192.0.2.10" {
		t.Fatalf("clientAddress = %q, want peer address", got)
	}
	req.RemoteAddr = "[2001:db8::1]:443"
	if got := clientAddress(req); got != "2001:db8::1" {
		t.Fatalf("clientAddress = %q, want IPv6 peer address", got)
	}
	req.RemoteAddr = ""
	if got := clientAddress(req); got != "unknown" {
		t.Fatalf("clientAddress = %q, want unknown", got)
	}
}
