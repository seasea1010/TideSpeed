package base

// DownloadRule is one user-defined automation rule evaluated when a task is
// created. Every non-empty condition must match (AND); the first matching
// enabled rule in DownloaderStoreConfig.Rules applies its action and the
// rest are skipped, so rule order is the priority order. A rule with no
// conditions matches every task.
type DownloadRule struct {
	ID      string `json:"id,omitempty"`
	Name    string `json:"name"`
	Enabled bool   `json:"enabled"`

	// Conditions. Empty/zero means "do not care".
	Extensions   []string `json:"extensions,omitempty"`   // file extensions without dots, e.g. ["zip", "7z"]
	NameContains string   `json:"nameContains,omitempty"` // case-insensitive substring of the file name
	Host         string   `json:"host,omitempty"`         // exact host or a parent domain, e.g. "github.com" also matches "api.github.com"
	MinSize      int64    `json:"minSize,omitempty"`      // bytes, inclusive
	MaxSize      int64    `json:"maxSize,omitempty"`      // bytes, inclusive
	Protocol     string   `json:"protocol,omitempty"`     // fetcher name, e.g. "http", "bt", "ftp", "hls", "ed2k"

	Action DownloadRuleAction `json:"action"`
}

// DownloadRuleAction is what a matched rule changes about the new task.
// Empty/zero fields leave the task as the caller created it.
type DownloadRuleAction struct {
	// Path overrides the save directory. It wins over category routing.
	Path string `json:"path,omitempty"`
	// Category names a configured download category (by name or built-in
	// name key); the task is saved into that category's directory. Path
	// takes precedence when both are set.
	Category string `json:"category,omitempty"`
	// Connections sets the per-task HTTP connection count.
	Connections int `json:"connections,omitempty"`
	// StartPaused creates the task in the paused state instead of starting it.
	StartPaused bool `json:"startPaused,omitempty"`
	// Labels are merged into the request labels (rule values win on conflict).
	Labels map[string]string `json:"labels,omitempty"`
}
