package util

import (
	"strings"
	"testing"
)

func TestRedactSecrets(t *testing.T) {
	tests := []struct {
		name string
		in   string
		want string
	}{
		{
			name: "signed url query",
			in:   `download failed: Get "https://cdn.example.com/file.zip?sig=abc123&exp=999": timeout`,
			want: `download failed: Get "https://cdn.example.com/file.zip?***": timeout`,
		},
		{
			name: "url userinfo",
			in:   "proxy http://user:hunter2@proxy.example.com:8080 refused",
			want: "proxy http://***@proxy.example.com:8080 refused",
		},
		{
			name: "magnet uri",
			in:   "resolve magnet:?xt=urn:btih:0123456789abcdef&dn=name failed",
			want: "resolve magnet:?*** failed",
		},
		{
			name: "request path query",
			in:   "http server panic: GET /api/v1/tasks?token=abc123",
			want: "http server panic: GET /api/v1/tasks?***",
		},
		{
			name: "cookie header",
			in:   "Cookie: tidespeed-session=abc123; theme=dark",
			want: "Cookie: ***",
		},
		{
			name: "authorization basic",
			in:   "Authorization: Basic dXNlcjpwYXNz",
			want: "Authorization: ***",
		},
		{
			name: "bearer token",
			in:   "sent bearer abc.def-123 to upstream",
			want: "sent bearer *** to upstream",
		},
		{
			name: "json pairs",
			in:   `{"token":"abc123","password":"hunter2","name":"keep"}`,
			want: `{"token":***,"password":***,"name":"keep"}`,
		},
		{
			name: "key value pairs",
			in:   "api_key=abc123 pwd=hunter2 other=keep",
			want: "api_key=*** pwd=*** other=keep",
		},
		{
			name: "virustotal api key header",
			in:   "x-apikey: abc123secret",
			want: "x-apikey: ***",
		},
		{
			name: "ordinary text untouched",
			in:   "task 01JXYZ finished: file.zip (3/4 parts) saved to /home/user/Downloads",
			want: "task 01JXYZ finished: file.zip (3/4 parts) saved to /home/user/Downloads",
		},
		{
			name: "empty",
			in:   "",
			want: "",
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if got := RedactSecrets(test.in); got != test.want {
				t.Errorf("RedactSecrets(%q) = %q, want %q", test.in, got, test.want)
			}
		})
	}
}

func TestRedactSecretsDoesNotLeak(t *testing.T) {
	secrets := []string{"abc123", "hunter2", "dXNlcjpwYXNz"}
	inputs := []string{
		"https://user:hunter2@example.com/x?token=abc123",
		"Cookie: session=abc123",
		"Authorization: Basic dXNlcjpwYXNz",
		`{"x-api-token":"abc123"}`,
	}
	for _, in := range inputs {
		out := RedactSecrets(in)
		for _, secret := range secrets {
			if strings.Contains(out, secret) {
				t.Errorf("RedactSecrets(%q) = %q still contains %q", in, out, secret)
			}
		}
	}
}

func TestRedactURL(t *testing.T) {
	tests := map[string]string{
		"https://discord.com/api/webhooks/123/secret-token": "https://discord.com/***",
		"http://user:pass@host.example:8080/path?q=1":       "http://host.example:8080/***",
		"not a url": "***",
		"":          "***",
	}
	for in, want := range tests {
		if got := RedactURL(in); got != want {
			t.Errorf("RedactURL(%q) = %q, want %q", in, got, want)
		}
	}
}
