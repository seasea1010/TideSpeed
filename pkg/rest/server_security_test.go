package rest

import (
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestIsAllowedHost(t *testing.T) {
	tests := []struct {
		name    string
		network string
		address string
		host    string
		want    bool
	}{
		// Loopback bind (desktop API default).
		{"loopback ipv4", "tcp", "127.0.0.1:9999", "127.0.0.1:9999", true},
		{"loopback other 127/8", "tcp", "127.0.0.1:9999", "127.0.0.2:9999", true},
		{"localhost", "tcp", "127.0.0.1:9999", "localhost:9999", true},
		{"localhost trailing dot", "tcp", "127.0.0.1:9999", "LOCALHOST.:9999", true},
		{"loopback ipv6", "tcp", "127.0.0.1:9999", "[::1]:9999", true},
		{"rebinding name", "tcp", "127.0.0.1:9999", "evil.example.com:9999", false},
		{"lan ip not bound", "tcp", "127.0.0.1:9999", "192.168.1.10:9999", false},
		{"empty host", "tcp", "127.0.0.1:9999", "", false},

		// Specific non-loopback bind.
		{"bind ip", "tcp", "192.168.1.10:9999", "192.168.1.10:9999", true},
		{"bind ip other port via proxy", "tcp", "192.168.1.10:9999", "192.168.1.10", true},
		{"other lan ip", "tcp", "192.168.1.10:9999", "192.168.1.11:9999", false},
		{"name on ip bind", "tcp", "192.168.1.10:9999", "nas.local:9999", false},
		{"loopback still allowed", "tcp", "192.168.1.10:9999", "localhost:9999", true},
		{"bind hostname", "tcp", "nas.local:9999", "NAS.local:9999", true},
		{"bind ipv6 equivalent spelling", "tcp", "[2001:db8::1]:9999", "[2001:0db8:0000:0000:0000:0000:0000:0001]:9999", true},

		// Unspecified bind (explicit 0.0.0.0 / :: / empty host): IP literals
		// are reachable interfaces, DNS names are not trusted.
		{"unspecified ipv4 lan ip", "tcp", "0.0.0.0:9999", "192.168.1.10:9999", true},
		{"unspecified ipv4 name", "tcp", "0.0.0.0:9999", "nas.local:9999", false},
		{"unspecified ipv4 rebinding name", "tcp", "0.0.0.0:9999", "evil.example.com", false},
		{"unspecified ipv6 lan ip", "tcp", "[::]:9999", "[2001:db8::5]:9999", true},
		{"empty bind host lan ip", "tcp", ":9999", "10.0.0.5:9999", true},
		{"empty bind host name", "tcp", ":9999", "example.com:9999", false},

		// Unix sockets are not reachable from a browser.
		{"unix any host", "unix", "/tmp/gopeed.sock", "anything.example.com", true},
		{"unix empty host", "unix", "/tmp/gopeed.sock", "", true},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := isAllowedHost(tt.network, tt.address, tt.host); got != tt.want {
				t.Errorf("isAllowedHost(%q, %q, %q) = %v, want %v",
					tt.network, tt.address, tt.host, got, tt.want)
			}
		})
	}
}

func TestProtectHandler(t *testing.T) {
	next := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
	})
	handler := protectHandler("tcp", "127.0.0.1:9999", next)

	tests := []struct {
		name   string
		method string
		host   string
		origin string
		want   int
	}{
		{"same-origin post", http.MethodPost, "127.0.0.1:9999", "http://127.0.0.1:9999", http.StatusOK},
		{"no-origin post (non-browser client)", http.MethodPost, "127.0.0.1:9999", "", http.StatusOK},
		{"cross-origin post", http.MethodPost, "127.0.0.1:9999", "https://evil.example.com", http.StatusForbidden},
		{"cross-origin delete", http.MethodDelete, "localhost:9999", "https://evil.example.com", http.StatusForbidden},
		{"rebinding post", http.MethodPost, "evil.example.com:9999", "http://evil.example.com:9999", http.StatusForbidden},
		{"rebinding get", http.MethodGet, "evil.example.com:9999", "", http.StatusForbidden},
		{"same-origin get", http.MethodGet, "localhost:9999", "http://localhost:9999", http.StatusOK},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			req := httptest.NewRequest(tt.method, "http://placeholder/", nil)
			req.Host = tt.host
			if tt.origin != "" {
				req.Header.Set("Origin", tt.origin)
			}
			recorder := httptest.NewRecorder()
			handler.ServeHTTP(recorder, req)
			if recorder.Code != tt.want {
				t.Errorf("status = %d, want %d", recorder.Code, tt.want)
			}
			// CORS must not be granted to any origin anymore.
			if got := recorder.Header().Get("Access-Control-Allow-Origin"); got != "" {
				t.Errorf("Access-Control-Allow-Origin = %q, want empty", got)
			}
		})
	}
}

func TestLimitRequestBody(t *testing.T) {
	next := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, err := io.ReadAll(r.Body)
		if err != nil {
			writeBodyReadError(w, err)
			return
		}
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write(body)
	})
	handler := limitRequestBody(next)

	// Known oversized length is rejected before the handler runs.
	oversized := strings.NewReader(strings.Repeat("x", int(maxRequestBodyBytes("/api/web/login"))+1))
	req := httptest.NewRequest(http.MethodPost, "http://placeholder/api/web/login", oversized)
	recorder := httptest.NewRecorder()
	handler.ServeHTTP(recorder, req)
	if recorder.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("oversized login body status = %d, want 413", recorder.Code)
	}

	// Unknown (chunked) length is capped while reading.
	req = httptest.NewRequest(http.MethodPost, "http://placeholder/api/web/login",
		strings.NewReader(strings.Repeat("x", int(maxRequestBodyBytes("/api/web/login"))+1)))
	req.ContentLength = -1
	recorder = httptest.NewRecorder()
	handler.ServeHTTP(recorder, req)
	if recorder.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("chunked oversized body status = %d, want 413", recorder.Code)
	}

	// A normal body passes through untouched.
	req = httptest.NewRequest(http.MethodPost, "http://placeholder/api/web/login",
		strings.NewReader(`{"username":"a","password":"b"}`))
	recorder = httptest.NewRecorder()
	handler.ServeHTTP(recorder, req)
	if recorder.Code != http.StatusOK {
		t.Fatalf("normal body status = %d, want 200", recorder.Code)
	}

	// Batch creation gets a much larger budget than login.
	if maxRequestBodyBytes("/api/v1/tasks/batch") <= maxRequestBodyBytes("/api/web/login") {
		t.Fatal("batch endpoint should allow larger bodies than login")
	}
}

func TestOpenWithinRoot(t *testing.T) {
	root := t.TempDir()
	outside := t.TempDir()
	if err := os.WriteFile(filepath.Join(root, "file.txt"), []byte("inside"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Join(root, "sub"), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(root, "sub", "nested.txt"), []byte("nested"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(outside, "secret.txt"), []byte("secret"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(filepath.Join(outside, "secret.txt"), filepath.Join(root, "escape.txt")); err != nil {
		t.Skipf("symlinks unavailable: %v", err)
	}
	if err := os.Symlink(outside, filepath.Join(root, "escape-dir")); err != nil {
		t.Skipf("symlinks unavailable: %v", err)
	}
	if err := os.Symlink(filepath.Join(root, "file.txt"), filepath.Join(root, "inside-link.txt")); err != nil {
		t.Skipf("symlinks unavailable: %v", err)
	}
	if err := os.Symlink("file.txt", filepath.Join(root, "relative-link.txt")); err != nil {
		t.Skipf("symlinks unavailable: %v", err)
	}
	if err := os.Symlink(filepath.Join(root, "sub"), filepath.Join(root, "inside-dir-link")); err != nil {
		t.Skipf("symlinks unavailable: %v", err)
	}

	read := func(relPath string) (string, error) {
		file, err := openWithinRoot(root, relPath)
		if err != nil {
			return "", err
		}
		defer file.Close()
		data, err := io.ReadAll(file)
		return string(data), err
	}

	if data, err := read("file.txt"); err != nil || data != "inside" {
		t.Fatalf("plain file = %q, %v", data, err)
	}
	if data, err := read("sub/nested.txt"); err != nil || data != "nested" {
		t.Fatalf("nested file = %q, %v", data, err)
	}
	if data, err := read("inside-link.txt"); err != nil || data != "inside" {
		t.Fatalf("symlink staying inside root = %q, %v", data, err)
	}
	if data, err := read("relative-link.txt"); err != nil || data != "inside" {
		t.Fatalf("relative symlink staying inside root = %q, %v", data, err)
	}
	if data, err := read("inside-dir-link/nested.txt"); err != nil || data != "nested" {
		t.Fatalf("directory symlink staying inside root = %q, %v", data, err)
	}
	for _, relPath := range []string{
		"escape.txt",            // symlink to a file outside the root
		"escape-dir/secret.txt", // symlink to a directory outside the root
		"../secret.txt",         // traversal
		"sub/../../secret.txt",
		"sub", // directory: no listing, no index.html
		"",
		".",
		"missing.txt",
	} {
		if data, err := read(relPath); err == nil {
			t.Errorf("openWithinRoot(%q) = %q, want error", relPath, data)
		}
	}
}

func TestWebFileHandlerHeaders(t *testing.T) {
	root := t.TempDir()
	if err := os.WriteFile(filepath.Join(root, "page.html"), []byte("<script>alert(1)</script>"), 0o644); err != nil {
		t.Fatal(err)
	}
	handler := webFileHandler(http.Dir(root))
	req := httptest.NewRequest(http.MethodGet, "http://placeholder/page.html", nil)
	recorder := httptest.NewRecorder()
	handler.ServeHTTP(recorder, req)
	if recorder.Code != http.StatusOK {
		t.Fatalf("status = %d, want 200", recorder.Code)
	}
	if got := recorder.Header().Get("Content-Security-Policy"); !strings.Contains(got, "sandbox") {
		t.Fatalf("Content-Security-Policy = %q, want sandbox", got)
	}
	if got := recorder.Header().Get("X-Content-Type-Options"); got != "nosniff" {
		t.Fatalf("X-Content-Type-Options = %q, want nosniff", got)
	}
}
