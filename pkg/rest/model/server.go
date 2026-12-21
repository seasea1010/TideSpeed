package model

import (
	"github.com/GopeedLab/gopeed/pkg/base"
	enginewebview "github.com/GopeedLab/gopeed/pkg/download/engine/webview"
)

type Storage string

const (
	StorageMem  Storage = "mem"
	StorageBolt Storage = "bolt"
)

type StartConfig struct {
	Network           string                      `json:"network"`
	Address           string                      `json:"address"`
	ApiEnable         *bool                       `json:"apiEnable,omitempty"`
	RefreshInterval   int                         `json:"refreshInterval"`
	Storage           Storage                     `json:"storage"`
	StorageDir        string                      `json:"storageDir"`
	TempDir           string                      `json:"tempDir"`
	WhiteDownloadDirs []string                    `json:"whiteDownloadDirs"`
	ApiToken          string                      `json:"apiToken"`
	DownloadConfig    *base.DownloaderStoreConfig `json:"downloadConfig"`
	WebViewRPCConfig  *enginewebview.RPCConfig    `json:"webViewRpcConfig,omitempty"`

	ProductionMode  bool
	NativeMode      bool
	WebViewProvider enginewebview.Provider `json:"-"`
}

func (cfg *StartConfig) APIEnabled() bool {
	if cfg == nil {
		return true
	}
	// Preserve the behavior of existing CLI and library callers. Native
	// Flutter explicitly sends false when it wants an in-process-only runtime.
	return cfg.ApiEnable == nil || *cfg.ApiEnable
}

func (cfg *StartConfig) Init() *StartConfig {
	if cfg.Network == "" {
		cfg.Network = "tcp"
	}
	if cfg.Address == "" {
		cfg.Address = "127.0.0.1:0"
	}
	if cfg.RefreshInterval == 0 {
		cfg.RefreshInterval = 350
	}
	if cfg.Storage == "" {
		cfg.Storage = StorageBolt
	}
	if cfg.StorageDir == "" {
		cfg.StorageDir = "./"
	}
	return cfg
}

// APIServerState describes the listener that is actually running. The
// persisted APIServerConfig remains the desired state.
type APIServerState struct {
	Enabled      bool   `json:"enabled"`
	Running      bool   `json:"running"`
	Network      string `json:"network"`
	Address      string `json:"address"`
	RunningPort  int    `json:"runningPort"`
	PendingApply bool   `json:"pendingApply"`
	LastError    string `json:"lastError"`
}

type APIServerOperationResult struct {
	State *APIServerState `json:"state"`
	Error string          `json:"error"`
}
