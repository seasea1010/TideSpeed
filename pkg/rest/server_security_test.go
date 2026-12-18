package rest

import (
	"net/http"
	"net/http/httptest"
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
