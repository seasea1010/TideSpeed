//go:build web
// +build web

package main

import (
	"embed"
	"fmt"
	"io/fs"
	"net"
	"os"
	"path/filepath"
	"strconv"
	"strings"

	"github.com/GopeedLab/gopeed/cmd"
	"github.com/GopeedLab/gopeed/pkg/rest/model"
)

//go:embed dist/*
var dist embed.FS

func main() {
	sub, err := fs.Sub(dist, "dist")
	if err != nil {
		panic(err)
	}

	args := parse()
	if err := validateBindSecurity(args); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	var webAuth *model.WebAuth
	if isNotBlank(args.Username) && isNotBlank(args.Password) {
		webAuth = &model.WebAuth{
			Username: *args.Username,
			Password: *args.Password,
		}
	}

	var storageDir string
	if args.StorageDir != nil && *args.StorageDir != "" {
		storageDir = *args.StorageDir
	} else {
		exe, err := os.Executable()
		if err != nil {
			panic(err)
		}
		storageDir = filepath.Join(filepath.Dir(exe), "storage")
	}

	tempDir := ""
	if args.TempDir != nil {
		tempDir = *args.TempDir
	}
	// JoinHostPort keeps IPv6 bind addresses such as ::1 usable; accept the
	// bracketed spelling too by stripping brackets before joining.
	bindAddress := strings.TrimSuffix(strings.TrimPrefix(*args.Address, "["), "]")
	cfg := &model.StartConfig{
		Network:           "tcp",
		Address:           net.JoinHostPort(bindAddress, strconv.Itoa(*args.Port)),
		Storage:           model.StorageBolt,
		StorageDir:        storageDir,
		TempDir:           tempDir,
		WhiteDownloadDirs: args.WhiteDownloadDirs,
		ApiToken:          *args.ApiToken,
		MCPEnable:         args.MCPEnable,
		DownloadConfig:    args.DownloadConfig,
		ProductionMode:    true,
		WebEnable:         true,
		WebFS:             sub,
		WebFSImmutable:    true,
		WebAuth:           webAuth,
	}
	if err := cmd.Start(cfg); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

func isNotBlank(str *string) bool {
	return str != nil && *str != ""
}
