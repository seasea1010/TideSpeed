package main

import (
	"encoding/hex"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"strings"
)

// The desktop RPC (fixed-name pipe/socket) requires a per-launch token that
// only the native host can read: the app publishes it to a per-user file
// (0600 on Unix, %LOCALAPPDATA% profile ACL on Windows). The browser
// extension never sees it; this process reads it fresh for every request so
// a token rotated by an app restart is picked up without reconnecting.
// Keep the locations in sync with hostRpcTokenPath in
// ui/flutter/lib/app/rpc/rpc_token.dart.
const (
	hostTokenHeader   = "X-Tidespeed-Host-Token"
	hostTokenFileName = "tidespeed_host.token"
)

// hostTokenPathOverride lets tests point at a temp token file.
var hostTokenPathOverride string

func hostTokenPath() (string, error) {
	if hostTokenPathOverride != "" {
		return hostTokenPathOverride, nil
	}
	if runtime.GOOS == "windows" {
		if localAppData := os.Getenv("LOCALAPPDATA"); localAppData != "" {
			return filepath.Join(localAppData, "Tidespeed", hostTokenFileName), nil
		}
	}
	// Beside this executable: on Unix that is the app support directory the
	// socket lives in; on Windows it matches the app's fallback when
	// %LOCALAPPDATA% is unset.
	exe, err := os.Executable()
	if err != nil {
		return "", err
	}
	return filepath.Join(filepath.Dir(exe), hostTokenFileName), nil
}

func readHostToken() (string, error) {
	path, err := hostTokenPath()
	if err != nil {
		return "", err
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return "", fmt.Errorf("tidespeed host token unavailable (is Tidespeed running?): %w", err)
	}
	token := strings.TrimSpace(string(data))
	if len(token) != 64 {
		return "", fmt.Errorf("invalid tidespeed host token")
	}
	if _, err := hex.DecodeString(token); err != nil {
		return "", fmt.Errorf("invalid tidespeed host token")
	}
	return token, nil
}
