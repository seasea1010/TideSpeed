package download

import (
	"os"
	"path/filepath"
	"testing"
)

func TestValidExtensionIdentity(t *testing.T) {
	for _, identity := range []string{"ext", "author@ext", "my ext", "..@ext", "...ext"} {
		if !validExtensionIdentity(identity) {
			t.Errorf("validExtensionIdentity(%q) = false, want true", identity)
		}
	}
	for _, identity := range []string{
		"", ".", "..", "../evil", `..\evil`, "a/b", `a\b`, "/abs",
		".. ", "ext.", "ext ", " ext", "CON", "con.txt", "a:b", "a|b",
		"a\x00b", "a\nb",
	} {
		if validExtensionIdentity(identity) {
			t.Errorf("validExtensionIdentity(%q) = true, want false", identity)
		}
	}
}

func TestCleanExtensionSubPath(t *testing.T) {
	valid := map[string]string{
		"":                ".",
		".":               ".",
		"nested/ext":      "nested/ext",
		"./nested/ext":    "nested/ext",
		"nested/../ext":   "ext",
		"nested//ext/":    "nested/ext",
		`nested\ext`:      "nested/ext",
		"a/b/../../c":     "c",
		"my-extension.js": "my-extension.js",
	}
	for raw, want := range valid {
		got, ok := cleanExtensionSubPath(raw)
		if !ok || got != want {
			t.Errorf("cleanExtensionSubPath(%q) = %q, %v, want %q, true", raw, got, ok, want)
		}
	}
	for _, raw := range []string{
		"..", "../evil", "a/../..", "a/../../evil", "/abs", `\\server\share`,
		`..\evil`, `a\..\..\evil`, "C:/evil", `C:\evil`, "C:evil",
		"a/b:c", "CON/ext", "ext/CON", "dir /ext", "dir./ext", "a\x00b",
	} {
		if got, ok := cleanExtensionSubPath(raw); ok {
			t.Errorf("cleanExtensionSubPath(%q) = %q, true, want rejected", raw, got)
		}
	}
}

func TestExtensionPathQuarantinesTamperedIdentity(t *testing.T) {
	dir := t.TempDir()
	d := &Downloader{cfg: &DownloaderConfig{StorageDir: dir}}
	quarantine := filepath.Join(dir, extensionsDir, ".invalid-extension")

	good := &Extension{Identity: "author@ext", Author: "author", Name: "ext"}
	if got, want := d.ExtensionPath(good), filepath.Join(dir, extensionsDir, "author@ext"); got != want {
		t.Fatalf("ExtensionPath(good) = %q, want %q", got, want)
	}
	for _, ext := range []*Extension{
		nil,
		{Identity: "../../evil", Name: "evil"},
		{Identity: "..", Name: ".."},
		// Identity pointing at a sibling extension must not resolve there.
		{Identity: "author@other", Author: "author", Name: "ext"},
		{Identity: "CON", Name: "CON"},
	} {
		if got := d.ExtensionPath(ext); got != quarantine {
			t.Errorf("ExtensionPath(%+v) = %q, want quarantine %q", ext, got, quarantine)
		}
	}
}

func TestResolveWithinDirRejectsSymlinkEscape(t *testing.T) {
	base := t.TempDir()
	outside := t.TempDir()
	if err := os.MkdirAll(filepath.Join(base, "inner"), 0o755); err != nil {
		t.Fatal(err)
	}
	if got, err := resolveWithinDir(base, "inner"); err != nil || got != filepath.Join(base, "inner") {
		t.Fatalf("resolveWithinDir(inner) = %q, %v", got, err)
	}
	// A missing target keeps the caller's not-found behaviour.
	if got, err := resolveWithinDir(base, "missing"); err != nil || got != filepath.Join(base, "missing") {
		t.Fatalf("resolveWithinDir(missing) = %q, %v", got, err)
	}
	if err := os.Symlink(outside, filepath.Join(base, "escape")); err != nil {
		t.Skipf("symlinks unavailable: %v", err)
	}
	if _, err := resolveWithinDir(base, "escape"); err == nil {
		t.Fatal("resolveWithinDir(symlink escape) error = nil, want rejection")
	}
}

func TestExtensionValidateRejectsTraversal(t *testing.T) {
	base := func() *Extension {
		return &Extension{
			Name: "ext", Author: "author", Title: "Ext", Version: "1.0.0",
			Scripts: []*Script{{Entry: "index.js"}},
		}
	}
	if err := base().validate(); err != nil {
		t.Fatalf("validate(good) error = %v", err)
	}
	badName := base()
	badName.Name = ".."
	if err := badName.validate(); err == nil {
		t.Fatal("validate(name ..) error = nil")
	}
	for _, entry := range []string{"../evil.js", "/abs.js", `..\evil.js`, "C:evil.js", "", "."} {
		ext := base()
		ext.Scripts = []*Script{{Entry: entry}}
		if err := ext.validate(); err == nil {
			t.Errorf("validate(entry %q) error = nil", entry)
		}
	}
	nested := base()
	nested.Scripts = []*Script{{Entry: "lib/index.js"}}
	if err := nested.validate(); err != nil {
		t.Fatalf("validate(nested entry) error = %v", err)
	}
}
