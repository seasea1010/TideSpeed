package download

import (
	"net/url"
	"path/filepath"
	"strings"

	"github.com/GopeedLab/gopeed/internal/fetcher"
	"github.com/GopeedLab/gopeed/pkg/base"
)

// DuplicateWarning reports an existing task that looks like the one being
// created. It is advisory only: creation is never blocked by it.
type DuplicateWarning struct {
	TaskID   string `json:"taskId"`
	TaskName string `json:"taskName"`
	// Reason is "url" (same normalized URL) or "path" (same save directory
	// and file name).
	Reason string `json:"reason"`
}

// normalizeDownloadURL canonicalizes a URL for duplicate comparison: scheme
// and host are lowercased, default ports and the fragment are dropped.
// The path and query are kept as-is, since signed URLs differ there.
func normalizeDownloadURL(raw string) string {
	u, err := url.Parse(strings.TrimSpace(raw))
	if err != nil || u.Host == "" {
		return strings.TrimSpace(raw)
	}
	u.Scheme = strings.ToLower(u.Scheme)
	host := strings.ToLower(u.Hostname())
	port := u.Port()
	if (u.Scheme == "http" && port == "80") || (u.Scheme == "https" && port == "443") {
		port = ""
	}
	if port != "" {
		host = host + ":" + port
	}
	u.Host = host
	u.Fragment = ""
	u.RawFragment = ""
	return u.String()
}

// duplicateCheckDir picks the directory a new task would land in for the
// path comparison. A matching download rule's directory wins (that is
// where creation will actually put it), then the suggested category
// directory, then the configured download directory.
func (d *Downloader) duplicateCheckDir(req *base.Request, res *base.Resource, suggested string) string {
	if dir := d.ruleRoutedDir(req, res); dir != "" {
		return dir
	}
	if suggested != "" {
		return suggested
	}
	if cfg, err := d.GetConfig(); err == nil {
		return cfg.DownloadDir
	}
	return ""
}

// ruleRoutedDir returns the directory the first matching download rule
// would route this resource to, or "" when no rule routes it. It mirrors
// applyDownloadRules without mutating anything.
func (d *Downloader) ruleRoutedDir(req *base.Request, res *base.Resource) string {
	cfg, err := d.GetConfig()
	if err != nil || len(cfg.Rules) == 0 || req == nil {
		return ""
	}
	protocol := ""
	if fm, err := d.parseFm(req.URL); err == nil && fm != nil {
		protocol = fm.Name()
	}
	candidate := candidateForTask(&fetcher.FetcherMeta{Req: req, Res: res}, protocol)
	for _, rule := range cfg.Rules {
		if !matchDownloadRule(rule, candidate) {
			continue
		}
		dir, ok := ruleTargetDir(cfg, rule.Action)
		if !ok {
			continue
		}
		if dir != "" && d.isDownloadPathAllowed(dir) {
			return dir
		}
		return ""
	}
	return ""
}

// resourceNames returns every name a resource may land under: the folder
// name, or the first file's name. Custom task names are handled on the
// existing-task side, since resolve does not know the chosen name yet.
func resourceNames(res *base.Resource) []string {
	if res == nil {
		return nil
	}
	var names []string
	if res.Name != "" {
		names = append(names, res.Name)
	}
	if len(res.Files) > 0 && res.Files[0] != nil && res.Files[0].Name != "" {
		names = append(names, res.Files[0].Name)
	}
	return names
}

// taskNames returns the names an existing task may occupy on disk: its
// custom name (what actually lands) and the underlying resource names.
func taskNames(task *Task) []string {
	names := []string{task.Name()}
	if task.Meta != nil {
		for _, name := range resourceNames(task.Meta.Res) {
			seen := false
			for _, existing := range names {
				if existing == name {
					seen = true
					break
				}
			}
			if !seen {
				names = append(names, name)
			}
		}
	}
	return names
}

// taskDir returns the directory an existing task's file lands in,
// including a single file's relative subdirectory.
func taskDir(task *Task) string {
	if task.Meta == nil || task.Meta.Opts == nil {
		return ""
	}
	dir := task.Meta.Opts.Path
	if task.Meta.Res != nil && task.Meta.Res.Name == "" &&
		len(task.Meta.Res.Files) > 0 && task.Meta.Res.Files[0] != nil &&
		task.Meta.Res.Files[0].Path != "" {
		dir = filepath.Join(dir, task.Meta.Res.Files[0].Path)
	}
	return dir
}

// findDuplicates returns warnings for existing tasks (including completed
// ones) that share the normalized URL, or the save directory + file name,
// with the resource about to be created. dir may be empty, in which case
// only the URL is compared.
func (d *Downloader) findDuplicates(req *base.Request, res *base.Resource, dir string) []*DuplicateWarning {
	if req == nil {
		return nil
	}
	wantURL := normalizeDownloadURL(req.URL)
	wantNames := resourceNames(res)
	var warnings []*DuplicateWarning
	for _, task := range d.GetTasks() {
		if task == nil || task.Meta == nil || task.Meta.Req == nil {
			continue
		}
		if wantURL != "" && normalizeDownloadURL(task.Meta.Req.URL) == wantURL {
			warnings = append(warnings, &DuplicateWarning{TaskID: task.ID, TaskName: task.Name(), Reason: "url"})
			continue
		}
		if dir == "" || len(wantNames) == 0 {
			continue
		}
		nameMatch := false
		for _, existing := range taskNames(task) {
			for _, want := range wantNames {
				if existing == want {
					nameMatch = true
				}
			}
		}
		if !nameMatch {
			continue
		}
		existingDir := taskDir(task)
		if existingDir == "" {
			continue
		}
		if foldPathForCompare(filepath.Clean(existingDir)) == foldPathForCompare(filepath.Clean(dir)) {
			warnings = append(warnings, &DuplicateWarning{TaskID: task.ID, TaskName: task.Name(), Reason: "path"})
		}
	}
	return warnings
}
