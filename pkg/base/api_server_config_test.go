package base

import "testing"

func TestAPIServerConfigValidate(t *testing.T) {
	cases := []struct {
		name    string
		cfg     *APIServerConfig
		wantErr bool
	}{
		{"disabled non-loopback no token", &APIServerConfig{Enable: false, Network: "tcp", Address: "0.0.0.0:9999"}, false},
		{"loopback no token", &APIServerConfig{Enable: true, Network: "tcp", Address: "127.0.0.1:9999"}, false},
		{"localhost no token", &APIServerConfig{Enable: true, Network: "tcp", Address: "localhost:9999"}, false},
		{"ipv6 loopback no token", &APIServerConfig{Enable: true, Network: "tcp", Address: "[::1]:9999"}, false},
		{"unspecified no token", &APIServerConfig{Enable: true, Network: "tcp", Address: "0.0.0.0:9999"}, true},
		{"empty host no token", &APIServerConfig{Enable: true, Network: "tcp", Address: ":9999"}, true},
		{"lan ip no token", &APIServerConfig{Enable: true, Network: "tcp", Address: "192.168.1.10:9999"}, true},
		{"hostname no token", &APIServerConfig{Enable: true, Network: "tcp", Address: "nas.local:9999"}, true},
		{"unspecified with token", &APIServerConfig{Enable: true, Network: "tcp", Address: "0.0.0.0:9999", Token: "secret"}, false},
		{"unix no token", &APIServerConfig{Enable: true, Network: "unix", Address: "/tmp/tidespeed.sock"}, false},
		{"defaults", &APIServerConfig{Enable: true}, false},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			err := tc.cfg.Validate()
			if tc.wantErr && err == nil {
				t.Fatal("expected error")
			}
			if !tc.wantErr && err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
		})
	}
}
