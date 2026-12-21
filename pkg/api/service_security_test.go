package api

import (
	"encoding/json"
	"net/http"
	"path/filepath"
	"testing"

	"github.com/GopeedLab/gopeed/pkg/download"
	restmodel "github.com/GopeedLab/gopeed/pkg/rest/model"
)

func newSecurityTestService(t *testing.T) (*Service, *download.Downloader) {
	t.Helper()
	d := download.NewDownloader(&download.DownloaderConfig{StorageDir: t.TempDir(), TempDir: t.TempDir()})
	if err := d.Setup(); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = d.Close() })
	service, err := NewService(d)
	if err != nil {
		t.Fatal(err)
	}
	return service, d
}

// Errors travel as HTTP 200 with a non-zero result code.
func respFailed(resp *Response) bool {
	data, err := json.Marshal(resp.Body)
	if err != nil {
		return true
	}
	var result restmodel.Result[any]
	if err := json.Unmarshal(data, &result); err != nil {
		return true
	}
	return result.Code != restmodel.CodeOk
}

func putConfigRequest(t *testing.T, service *Service, inProcess bool, body string) *Response {
	t.Helper()
	return service.putConfig(&Context{
		Method:    http.MethodPut,
		Path:      "/api/v1/config",
		Body:      []byte(body),
		InProcess: inProcess,
	})
}

func TestPutConfigExecutableSettingsOverHTTP(t *testing.T) {
	service, d := newSecurityTestService(t)

	// The desktop UI (in-process) can set the command and scripts.
	resp := putConfigRequest(t, service, true,
		`{"postDownload":{"command":"stored-command"},"script":{"enable":true,"paths":["/stored/script.sh"]}}`)
	if respFailed(resp) {
		t.Fatalf("in-process putConfig failed: %+v", resp)
	}

	// Over HTTP neither planting nor clearing works; other settings do.
	resp = putConfigRequest(t, service, false,
		`{"maxRunning":7,"postDownload":{"openFolder":true,"command":"evil-command"},"script":{"enable":true,"paths":["/tmp/evil.sh"]}}`)
	if respFailed(resp) {
		t.Fatalf("HTTP putConfig failed: %+v", resp)
	}
	config, err := d.GetConfig()
	if err != nil {
		t.Fatal(err)
	}
	if config.PostDownload.Command != "stored-command" {
		t.Fatalf("HTTP update changed the post-download command: %q", config.PostDownload.Command)
	}
	if !config.PostDownload.OpenFolder || config.MaxRunning != 7 {
		t.Fatalf("non-executable HTTP settings must still apply: %+v maxRunning=%d",
			config.PostDownload, config.MaxRunning)
	}
	if len(config.Script.Paths) != 1 || config.Script.Paths[0] != "/stored/script.sh" {
		t.Fatalf("HTTP update changed the scripts: %v", config.Script.Paths)
	}

	resp = putConfigRequest(t, service, false,
		`{"postDownload":{"command":""},"script":{"enable":false,"paths":[]}}`)
	if respFailed(resp) {
		t.Fatalf("HTTP putConfig clear failed: %+v", resp)
	}
	config, err = d.GetConfig()
	if err != nil {
		t.Fatal(err)
	}
	if config.PostDownload.Command != "stored-command" || !config.Script.Enable {
		t.Fatalf("HTTP update cleared executable settings: %+v / %+v",
			config.PostDownload, config.Script)
	}
}

func TestInstallExtensionDevModeOverHTTP(t *testing.T) {
	service, d := newSecurityTestService(t)
	extDir, err := filepath.Abs(filepath.Join("..", "download", "testdata", "extensions", "basic"))
	if err != nil {
		t.Fatal(err)
	}
	body, err := json.Marshal(restmodel.InstallExtension{DevMode: true, URL: extDir})
	if err != nil {
		t.Fatal(err)
	}

	// Over HTTP devMode is forced off: the local folder is treated as a
	// git repository URL and rejected, nothing is installed.
	resp := service.installExtension(&Context{
		Method: http.MethodPost,
		Path:   "/api/v1/extensions",
		Body:   body,
	})
	if !respFailed(resp) {
		t.Fatalf("HTTP dev-mode install must fail: %+v", resp)
	}
	if extensions := d.GetExtensions(); len(extensions) != 0 {
		t.Fatalf("HTTP dev-mode install installed an extension: %+v", extensions)
	}

	// The in-process desktop UI can still install from a local folder.
	resp = service.installExtension(&Context{
		Method:    http.MethodPost,
		Path:      "/api/v1/extensions",
		Body:      body,
		InProcess: true,
	})
	if respFailed(resp) {
		t.Fatalf("in-process dev-mode install failed: %+v", resp)
	}
	extensions := d.GetExtensions()
	if len(extensions) != 1 || !extensions[0].DevMode {
		t.Fatalf("in-process dev-mode install not recorded: %+v", extensions)
	}
}
