package base

import (
	"encoding/json"
	"path/filepath"
	"reflect"
	"strings"
	"testing"

	"github.com/GopeedLab/gopeed/pkg/util"
)

func TestDownloaderStoreConfig_Init(t *testing.T) {
	tests := []struct {
		name   string
		fields *DownloaderStoreConfig
		want   *DownloaderStoreConfig
	}{
		{
			"Init",
			&DownloaderStoreConfig{},
			&DownloaderStoreConfig{
				GithubMirror:   DefaultGithubMirrorConfig(),
				MaxRunning:     50,
				ProtocolConfig: map[string]any{},
				Proxy:          &DownloaderProxyConfig{},
				Webhook:        &WebhookConfig{},
				Script:         &ScriptConfig{},
				AutoTorrent: &AutoTorrentConfig{
					Enable:              false,
					DeleteAfterDownload: false,
				},
				Archive: &ArchiveConfig{
					AutoExtract:        false,
					DeleteAfterExtract: false,
				},
				PostDownload: &PostDownloadConfig{},
				Bandwidth:    &BandwidthConfig{},
				VirusTotal:   &VirusTotalConfig{},
			},
		},
		{
			"Init MaxRunning",
			&DownloaderStoreConfig{
				MaxRunning: 10,
			},
			&DownloaderStoreConfig{
				GithubMirror:   DefaultGithubMirrorConfig(),
				MaxRunning:     10,
				ProtocolConfig: map[string]any{},
				Proxy:          &DownloaderProxyConfig{},
				Webhook:        &WebhookConfig{},
				Script:         &ScriptConfig{},
				AutoTorrent: &AutoTorrentConfig{
					Enable:              false,
					DeleteAfterDownload: false,
				},
				Archive: &ArchiveConfig{
					AutoExtract:        false,
					DeleteAfterExtract: false,
				},
				PostDownload: &PostDownloadConfig{},
				Bandwidth:    &BandwidthConfig{},
				VirusTotal:   &VirusTotalConfig{},
			},
		},
		{
			"Init ProtocolConfig",
			&DownloaderStoreConfig{
				ProtocolConfig: map[string]any{
					"key": "value",
				},
			},
			&DownloaderStoreConfig{
				GithubMirror: DefaultGithubMirrorConfig(),
				MaxRunning:   50,
				ProtocolConfig: map[string]any{
					"key": "value",
				},
				Proxy:   &DownloaderProxyConfig{},
				Webhook: &WebhookConfig{},
				Script:  &ScriptConfig{},
				AutoTorrent: &AutoTorrentConfig{
					Enable:              false,
					DeleteAfterDownload: false,
				},
				Archive: &ArchiveConfig{
					AutoExtract:        false,
					DeleteAfterExtract: false,
				},
				PostDownload: &PostDownloadConfig{},
				Bandwidth:    &BandwidthConfig{},
				VirusTotal:   &VirusTotalConfig{},
			},
		},
		{
			"Init Proxy",
			&DownloaderStoreConfig{
				Proxy: &DownloaderProxyConfig{
					Enable: true,
				},
			},
			&DownloaderStoreConfig{
				GithubMirror:   DefaultGithubMirrorConfig(),
				MaxRunning:     50,
				ProtocolConfig: map[string]any{},
				Proxy: &DownloaderProxyConfig{
					Enable: true,
				},
				Webhook: &WebhookConfig{},
				Script:  &ScriptConfig{},
				AutoTorrent: &AutoTorrentConfig{
					Enable:              false,
					DeleteAfterDownload: false,
				},
				Archive: &ArchiveConfig{
					AutoExtract:        false,
					DeleteAfterExtract: false,
				},
				PostDownload: &PostDownloadConfig{},
				Bandwidth:    &BandwidthConfig{},
				VirusTotal:   &VirusTotalConfig{},
			},
		},
		{
			"Init AutoTorrent",
			&DownloaderStoreConfig{
				AutoTorrent: &AutoTorrentConfig{
					Enable:              true,
					DeleteAfterDownload: true,
				},
			},
			&DownloaderStoreConfig{
				GithubMirror:   DefaultGithubMirrorConfig(),
				MaxRunning:     50,
				ProtocolConfig: map[string]any{},
				Proxy:          &DownloaderProxyConfig{},
				Webhook:        &WebhookConfig{},
				Script:         &ScriptConfig{},
				AutoTorrent: &AutoTorrentConfig{
					Enable:              true,
					DeleteAfterDownload: true,
				},
				Archive: &ArchiveConfig{
					AutoExtract:        false,
					DeleteAfterExtract: false,
				},
				PostDownload: &PostDownloadConfig{},
				Bandwidth:    &BandwidthConfig{},
				VirusTotal:   &VirusTotalConfig{},
			},
		},
		{
			"Init Archive",
			&DownloaderStoreConfig{
				Archive: &ArchiveConfig{
					AutoExtract:        true,
					DeleteAfterExtract: false,
				},
			},
			&DownloaderStoreConfig{
				GithubMirror:   DefaultGithubMirrorConfig(),
				MaxRunning:     50,
				ProtocolConfig: map[string]any{},
				Proxy:          &DownloaderProxyConfig{},
				Webhook:        &WebhookConfig{},
				Script:         &ScriptConfig{},
				AutoTorrent: &AutoTorrentConfig{
					Enable:              false,
					DeleteAfterDownload: false,
				},
				Archive: &ArchiveConfig{
					AutoExtract:        true,
					DeleteAfterExtract: false,
				},
				PostDownload: &PostDownloadConfig{},
				Bandwidth:    &BandwidthConfig{},
				VirusTotal:   &VirusTotalConfig{},
			},
		},
		{
			name:   "Init explicitly disabled mirrors with empty list",
			fields: &DownloaderStoreConfig{GithubMirror: &GithubMirrorConfig{Enabled: false, Mirrors: []GithubMirror{}}},
			want: &DownloaderStoreConfig{
				MaxRunning:     50,
				ProtocolConfig: map[string]any{},
				GithubMirror:   &GithubMirrorConfig{Enabled: false, Mirrors: []GithubMirror{}},
				Proxy:          &DownloaderProxyConfig{},
				Webhook:        &WebhookConfig{},
				Script:         &ScriptConfig{},
				AutoTorrent:    &AutoTorrentConfig{},
				Archive:        &ArchiveConfig{},
				PostDownload:   &PostDownloadConfig{},
				Bandwidth:      &BandwidthConfig{},
				VirusTotal:     &VirusTotalConfig{},
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			cfg := &DownloaderStoreConfig{
				FirstLoad:      tt.fields.FirstLoad,
				DownloadDir:    tt.fields.DownloadDir,
				MaxRunning:     tt.fields.MaxRunning,
				ProtocolConfig: tt.fields.ProtocolConfig,
				GithubMirror:   tt.fields.GithubMirror,
				Extra:          tt.fields.Extra,
				Proxy:          tt.fields.Proxy,
				Webhook:        tt.fields.Webhook,
				Script:         tt.fields.Script,
				AutoTorrent:    tt.fields.AutoTorrent,
				Archive:        tt.fields.Archive,
			}
			if got := cfg.Init(); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("Init() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestDownloaderStoreConfig_InitSeedsBuiltInCategories(t *testing.T) {
	t.Run("fresh config with a download dir gets the built-in categories", func(t *testing.T) {
		dir := t.TempDir()
		cfg := &DownloaderStoreConfig{DownloadDir: dir}
		cfg.Init()

		wantKeys := []string{"categoryMusic", "categoryVideo", "categoryDocument", "categoryProgram", "categoryArchive", "categoryImage"}
		wantNames := []string{"Music", "Video", "Document", "Program", "Archive", "Image"}
		if len(cfg.Categories) != len(wantKeys) {
			t.Fatalf("categories = %d, want %d", len(cfg.Categories), len(wantKeys))
		}
		for i, category := range cfg.Categories {
			if category.NameKey != wantKeys[i] {
				t.Errorf("category[%d].NameKey = %q, want %q", i, category.NameKey, wantKeys[i])
			}
			if !category.IsBuiltIn {
				t.Errorf("category[%d] %q is not built-in", i, category.NameKey)
			}
			if category.Path != filepath.Join(dir, wantNames[i]) {
				t.Errorf("category[%d].Path = %q, want %q", i, category.Path, filepath.Join(dir, wantNames[i]))
			}
			if len(category.Extensions) == 0 {
				t.Errorf("category[%d] %q has no default extensions", i, category.NameKey)
			}
		}
	})

	// Init itself never reads the legacy key: Setup calls
	// MigrateLegacyExtraCategories first, and only a config that skipped the
	// migration ends up with the built-in seed.
	t.Run("legacy extra downloadCategories is not read by Init alone", func(t *testing.T) {
		cfg := &DownloaderStoreConfig{
			DownloadDir: t.TempDir(),
			Extra: map[string]any{
				"downloadCategories": []any{map[string]any{"name": "Music", "path": "/old/Music"}},
			},
		}
		cfg.Init()
		if len(cfg.Categories) != 6 {
			t.Fatalf("categories = %d, want the 6 built-ins seeded anyway", len(cfg.Categories))
		}
	})

	t.Run("existing categories and missing download dirs are untouched", func(t *testing.T) {
		existing := []*DownloadCategory{{Name: "Mine", Path: "/downloads/Mine"}}
		cfg := &DownloaderStoreConfig{DownloadDir: t.TempDir(), Categories: existing}
		cfg.Init()
		if len(cfg.Categories) != 1 || cfg.Categories[0].Name != "Mine" {
			t.Fatalf("categories = %v, want the existing one", cfg.Categories)
		}

		empty := &DownloaderStoreConfig{}
		empty.Init()
		if len(empty.Categories) != 0 {
			t.Fatalf("categories = %d, want 0 without a download dir", len(empty.Categories))
		}
	})
}

func TestDownloaderStoreConfig_AutoCategorizeEnabled(t *testing.T) {
	// A config written before the switch existed has no value, and stays off.
	if (&DownloaderStoreConfig{}).AutoCategorizeEnabled() {
		t.Fatal("unset auto categorize = enabled, want disabled by default")
	}
	if !(&DownloaderStoreConfig{AutoCategorize: util.BoolPtr(true)}).AutoCategorizeEnabled() {
		t.Fatal("explicit on = disabled, want the opt-in preserved")
	}
	if (&DownloaderStoreConfig{AutoCategorize: util.BoolPtr(false)}).AutoCategorizeEnabled() {
		t.Fatal("explicit off = enabled, want the opt-out preserved")
	}
}

func TestDownloaderStoreConfig_MigrateLegacyExtraCategories(t *testing.T) {
	t.Run("legacy built-ins move to the top level with their default extensions", func(t *testing.T) {
		cfg := &DownloaderStoreConfig{
			DownloadDir: "/downloads",
			Extra: map[string]any{
				"downloadCategories": []any{
					map[string]any{"name": "", "path": "/old/Music", "isBuiltIn": true, "nameKey": "categoryMusic"},
					map[string]any{"name": "Games", "path": "/old/Games"},
				},
				"themeMode": "dark",
			},
		}
		if !cfg.MigrateLegacyExtraCategories() {
			t.Fatal("migration reported no change")
		}
		if len(cfg.Categories) != 2 {
			t.Fatalf("categories = %d, want the 2 legacy entries", len(cfg.Categories))
		}
		builtIn := cfg.Categories[0]
		if builtIn.NameKey != "categoryMusic" || !builtIn.IsBuiltIn || builtIn.Path != "/old/Music" {
			t.Fatalf("built-in category = %+v, want the legacy entry", builtIn)
		}
		if len(builtIn.Extensions) == 0 {
			t.Fatal("migrated built-in must regain its default extensions")
		}
		custom := cfg.Categories[1]
		if custom.Name != "Games" || custom.Path != "/old/Games" || len(custom.Extensions) != 0 {
			t.Fatalf("custom category = %+v, want the legacy folder untouched", custom)
		}
		if _, ok := cfg.Extra["downloadCategories"]; ok {
			t.Fatal("legacy key must be cleared")
		}
		if cfg.Extra["themeMode"] != "dark" {
			t.Fatalf("unrelated extra entries must survive, got %v", cfg.Extra)
		}

		// Setup runs Init after the migration, which must not seed over it.
		cfg.Init()
		if len(cfg.Categories) != 2 {
			t.Fatalf("categories after Init = %d, want the migrated list kept", len(cfg.Categories))
		}
	})

	t.Run("existing top level categories are left alone", func(t *testing.T) {
		cfg := &DownloaderStoreConfig{
			Extra: map[string]any{
				"downloadCategories": []any{map[string]any{"name": "Old", "path": "/old/Default"}},
			},
			Categories: []*DownloadCategory{{Name: "Mine", Path: "/downloads/Mine"}},
		}
		if cfg.MigrateLegacyExtraCategories() {
			t.Fatal("migration must not overwrite existing categories")
		}
		if len(cfg.Categories) != 1 || cfg.Categories[0].Name != "Mine" {
			t.Fatalf("categories = %v, want the existing one", cfg.Categories)
		}
		if _, ok := cfg.Extra["downloadCategories"]; !ok {
			t.Fatal("legacy key must stay for a manual move")
		}
	})

	t.Run("missing, empty and malformed legacy lists are a no-op", func(t *testing.T) {
		if (&DownloaderStoreConfig{}).MigrateLegacyExtraCategories() {
			t.Fatal("empty config reported a change")
		}
		unrelated := &DownloaderStoreConfig{
			Extra: map[string]any{"themeMode": "dark"},
		}
		if unrelated.MigrateLegacyExtraCategories() {
			t.Fatal("config without the legacy key reported a change")
		}
		empty := &DownloaderStoreConfig{
			Extra: map[string]any{"downloadCategories": []any{}},
		}
		if empty.MigrateLegacyExtraCategories() {
			t.Fatal("empty legacy list reported a change")
		}
		malformed := &DownloaderStoreConfig{
			Extra: map[string]any{"downloadCategories": "not-a-list"},
		}
		if malformed.MigrateLegacyExtraCategories() {
			t.Fatal("malformed legacy list reported a change")
		}
		if _, ok := malformed.Extra["downloadCategories"]; !ok {
			t.Fatal("malformed legacy key must stay untouched")
		}
	})

	t.Run("a nil entry in the legacy list is skipped", func(t *testing.T) {
		cfg := &DownloaderStoreConfig{
			DownloadDir: "/downloads",
			Extra: map[string]any{
				"downloadCategories": []any{
					nil,
					map[string]any{"name": "Games", "path": "/old/Games"},
				},
			},
		}
		if !cfg.MigrateLegacyExtraCategories() {
			t.Fatal("migration reported no change")
		}
		if len(cfg.Categories) != 1 || cfg.Categories[0].Name != "Games" {
			t.Fatalf("categories = %+v, want the single valid legacy entry", cfg.Categories)
		}
	})
}

func TestDownloaderStoreConfig_AutoCategorizeJSON(t *testing.T) {
	unset, err := json.Marshal(&DownloaderStoreConfig{})
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(unset), `"autoCategorize"`) {
		t.Fatalf("unset autoCategorize must be omitted from the api json, got %s", unset)
	}
	off, err := json.Marshal(&DownloaderStoreConfig{AutoCategorize: util.BoolPtr(false)})
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(off), `"autoCategorize":false`) {
		t.Fatalf("explicit autoCategorize=false must be emitted, got %s", off)
	}
}

func TestDownloaderStoreConfig_Merge(t *testing.T) {
	type args struct {
		beforeCfg *DownloaderStoreConfig
	}
	tests := []struct {
		name   string
		fields *DownloaderStoreConfig
		args   args
		want   *DownloaderStoreConfig
	}{
		{
			"Merge Nil",
			&DownloaderStoreConfig{},
			args{
				beforeCfg: nil,
			},
			&DownloaderStoreConfig{},
		},
		{
			"Merge DownloadDir No Override",
			&DownloaderStoreConfig{
				DownloadDir: "before",
			},
			args{
				beforeCfg: &DownloaderStoreConfig{
					DownloadDir: "after",
				},
			},
			&DownloaderStoreConfig{
				DownloadDir: "before",
			},
		},
		{
			"Merge DownloadDir Override",
			&DownloaderStoreConfig{},
			args{
				beforeCfg: &DownloaderStoreConfig{
					DownloadDir: "after",
				},
			},
			&DownloaderStoreConfig{
				DownloadDir: "after",
			},
		},
		{
			"Merge Categories and AutoCategorize Override",
			&DownloaderStoreConfig{},
			args{
				beforeCfg: &DownloaderStoreConfig{
					Categories: []*DownloadCategory{
						{Name: "Music", Path: "/downloads/Music"},
					},
					AutoCategorize: util.BoolPtr(true),
				},
			},
			&DownloaderStoreConfig{
				Categories: []*DownloadCategory{
					{Name: "Music", Path: "/downloads/Music"},
				},
				AutoCategorize: util.BoolPtr(true),
			},
		},
		{
			"Merge MaxRunning No Override",
			&DownloaderStoreConfig{
				MaxRunning: 1,
			},
			args{
				beforeCfg: &DownloaderStoreConfig{
					MaxRunning: 10,
				},
			},
			&DownloaderStoreConfig{
				MaxRunning: 1,
			},
		},
		{
			"Merge MaxRunning Override",
			&DownloaderStoreConfig{},
			args{
				beforeCfg: &DownloaderStoreConfig{
					MaxRunning: 10,
				},
			},
			&DownloaderStoreConfig{
				MaxRunning: 10,
			},
		},
		{
			"Merge ProtocolConfig No Override",
			&DownloaderStoreConfig{
				ProtocolConfig: map[string]any{},
			},
			args{
				beforeCfg: &DownloaderStoreConfig{
					ProtocolConfig: map[string]any{
						"key": "after",
					},
				},
			},
			&DownloaderStoreConfig{
				ProtocolConfig: map[string]any{},
			},
		},
		{
			"Merge ProtocolConfig Override",
			&DownloaderStoreConfig{},
			args{
				beforeCfg: &DownloaderStoreConfig{
					ProtocolConfig: map[string]any{
						"key": "after",
					},
				},
			},
			&DownloaderStoreConfig{
				ProtocolConfig: map[string]any{
					"key": "after",
				},
			},
		},
		{
			"Merge Extra No Override",
			&DownloaderStoreConfig{
				Extra: map[string]any{},
			},
			args{
				beforeCfg: &DownloaderStoreConfig{
					Extra: map[string]any{
						"key": "after",
					},
				},
			},
			&DownloaderStoreConfig{
				Extra: map[string]any{},
			},
		},
		{
			"Merge Extra Override",
			&DownloaderStoreConfig{},
			args{
				beforeCfg: &DownloaderStoreConfig{
					Extra: map[string]any{
						"key": "after",
					},
				},
			},
			&DownloaderStoreConfig{
				Extra: map[string]any{
					"key": "after",
				},
			},
		},
		{
			// A nested object present but empty is a partial update:
			// its omitted fields inherit instead of wiping siblings.
			"Merge Proxy Partial Inherits Siblings",
			&DownloaderStoreConfig{
				Proxy: &DownloaderProxyConfig{},
			},
			args{
				beforeCfg: &DownloaderStoreConfig{
					Proxy: &DownloaderProxyConfig{
						Scheme: "http",
					},
				},
			},
			&DownloaderStoreConfig{
				Proxy: &DownloaderProxyConfig{
					Scheme: "http",
				},
			},
		},
		{
			"Merge Proxy Override",
			&DownloaderStoreConfig{},
			args{
				beforeCfg: &DownloaderStoreConfig{
					Proxy: &DownloaderProxyConfig{
						Scheme: "http",
					},
				},
			},
			&DownloaderStoreConfig{
				Proxy: &DownloaderProxyConfig{
					Scheme: "http",
				},
			},
		},
		{
			"Merge AutoTorrent No Override",
			&DownloaderStoreConfig{
				AutoTorrent: &AutoTorrentConfig{
					Enable: true,
				},
			},
			args{
				beforeCfg: &DownloaderStoreConfig{
					AutoTorrent: &AutoTorrentConfig{
						Enable:              false,
						DeleteAfterDownload: false,
					},
				},
			},
			&DownloaderStoreConfig{
				AutoTorrent: &AutoTorrentConfig{
					Enable: true,
				},
			},
		},
		{
			"Merge AutoTorrent Override",
			&DownloaderStoreConfig{},
			args{
				beforeCfg: &DownloaderStoreConfig{
					AutoTorrent: &AutoTorrentConfig{
						Enable:              true,
						DeleteAfterDownload: true,
					},
				},
			},
			&DownloaderStoreConfig{
				AutoTorrent: &AutoTorrentConfig{
					Enable:              true,
					DeleteAfterDownload: true,
				},
			},
		},
		{
			"Merge Archive No Override",
			&DownloaderStoreConfig{
				Archive: &ArchiveConfig{
					AutoExtract: true,
				},
			},
			args{
				beforeCfg: &DownloaderStoreConfig{
					Archive: &ArchiveConfig{
						AutoExtract:        false,
						DeleteAfterExtract: false,
					},
				},
			},
			&DownloaderStoreConfig{
				Archive: &ArchiveConfig{
					AutoExtract: true,
				},
			},
		},
		{
			"Merge Archive Override",
			&DownloaderStoreConfig{},
			args{
				beforeCfg: &DownloaderStoreConfig{
					Archive: &ArchiveConfig{
						AutoExtract:        false,
						DeleteAfterExtract: false,
					},
				},
			},
			&DownloaderStoreConfig{
				Archive: &ArchiveConfig{
					AutoExtract:        false,
					DeleteAfterExtract: false,
				},
			},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			cfg := &DownloaderStoreConfig{
				FirstLoad:      tt.fields.FirstLoad,
				DownloadDir:    tt.fields.DownloadDir,
				MaxRunning:     tt.fields.MaxRunning,
				ProtocolConfig: tt.fields.ProtocolConfig,
				Extra:          tt.fields.Extra,
				Proxy:          tt.fields.Proxy,
				Webhook:        tt.fields.Webhook,
				AutoTorrent:    tt.fields.AutoTorrent,
				Archive:        tt.fields.Archive,
				Categories:     tt.fields.Categories,
				AutoCategorize: tt.fields.AutoCategorize,
			}
			if got := cfg.Merge(tt.args.beforeCfg); !reflect.DeepEqual(got, tt.want) {
				t.Errorf("Merge() = %v, want %v", got, tt.want)
			}
		})
	}
}

// A partial config update must not wipe stored scalar settings, while an
// explicitly sent zero value must be honoured.
func TestDownloaderStoreConfig_MergeScalarPresence(t *testing.T) {
	before := &DownloaderStoreConfig{
		DownloadDir:                "/downloads",
		MaxRunning:                 7,
		AutoStartTasks:             true,
		AutoDeleteMissingFileTasks: true,
	}

	t.Run("omitted keys inherit", func(t *testing.T) {
		var cfg DownloaderStoreConfig
		if err := json.Unmarshal([]byte(`{"downloadDir":"/other"}`), &cfg); err != nil {
			t.Fatal(err)
		}
		cfg.Merge(before)
		if cfg.DownloadDir != "/other" || cfg.MaxRunning != 7 || !cfg.AutoStartTasks || !cfg.AutoDeleteMissingFileTasks {
			t.Fatalf("merged = %+v", cfg)
		}
	})

	t.Run("explicit zero values are kept", func(t *testing.T) {
		var cfg DownloaderStoreConfig
		body := `{"downloadDir":"","maxRunning":0,"autoStartTasks":false,"autoDeleteMissingFileTasks":false}`
		if err := json.Unmarshal([]byte(body), &cfg); err != nil {
			t.Fatal(err)
		}
		cfg.Merge(before)
		if cfg.DownloadDir != "" || cfg.MaxRunning != 0 || cfg.AutoStartTasks || cfg.AutoDeleteMissingFileTasks {
			t.Fatalf("merged = %+v", cfg)
		}
	})

	t.Run("null counts as omitted", func(t *testing.T) {
		var cfg DownloaderStoreConfig
		if err := json.Unmarshal([]byte(`{"autoStartTasks":null,"maxRunning":null}`), &cfg); err != nil {
			t.Fatal(err)
		}
		cfg.Merge(before)
		if !cfg.AutoStartTasks || cfg.MaxRunning != 7 {
			t.Fatalf("merged = %+v", cfg)
		}
	})

	t.Run("clone preserves presence", func(t *testing.T) {
		var cfg DownloaderStoreConfig
		if err := json.Unmarshal([]byte(`{"autoStartTasks":false}`), &cfg); err != nil {
			t.Fatal(err)
		}
		clone := cfg.Clone()
		clone.Merge(before)
		if clone.AutoStartTasks {
			t.Fatal("clone lost the explicit false")
		}
		if !clone.AutoDeleteMissingFileTasks {
			t.Fatal("clone should still inherit the omitted bool")
		}
	})

	t.Run("setters force a bool off", func(t *testing.T) {
		cfg := &DownloaderStoreConfig{}
		cfg.SetAutoStartTasks(false)
		cfg.SetAutoDeleteMissingFileTasks(false)
		cfg.Merge(before)
		if cfg.AutoStartTasks || cfg.AutoDeleteMissingFileTasks {
			t.Fatalf("merged = %+v", cfg)
		}
	})
}

func TestDownloaderStoreConfig_InitClampsMaxRunning(t *testing.T) {
	for _, test := range []struct{ in, want int }{
		{0, DefaultMaxRunning},
		{-3, 1},
		{1, 1},
		{256, 256},
		{9999, MaxRunningLimit},
	} {
		cfg := (&DownloaderStoreConfig{MaxRunning: test.in}).Init()
		if cfg.MaxRunning != test.want {
			t.Errorf("Init MaxRunning %d = %d, want %d", test.in, cfg.MaxRunning, test.want)
		}
	}
	if got := ClampMaxRunning(0); got != 1 {
		t.Errorf("ClampMaxRunning(0) = %d, want 1", got)
	}
}

// A partial update of a nested object must not wipe its sibling fields:
// toggling virusTotal.autoLookup keeps the stored API key, and an
// explicitly sent empty value still clears.
func TestDownloaderStoreConfig_MergeNestedPresence(t *testing.T) {
	before := &DownloaderStoreConfig{
		VirusTotal:   &VirusTotalConfig{APIKey: "vt-secret", AutoLookup: false},
		API:          &APIServerConfig{Enable: false, Network: "tcp", Address: "127.0.0.1:9999", Token: "api-secret"},
		Bandwidth:    &BandwidthConfig{ManualLimitKBps: 1024, ScheduleEnabled: true, Rules: []BandwidthRule{{StartMinute: 0, EndMinute: 60, LimitKBps: 100}}},
		PostDownload: &PostDownloadConfig{DefenderScan: true, OpenFolder: true, Command: "echo done"},
		Proxy:        &DownloaderProxyConfig{Enable: true, Scheme: "http", Host: "127.0.0.1:8080", Pwd: "proxy-secret"},
	}

	t.Run("omitted siblings inherit", func(t *testing.T) {
		var cfg DownloaderStoreConfig
		body := `{"virusTotal":{"autoLookup":true},"api":{"enable":true},` +
			`"bandwidth":{"manualLimitKBps":2048},"postDownload":{"openFolder":false}}`
		if err := json.Unmarshal([]byte(body), &cfg); err != nil {
			t.Fatal(err)
		}
		cfg.Merge(before)
		if cfg.VirusTotal.APIKey != "vt-secret" || !cfg.VirusTotal.AutoLookup {
			t.Fatalf("virusTotal = %+v, want key kept and autoLookup on", cfg.VirusTotal)
		}
		if !cfg.API.Enable || cfg.API.Token != "api-secret" || cfg.API.Address != "127.0.0.1:9999" {
			t.Fatalf("api = %+v, want token/address kept", cfg.API)
		}
		if cfg.Bandwidth.ManualLimitKBps != 2048 || !cfg.Bandwidth.ScheduleEnabled || len(cfg.Bandwidth.Rules) != 1 {
			t.Fatalf("bandwidth = %+v, want schedule and rules kept", cfg.Bandwidth)
		}
		if cfg.PostDownload.OpenFolder || !cfg.PostDownload.DefenderScan || cfg.PostDownload.Command != "echo done" {
			t.Fatalf("postDownload = %+v, want explicit false kept and siblings inherited", cfg.PostDownload)
		}
		if cfg.Proxy == nil || cfg.Proxy.Pwd != "proxy-secret" {
			t.Fatalf("proxy = %+v, want whole object inherited when omitted", cfg.Proxy)
		}
	})

	t.Run("explicit empty clears", func(t *testing.T) {
		var cfg DownloaderStoreConfig
		body := `{"virusTotal":{"apiKey":"","autoLookup":false},"bandwidth":{"rules":[]}}`
		if err := json.Unmarshal([]byte(body), &cfg); err != nil {
			t.Fatal(err)
		}
		cfg.Merge(before)
		if cfg.VirusTotal.APIKey != "" {
			t.Fatalf("apiKey = %q, want explicitly cleared", cfg.VirusTotal.APIKey)
		}
		if len(cfg.Bandwidth.Rules) != 0 || cfg.Bandwidth.ManualLimitKBps != 1024 {
			t.Fatalf("bandwidth = %+v, want rules cleared and limit kept", cfg.Bandwidth)
		}
	})

	t.Run("clone preserves nested presence", func(t *testing.T) {
		var cfg DownloaderStoreConfig
		if err := json.Unmarshal([]byte(`{"virusTotal":{"autoLookup":true}}`), &cfg); err != nil {
			t.Fatal(err)
		}
		clone := cfg.Clone()
		clone.Merge(before)
		if clone.VirusTotal.APIKey != "vt-secret" {
			t.Fatalf("clone lost nested presence: %+v", clone.VirusTotal)
		}
	})
}
