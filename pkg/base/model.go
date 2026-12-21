package base

import (
	"encoding/json"
	"fmt"
	"net"
	"net/http"
	"net/url"
	"path/filepath"
	"reflect"
	"strings"
	"sync"
	"time"

	"github.com/GopeedLab/gopeed/pkg/util"
	"github.com/mattn/go-ieproxy"
	"golang.org/x/exp/slices"
)

// Request download request
type Request struct {
	RawURL string `json:"rawUrl"`
	URL    string `json:"url"`
	Extra  any    `json:"extra"`
	// Labels is used to mark the download task
	Labels map[string]string `json:"labels"`
	// Proxy is special proxy config for request
	Proxy *RequestProxy `json:"proxy"`
	// SkipVerifyCert is the flag that skip verify cert
	SkipVerifyCert bool `json:"skipVerifyCert"`
}

// SetLabels replaces all labels on the request.
//
// Deprecated: In onResolve and onDone, assign request labels directly.
// In onStart and onError, use task.meta.req.setLabels instead.
func (r *Request) SetLabels(labels map[string]string) {
	r.Labels = labels
}

// PutLabel sets a label on the request.
//
// Deprecated: In onResolve and onDone, assign request labels directly.
// In onStart and onError, use task.meta.req.putLabel instead.
func (r *Request) PutLabel(key, value string) {
	if r.Labels == nil {
		r.Labels = make(map[string]string)
	}
	r.Labels[key] = value
}

// DelLabel deletes a label from the request.
//
// Deprecated: In onResolve and onDone, delete request labels directly.
// In onStart and onError, use task.meta.req.delLabel instead.
func (r *Request) DelLabel(key string) {
	delete(r.Labels, key)
}

func (r *Request) Validate() error {
	if r.URL == "" {
		return fmt.Errorf("invalid request url")
	}
	return nil
}

type RequestProxyMode string

const (
	// RequestProxyModeFollow follow setting proxy
	RequestProxyModeFollow RequestProxyMode = "follow"
	// RequestProxyModeNone not use proxy
	RequestProxyModeNone RequestProxyMode = "none"
	// RequestProxyModeCustom custom proxy
	RequestProxyModeCustom RequestProxyMode = "custom"
)

type RequestProxy struct {
	Mode   RequestProxyMode `json:"mode"`
	Scheme string           `json:"scheme"`
	Host   string           `json:"host"`
	Usr    string           `json:"usr"`
	Pwd    string           `json:"pwd"`
}

func (p *RequestProxy) ToHandler() func(r *http.Request) (*url.URL, error) {
	if p == nil || p.Mode != RequestProxyModeCustom {
		return nil
	}

	if p.Scheme == "" || p.Host == "" {
		return nil
	}

	return http.ProxyURL(util.BuildProxyUrl(p.Scheme, p.Host, p.Usr, p.Pwd))
}

// Resource download resource
type Resource struct {
	// if name is not empty, the resource is a folder and the name is the folder name
	Name string `json:"name"`
	Size int64  `json:"size"`
	// is support range download
	Range bool `json:"range"`
	// file list
	Files []*FileInfo `json:"files"`
	Hash  string      `json:"hash"`
}

func (r *Resource) Validate() error {
	if len(r.Files) == 0 {
		return fmt.Errorf("invalid resource files")
	}
	for _, file := range r.Files {
		if file.Name == "" {
			return fmt.Errorf("invalid resource file name")
		}
	}
	return nil
}

func (r *Resource) CalcSize(selectFiles []int) {
	var size int64
	for i, file := range r.Files {
		if len(selectFiles) == 0 || slices.Contains(selectFiles, i) {
			size += file.Size
		}
	}
	r.Size = size
}

type FileInfo struct {
	Name  string     `json:"name"`
	Path  string     `json:"path"`
	Size  int64      `json:"size"`
	Ctime *time.Time `json:"ctime"`

	Req *Request `json:"req"`
}

// Options for download
type Options struct {
	// Size is an optional HTTP download size estimate. HTTP metadata and clean EOF take precedence.
	// Other protocols ignore it.
	Size int64 `json:"size,omitempty"`
	// Download file name
	Name string `json:"name"`
	// Download file path
	Path string `json:"path"`
	// Use this path as the default download directory after creation succeeds
	AsDefaultPath bool `json:"asDefaultPath,omitempty"`
	// SkipAutoCategorize keeps the base download directory of this task instead
	// of routing it to the category directory of its resolved file
	SkipAutoCategorize bool `json:"skipAutoCategorize,omitempty"`
	// Select file indexes to download
	SelectFiles []int `json:"selectFiles"`
	// Extra info for specific fetcher
	Extra any `json:"extra"`
}

func (o *Options) InitSelectFiles(fileSize int) {
	// if selectFiles is empty, select all files
	if len(o.SelectFiles) == 0 {
		o.SelectFiles = make([]int, fileSize)
		for i := range fileSize {
			o.SelectFiles[i] = i
		}
	}
}

func (o *Options) Clone() *Options {
	return util.DeepClone(o)
}

func ParseReqExtra[E any](req *Request) error {
	if req.Extra == nil {
		return nil
	}
	if _, ok := req.Extra.(*E); ok {
		return nil
	}
	var t E
	if err := util.MapToStruct(req.Extra, &t); err != nil {
		return err
	}
	req.Extra = &t
	return nil
}

func ParseOptExtra[E any](opts *Options) error {
	if opts.Extra == nil {
		return nil
	}
	if _, ok := opts.Extra.(*E); ok {
		return nil
	}
	var t E
	if err := util.MapToStruct(opts.Extra, &t); err != nil {
		return err
	}
	opts.Extra = &t
	return nil
}

type CreateTaskBatch struct {
	Reqs      []*CreateTaskBatchItem `json:"reqs"`
	Opts      *Options               `json:"opts"`
	Group     bool                   `json:"group"`
	GroupName string                 `json:"groupName"`
}

type CreateTaskBatchItem struct {
	Rid  string   `json:"rid,omitempty"`
	Req  *Request `json:"req"`
	Opts *Options `json:"opts"`
}

// DefaultMaxRunning is the default number of downloads that may run at
// the same time. It is deliberately generous; users can lower it in
// settings (up to 256) when their connection or disk cannot keep up.
const DefaultMaxRunning = 50

// MaxRunningLimit is the largest accepted MaxRunning value. It mirrors the
// 1..256 range the settings ui offers.
const MaxRunningLimit = 256

// ClampMaxRunning bounds a MaxRunning value to the accepted 1..256 range.
func ClampMaxRunning(value int) int {
	if value < 1 {
		return 1
	}
	if value > MaxRunningLimit {
		return MaxRunningLimit
	}
	return value
}

// DownloaderStoreConfig is the config that can restore the downloader.
type DownloaderStoreConfig struct {
	FirstLoad bool `json:"-"` // FirstLoad is the flag that the config is first time init and not from store

	DownloadDir                string                 `json:"downloadDir"`    // DownloadDir is the default directory to save the downloaded files
	MaxRunning                 int                    `json:"maxRunning"`     // MaxRunning is the max running download count
	ProtocolConfig             map[string]any         `json:"protocolConfig"` // ProtocolConfig is special config for each protocol
	GithubMirror               *GithubMirrorConfig    `json:"githubMirror"`
	Extra                      map[string]any         `json:"extra"`
	Proxy                      *DownloaderProxyConfig `json:"proxy"`
	Webhook                    *WebhookConfig         `json:"webhook"`                    // Webhook is the webhook configuration
	Script                     *ScriptConfig          `json:"script"`                     // Script is the script execution configuration
	AutoTorrent                *AutoTorrentConfig     `json:"autoTorrent"`                // AutoTorrent is the auto torrent task creation configuration
	Archive                    *ArchiveConfig         `json:"archive"`                    // Archive is the archive extraction configuration
	PostDownload               *PostDownloadConfig    `json:"postDownload"`               // PostDownload is the after-download action chain configuration
	Bandwidth                  *BandwidthConfig       `json:"bandwidth"`                  // Bandwidth is the download rate limit and schedule configuration
	VirusTotal                 *VirusTotalConfig      `json:"virusTotal"`                 // VirusTotal is the VirusTotal scan configuration
	Categories                 []*DownloadCategory    `json:"categories"`                 // Categories is the download directory category configuration
	AutoCategorize             *bool                  `json:"autoCategorize,omitempty"`   // AutoCategorize routes downloads to category directories by file extension; unset defaults to disabled
	API                        *APIServerConfig       `json:"api"`                        // API is the optional REST server configuration
	Rules                      []*DownloadRule        `json:"rules,omitempty"`            // Rules are the user-defined automation rules applied at task creation, see DownloadRule
	AutoStartTasks             bool                   `json:"autoStartTasks"`             // AutoStartTasks continues all unfinished tasks when the backend starts
	AutoDeleteMissingFileTasks bool                   `json:"autoDeleteMissingFileTasks"` // AutoDeleteMissingFileTasks enables automatic deletion of tasks with missing files

	// Presence of the scalar fields above, recorded by UnmarshalJSON so a
	// partial config update can tell "not sent" apart from an explicit
	// zero value such as autoStartTasks=false or maxRunning=0. The flutter
	// ui always sends every field, so an explicit false from the ui stays
	// false after Merge, while a partial api PUT that omits the key keeps
	// the stored value. Programmatic callers that build a config literal
	// and want to force a bool off use the Set* helpers below, or start
	// from a config obtained through GetConfig (which carries presence).
	downloadDirSet                bool
	maxRunningSet                 bool
	autoStartTasksSet             bool
	autoDeleteMissingFileTasksSet bool
	// nestedPresent records, per nested config object key, which of its
	// fields were present in the JSON this config was decoded from, so
	// Merge can fill omitted sibling fields instead of wiping them.
	nestedPresent map[string]map[string]bool
}

// nestedConfigKeys are the object-valued fields Merge fills field by
// field on a partial update.
var nestedConfigKeys = []string{
	"githubMirror", "proxy", "webhook", "script", "autoTorrent",
	"archive", "postDownload", "bandwidth", "virusTotal", "api",
}

// UnmarshalJSON decodes the config and records which scalar keys were
// present, see the presence fields on DownloaderStoreConfig. A JSON null
// for a key counts as not sent.
func (cfg *DownloaderStoreConfig) UnmarshalJSON(data []byte) error {
	if string(data) == "null" {
		return nil
	}
	type downloaderStoreConfigAlias DownloaderStoreConfig
	var alias downloaderStoreConfigAlias
	if err := json.Unmarshal(data, &alias); err != nil {
		return err
	}
	*cfg = DownloaderStoreConfig(alias)
	var raw map[string]json.RawMessage
	if err := json.Unmarshal(data, &raw); err != nil {
		return err
	}
	present := func(key string) bool {
		value, ok := raw[key]
		return ok && string(value) != "null"
	}
	cfg.downloadDirSet = present("downloadDir")
	cfg.maxRunningSet = present("maxRunning")
	cfg.autoStartTasksSet = present("autoStartTasks")
	cfg.autoDeleteMissingFileTasksSet = present("autoDeleteMissingFileTasks")
	for _, key := range nestedConfigKeys {
		value, ok := raw[key]
		if !ok || string(value) == "null" {
			continue
		}
		var fields map[string]json.RawMessage
		if err := json.Unmarshal(value, &fields); err != nil {
			continue
		}
		if cfg.nestedPresent == nil {
			cfg.nestedPresent = make(map[string]map[string]bool)
		}
		presentFields := make(map[string]bool, len(fields))
		for field, fieldValue := range fields {
			if string(fieldValue) != "null" {
				presentFields[field] = true
			}
		}
		cfg.nestedPresent[key] = presentFields
	}
	return nil
}

// Clone deep copies the config, preserving the scalar presence recorded by
// UnmarshalJSON. A plain json round trip would lose it, because marshaling
// always emits the scalar keys. FirstLoad is not preserved, matching the
// previous DeepClone behaviour of PutConfig.
func (cfg *DownloaderStoreConfig) Clone() *DownloaderStoreConfig {
	if cfg == nil {
		return nil
	}
	clone := util.DeepClone(cfg)
	clone.downloadDirSet = cfg.downloadDirSet
	clone.maxRunningSet = cfg.maxRunningSet
	clone.autoStartTasksSet = cfg.autoStartTasksSet
	clone.autoDeleteMissingFileTasksSet = cfg.autoDeleteMissingFileTasksSet
	if cfg.nestedPresent != nil {
		clone.nestedPresent = make(map[string]map[string]bool, len(cfg.nestedPresent))
		for key, fields := range cfg.nestedPresent {
			copied := make(map[string]bool, len(fields))
			for field, present := range fields {
				copied[field] = present
			}
			clone.nestedPresent[key] = copied
		}
	}
	return clone
}

// SetAutoStartTasks sets AutoStartTasks as an explicit value, so Merge
// keeps it even when it is false.
func (cfg *DownloaderStoreConfig) SetAutoStartTasks(value bool) {
	cfg.AutoStartTasks = value
	cfg.autoStartTasksSet = true
}

// SetAutoDeleteMissingFileTasks sets AutoDeleteMissingFileTasks as an
// explicit value, so Merge keeps it even when it is false.
func (cfg *DownloaderStoreConfig) SetAutoDeleteMissingFileTasks(value bool) {
	cfg.AutoDeleteMissingFileTasks = value
	cfg.autoDeleteMissingFileTasksSet = true
}

func (cfg *DownloaderStoreConfig) Init() *DownloaderStoreConfig {
	if cfg.MaxRunning == 0 {
		cfg.MaxRunning = DefaultMaxRunning
	} else {
		cfg.MaxRunning = ClampMaxRunning(cfg.MaxRunning)
	}
	if cfg.ProtocolConfig == nil {
		cfg.ProtocolConfig = make(map[string]any)
	}
	if cfg.GithubMirror == nil {
		cfg.GithubMirror = DefaultGithubMirrorConfig()
	}
	if cfg.Proxy == nil {
		cfg.Proxy = &DownloaderProxyConfig{}
	}
	if cfg.Webhook == nil {
		cfg.Webhook = &WebhookConfig{}
	}
	if cfg.Script == nil {
		cfg.Script = &ScriptConfig{}
	}
	if cfg.AutoTorrent == nil {
		cfg.AutoTorrent = &AutoTorrentConfig{
			Enable:              false,
			DeleteAfterDownload: false,
		}
	}
	if cfg.Archive == nil {
		cfg.Archive = &ArchiveConfig{
			AutoExtract:        false,
			DeleteAfterExtract: false,
		}
	}
	if cfg.PostDownload == nil {
		cfg.PostDownload = &PostDownloadConfig{}
	}
	if cfg.Bandwidth == nil {
		cfg.Bandwidth = &BandwidthConfig{}
	}
	if cfg.VirusTotal == nil {
		cfg.VirusTotal = &VirusTotalConfig{}
	}
	// Seed the built-in categories for deployments that never run the flutter
	// startup flow, e.g. headless api servers.
	if len(cfg.Categories) == 0 && cfg.DownloadDir != "" {
		cfg.Categories = []*DownloadCategory{
			builtinSeedCategory("categoryMusic", "Music", cfg.DownloadDir),
			builtinSeedCategory("categoryVideo", "Video", cfg.DownloadDir),
			builtinSeedCategory("categoryDocument", "Document", cfg.DownloadDir),
			builtinSeedCategory("categoryProgram", "Program", cfg.DownloadDir),
			builtinSeedCategory("categoryArchive", "Archive", cfg.DownloadDir),
			builtinSeedCategory("categoryImage", "Image", cfg.DownloadDir),
		}
	}
	return cfg
}

// builtinCategoryExtensions mirrors the flutter side
// kDefaultCategoryExtensions, keep both maps in sync.
var builtinCategoryExtensions = map[string][]string{
	"categoryProgram":  {"exe", "msi", "msix", "apk", "dmg", "deb", "rpm", "pkg", "appimage", "iso", "img", "jar", "appx"},
	"categoryVideo":    {"mp4", "mkv", "avi", "mov", "wmv", "flv", "webm", "m4v", "mpg", "mpeg", "3gp", "ts", "m2ts", "ogv", "rmvb"},
	"categoryMusic":    {"mp3", "flac", "wav", "aac", "ogg", "m4a", "wma", "ape", "opus", "mid", "midi", "aif", "aiff"},
	"categoryDocument": {"pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "md", "csv", "epub", "rtf", "odt", "ods", "odp", "azw3", "mobi", "chm"},
	"categoryArchive":  {"zip", "7z", "rar", "tar", "gz", "bz2", "xz", "zst", "lz4", "cab"},
	"categoryImage":    {"jpg", "jpeg", "png", "gif", "webp", "bmp", "svg", "ico", "heic", "heif", "avif", "tiff"},
}

func builtinSeedCategory(nameKey, name, downloadDir string) *DownloadCategory {
	return &DownloadCategory{
		Name:       "",
		Path:       filepath.Join(downloadDir, name),
		NameKey:    nameKey,
		IsBuiltIn:  true,
		Extensions: append([]string(nil), builtinCategoryExtensions[nameKey]...),
	}
}

// MigrateLegacyExtraCategories moves the extra.downloadCategories list written
// by v2.0.0-beta builds into the top level categories field and clears the
// legacy key. The legacy list predates extension based routing, so built-in
// entries regain their default extension lists from their name key, while user
// created folders keep their empty list until edited in settings. It reports
// whether the config changed so the caller can persist the cleared key.
func (cfg *DownloaderStoreConfig) MigrateLegacyExtraCategories() bool {
	if len(cfg.Categories) > 0 || cfg.Extra == nil {
		return false
	}
	raw, ok := cfg.Extra["downloadCategories"]
	if !ok {
		return false
	}
	data, err := json.Marshal(raw)
	if err != nil {
		return false
	}
	var legacy []*DownloadCategory
	if err := json.Unmarshal(data, &legacy); err != nil {
		return false
	}
	categories := make([]*DownloadCategory, 0, len(legacy))
	for _, category := range legacy {
		if category == nil {
			continue
		}
		if extensions, exist := builtinCategoryExtensions[category.NameKey]; exist && len(category.Extensions) == 0 {
			category.Extensions = append([]string(nil), extensions...)
		}
		categories = append(categories, category)
	}
	if len(categories) == 0 {
		return false
	}
	cfg.Categories = categories
	delete(cfg.Extra, "downloadCategories")
	return true
}

// AutoCategorizeEnabled reports whether downloads are routed to category
// directories by file extension. The switch is optional: an unset value keeps
// the feature off, so an older config that never saved the field stays off.
func (cfg *DownloaderStoreConfig) AutoCategorizeEnabled() bool {
	return cfg.AutoCategorize != nil && *cfg.AutoCategorize
}

// Merge fills every field this config did not specify from beforeCfg, so a
// partial update does not wipe stored settings with zero values. Pointer,
// map and slice fields count as unspecified when nil; scalar fields use
// the presence recorded by UnmarshalJSON, so an explicit false or 0 sent
// over the api is kept while an omitted key inherits. A scalar set to a
// non-zero value in a struct literal also counts as specified.
func (cfg *DownloaderStoreConfig) Merge(beforeCfg *DownloaderStoreConfig) *DownloaderStoreConfig {
	if beforeCfg == nil {
		return cfg
	}
	if !cfg.downloadDirSet && cfg.DownloadDir == "" {
		cfg.DownloadDir = beforeCfg.DownloadDir
	}
	if !cfg.maxRunningSet && cfg.MaxRunning == 0 {
		cfg.MaxRunning = beforeCfg.MaxRunning
	}
	if !cfg.autoStartTasksSet && !cfg.AutoStartTasks {
		cfg.AutoStartTasks = beforeCfg.AutoStartTasks
	}
	if !cfg.autoDeleteMissingFileTasksSet && !cfg.AutoDeleteMissingFileTasks {
		cfg.AutoDeleteMissingFileTasks = beforeCfg.AutoDeleteMissingFileTasks
	}
	if cfg.ProtocolConfig == nil {
		cfg.ProtocolConfig = beforeCfg.ProtocolConfig
	}
	if cfg.Extra == nil {
		cfg.Extra = beforeCfg.Extra
	}
	// Nested objects merge field by field: a partial update such as
	// {"virusTotal":{"autoLookup":true}} must not wipe the stored API
	// key, and {"api":{"enable":true}} must not wipe the token.
	cfg.GithubMirror = mergeNestedConfig(cfg.GithubMirror, beforeCfg.GithubMirror, cfg.nestedPresent["githubMirror"])
	cfg.Proxy = mergeNestedConfig(cfg.Proxy, beforeCfg.Proxy, cfg.nestedPresent["proxy"])
	cfg.Webhook = mergeNestedConfig(cfg.Webhook, beforeCfg.Webhook, cfg.nestedPresent["webhook"])
	cfg.Script = mergeNestedConfig(cfg.Script, beforeCfg.Script, cfg.nestedPresent["script"])
	cfg.AutoTorrent = mergeNestedConfig(cfg.AutoTorrent, beforeCfg.AutoTorrent, cfg.nestedPresent["autoTorrent"])
	cfg.Archive = mergeNestedConfig(cfg.Archive, beforeCfg.Archive, cfg.nestedPresent["archive"])
	cfg.PostDownload = mergeNestedConfig(cfg.PostDownload, beforeCfg.PostDownload, cfg.nestedPresent["postDownload"])
	cfg.Bandwidth = mergeNestedConfig(cfg.Bandwidth, beforeCfg.Bandwidth, cfg.nestedPresent["bandwidth"])
	cfg.VirusTotal = mergeNestedConfig(cfg.VirusTotal, beforeCfg.VirusTotal, cfg.nestedPresent["virusTotal"])
	if cfg.Categories == nil {
		cfg.Categories = beforeCfg.Categories
	}
	if cfg.AutoCategorize == nil {
		cfg.AutoCategorize = beforeCfg.AutoCategorize
	}
	cfg.API = mergeNestedConfig(cfg.API, beforeCfg.API, cfg.nestedPresent["api"])
	if cfg.Rules == nil {
		cfg.Rules = beforeCfg.Rules
	}
	return cfg
}

// mergeNestedConfig fills the fields of next that a partial update did
// not specify from before. A field counts as specified when its JSON key
// was present (recorded by UnmarshalJSON, so an explicit false, 0 or ""
// sent over the api is kept) or when a struct literal set it to a
// non-zero value. Slice and pointer fields follow the same rule through
// their zero value: nil inherits, an explicit empty list clears.
func mergeNestedConfig[T any](next, before *T, present map[string]bool) *T {
	if next == nil {
		return before
	}
	if before == nil {
		return next
	}
	nextValue := reflect.ValueOf(next).Elem()
	beforeValue := reflect.ValueOf(before).Elem()
	nextType := nextValue.Type()
	for i := 0; i < nextType.NumField(); i++ {
		field := nextType.Field(i)
		if field.PkgPath != "" {
			continue // unexported
		}
		jsonName := field.Tag.Get("json")
		if comma := indexComma(jsonName); comma >= 0 {
			jsonName = jsonName[:comma]
		}
		if jsonName == "" || jsonName == "-" {
			continue
		}
		if present[jsonName] {
			continue
		}
		if nextValue.Field(i).IsZero() {
			nextValue.Field(i).Set(beforeValue.Field(i))
		}
	}
	return next
}

func indexComma(s string) int {
	for i := 0; i < len(s); i++ {
		if s[i] == ',' {
			return i
		}
	}
	return -1
}

// SecretMask replaces secret config values (the API token and the proxy
// password) in config responses sent over HTTP, so reading the config
// never discloses them. A config update that sends SecretMask back for
// one of those fields means "keep the stored value": PutConfig restores
// it instead of storing the mask. Sending an empty string still clears
// the value. The mask itself therefore cannot be used as a real token
// or proxy password.
const SecretMask = "********"

// MaskSecrets replaces the secret fields of the config with SecretMask
// in place. Empty secrets stay empty so callers can tell "not set" apart
// from "set but hidden".
func (cfg *DownloaderStoreConfig) MaskSecrets() {
	if cfg == nil {
		return
	}
	if cfg.API != nil && cfg.API.Token != "" {
		cfg.API.Token = SecretMask
	}
	if cfg.Proxy != nil && cfg.Proxy.Pwd != "" {
		cfg.Proxy.Pwd = SecretMask
	}
	if cfg.VirusTotal != nil && cfg.VirusTotal.APIKey != "" {
		cfg.VirusTotal.APIKey = SecretMask
	}
}

// RestoreMaskedSecrets replaces any secret field that still carries
// SecretMask with the value from the stored config, so a client that
// round-trips a masked config response does not overwrite the real
// secret with the mask. When nothing is stored the field is cleared
// rather than persisting the mask as a literal value.
func (cfg *DownloaderStoreConfig) RestoreMaskedSecrets(stored *DownloaderStoreConfig) {
	if cfg == nil {
		return
	}
	if cfg.API != nil && cfg.API.Token == SecretMask {
		cfg.API.Token = ""
		if stored != nil && stored.API != nil {
			cfg.API.Token = stored.API.Token
		}
	}
	if cfg.Proxy != nil && cfg.Proxy.Pwd == SecretMask {
		cfg.Proxy.Pwd = ""
		if stored != nil && stored.Proxy != nil {
			cfg.Proxy.Pwd = stored.Proxy.Pwd
		}
	}
	if cfg.VirusTotal != nil && cfg.VirusTotal.APIKey == SecretMask {
		cfg.VirusTotal.APIKey = ""
		if stored != nil && stored.VirusTotal != nil {
			cfg.VirusTotal.APIKey = stored.VirusTotal.APIKey
		}
	}
}

// PreserveExecutableSettings forces the settings that run local code on
// task completion — the post-download command and the script list — back
// to the stored values. Config updates that arrive over HTTP (REST API
// or a web session) go through this so a remote caller cannot plant a
// command that later runs on this machine; the embedded desktop UI
// updates config in-process and may change them. Other post-download
// toggles (Defender scan, open folder) are not executable and stay
// editable over HTTP.
func (cfg *DownloaderStoreConfig) PreserveExecutableSettings(stored *DownloaderStoreConfig) {
	if cfg == nil {
		return
	}
	if cfg.PostDownload != nil {
		cfg.PostDownload.Command = ""
		if stored != nil && stored.PostDownload != nil {
			cfg.PostDownload.Command = stored.PostDownload.Command
		}
	}
	if cfg.Script != nil {
		cfg.Script = &ScriptConfig{}
		if stored != nil && stored.Script != nil {
			cfg.Script = util.DeepClone(stored.Script)
		}
	}
}

type APIServerConfig struct {
	Enable  bool   `json:"enable"`
	Network string `json:"network"`
	Address string `json:"address"`
	Token   string `json:"token"`
}

func (cfg *APIServerConfig) Init() *APIServerConfig {
	if cfg.Network == "" {
		cfg.Network = "tcp"
	}
	if cfg.Address == "" {
		cfg.Address = "127.0.0.1:9999"
	}
	return cfg
}

// Validate rejects an enabled API server that would be reachable beyond
// this machine without a token: a non-loopback bind with an empty token
// exposes the full API (task creation, config, extension install) to the
// network unauthenticated. Loopback binds and unix sockets (filesystem
// permissions are the boundary there) may run tokenless. A disabled
// server is not validated, so the address can be edited before a token
// is set.
func (cfg *APIServerConfig) Validate() error {
	if cfg == nil || !cfg.Enable {
		return nil
	}
	network := cfg.Network
	if network == "" {
		network = "tcp"
	}
	if network == "unix" || strings.TrimSpace(cfg.Token) != "" {
		return nil
	}
	address := cfg.Address
	if address == "" {
		address = "127.0.0.1:9999"
	}
	if IsLoopbackBindAddress(address) {
		return nil
	}
	return fmt.Errorf("API token is required when the API server binds to a non-loopback address (%s)", address)
}

// IsLoopbackBindAddress reports whether a listen address binds only the
// loopback interface. An empty host, an unspecified address (0.0.0.0,
// ::) and any non-loopback IP or hostname count as exposed; only
// "localhost" and loopback IP literals are loopback.
func IsLoopbackBindAddress(address string) bool {
	host := strings.TrimSpace(address)
	if h, _, err := net.SplitHostPort(host); err == nil {
		host = h
	} else {
		host = strings.TrimPrefix(host, "[")
		host = strings.TrimSuffix(host, "]")
	}
	if zone := strings.Index(host, "%"); zone >= 0 {
		host = host[:zone]
	}
	host = strings.TrimSuffix(strings.ToLower(host), ".")
	if host == "localhost" {
		return true
	}
	ip := net.ParseIP(host)
	return ip != nil && ip.IsLoopback()
}

// WebhookConfig is the webhook configuration
type WebhookConfig struct {
	Enable bool     `json:"enable"` // Enable is the flag to enable/disable webhooks
	URLs   []string `json:"urls"`   // URLs is the list of webhook URLs
}

// ScriptConfig is the script execution configuration
type ScriptConfig struct {
	Enable bool     `json:"enable"` // Enable is the flag to enable/disable script execution
	Paths  []string `json:"paths"`  // Paths is the list of script paths to execute
}

// AutoTorrentConfig is the auto torrent task creation configuration
type AutoTorrentConfig struct {
	Enable              bool `json:"enable"`              // Enable enables automatic BT task creation when downloading .torrent files
	DeleteAfterDownload bool `json:"deleteAfterDownload"` // DeleteAfterDownload deletes the .torrent file after BT task creation
}

// ArchiveConfig is the archive extraction configuration
type ArchiveConfig struct {
	AutoExtract        bool `json:"autoExtract"`        // AutoExtract enables automatic extraction of archives after download
	DeleteAfterExtract bool `json:"deleteAfterExtract"` // DeleteAfterExtract deletes the archive after successful extraction
}

// PostDownloadConfig is the chain of actions run after a task completes,
// in this order: automatic extraction (ArchiveConfig), Defender scan,
// open folder, custom command. Every step is opt-in and a failing step
// never changes the task's done status. The existing ScriptConfig
// scripts keep running independently of this chain.
type PostDownloadConfig struct {
	// DefenderScan scans the downloaded file (or folder) with Windows
	// Defender (MpCmdRun) on Windows. Ignored on other platforms.
	DefenderScan bool `json:"defenderScan"`
	// OpenFolder opens the download folder in the OS file manager,
	// selecting the file where the platform supports it.
	OpenFolder bool `json:"openFolder"`
	// Command is an optional shell command run after completion
	// (cmd /C on Windows, sh -c elsewhere). Task details are passed in
	// the TIDESPEED_TASK_* environment variables, same as scripts.
	Command string `json:"command"`
}

// BandwidthRule caps the download rate during a weekly time window.
// Days uses Go weekday numbers (0 = Sunday .. 6 = Saturday); an empty
// list means every day. StartMinute/EndMinute are minutes after local
// midnight; EndMinute < StartMinute wraps past midnight (the rule then
// also matches the early hours of the following day), while
// EndMinute == StartMinute is an empty window that never matches (not a
// 24-hour rule). LimitKBps is in KiB/s; 0 means explicitly unlimited
// while the rule matches, and a negative value clamps to 1 KiB/s.
type BandwidthRule struct {
	Days        []int `json:"days"`
	StartMinute int   `json:"startMinute"`
	EndMinute   int   `json:"endMinute"`
	LimitKBps   int64 `json:"limitKBps"`
}

// BandwidthConfig is the global download rate limit. Priority: when the
// schedule is enabled and a rule matches the current time, that rule's
// limit wins (including 0 = unlimited); otherwise ManualLimitKBps
// applies. Limits are KiB/s, 0 = unlimited.
type BandwidthConfig struct {
	ManualLimitKBps int64           `json:"manualLimitKBps"`
	ScheduleEnabled bool            `json:"scheduleEnabled"`
	Rules           []BandwidthRule `json:"rules"`
}

// VirusTotalConfig is the VirusTotal scan configuration. APIKey is a
// secret: it is masked in HTTP config responses like the API token.
// AutoLookup only ever sends the SHA-256 hash of a finished file, never
// the file itself; uploading requires an explicit per-file confirmation.
type VirusTotalConfig struct {
	APIKey     string `json:"apiKey"`
	AutoLookup bool   `json:"autoLookup"`
}

// DownloadCategory is a download directory category that files can be routed to by extension
type DownloadCategory struct {
	Name       string   `json:"name"`                 // Name is the category display name, empty for built-in categories that use NameKey
	Path       string   `json:"path"`                 // Path is the download directory of the category
	NameKey    string   `json:"nameKey,omitempty"`    // NameKey is the i18n key of the built-in category name
	IsBuiltIn  bool     `json:"isBuiltIn,omitempty"`  // IsBuiltIn marks the category as built-in
	IsDeleted  bool     `json:"isDeleted,omitempty"`  // IsDeleted marks the built-in category as deleted
	Extensions []string `json:"extensions,omitempty"` // Extensions is the file extension list routed to the category, without leading dots
}

type DownloaderProxyConfig struct {
	Enable bool `json:"enable"`
	// System is the flag that use system proxy
	System bool   `json:"system"`
	Scheme string `json:"scheme"`
	Host   string `json:"host"`
	Usr    string `json:"usr"`
	Pwd    string `json:"pwd"`
}

func (cfg *DownloaderProxyConfig) ToHandler() func(r *http.Request) (*url.URL, error) {
	if cfg == nil || cfg.Enable == false {
		return nil
	}
	if cfg.System {
		safeProxyReloadConf()
		return ieproxy.GetProxyFunc()
	}
	if cfg.Scheme == "" || cfg.Host == "" {
		return nil
	}
	return http.ProxyURL(util.BuildProxyUrl(cfg.Scheme, cfg.Host, cfg.Usr, cfg.Pwd))
}

// ToUrl returns the proxy url, just for git clone
func (cfg *DownloaderProxyConfig) ToUrl() *url.URL {
	if cfg == nil || cfg.Enable == false {
		return nil
	}
	if cfg.System {
		safeProxyReloadConf()
		static := ieproxy.GetConf().Static
		if static.Active && len(static.Protocols) > 0 {
			// If only one protocol, use it
			if len(static.Protocols) == 1 {
				for _, v := range static.Protocols {
					return parseUrlSafe(v)
				}
			}
			// Check https
			if v, ok := static.Protocols["https"]; ok {
				return parseUrlSafe(v)
			}
			// Check http
			if v, ok := static.Protocols["http"]; ok {
				return parseUrlSafe(v)
			}
		}
		return nil
	}
	if cfg.Scheme == "" || cfg.Host == "" {
		return nil
	}
	return util.BuildProxyUrl(cfg.Scheme, cfg.Host, cfg.Usr, cfg.Pwd)
}

var prcLock sync.Mutex

func safeProxyReloadConf() {
	prcLock.Lock()
	defer prcLock.Unlock()

	ieproxy.ReloadConf()
}

func parseUrlSafe(rawUrl string) *url.URL {
	u, err := url.Parse(rawUrl)
	if err != nil {
		return nil
	}
	return u
}
