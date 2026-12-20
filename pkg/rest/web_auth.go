package rest

import (
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"net"
	"net/http"
	"sync"
	"time"

	"github.com/GopeedLab/gopeed/pkg/rest/model"
	"github.com/pkg/errors"
)

const (
	webAuthCookieName = "tidespeed-session"
	// webAuthSessionTTL is the absolute session lifetime. A session also
	// expires after webAuthSessionIdleTTL without use, so a stolen cookie
	// stops working quickly while an actively used browser stays signed
	// in for up to a week.
	webAuthSessionTTL     = 7 * 24 * time.Hour
	webAuthSessionIdleTTL = 24 * time.Hour
	// maxWebSessions bounds the in-memory session table; the oldest
	// session is evicted beyond it.
	maxWebSessions = 64
)

type webSession struct {
	createdAt  time.Time
	lastSeenAt time.Time
}

type webSessionStore struct {
	mu       sync.Mutex
	sessions map[string]*webSession
	now      func() time.Time
}

func newWebSessionStore() *webSessionStore {
	return &webSessionStore{
		sessions: make(map[string]*webSession),
		now:      time.Now,
	}
}

func (s *webSessionStore) create() (string, time.Time, error) {
	rawToken := make([]byte, 32)
	if _, err := rand.Read(rawToken); err != nil {
		return "", time.Time{}, errors.Wrap(err, "generate web session failed")
	}

	sessionID := base64.RawURLEncoding.EncodeToString(rawToken)
	now := s.now()
	expiresAt := now.Add(webAuthSessionTTL)

	s.mu.Lock()
	defer s.mu.Unlock()
	s.pruneLocked(now)
	for len(s.sessions) >= maxWebSessions {
		s.evictOldestLocked()
	}
	s.sessions[sessionID] = &webSession{createdAt: now, lastSeenAt: now}
	return sessionID, expiresAt, nil
}

func (s *webSessionStore) valid(sessionID string) bool {
	if sessionID == "" {
		return false
	}

	s.mu.Lock()
	defer s.mu.Unlock()
	session, ok := s.sessions[sessionID]
	if !ok {
		return false
	}
	now := s.now()
	if s.expiredLocked(session, now) {
		delete(s.sessions, sessionID)
		return false
	}
	session.lastSeenAt = now
	return true
}

// delete invalidates a session immediately (logout).
func (s *webSessionStore) delete(sessionID string) {
	if sessionID == "" {
		return
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.sessions, sessionID)
}

func (s *webSessionStore) expiredLocked(session *webSession, now time.Time) bool {
	return !session.createdAt.Add(webAuthSessionTTL).After(now) ||
		!session.lastSeenAt.Add(webAuthSessionIdleTTL).After(now)
}

func (s *webSessionStore) pruneLocked(now time.Time) {
	for sessionID, session := range s.sessions {
		if s.expiredLocked(session, now) {
			delete(s.sessions, sessionID)
		}
	}
}

func (s *webSessionStore) evictOldestLocked() {
	var oldestID string
	var oldest *webSession
	for sessionID, session := range s.sessions {
		if oldest == nil || session.createdAt.Before(oldest.createdAt) {
			oldestID, oldest = sessionID, session
		}
	}
	if oldestID != "" {
		delete(s.sessions, oldestID)
	}
}

// Login rate limiting: after loginMaxFailures failed attempts from one
// client address within loginFailureWindow, further attempts from that
// address are refused for a lockout that doubles on every repeat
// lockout (5m, 10m, 20m, ... capped at loginLockoutMax). A successful
// login clears the record. The client address is the TCP peer address;
// X-Forwarded-For is deliberately not trusted, because a direct client
// could spoof it to rotate identities. Behind a reverse proxy all
// clients therefore share one bucket, which still bounds guessing.
const (
	loginMaxFailures        = 5
	loginFailureWindow      = 15 * time.Minute
	loginLockoutBase        = 5 * time.Minute
	loginLockoutMax         = time.Hour
	maxLoginAttemptsTracked = 4096
)

type loginAttempt struct {
	failures     int
	firstFailure time.Time
	lastFailure  time.Time
	lockedUntil  time.Time
	lockouts     int
}

type loginLimiter struct {
	mu       sync.Mutex
	attempts map[string]*loginAttempt
	now      func() time.Time
}

func newLoginLimiter() *loginLimiter {
	return &loginLimiter{
		attempts: make(map[string]*loginAttempt),
		now:      time.Now,
	}
}

// retryAfter reports whether the client is currently locked out and, if
// so, how long until it may try again.
func (l *loginLimiter) retryAfter(client string) (time.Duration, bool) {
	l.mu.Lock()
	defer l.mu.Unlock()
	attempt, ok := l.attempts[client]
	if !ok {
		return 0, false
	}
	now := l.now()
	if attempt.lockedUntil.After(now) {
		return attempt.lockedUntil.Sub(now), true
	}
	return 0, false
}

// recordFailure counts one failed login and reports the lockout when
// this failure triggered one.
func (l *loginLimiter) recordFailure(client string) (time.Duration, bool) {
	l.mu.Lock()
	defer l.mu.Unlock()
	now := l.now()
	attempt, ok := l.attempts[client]
	if !ok {
		l.pruneLocked(now)
		attempt = &loginAttempt{}
		l.attempts[client] = attempt
	}
	if attempt.lockedUntil.After(now) {
		return attempt.lockedUntil.Sub(now), true
	}
	// A quiet period resets both the failure count and the lockout
	// escalation, so an old lockout does not punish a later typo.
	if !attempt.lastFailure.IsZero() && now.Sub(attempt.lastFailure) > loginLockoutMax {
		attempt.lockouts = 0
		attempt.failures = 0
	}
	if attempt.failures == 0 || now.Sub(attempt.firstFailure) > loginFailureWindow {
		attempt.failures = 0
		attempt.firstFailure = now
	}
	attempt.failures++
	attempt.lastFailure = now
	if attempt.failures < loginMaxFailures {
		return 0, false
	}
	attempt.failures = 0
	attempt.lockouts++
	lockout := loginLockoutBase
	for i := 1; i < attempt.lockouts && lockout < loginLockoutMax; i++ {
		lockout *= 2
	}
	if lockout > loginLockoutMax {
		lockout = loginLockoutMax
	}
	attempt.lockedUntil = now.Add(lockout)
	return lockout, true
}

func (l *loginLimiter) recordSuccess(client string) {
	l.mu.Lock()
	defer l.mu.Unlock()
	delete(l.attempts, client)
}

// pruneLocked keeps the table bounded when many distinct client
// addresses fail logins: stale records go first, then the least
// recently active one.
func (l *loginLimiter) pruneLocked(now time.Time) {
	if len(l.attempts) < maxLoginAttemptsTracked {
		return
	}
	for client, attempt := range l.attempts {
		if !attempt.lockedUntil.After(now) && now.Sub(attempt.lastFailure) > loginFailureWindow {
			delete(l.attempts, client)
		}
	}
	for len(l.attempts) >= maxLoginAttemptsTracked {
		var oldestClient string
		var oldest *loginAttempt
		for client, attempt := range l.attempts {
			if oldest == nil || attempt.lastFailure.Before(oldest.lastFailure) {
				oldestClient, oldest = client, attempt
			}
		}
		if oldestClient == "" {
			return
		}
		delete(l.attempts, oldestClient)
	}
}

// clientAddress identifies a login client by its TCP peer address.
func clientAddress(r *http.Request) string {
	if r == nil || r.RemoteAddr == "" {
		return "unknown"
	}
	if host, _, err := net.SplitHostPort(r.RemoteAddr); err == nil && host != "" {
		return host
	}
	return r.RemoteAddr
}

// webAuthCredentialsMatch compares credentials in constant time. Both
// fields are always compared, and hashing first keeps the comparison
// independent of the configured lengths.
func webAuthCredentialsMatch(got, want *model.WebAuth) bool {
	if got == nil || want == nil {
		return false
	}
	gotUser := sha256.Sum256([]byte(got.Username))
	wantUser := sha256.Sum256([]byte(want.Username))
	gotPassword := sha256.Sum256([]byte(got.Password))
	wantPassword := sha256.Sum256([]byte(want.Password))
	userMatch := subtle.ConstantTimeCompare(gotUser[:], wantUser[:])
	passwordMatch := subtle.ConstantTimeCompare(gotPassword[:], wantPassword[:])
	return userMatch&passwordMatch == 1
}
