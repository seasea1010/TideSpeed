package download

import (
	"archive/zip"
	"context"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"

	"github.com/GopeedLab/gopeed/pkg/base"
	"github.com/GopeedLab/gopeed/pkg/virustotal"
)

// VirusTotal scanning. Manual scans look up the SHA-256 hash first and
// only upload the file itself when the caller passes upload=true, which
// the UI only does after an explicit confirmation. The automatic lookup
// on completion never uploads.

var (
	ErrVirusTotalNoAPIKey = virustotal.ErrNoAPIKey
	ErrVirusTotalNotDone  = errors.New("task is not completed")
	ErrVirusTotalNoFile   = errors.New("task has no single file to scan")
	// ErrVirusTotalFileChanged aborts an upload when the file changed
	// between hashing and uploading: the user confirmed sharing the
	// hashed file, not whatever replaced it meanwhile.
	ErrVirusTotalFileChanged = errors.New("file changed since it was hashed; scan again")
)

// virusTotalAutoLookupSem caps concurrent automatic lookups so a batch
// of completions cannot fan out into unbounded hashing and API calls.
var virusTotalAutoLookupSem = make(chan struct{}, 2)

// virusTotalClient is overridable in tests.
var virusTotalClient = func(apiKey string) *virustotal.Client {
	return virustotal.NewClient(apiKey)
}

func (d *Downloader) virusTotalConfig() (*base.VirusTotalConfig, error) {
	cfg, err := d.GetConfig()
	if err != nil {
		return nil, err
	}
	if cfg == nil || cfg.VirusTotal == nil || strings.TrimSpace(cfg.VirusTotal.APIKey) == "" {
		return nil, ErrVirusTotalNoAPIKey
	}
	return cfg.VirusTotal, nil
}

func hashFileSHA256(path string) (string, error) {
	return hashFileSHA256Context(context.Background(), path)
}

// hashFileSHA256Context hashes the file, honouring ctx cancellation
// between chunks so cancelling a scan of a huge file returns promptly.
func hashFileSHA256Context(ctx context.Context, path string) (string, error) {
	file, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer file.Close()
	hash := sha256.New()
	buf := make([]byte, 1<<20)
	for {
		if err := ctx.Err(); err != nil {
			return "", err
		}
		n, readErr := file.Read(buf)
		if n > 0 {
			hash.Write(buf[:n])
		}
		if readErr == io.EOF {
			break
		}
		if readErr != nil {
			return "", readErr
		}
	}
	return hex.EncodeToString(hash.Sum(nil)), nil
}

// fileFingerprint captures size and mtime so a change between hashing
// and uploading is detected before anything is sent.
type fileFingerprint struct {
	size    int64
	modTime time.Time
}

func fingerprintFile(path string) (fileFingerprint, error) {
	info, err := os.Stat(path)
	if err != nil {
		return fileFingerprint{}, err
	}
	return fileFingerprint{size: info.Size(), modTime: info.ModTime()}, nil
}

func (fp fileFingerprint) unchanged(path string) bool {
	current, err := fingerprintFile(path)
	return err == nil && current.size == fp.size && current.modTime.Equal(fp.modTime)
}

// taskSingleFilePath returns the downloaded file of a finished
// single-file task.
func taskSingleFilePath(task *Task) (string, error) {
	if task == nil || task.Meta == nil || task.Meta.Res == nil ||
		task.Meta.Res.Name != "" || len(task.Meta.Res.Files) != 1 {
		return "", ErrVirusTotalNoFile
	}
	return task.Meta.SingleFilepath(), nil
}

// ScanTaskVirusTotal hashes the task's file and looks the hash up on
// VirusTotal. When the hash is unknown and upload is false, the report
// comes back with Found=false so the UI can ask before uploading. When
// upload is true (explicit user confirmation), the file is uploaded and
// the finished analysis report is returned.
func (d *Downloader) ScanTaskVirusTotal(ctx context.Context, taskID string, upload bool) (*virustotal.Report, error) {
	vtCfg, err := d.virusTotalConfig()
	if err != nil {
		return nil, err
	}
	task := d.GetTask(taskID)
	if task == nil {
		return nil, ErrTaskNotFound
	}
	if d.taskStatus(task) != base.DownloadStatusDone {
		return nil, ErrVirusTotalNotDone
	}
	path, err := taskSingleFilePath(task)
	if err != nil {
		return nil, err
	}
	report, err := scanFileVirusTotal(ctx, virusTotalClient(vtCfg.APIKey), path, upload)
	if err != nil {
		return nil, err
	}
	d.storeVirusTotalReport(task, report)
	return report, nil
}

func scanFileVirusTotal(ctx context.Context, client *virustotal.Client, path string, upload bool) (*virustotal.Report, error) {
	before, err := fingerprintFile(path)
	if err != nil {
		return nil, err
	}
	sum, err := hashFileSHA256Context(ctx, path)
	if err != nil {
		return nil, err
	}
	if !before.unchanged(path) {
		return nil, ErrVirusTotalFileChanged
	}
	report, err := client.LookupHash(ctx, sum)
	if errors.Is(err, virustotal.ErrNotFound) {
		if !upload {
			return &virustotal.Report{SHA256: sum, Found: false, CheckedAt: time.Now().Unix()}, nil
		}
		// The user confirmed uploading the hashed file. If it changed
		// since (size/mtime, and a full re-hash to be sure), abort
		// instead of uploading a different file under this report.
		if !before.unchanged(path) {
			return nil, ErrVirusTotalFileChanged
		}
		again, err := hashFileSHA256Context(ctx, path)
		if err != nil {
			return nil, err
		}
		if again != sum || !before.unchanged(path) {
			return nil, ErrVirusTotalFileChanged
		}
		return client.UploadAndWait(ctx, path, sum)
	}
	return report, err
}

// storeVirusTotalReport persists the latest report on the task so the
// UI can show it without re-querying.
func (d *Downloader) storeVirusTotalReport(task *Task, report *virustotal.Report) {
	if task == nil || report == nil {
		return
	}
	if task.statusLock != nil {
		task.statusLock.Lock()
		if task.VirusTotal != nil && task.VirusTotal.CheckedAt > report.CheckedAt {
			// A slower, older lookup finishing late must not overwrite
			// a newer report.
			task.statusLock.Unlock()
			return
		}
		task.VirusTotal = report
		task.statusLock.Unlock()
	} else {
		if task.VirusTotal != nil && task.VirusTotal.CheckedAt > report.CheckedAt {
			return
		}
		task.VirusTotal = report
	}
	if err := d.putTaskRecord(task, task.clone()); err != nil && d.Logger != nil {
		d.Logger.Warn().Err(err).Msgf("persist virustotal report failed, task id: %s", task.ID)
	}
}

// maybeAutoVirusTotalLookup runs the opt-in hash-only lookup after a
// task completes. It never uploads the file. Detections are stored on
// the task and surfaced through a task event so the UI can notify.
func (d *Downloader) maybeAutoVirusTotalLookup(task *Task) {
	cfg, err := d.GetConfig()
	if err != nil || cfg == nil || cfg.VirusTotal == nil ||
		!cfg.VirusTotal.AutoLookup || strings.TrimSpace(cfg.VirusTotal.APIKey) == "" {
		return
	}
	path, err := taskSingleFilePath(task)
	if err != nil {
		return
	}
	apiKey := cfg.VirusTotal.APIKey
	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
		defer cancel()
		select {
		case virusTotalAutoLookupSem <- struct{}{}:
			defer func() { <-virusTotalAutoLookupSem }()
		case <-ctx.Done():
			return
		}
		report, err := scanFileVirusTotal(ctx, virusTotalClient(apiKey), path, false)
		if err != nil {
			if d.Logger != nil {
				d.Logger.Warn().Err(err).Msgf("virustotal auto lookup failed, task id: %s", task.ID)
			}
			return
		}
		d.storeVirusTotalReport(task, report)
		if report.Detected() > 0 {
			if d.Logger != nil {
				d.Logger.Warn().Msgf("virustotal detected %d/%d engines for task id: %s",
					report.Detected(), report.Total, task.ID)
			}
			d.emit(EventKeyVirusTotal, task)
		}
	}()
}

// --- Extension scanning ---

// ExtensionVirusTotalFile is the per-file lookup result for one script
// entry of an extension.
type ExtensionVirusTotalFile struct {
	Name   string             `json:"name"`
	Report *virustotal.Report `json:"report"`
}

// StaticFinding is one suspicious pattern hit in extension code. It is
// a heuristic heads-up, not a verdict.
type StaticFinding struct {
	File    string `json:"file"`
	Line    int    `json:"line"`
	Pattern string `json:"pattern"`
}

// ExtensionVirusTotalResult bundles the per-entry hash lookups, the
// static check, and (after a confirmed upload) the whole-folder zip
// analysis report.
type ExtensionVirusTotalResult struct {
	Identity string                    `json:"identity"`
	Files    []ExtensionVirusTotalFile `json:"files"`
	Findings []StaticFinding           `json:"findings,omitempty"`
	// UploadReport is set only when the user confirmed uploading a zip
	// of the whole extension folder.
	UploadReport *virustotal.Report `json:"uploadReport,omitempty"`
	// NeedsUpload is true when at least one entry hash is unknown to
	// VirusTotal, so the UI can offer the confirmed upload.
	NeedsUpload bool `json:"needsUpload"`
}

// ScanExtensionVirusTotal looks up the SHA-256 of each script entry
// file of an installed extension. Entry files are what actually runs,
// and their hashes are the ones that could already be known to
// VirusTotal; hashing a locally generated zip instead would almost
// always miss. When upload is true (explicit confirmation), a zip of
// the whole extension folder is uploaded so every file gets analysed,
// including ones the entries load at runtime.
func (d *Downloader) ScanExtensionVirusTotal(ctx context.Context, identity string, upload bool) (*ExtensionVirusTotalResult, error) {
	vtCfg, err := d.virusTotalConfig()
	if err != nil {
		return nil, err
	}
	ext, err := d.GetExtension(identity)
	if err != nil {
		return nil, err
	}
	dir := d.ExtensionPath(ext)
	client := virusTotalClient(vtCfg.APIKey)

	result := &ExtensionVirusTotalResult{Identity: identity}
	seen := map[string]bool{}
	for _, script := range ext.Scripts {
		if script == nil || script.Entry == "" || seen[script.Entry] {
			continue
		}
		seen[script.Entry] = true
		entryPath, ok := joinWithinDir(dir, filepath.FromSlash(script.Entry))
		if !ok {
			continue
		}
		report, err := scanFileVirusTotal(ctx, client, entryPath, false)
		if err != nil {
			return nil, err
		}
		if !report.Found {
			result.NeedsUpload = true
		}
		result.Files = append(result.Files, ExtensionVirusTotalFile{Name: script.Entry, Report: report})
	}
	result.Findings = staticCheckExtension(dir)

	if upload {
		zipPath, cleanup, err := zipExtensionDir(dir)
		if err != nil {
			return nil, err
		}
		defer cleanup()
		sum, err := hashFileSHA256Context(ctx, zipPath)
		if err != nil {
			return nil, err
		}
		report, err := client.UploadAndWait(ctx, zipPath, sum)
		if err != nil {
			return nil, err
		}
		result.UploadReport = report
		result.NeedsUpload = false
	}
	return result, nil
}

// zipExtensionDir packs the extension folder (minus .git and
// node_modules) into a temporary zip for a confirmed upload.
func zipExtensionDir(dir string) (string, func(), error) {
	tmp, err := os.CreateTemp("", "tidespeed-extension-*.zip")
	if err != nil {
		return "", nil, err
	}
	cleanup := func() { _ = os.Remove(tmp.Name()) }
	zw := zip.NewWriter(tmp)
	walkErr := filepath.Walk(dir, func(path string, info os.FileInfo, err error) error {
		if err != nil {
			return err
		}
		rel, err := filepath.Rel(dir, path)
		if err != nil {
			return err
		}
		if rel == "." {
			return nil
		}
		for _, ignore := range extensionIgnoreDirs {
			if info.IsDir() && info.Name() == ignore {
				return filepath.SkipDir
			}
		}
		if info.IsDir() {
			return nil
		}
		// Never follow symlinks: a link inside the extension folder must
		// not pull arbitrary local files into the VirusTotal upload.
		if info.Mode()&os.ModeSymlink != 0 {
			return nil
		}
		header, err := zip.FileInfoHeader(info)
		if err != nil {
			return err
		}
		header.Name = filepath.ToSlash(rel)
		header.Method = zip.Deflate
		writer, err := zw.CreateHeader(header)
		if err != nil {
			return err
		}
		file, err := os.Open(path)
		if err != nil {
			return err
		}
		defer file.Close()
		_, err = io.Copy(writer, file)
		return err
	})
	if walkErr == nil {
		walkErr = zw.Close()
	} else {
		_ = zw.Close()
	}
	if closeErr := tmp.Close(); walkErr == nil {
		walkErr = closeErr
	}
	if walkErr != nil {
		cleanup()
		return "", nil, fmt.Errorf("zip extension: %w", walkErr)
	}
	return tmp.Name(), cleanup, nil
}

var staticPatterns = []struct {
	name string
	re   *regexp.Regexp
}{
	{"eval", regexp.MustCompile(`\beval\s*\(`)},
	{"Function constructor", regexp.MustCompile(`\bnew\s+Function\s*\(|\bFunction\s*\(`)},
	{"external request", regexp.MustCompile(`\b(fetch|XMLHttpRequest|WebSocket)\b[^;]{0,120}https?://`)},
	{"file deletion", regexp.MustCompile(`\b(unlink|rmSync|rmdir|removeSync|deleteFile)\b`)},
	{"process execution", regexp.MustCompile(`\b(child_process|execSync|spawnSync|execFile)\b`)},
	{"base64 decode", regexp.MustCompile(`\b(atob|Buffer\.from)\s*\([^)]*base64`)},
}

// staticCheckExtension scans the extension's JS files for a small set
// of risky patterns. Best-effort and capped; it never blocks a scan.
func staticCheckExtension(dir string) []StaticFinding {
	var findings []StaticFinding
	_ = filepath.Walk(dir, func(path string, info os.FileInfo, err error) error {
		if err != nil || len(findings) >= 50 {
			return nil
		}
		if info.IsDir() {
			for _, ignore := range extensionIgnoreDirs {
				if info.Name() == ignore {
					return filepath.SkipDir
				}
			}
			return nil
		}
		if info.Mode()&os.ModeSymlink != 0 {
			return nil
		}
		if !strings.HasSuffix(strings.ToLower(info.Name()), ".js") || info.Size() > 2<<20 {
			return nil
		}
		data, err := os.ReadFile(path)
		if err != nil {
			return nil
		}
		rel, _ := filepath.Rel(dir, path)
		for i, line := range strings.Split(string(data), "\n") {
			for _, pattern := range staticPatterns {
				if pattern.re.MatchString(line) {
					findings = append(findings, StaticFinding{
						File:    filepath.ToSlash(rel),
						Line:    i + 1,
						Pattern: pattern.name,
					})
					if len(findings) >= 50 {
						return nil
					}
				}
			}
		}
		return nil
	})
	sort.Slice(findings, func(i, j int) bool {
		if findings[i].File != findings[j].File {
			return findings[i].File < findings[j].File
		}
		return findings[i].Line < findings[j].Line
	})
	return findings
}
