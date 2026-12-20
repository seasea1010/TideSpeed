package main

import (
	"context"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

const testHostToken = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

// useTestHostToken publishes a token file like the desktop app does and
// points the host at it for the duration of the test.
func useTestHostToken(t *testing.T) {
	t.Helper()
	path := filepath.Join(t.TempDir(), hostTokenFileName)
	if err := os.WriteFile(path, []byte(testHostToken+"\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	original := hostTokenPathOverride
	hostTokenPathOverride = path
	t.Cleanup(func() { hostTokenPathOverride = original })
}

func TestReadHostToken(t *testing.T) {
	useTestHostToken(t)
	token, err := readHostToken()
	if err != nil || token != testHostToken {
		t.Fatalf("token=%q err=%v", token, err)
	}

	for _, contents := range []string{"", "short", strings.Repeat("z", 64)} {
		if err := os.WriteFile(hostTokenPathOverride, []byte(contents), 0o600); err != nil {
			t.Fatal(err)
		}
		if _, err := readHostToken(); err == nil {
			t.Errorf("contents %q: expected error", contents)
		}
	}

	hostTokenPathOverride = filepath.Join(t.TempDir(), "missing.token")
	if _, err := readHostToken(); err == nil {
		t.Error("missing token file: expected error")
	}
}

func TestDesktopRequestCarriesToken(t *testing.T) {
	useTestHostToken(t)
	req, err := newDesktopRequest(context.Background(), "/forward", []byte("{}"), map[string]string{
		"X-Tidespeed-Host-Meta": "{}",
		hostTokenHeader:         "caller-supplied",
	})
	if err != nil {
		t.Fatal(err)
	}
	if got := req.Header.Get(hostTokenHeader); got != testHostToken {
		t.Fatalf("token header=%q", got)
	}

	hostTokenPathOverride = filepath.Join(t.TempDir(), "missing.token")
	if _, err := newDesktopRequest(context.Background(), "/ping", []byte("{}"), nil); err == nil {
		t.Error("missing token file: expected error, request must not go out unauthenticated")
	}
}
