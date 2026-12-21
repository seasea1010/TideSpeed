package download

import (
	"encoding/json"
	"net/url"
	"path"
	"strings"

	"github.com/GopeedLab/gopeed/internal/fetcher"
	"github.com/GopeedLab/gopeed/pkg/base"
)

// ruleCandidate is the information a rule is matched against at task
// creation. Size is 0 when unknown (a direct create that has not resolved
// yet); size conditions then simply do not match.
type ruleCandidate struct {
	name     string
	host     string
	size     int64
	protocol string
}

func candidateForTask(meta *fetcher.FetcherMeta, protocol string) ruleCandidate {
	c := ruleCandidate{protocol: protocol}
	if meta == nil {
		return c
	}
	if meta.Req != nil {
		if u, err := url.Parse(meta.Req.URL); err == nil {
			c.host = strings.ToLower(u.Hostname())
			c.name = path.Base(u.Path)
		}
	}
	if meta.Res != nil {
		c.size = meta.Res.Size
		if meta.Res.Name != "" {
			c.name = meta.Res.Name
		} else if len(meta.Res.Files) > 0 && meta.Res.Files[0] != nil && meta.Res.Files[0].Name != "" {
			c.name = meta.Res.Files[0].Name
		}
	}
	if meta.Opts != nil {
		if meta.Opts.Name != "" {
			c.name = meta.Opts.Name
		}
		if c.size == 0 {
			c.size = meta.Opts.Size
		}
	}
	return c
}

// matchDownloadRule reports whether every condition of the rule matches.
// Disabled rules never match.
func matchDownloadRule(rule *base.DownloadRule, c ruleCandidate) bool {
	if rule == nil || !rule.Enabled {
		return false
	}
	if len(rule.Extensions) > 0 {
		ext := fileExtension(c.name)
		matched := false
		for _, e := range normalizeCategoryExtensions(rule.Extensions) {
			if e == ext && ext != "" {
				matched = true
				break
			}
		}
		if !matched {
			return false
		}
	}
	if rule.NameContains != "" &&
		!strings.Contains(strings.ToLower(c.name), strings.ToLower(rule.NameContains)) {
		return false
	}
	if rule.Host != "" {
		host := strings.ToLower(strings.TrimSpace(rule.Host))
		if c.host != host && !strings.HasSuffix(c.host, "."+host) {
			return false
		}
	}
	if rule.MinSize > 0 && c.size < rule.MinSize {
		return false
	}
	if rule.MaxSize > 0 && (c.size == 0 || c.size > rule.MaxSize) {
		return false
	}
	if rule.Protocol != "" && !strings.EqualFold(rule.Protocol, c.protocol) {
		return false
	}
	return true
}

// explicitConnections reports a per-task connection count the caller
// already set in the options extra (map or typed struct form).
func explicitConnections(extra any) bool {
	switch v := extra.(type) {
	case nil:
		return false
	case map[string]any:
		switch n := v["connections"].(type) {
		case int:
			return n > 0
		case int64:
			return n > 0
		case float64:
			return n > 0
		}
		return false
	default:
		merged := mergeOptsExtraConnections(v, 0)
		if m, ok := merged.(map[string]any); ok {
			return explicitConnections(map[string]any{"connections": m["connections"]})
		}
		return false
	}
}

// ruleTargetDir resolves a rule's path/category action to a directory.
// ok=false means the named category does not exist (or has no directory):
// the rule cannot do what it says, so later rules get their chance
// instead of this one silently blocking them.
func ruleTargetDir(cfg *base.DownloaderStoreConfig, action base.DownloadRuleAction) (dir string, ok bool) {
	if action.Path != "" {
		return action.Path, true
	}
	if action.Category == "" {
		return "", true
	}
	for _, category := range cfg.Categories {
		if category == nil || category.IsDeleted {
			continue
		}
		if category.Name == action.Category || category.NameKey == action.Category {
			if dir := dartTrimSpace(category.Path); dir != "" {
				return dir, true
			}
			return "", false
		}
	}
	return "", false
}

// applyDownloadRules evaluates the configured rules against a task that is
// about to be created and applies the first matching rule's action to the
// task metadata. It returns true when the task must be created paused.
// With no rules configured it changes nothing.
//
// Explicit caller choices win over rules: a manually chosen directory
// (SkipAutoCategorize, which group tasks also carry) and an explicitly
// set connection count are never overwritten. A rule directory that the
// white list rejects, or that lies outside the task's group directory,
// is skipped instead of wedging the task on every start; the rest of
// the rule still applies.
func (d *Downloader) applyDownloadRules(task *Task) bool {
	cfg, err := d.GetConfig()
	if err != nil || len(cfg.Rules) == 0 || task.Meta == nil {
		return false
	}
	candidate := candidateForTask(task.Meta, task.Protocol)
	for _, rule := range cfg.Rules {
		if !matchDownloadRule(rule, candidate) {
			continue
		}
		action := rule.Action
		targetDir, ok := ruleTargetDir(cfg, action)
		if !ok {
			d.Logger.Warn().Msgf("download rule %q names unknown category %q, trying later rules", rule.Name, action.Category)
			continue
		}
		if task.Meta.Opts == nil {
			task.Meta.Opts = &base.Options{}
		}
		opts := task.Meta.Opts
		explicitDir := opts.SkipAutoCategorize && opts.Path != ""
		if explicitDir && task.ParentID != "" {
			// Group tasks carry SkipAutoCategorize with the group
			// directory itself; that is not a manual choice, so a rule
			// may still route inside the group. A chosen subdirectory
			// (path != group path) is explicit.
			d.lock.Lock()
			group := d.groups[task.ParentID]
			d.lock.Unlock()
			if group != nil && opts.Path == group.Path {
				explicitDir = false
			}
		}
		if targetDir != "" && !explicitDir {
			switch {
			case task.ParentID != "" && !d.ruleDirWithinGroup(task.ParentID, targetDir):
				d.Logger.Warn().Msgf("download rule %q directory %q is outside the task group, keeping group directory", rule.Name, targetDir)
			case !d.isDownloadPathAllowed(targetDir):
				d.Logger.Warn().Msgf("download rule %q directory %q is not in the white list, keeping default directory", rule.Name, targetDir)
			default:
				// An explicit rule directory (or a named category) wins
				// over the extension-based category routing.
				opts.Path = targetDir
				opts.SkipAutoCategorize = true
			}
		}
		if action.Connections > 0 && !explicitConnections(opts.Extra) {
			opts.Extra = mergeOptsExtraConnections(opts.Extra, action.Connections)
		}
		if len(action.Labels) > 0 && task.Meta.Req != nil {
			if task.Meta.Req.Labels == nil {
				task.Meta.Req.Labels = make(map[string]string, len(action.Labels))
			}
			for k, v := range action.Labels {
				if _, exists := task.Meta.Req.Labels[k]; !exists {
					task.Meta.Req.Labels[k] = v
				}
			}
		}
		d.Logger.Info().Msgf("download rule %q applied to task %s", rule.Name, task.ID)
		return action.StartPaused
	}
	return false
}

// ruleDirWithinGroup reports whether dir lies inside the group's
// directory. An unknown group is treated as inside: creation validates
// the group separately and must not lose the rule over it.
func (d *Downloader) ruleDirWithinGroup(groupID, dir string) bool {
	d.lock.Lock()
	group := d.groups[groupID]
	d.lock.Unlock()
	if group == nil {
		return true
	}
	return isPathWithinDir(group.Path, dir)
}

// mergeOptsExtraConnections sets the per-task HTTP connection count in the
// options extra, preserving any other extra fields the caller supplied.
// Extra arrives either as a decoded map (api) or a typed struct (in-process
// callers); both are normalized to a map, which ParseOptExtra accepts.
func mergeOptsExtraConnections(extra any, connections int) any {
	merged := map[string]any{}
	switch v := extra.(type) {
	case map[string]any:
		for k, value := range v {
			merged[k] = value
		}
	case nil:
	default:
		// Typed extras (e.g. *http.OptsExtra) keep their other fields via a
		// JSON round trip.
		if data, err := json.Marshal(v); err == nil {
			_ = json.Unmarshal(data, &merged)
		}
	}
	merged["connections"] = connections
	return merged
}
