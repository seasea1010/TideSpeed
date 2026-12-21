package base

import "testing"

func TestPreserveExecutableSettings(t *testing.T) {
	stored := &DownloaderStoreConfig{
		PostDownload: &PostDownloadConfig{DefenderScan: true, Command: "stored-command"},
		Script:       &ScriptConfig{Enable: true, Paths: []string{"/stored/script.sh"}},
	}

	// An HTTP update trying to plant a command and scripts keeps the
	// stored executable settings; other toggles still apply.
	incoming := &DownloaderStoreConfig{
		PostDownload: &PostDownloadConfig{OpenFolder: true, Command: "evil-command"},
		Script:       &ScriptConfig{Enable: true, Paths: []string{"/tmp/evil.sh"}},
	}
	incoming.PreserveExecutableSettings(stored)
	if incoming.PostDownload.Command != "stored-command" {
		t.Fatalf("command not preserved: %q", incoming.PostDownload.Command)
	}
	if !incoming.PostDownload.OpenFolder {
		t.Fatal("non-executable post-download toggles must stay editable")
	}
	if len(incoming.Script.Paths) != 1 || incoming.Script.Paths[0] != "/stored/script.sh" {
		t.Fatalf("script paths not preserved: %v", incoming.Script.Paths)
	}
	// The preserved script list must not alias the stored one.
	incoming.Script.Paths[0] = "/mutated.sh"
	if stored.Script.Paths[0] != "/stored/script.sh" {
		t.Fatal("preserved script paths alias the stored config")
	}

	// Clearing over HTTP is also ignored.
	cleared := &DownloaderStoreConfig{
		PostDownload: &PostDownloadConfig{},
		Script:       &ScriptConfig{},
	}
	cleared.PreserveExecutableSettings(stored)
	if cleared.PostDownload.Command != "stored-command" || !cleared.Script.Enable {
		t.Fatalf("clearing executable settings over HTTP must be ignored: %+v / %+v",
			cleared.PostDownload, cleared.Script)
	}

	// Nothing stored: planted values are dropped, not kept.
	planted := &DownloaderStoreConfig{
		PostDownload: &PostDownloadConfig{Command: "evil-command"},
		Script:       &ScriptConfig{Enable: true, Paths: []string{"/tmp/evil.sh"}},
	}
	planted.PreserveExecutableSettings(&DownloaderStoreConfig{})
	if planted.PostDownload.Command != "" || planted.Script.Enable || len(planted.Script.Paths) != 0 {
		t.Fatalf("planted executable settings must be dropped: %+v / %+v",
			planted.PostDownload, planted.Script)
	}

	// Omitted sections stay omitted (Merge fills them from stored).
	omitted := &DownloaderStoreConfig{}
	omitted.PreserveExecutableSettings(stored)
	if omitted.PostDownload != nil || omitted.Script != nil {
		t.Fatal("omitted sections must stay nil")
	}

	var nilConfig *DownloaderStoreConfig
	nilConfig.PreserveExecutableSettings(stored)
}
