package download

import (
	"archive/zip"
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"mime"
	"net/http"
	"net/url"
	"os"
	"path"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"sync"
	"sync/atomic"
	"time"
	"unicode/utf8"

	gonanoid "github.com/matoous/go-nanoid/v2"
	"golang.org/x/net/html"
	"golang.org/x/net/html/charset"
)

// Webpage download ("site download" / save page as) support.
//
// A webpage job fetches one HTML page plus the resources it references
// (stylesheets, scripts, images, media, ...), rewrites the references
// to local relative paths and stores everything as one zip in the
// chosen download directory:
//
//	<dir>/<site name>_Full_save.zip     (full mode)
//	<dir>/<site name>_HTML_only.zip     (HTML-only mode)
//	    index.html
//	    assets/<resource files>
//
// The site name comes from og:site_name, then the application-name
// meta, then the page title, then the host name (for example
// "YouTube_Full_save.zip" or "seasea1010.pages.dev_Full_save.zip").
// An existing zip is never overwritten; a numbered name is used
// instead. Resources are always fetched in parallel.
//
// Jobs live in memory only; they are not persisted and do not survive a
// restart. Progress is polled through GetWebpageJob (GET
// /api/v1/webpage/{id}).
//
// Every fetch goes through the public-only resource client (see
// resourceClient in github_mirror.go): only http/https, private,
// loopback and link-local targets are refused, redirects are validated
// the same way, and without a configured proxy the dialer connects to
// the pre-validated resolved IPs, which closes the DNS-rebinding gap
// between check and connect. With a proxy configured the proxy resolves
// the target itself, so only the pre-flight and redirect checks apply.

const (
	WebpageStatusRunning = "running"
	WebpageStatusDone    = "done"
	WebpageStatusError   = "error"
)

const (
	// Defaults, overridable per job through WebpageRequest.
	webpageDefaultMaxResources     = 200
	webpageDefaultMaxResourceBytes = 32 << 20  // 32 MiB per resource
	webpageDefaultMaxTotalBytes    = 256 << 20 // 256 MiB per page, HTML included
	webpageDefaultConcurrency      = 8

	// Hard caps a request cannot exceed, whatever it asks for.
	webpageHardMaxResources     = 1000
	webpageHardMaxResourceBytes = 1 << 30
	webpageHardMaxTotalBytes    = 4 << 30
	webpageHardMaxConcurrency   = 32

	webpageMaxHTMLBytes    = 16 << 20
	webpageMaxCSSBytes     = 8 << 20 // larger stylesheets are saved unrewritten
	webpageJobTimeout      = 10 * time.Minute
	webpageMaxRetainedJobs = 128
	webpageUserAgent       = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36 Tidespeed"
)

// Webpage modes for WebpageRequest.Mode.
const (
	WebpageModeFull = "full" // HTML plus referenced resources
	WebpageModeHTML = "html" // HTML only, references stay absolute
)

// Resource categories for WebpageRequest.Exclude.
const (
	WebpageCategoryImages  = "images"
	WebpageCategoryStyles  = "styles"
	WebpageCategoryScripts = "scripts"
	WebpageCategoryFonts   = "fonts"
	WebpageCategoryMedia   = "media"  // video, audio, subtitles
	WebpageCategoryFrames  = "frames" // iframe, embed, object
	WebpageCategoryOther   = "other"
)

var webpageCategories = map[string]bool{
	WebpageCategoryImages: true, WebpageCategoryStyles: true,
	WebpageCategoryScripts: true, WebpageCategoryFonts: true,
	WebpageCategoryMedia: true, WebpageCategoryFrames: true,
	WebpageCategoryOther: true,
}

// ErrWebpageJobNotFound is returned for an unknown webpage job id.
var ErrWebpageJobNotFound = errors.New("webpage job not found")

// WebpageRequest starts a webpage download job. Dir defaults to the
// configured download directory. Name overrides the site name used in
// the zip file name. Mode is "full" (default) or "html" (HTML only).
// Exclude lists resource categories to skip (images, styles, scripts,
// fonts, media, frames, other); skipped references stay absolute in
// the saved HTML. SameDomainOnly skips resources whose host differs
// from the page host (subdomains count as external). The limits
// default to 200 resources, 32 MiB per file, 256 MiB total and 8
// parallel downloads, and are clamped to hard caps (1000 resources,
// 1 GiB per file, 4 GiB total, 2..32 parallel).
type WebpageRequest struct {
	URL              string   `json:"url"`
	Dir              string   `json:"dir,omitempty"`
	Name             string   `json:"name,omitempty"`
	Mode             string   `json:"mode,omitempty"`
	Exclude          []string `json:"exclude,omitempty"`
	SameDomainOnly   bool     `json:"sameDomainOnly,omitempty"`
	MaxResources     int      `json:"maxResources,omitempty"`
	MaxResourceBytes int64    `json:"maxResourceBytes,omitempty"`
	MaxTotalBytes    int64    `json:"maxTotalBytes,omitempty"`
	Concurrency      int      `json:"concurrency,omitempty"`
}

type webpageOptions struct {
	mode             string
	exclude          map[string]bool
	sameDomainOnly   bool
	maxResources     int
	maxResourceBytes int64
	maxTotalBytes    int64
	concurrency      int
}

func (r *WebpageRequest) resolveOptions() (webpageOptions, error) {
	options := webpageOptions{
		mode:             strings.ToLower(strings.TrimSpace(r.Mode)),
		exclude:          map[string]bool{},
		sameDomainOnly:   r.SameDomainOnly,
		maxResources:     r.MaxResources,
		maxResourceBytes: r.MaxResourceBytes,
		maxTotalBytes:    r.MaxTotalBytes,
		concurrency:      r.Concurrency,
	}
	if options.mode == "" {
		options.mode = WebpageModeFull
	}
	if options.mode != WebpageModeFull && options.mode != WebpageModeHTML {
		return options, fmt.Errorf("param invalid: mode %q (want %q or %q)", r.Mode, WebpageModeFull, WebpageModeHTML)
	}
	for _, category := range r.Exclude {
		category = strings.ToLower(strings.TrimSpace(category))
		if !webpageCategories[category] {
			return options, fmt.Errorf("param invalid: exclude category %q", category)
		}
		options.exclude[category] = true
	}
	if options.maxResources <= 0 {
		options.maxResources = webpageDefaultMaxResources
	}
	options.maxResources = min(options.maxResources, webpageHardMaxResources)
	if options.maxResourceBytes <= 0 {
		options.maxResourceBytes = webpageDefaultMaxResourceBytes
	}
	options.maxResourceBytes = min(options.maxResourceBytes, webpageHardMaxResourceBytes)
	if options.maxTotalBytes <= 0 {
		options.maxTotalBytes = webpageDefaultMaxTotalBytes
	}
	options.maxTotalBytes = min(options.maxTotalBytes, webpageHardMaxTotalBytes)
	if options.concurrency <= 0 {
		options.concurrency = webpageDefaultConcurrency
	}
	// Resources are always downloaded in parallel.
	options.concurrency = max(2, min(options.concurrency, webpageHardMaxConcurrency))
	return options, nil
}

// WebpageFailure is one resource that could not be saved. The reference
// in index.html is left pointing at the original absolute URL.
type WebpageFailure struct {
	URL    string `json:"url"`
	Reason string `json:"reason"`
}

// WebpageJob is the pollable state of a webpage download. Total is the
// number of unique resources discovered so far (it can grow once
// stylesheets are parsed), Completed counts the resources saved
// successfully, and Failed lists the rest with reasons, so
// Completed+len(Failed) out of Total is the overall progress. Dir is
// the requested directory while running and the created zip path once
// done; File holds the same zip path.
type WebpageJob struct {
	ID        string           `json:"id"`
	URL       string           `json:"url"`
	Status    string           `json:"status"`
	Dir       string           `json:"dir"`
	Total     int              `json:"total"`
	Completed int              `json:"completed"`
	Failed    []WebpageFailure `json:"failed"`
	File      string           `json:"file,omitempty"`
	Error     string           `json:"error,omitempty"`

	mu        sync.Mutex
	name      string
	options   webpageOptions
	createdAt time.Time
}

func (j *WebpageJob) snapshot() *WebpageJob {
	j.mu.Lock()
	defer j.mu.Unlock()
	return &WebpageJob{
		ID:        j.ID,
		URL:       j.URL,
		Status:    j.Status,
		Dir:       j.Dir,
		Total:     j.Total,
		Completed: j.Completed,
		Failed:    append([]WebpageFailure{}, j.Failed...),
		File:      j.File,
		Error:     j.Error,
	}
}

func (j *WebpageJob) update(fn func(*WebpageJob)) {
	j.mu.Lock()
	defer j.mu.Unlock()
	fn(j)
}

var webpageJobs = struct {
	sync.Mutex
	byID  map[string]*WebpageJob
	order []string
}{byID: map[string]*WebpageJob{}}

func registerWebpageJob(job *WebpageJob) {
	webpageJobs.Lock()
	defer webpageJobs.Unlock()
	webpageJobs.byID[job.ID] = job
	webpageJobs.order = append(webpageJobs.order, job.ID)
	// Keep finished jobs pollable for a while, but never let the
	// registry grow without bound.
	for len(webpageJobs.order) > webpageMaxRetainedJobs {
		oldest := webpageJobs.order[0]
		candidate := webpageJobs.byID[oldest]
		if candidate != nil && candidate.snapshot().Status == WebpageStatusRunning {
			break
		}
		delete(webpageJobs.byID, oldest)
		webpageJobs.order = webpageJobs.order[1:]
	}
}

// StartWebpageDownload validates the request and starts the job in the
// background, returning its id immediately.
func (d *Downloader) StartWebpageDownload(request *WebpageRequest) (string, error) {
	if request == nil || strings.TrimSpace(request.URL) == "" {
		return "", errors.New("param invalid: url")
	}
	rawURL := strings.TrimSpace(request.URL)
	if err := validateWebpageURL(rawURL); err != nil {
		return "", err
	}
	options, err := request.resolveOptions()
	if err != nil {
		return "", err
	}
	dir := strings.TrimSpace(request.Dir)
	if dir == "" {
		cfg, err := d.GetConfig()
		if err != nil {
			return "", err
		}
		dir = strings.TrimSpace(cfg.DownloadDir)
	}
	if dir == "" {
		return "", errors.New("download directory is empty")
	}
	if !d.isDownloadPathAllowed(dir) {
		return "", fmt.Errorf("download directory %q is not allowed", dir)
	}
	client, err := d.resourceClient(true)
	if err != nil {
		return "", err
	}
	id, err := gonanoid.New()
	if err != nil {
		return "", err
	}
	job := &WebpageJob{
		ID:        id,
		URL:       rawURL,
		Status:    WebpageStatusRunning,
		Dir:       dir,
		Failed:    []WebpageFailure{},
		name:      strings.TrimSpace(request.Name),
		options:   options,
		createdAt: time.Now(),
	}
	registerWebpageJob(job)
	fetcher := &webpageFetcher{client: client, validate: validatePublicURL}
	parent := d.backgroundCtx
	if parent == nil {
		parent = context.Background()
	}
	go func() {
		defer client.CloseIdleConnections()
		ctx, cancel := context.WithTimeout(parent, webpageJobTimeout)
		defer cancel()
		runWebpageJob(ctx, job, fetcher)
	}()
	return id, nil
}

// GetWebpageJob returns a snapshot of a webpage job.
func (d *Downloader) GetWebpageJob(id string) (*WebpageJob, error) {
	webpageJobs.Lock()
	job := webpageJobs.byID[id]
	webpageJobs.Unlock()
	if job == nil {
		return nil, ErrWebpageJobNotFound
	}
	return job.snapshot(), nil
}

func validateWebpageURL(raw string) error {
	u, err := url.Parse(raw)
	if err != nil || u == nil || (u.Scheme != "http" && u.Scheme != "https") || u.Host == "" {
		return errors.New("invalid webpage URL: only http:// and https:// URLs can be saved")
	}
	if u.User != nil {
		return errors.New("invalid webpage URL: embedded credentials are not allowed")
	}
	return nil
}

// webpageFetcher fetches the page and its resources. validate, when set,
// is the SSRF guard applied to every URL before connecting (redirect
// targets are checked by the client's CheckRedirect).
type webpageFetcher struct {
	client   *http.Client
	validate func(ctx context.Context, raw string) error
}

func (f *webpageFetcher) get(ctx context.Context, rawURL, referer string) (*http.Response, error) {
	if err := validateWebpageURL(rawURL); err != nil {
		return nil, err
	}
	if f.validate != nil {
		if err := f.validate(ctx, rawURL); err != nil {
			return nil, err
		}
	}
	request, err := http.NewRequestWithContext(ctx, http.MethodGet, rawURL, nil)
	if err != nil {
		return nil, err
	}
	request.Header.Set("User-Agent", webpageUserAgent)
	request.Header.Set("Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8")
	request.Header.Set("Accept-Language", "ja,en;q=0.8")
	if referer != "" {
		request.Header.Set("Referer", referer)
	}
	return f.client.Do(request)
}

func runWebpageJob(ctx context.Context, job *WebpageJob, fetcher *webpageFetcher) {
	defer func() {
		if recovered := recover(); recovered != nil {
			job.update(func(j *WebpageJob) {
				j.Status = WebpageStatusError
				j.Error = fmt.Sprintf("%v", recovered)
			})
		}
	}()
	if err := executeWebpageJob(ctx, job, fetcher); err != nil {
		job.update(func(j *WebpageJob) {
			j.Status = WebpageStatusError
			j.Error = err.Error()
		})
		return
	}
	job.update(func(j *WebpageJob) { j.Status = WebpageStatusDone })
}

type webpageResource struct {
	url      string // absolute
	referer  string
	category string
	fileName string // assigned inside assets/
	isCSS    bool
	cssBody  []byte // set for stylesheets small enough to rewrite
	saved    bool
}

func executeWebpageJob(ctx context.Context, job *WebpageJob, fetcher *webpageFetcher) error {
	options := job.options
	if options.mode == "" { // jobs constructed directly in tests
		options, _ = (&WebpageRequest{}).resolveOptions()
	}
	pageURL, doc, title, err := fetchWebpageHTML(ctx, job.URL, fetcher)
	if err != nil {
		return err
	}

	baseURL := pageURL
	if base := findBaseHref(doc); base != "" {
		if resolved, ok := resolveWebpageRef(pageURL, base); ok {
			if parsed, parseErr := url.Parse(resolved); parseErr == nil {
				baseURL = parsed
			}
		}
	}

	// Resources are staged in a private temp folder and zipped into the
	// download directory at the end, so a failed job never leaves a
	// half-written zip behind.
	staging, err := os.MkdirTemp("", "tidespeed-site-*")
	if err != nil {
		return err
	}
	defer os.RemoveAll(staging)
	assetsDir := filepath.Join(staging, "assets")
	if err := os.Mkdir(assetsDir, 0o755); err != nil {
		return err
	}

	download := &webpageDownloader{
		ctx:       ctx,
		job:       job,
		fetcher:   fetcher,
		assetsDir: assetsDir,
		names:     newWebpageNameAllocator(),
		byURL:     map[string]*webpageResource{},
		options:   options,
	}
	keep := func(absolute, category string) bool {
		if options.exclude[category] {
			return false
		}
		if options.sameDomainOnly {
			if parsed, parseErr := url.Parse(absolute); parseErr != nil ||
				!strings.EqualFold(parsed.Host, pageURL.Host) {
				return false
			}
		}
		return true
	}

	var resources []*webpageResource
	if options.mode == WebpageModeFull {
		// Phase 1: references from the HTML itself (attributes, inline
		// styles and <style> elements). Excluded categories and, when
		// requested, external hosts are skipped silently: their
		// references stay absolute in the saved HTML and they do not
		// count towards the progress total.
		collector := newWebpageRefCollector(options.maxResources, keep)
		collectHTMLRefs(doc, baseURL, collector)
		resources = collector.resources(job.URL)
		job.update(func(j *WebpageJob) {
			j.Total = len(resources) + len(collector.over)
			for _, skipped := range collector.over {
				j.Failed = append(j.Failed, WebpageFailure{URL: skipped, Reason: "resource count limit exceeded"})
			}
		})
		for _, resource := range resources {
			download.byURL[resource.url] = resource
		}
		download.fetchAll(resources)

		// Phase 2: references inside downloaded stylesheets (@import
		// and url(), one level: stylesheets discovered here are saved
		// but not parsed again, so their own references stay absolute).
		var cssResources []*webpageResource
		seen := map[string]bool{}
		for _, resource := range resources {
			seen[resource.url] = true
		}
		for _, resource := range resources {
			if !resource.saved || resource.cssBody == nil {
				continue
			}
			cssBase, parseErr := url.Parse(resource.url)
			if parseErr != nil {
				continue
			}
			for _, ref := range extractCSSRefs(string(resource.cssBody)) {
				absolute, ok := resolveWebpageRef(cssBase, ref.url)
				if !ok || seen[absolute] {
					continue
				}
				seen[absolute] = true
				if !keep(absolute, ref.category) {
					continue
				}
				extra := &webpageResource{url: absolute, referer: resource.url, category: ref.category}
				cssResources = append(cssResources, extra)
				download.byURL[absolute] = extra
			}
		}
		if budget := options.maxResources - len(resources); len(cssResources) > budget {
			skipped := cssResources[max(budget, 0):]
			cssResources = cssResources[:max(budget, 0)]
			job.update(func(j *WebpageJob) {
				j.Total += len(skipped)
				for _, resource := range skipped {
					j.Failed = append(j.Failed, WebpageFailure{URL: resource.url, Reason: "resource count limit exceeded"})
				}
			})
		}
		if len(cssResources) > 0 {
			job.update(func(j *WebpageJob) { j.Total += len(cssResources) })
			download.fetchAll(cssResources)
			resources = append(resources, cssResources...)
		}
	}

	// Rewrite stylesheets now that their references are known, then the
	// HTML. Failed or excluded resources keep their absolute URL so the
	// saved page can still load them while online.
	for _, resource := range resources {
		if !resource.saved || resource.cssBody == nil {
			continue
		}
		cssBase, parseErr := url.Parse(resource.url)
		if parseErr != nil {
			continue
		}
		rewritten := rewriteCSSRefs(string(resource.cssBody), func(ref string) (string, bool) {
			absolute, ok := resolveWebpageRef(cssBase, ref)
			if !ok {
				return "", false
			}
			target := download.byURL[absolute]
			if target != nil && target.saved {
				// Stylesheets live in assets/ next to their references.
				return target.fileName, true
			}
			return absolute, true
		})
		target := filepath.Join(assetsDir, resource.fileName)
		if info, statErr := os.Lstat(target); statErr == nil && info.Mode().IsRegular() {
			// The file was created by this job inside its private
			// staging folder; rewriting it in place cannot follow a
			// planted symlink because Lstat just proved it is a
			// regular file.
			_ = os.WriteFile(target, []byte(rewritten), 0o644)
		}
	}

	rewriteHTMLRefs(doc, baseURL, func(absolute string) (string, bool) {
		target := download.byURL[absolute]
		if target != nil && target.saved {
			return "assets/" + target.fileName, true
		}
		return absolute, true
	})
	normalizeCharsetMeta(doc)

	var buffer bytes.Buffer
	buffer.WriteString("<!-- Saved from " + strings.ReplaceAll(pageURL.String(), "--", "-") + " -->\n")
	if err := html.Render(&buffer, doc); err != nil {
		return err
	}
	indexPath := filepath.Join(staging, "index.html")
	file, err := os.OpenFile(indexPath, os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0o644)
	if err != nil {
		return err
	}
	if _, err := file.Write(buffer.Bytes()); err != nil {
		file.Close()
		return err
	}
	if err := file.Close(); err != nil {
		return err
	}

	siteName := webpageSiteName(doc, title, pageURL, job.name)
	suffix := "_Full_save"
	if options.mode == WebpageModeHTML {
		suffix = "_HTML_only"
	}
	zipPath, err := writeWebpageZip(job.Dir, siteName+suffix+".zip", staging)
	if err != nil {
		return err
	}
	job.update(func(j *WebpageJob) {
		j.Dir = zipPath
		j.File = zipPath
	})
	return nil
}

// webpageSiteName picks the name used in the zip file name: an explicit
// override, then og:site_name, the application-name meta, the page
// title, and finally the host name.
func webpageSiteName(doc *html.Node, title string, pageURL *url.URL, override string) string {
	meta := map[string]string{}
	walkHTML(doc, func(node *html.Node) {
		if node.Type != html.ElementNode || node.Data != "meta" {
			return
		}
		content := strings.TrimSpace(getAttr(node, "content"))
		if content == "" {
			return
		}
		if property := strings.ToLower(getAttr(node, "property")); property != "" {
			meta[property] = content
		}
		if name := strings.ToLower(getAttr(node, "name")); name != "" {
			meta[name] = content
		}
	})
	for _, candidate := range []string{override, meta["og:site_name"], meta["application-name"], title, pageURL.Hostname()} {
		name := sanitizePathElement(strings.Join(strings.Fields(candidate), " "))
		name = strings.Trim(name, ". ")
		if name != "" {
			if webpageReservedNames[strings.ToLower(name)] {
				name = "_" + name
			}
			return truncateRunes(name, 60)
		}
	}
	return "webpage"
}

// writeWebpageZip zips the staging folder (index.html plus assets/)
// into dir under zipName, or a numbered variant when taken. The zip is
// created with O_EXCL, so an existing file, folder or symlink of that
// name is never overwritten or followed, and a partial zip is removed
// on failure.
func writeWebpageZip(dir, zipName, staging string) (string, error) {
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return "", err
	}
	resolvedDir, err := resolveDownloadPath(dir)
	if err != nil {
		return "", err
	}
	stem := strings.TrimSuffix(zipName, ".zip")
	for i := 1; i <= 1000; i++ {
		candidateName := zipName
		if i > 1 {
			candidateName = fmt.Sprintf("%s (%d).zip", stem, i)
		}
		if candidateName != filepath.Base(candidateName) {
			return "", errors.New("refusing to write the zip outside the download directory")
		}
		candidate := filepath.Join(resolvedDir, candidateName)
		file, err := os.OpenFile(candidate, os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0o644)
		if errors.Is(err, os.ErrExist) {
			continue
		}
		if err != nil {
			return "", err
		}
		if err := fillWebpageZip(file, staging); err != nil {
			file.Close()
			os.Remove(candidate)
			return "", err
		}
		if err := file.Close(); err != nil {
			os.Remove(candidate)
			return "", err
		}
		return candidate, nil
	}
	return "", errors.New("could not find a free zip file name for the page")
}

func fillWebpageZip(file *os.File, staging string) error {
	writer := zip.NewWriter(file)
	add := func(archiveName, diskPath string) error {
		header := &zip.FileHeader{Name: archiveName, Method: zip.Deflate}
		entry, err := writer.CreateHeader(header)
		if err != nil {
			return err
		}
		source, err := os.Open(diskPath)
		if err != nil {
			return err
		}
		defer source.Close()
		_, err = io.Copy(entry, source)
		return err
	}
	if err := add("index.html", filepath.Join(staging, "index.html")); err != nil {
		return err
	}
	assetsDir := filepath.Join(staging, "assets")
	entries, err := os.ReadDir(assetsDir)
	if err != nil {
		return err
	}
	names := make([]string, 0, len(entries))
	for _, entry := range entries {
		if entry.Type().IsRegular() {
			names = append(names, entry.Name())
		}
	}
	sort.Strings(names)
	for _, name := range names {
		if err := add("assets/"+name, filepath.Join(assetsDir, name)); err != nil {
			return err
		}
	}
	return writer.Close()
}

func fetchWebpageHTML(ctx context.Context, rawURL string, fetcher *webpageFetcher) (*url.URL, *html.Node, string, error) {
	response, err := fetcher.get(ctx, rawURL, "")
	if err != nil {
		return nil, nil, "", fmt.Errorf("could not fetch the page: %w", err)
	}
	defer response.Body.Close()
	if response.StatusCode < 200 || response.StatusCode >= 300 {
		return nil, nil, "", fmt.Errorf("could not fetch the page: HTTP %d", response.StatusCode)
	}
	finalURL := response.Request.URL
	contentType := response.Header.Get("Content-Type")
	mediaType, _, _ := mime.ParseMediaType(contentType)
	body, err := io.ReadAll(io.LimitReader(response.Body, webpageMaxHTMLBytes+1))
	if err != nil {
		return nil, nil, "", fmt.Errorf("could not read the page: %w", err)
	}
	if int64(len(body)) > webpageMaxHTMLBytes {
		return nil, nil, "", errors.New("the page HTML exceeds the size limit")
	}
	if mediaType != "text/html" && mediaType != "application/xhtml+xml" && !looksLikeHTML(body) {
		if mediaType == "" {
			mediaType = "unknown"
		}
		return nil, nil, "", fmt.Errorf("the URL did not return an HTML page (content type: %s)", mediaType)
	}
	reader, err := charset.NewReader(bytes.NewReader(body), contentType)
	if err != nil {
		reader = bytes.NewReader(body)
	}
	doc, err := html.Parse(reader)
	if err != nil {
		return nil, nil, "", fmt.Errorf("could not parse the page HTML: %w", err)
	}
	return finalURL, doc, webpageTitle(doc), nil
}

func looksLikeHTML(body []byte) bool {
	trimmed := strings.TrimSpace(string(body[:min(len(body), 1024)]))
	lower := strings.ToLower(trimmed)
	return strings.HasPrefix(lower, "<!doctype html") || strings.HasPrefix(lower, "<html") ||
		strings.Contains(lower, "<head") || strings.Contains(lower, "<body")
}

func webpageTitle(doc *html.Node) string {
	var title string
	walkHTML(doc, func(node *html.Node) {
		if title == "" && node.Type == html.ElementNode && node.Data == "title" {
			title = strings.Join(strings.Fields(nodeText(node)), " ")
		}
	})
	return title
}

func nodeText(node *html.Node) string {
	var builder strings.Builder
	// Iterative: a hostile page can nest elements deeply enough to
	// overflow a recursive walk.
	stack := []*html.Node{node}
	for len(stack) > 0 {
		current := stack[len(stack)-1]
		stack = stack[:len(stack)-1]
		if current.Type == html.TextNode {
			builder.WriteString(current.Data)
		}
		for child := current.LastChild; child != nil; child = child.PrevSibling {
			stack = append(stack, child)
		}
	}
	return builder.String()
}

func findBaseHref(doc *html.Node) string {
	href := ""
	walkHTML(doc, func(node *html.Node) {
		if href == "" && node.Type == html.ElementNode && node.Data == "base" {
			href = getAttr(node, "href")
		}
	})
	return href
}

// walkHTML visits node and its descendants in document order. It is
// iterative so deeply nested hostile markup cannot overflow the stack.
func walkHTML(node *html.Node, visit func(*html.Node)) {
	stack := []*html.Node{node}
	for len(stack) > 0 {
		current := stack[len(stack)-1]
		stack = stack[:len(stack)-1]
		visit(current)
		for child := current.LastChild; child != nil; child = child.PrevSibling {
			stack = append(stack, child)
		}
	}
}

func getAttr(node *html.Node, key string) string {
	for _, attr := range node.Attr {
		if attr.Key == key {
			return attr.Val
		}
	}
	return ""
}

func setAttr(node *html.Node, key, value string) {
	for i := range node.Attr {
		if node.Attr[i].Key == key {
			node.Attr[i].Val = value
			return
		}
	}
	node.Attr = append(node.Attr, html.Attribute{Key: key, Val: value})
}

// resolveWebpageRef resolves a reference against base. It reports false
// for references that must never be downloaded: empty, fragment-only,
// data:, javascript:, blob:, mailto: and every other non-http(s)
// scheme, and URLs with embedded credentials.
func resolveWebpageRef(base *url.URL, ref string) (string, bool) {
	ref = strings.TrimSpace(ref)
	if ref == "" || strings.HasPrefix(ref, "#") {
		return "", false
	}
	parsed, err := url.Parse(ref)
	if err != nil {
		return "", false
	}
	if parsed.Scheme != "" && parsed.Scheme != "http" && parsed.Scheme != "https" {
		return "", false
	}
	absolute := base.ResolveReference(parsed)
	if (absolute.Scheme != "http" && absolute.Scheme != "https") || absolute.Host == "" || absolute.User != nil {
		return "", false
	}
	absolute.Fragment = ""
	absolute.RawFragment = ""
	return absolute.String(), true
}

type webpageRefCollector struct {
	seen       map[string]bool
	order      []string
	categories map[string]string
	over       []string // beyond the resource cap, reported as failures
	limit      int
	keep       func(absolute, category string) bool
}

func newWebpageRefCollector(limit int, keep func(absolute, category string) bool) *webpageRefCollector {
	return &webpageRefCollector{seen: map[string]bool{}, categories: map[string]string{}, limit: limit, keep: keep}
}

func (c *webpageRefCollector) add(absolute, category string) {
	if c.seen[absolute] {
		return
	}
	// Excluded references neither count towards the cap nor mark the
	// URL as seen: the same URL may appear again under a category
	// that is kept.
	if c.keep != nil && !c.keep(absolute, category) {
		return
	}
	c.seen[absolute] = true
	c.categories[absolute] = category
	if len(c.order) >= c.limit {
		c.over = append(c.over, absolute)
		return
	}
	c.order = append(c.order, absolute)
}

func (c *webpageRefCollector) resources(referer string) []*webpageResource {
	resources := make([]*webpageResource, 0, len(c.order))
	for _, absolute := range c.order {
		resources = append(resources, &webpageResource{url: absolute, referer: referer, category: c.categories[absolute]})
	}
	return resources
}

// webpageCategoryForElement classifies a resource reference for the
// exclude options.
func webpageCategoryForElement(node *html.Node, attr string) string {
	switch node.Data {
	case "script":
		return WebpageCategoryScripts
	case "img", "input":
		return WebpageCategoryImages
	case "video", "audio", "track":
		if attr == "poster" {
			return WebpageCategoryImages
		}
		return WebpageCategoryMedia
	case "iframe", "embed", "object":
		return WebpageCategoryFrames
	case "source":
		mediaType := strings.ToLower(getAttr(node, "type"))
		switch {
		case strings.HasPrefix(mediaType, "image/"):
			return WebpageCategoryImages
		case strings.HasPrefix(mediaType, "video/"), strings.HasPrefix(mediaType, "audio/"):
			return WebpageCategoryMedia
		}
		return webpageCategoryForURL(getAttr(node, "src"))
	case "link":
		rel := strings.ToLower(getAttr(node, "rel"))
		switch {
		case strings.Contains(rel, "stylesheet"):
			return WebpageCategoryStyles
		case strings.Contains(rel, "icon"):
			return WebpageCategoryImages
		case strings.Contains(rel, "preload"), strings.Contains(rel, "modulepreload"):
			switch strings.ToLower(getAttr(node, "as")) {
			case "font":
				return WebpageCategoryFonts
			case "image":
				return WebpageCategoryImages
			case "style":
				return WebpageCategoryStyles
			case "script":
				return WebpageCategoryScripts
			case "video", "audio", "track":
				return WebpageCategoryMedia
			}
			return webpageCategoryForURL(getAttr(node, "href"))
		}
		return WebpageCategoryOther
	}
	return WebpageCategoryOther
}

// webpageCategoryForURL classifies by file extension, for CSS
// references and elements without a type hint.
func webpageCategoryForURL(raw string) string {
	ext := strings.ToLower(path.Ext(urlPath(raw)))
	switch ext {
	case ".css":
		return WebpageCategoryStyles
	case ".js", ".mjs":
		return WebpageCategoryScripts
	case ".png", ".jpg", ".jpeg", ".gif", ".webp", ".svg", ".avif", ".ico", ".bmp":
		return WebpageCategoryImages
	case ".woff2", ".woff", ".ttf", ".otf", ".eot":
		return WebpageCategoryFonts
	case ".mp4", ".webm", ".mov", ".mp3", ".ogg", ".wav", ".m4a", ".flac", ".vtt":
		return WebpageCategoryMedia
	case ".html", ".htm":
		return WebpageCategoryFrames
	}
	return WebpageCategoryOther
}

// webpageResourceAttrs lists the element/attribute pairs whose values
// are downloadable resources. Anchors are deliberately absent: links to
// other pages are made absolute instead of downloaded.
var webpageResourceAttrs = map[string][]string{
	"link":   {"href"},
	"script": {"src"},
	"img":    {"src"},
	"source": {"src"},
	"video":  {"src", "poster"},
	"audio":  {"src"},
	"track":  {"src"},
	"embed":  {"src"},
	"object": {"data"},
	"input":  {"src"},
	"iframe": {"src"},
}

var webpageSkippedLinkRels = map[string]bool{
	"canonical": true, "alternate": true, "preconnect": true,
	"dns-prefetch": true, "prefetch": true, "prerender": true,
	"author": true, "help": true, "license": true, "next": true,
	"prev": true, "search": true,
}

func isSkippedLink(node *html.Node) bool {
	for _, rel := range strings.Fields(strings.ToLower(getAttr(node, "rel"))) {
		if webpageSkippedLinkRels[rel] {
			return true
		}
	}
	return false
}

func collectHTMLRefs(doc *html.Node, base *url.URL, collector *webpageRefCollector) {
	walkHTML(doc, func(node *html.Node) {
		if node.Type != html.ElementNode {
			return
		}
		if node.Data == "link" && isSkippedLink(node) {
			// still fall through for style attributes below
		} else {
			for _, attr := range webpageResourceAttrs[node.Data] {
				if absolute, ok := resolveWebpageRef(base, getAttr(node, attr)); ok {
					collector.add(absolute, webpageCategoryForElement(node, attr))
				}
			}
		}
		if node.Data == "img" || node.Data == "source" {
			category := WebpageCategoryImages
			if node.Data == "source" {
				category = webpageCategoryForElement(node, "src")
			}
			for _, candidate := range parseSrcset(getAttr(node, "srcset")) {
				if absolute, ok := resolveWebpageRef(base, candidate.url); ok {
					collector.add(absolute, category)
				}
			}
		}
		if style := getAttr(node, "style"); style != "" {
			for _, ref := range extractCSSRefs(style) {
				if absolute, ok := resolveWebpageRef(base, ref.url); ok {
					collector.add(absolute, ref.category)
				}
			}
		}
		if node.Data == "style" {
			for _, ref := range extractCSSRefs(nodeText(node)) {
				if absolute, ok := resolveWebpageRef(base, ref.url); ok {
					collector.add(absolute, ref.category)
				}
			}
		}
	})
}

// rewriteHTMLRefs rewrites resource references through mapRef (absolute
// URL in, replacement out), makes page links absolute, drops <base> and
// rewrites inline CSS.
func rewriteHTMLRefs(doc *html.Node, base *url.URL, mapRef func(absolute string) (string, bool)) {
	var bases []*html.Node
	walkHTML(doc, func(node *html.Node) {
		if node.Type != html.ElementNode {
			return
		}
		switch node.Data {
		case "base":
			bases = append(bases, node)
			return
		case "a", "area":
			if absolute, ok := resolveWebpageRef(base, getAttr(node, "href")); ok {
				setAttr(node, "href", absolute)
			}
		case "form":
			if absolute, ok := resolveWebpageRef(base, getAttr(node, "action")); ok {
				setAttr(node, "action", absolute)
			}
		}
		if !(node.Data == "link" && isSkippedLink(node)) {
			for _, attr := range webpageResourceAttrs[node.Data] {
				if absolute, ok := resolveWebpageRef(base, getAttr(node, attr)); ok {
					if replacement, mapped := mapRef(absolute); mapped {
						setAttr(node, attr, replacement)
					}
				}
			}
		}
		if node.Data == "img" || node.Data == "source" {
			if srcset := getAttr(node, "srcset"); srcset != "" {
				candidates := parseSrcset(srcset)
				parts := make([]string, 0, len(candidates))
				for _, candidate := range candidates {
					value := candidate.url
					if absolute, ok := resolveWebpageRef(base, candidate.url); ok {
						if replacement, mapped := mapRef(absolute); mapped {
							value = replacement
						}
					}
					if candidate.descriptor != "" {
						value += " " + candidate.descriptor
					}
					parts = append(parts, value)
				}
				setAttr(node, "srcset", strings.Join(parts, ", "))
			}
		}
		if style := getAttr(node, "style"); style != "" {
			setAttr(node, "style", rewriteCSSRefs(style, func(ref string) (string, bool) {
				absolute, ok := resolveWebpageRef(base, ref)
				if !ok {
					return "", false
				}
				return mapRef(absolute)
			}))
		}
		if node.Data == "style" {
			for child := node.FirstChild; child != nil; child = child.NextSibling {
				if child.Type == html.TextNode {
					child.Data = rewriteCSSRefs(child.Data, func(ref string) (string, bool) {
						absolute, ok := resolveWebpageRef(base, ref)
						if !ok {
							return "", false
						}
						return mapRef(absolute)
					})
				}
			}
		}
	})
	for _, baseNode := range bases {
		if baseNode.Parent != nil {
			baseNode.Parent.RemoveChild(baseNode)
		}
	}
}

func normalizeCharsetMeta(doc *html.Node) {
	var head *html.Node
	found := false
	walkHTML(doc, func(node *html.Node) {
		if node.Type != html.ElementNode {
			return
		}
		if node.Data == "head" && head == nil {
			head = node
		}
		if node.Data == "meta" {
			if getAttr(node, "charset") != "" {
				setAttr(node, "charset", "utf-8")
				found = true
			}
			if strings.EqualFold(getAttr(node, "http-equiv"), "content-type") {
				setAttr(node, "content", "text/html; charset=utf-8")
				found = true
			}
		}
	})
	if !found && head != nil {
		meta := &html.Node{Type: html.ElementNode, Data: "meta", Attr: []html.Attribute{{Key: "charset", Val: "utf-8"}}}
		if head.FirstChild != nil {
			head.InsertBefore(meta, head.FirstChild)
		} else {
			head.AppendChild(meta)
		}
	}
}

type srcsetCandidate struct {
	url        string
	descriptor string
}

// parseSrcset splits a srcset attribute following the HTML
// algorithm: a candidate URL runs until whitespace (so commas inside
// a URL, including data: URIs, stay intact), a trailing comma means
// "no descriptor", otherwise the descriptor runs until the next comma.
func parseSrcset(srcset string) []srcsetCandidate {
	var candidates []srcsetCandidate
	rest := srcset
	for {
		rest = strings.TrimLeft(rest, " \t\n\r,")
		if rest == "" {
			break
		}
		rawURL := rest
		if idx := strings.IndexAny(rest, " \t\n\r"); idx >= 0 {
			rawURL, rest = rest[:idx], rest[idx:]
		} else {
			rest = ""
		}
		if strings.HasSuffix(rawURL, ",") {
			rawURL = strings.TrimRight(rawURL, ",")
			if rawURL != "" {
				candidates = append(candidates, srcsetCandidate{url: rawURL})
			}
			continue
		}
		descriptor := ""
		rest = strings.TrimLeft(rest, " \t\n\r")
		if rest != "" && !strings.HasPrefix(rest, ",") {
			if idx := strings.Index(rest, ","); idx >= 0 {
				descriptor, rest = strings.TrimSpace(rest[:idx]), rest[idx:]
			} else {
				descriptor, rest = strings.TrimSpace(rest), ""
			}
		}
		if rawURL != "" {
			candidates = append(candidates, srcsetCandidate{url: rawURL, descriptor: descriptor})
		}
	}
	return candidates
}

var (
	cssURLPattern    = regexp.MustCompile(`(?i)url\(\s*(?:"([^"]*)"|'([^']*)'|([^)]*?))\s*\)`)
	cssImportPattern = regexp.MustCompile(`(?i)@import\s+(?:"([^"]*)"|'([^']*)')`)
)

type cssRef struct {
	url      string
	category string
}

func extractCSSRefs(css string) []cssRef {
	var refs []cssRef
	for _, match := range cssURLPattern.FindAllStringSubmatch(css, -1) {
		ref := firstNonEmpty(match[1], match[2], match[3])
		refs = append(refs, cssRef{url: ref, category: webpageCategoryForURL(ref)})
	}
	for _, match := range cssImportPattern.FindAllStringSubmatch(css, -1) {
		refs = append(refs, cssRef{url: firstNonEmpty(match[1], match[2]), category: WebpageCategoryStyles})
	}
	return refs
}

// rewriteCSSRefs replaces url(...) and @import "..." targets through
// mapRef; unmapped references are left untouched.
func rewriteCSSRefs(css string, mapRef func(ref string) (string, bool)) string {
	css = cssURLPattern.ReplaceAllStringFunc(css, func(match string) string {
		groups := cssURLPattern.FindStringSubmatch(match)
		ref := firstNonEmpty(groups[1], groups[2], groups[3])
		if replacement, ok := mapRef(strings.TrimSpace(ref)); ok {
			return `url("` + strings.ReplaceAll(replacement, `"`, `%22`) + `")`
		}
		return match
	})
	css = cssImportPattern.ReplaceAllStringFunc(css, func(match string) string {
		groups := cssImportPattern.FindStringSubmatch(match)
		ref := firstNonEmpty(groups[1], groups[2])
		if replacement, ok := mapRef(strings.TrimSpace(ref)); ok {
			return `@import "` + strings.ReplaceAll(replacement, `"`, `%22`) + `"`
		}
		return match
	})
	return css
}

func firstNonEmpty(values ...string) string {
	for _, value := range values {
		if value != "" {
			return value
		}
	}
	return ""
}

// webpageDownloader downloads resources into assets/ with bounded
// concurrency and a shared byte budget.
type webpageDownloader struct {
	ctx       context.Context
	job       *WebpageJob
	fetcher   *webpageFetcher
	assetsDir string
	names     *webpageNameAllocator
	byURL     map[string]*webpageResource
	options   webpageOptions
	usedBytes atomic.Int64
}

func (d *webpageDownloader) fetchAll(resources []*webpageResource) {
	semaphore := make(chan struct{}, d.options.concurrency)
	var wait sync.WaitGroup
	for _, resource := range resources {
		wait.Add(1)
		go func(resource *webpageResource) {
			defer wait.Done()
			semaphore <- struct{}{}
			defer func() { <-semaphore }()
			if err := d.fetchOne(resource); err != nil {
				d.job.update(func(j *WebpageJob) {
					j.Failed = append(j.Failed, WebpageFailure{URL: resource.url, Reason: err.Error()})
					sort.Slice(j.Failed, func(a, b int) bool { return j.Failed[a].URL < j.Failed[b].URL })
				})
				return
			}
			d.job.update(func(j *WebpageJob) { j.Completed++ })
		}(resource)
	}
	wait.Wait()
}

func (d *webpageDownloader) fetchOne(resource *webpageResource) error {
	response, err := d.fetcher.get(d.ctx, resource.url, resource.referer)
	if err != nil {
		return err
	}
	defer response.Body.Close()
	if response.StatusCode < 200 || response.StatusCode >= 300 {
		return fmt.Errorf("HTTP %d", response.StatusCode)
	}
	if response.ContentLength > d.options.maxResourceBytes {
		return errors.New("resource exceeds the per-file size limit")
	}
	// Fail fast when the declared length already busts the total
	// budget; the writer then accounts actual bytes as they arrive,
	// so parallel workers cannot race past the cap together and a
	// lying Content-Length (or gzip expansion) is still bounded.
	if response.ContentLength > 0 && d.usedBytes.Load()+response.ContentLength > d.options.maxTotalBytes {
		return errors.New("page exceeds the total size limit")
	}
	mediaType, _, _ := mime.ParseMediaType(response.Header.Get("Content-Type"))
	resource.isCSS = mediaType == "text/css" || strings.HasSuffix(strings.ToLower(urlPath(resource.url)), ".css")

	name := d.names.allocate(webpageResourceFileName(resource.url, mediaType))
	target := filepath.Join(d.assetsDir, name)
	if !isPathWithinDir(d.assetsDir, target) {
		return errors.New("refusing to write outside the page folder")
	}
	file, err := os.OpenFile(target, os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0o644)
	if err != nil {
		return err
	}
	writer := &webpageBudgetWriter{file: file, downloader: d}
	written, copyErr := io.Copy(writer, io.LimitReader(response.Body, d.options.maxResourceBytes+1))
	closeErr := file.Close()
	if copyErr == nil {
		copyErr = closeErr
	}
	if copyErr != nil {
		os.Remove(target)
		d.usedBytes.Add(-writer.accounted)
		if errors.Is(copyErr, errWebpageTotalLimit) {
			return errors.New("page exceeds the total size limit")
		}
		return copyErr
	}
	if written > d.options.maxResourceBytes {
		os.Remove(target)
		d.usedBytes.Add(-writer.accounted)
		return errors.New("resource exceeds the per-file size limit")
	}
	resource.fileName = name
	resource.saved = true
	if resource.isCSS && written <= webpageMaxCSSBytes {
		if body, readErr := os.ReadFile(target); readErr == nil {
			resource.cssBody = body
		}
	}
	return nil
}

var errWebpageTotalLimit = errors.New("webpage total size limit")

// webpageBudgetWriter accounts bytes against the job's total budget
// as they are written. The check is an atomic add, so parallel
// workers share one hard cap; accounted tracks what this writer added
// so a failed resource can release its share.
type webpageBudgetWriter struct {
	file       *os.File
	downloader *webpageDownloader
	accounted  int64
}

func (w *webpageBudgetWriter) Write(p []byte) (int, error) {
	if w.downloader.usedBytes.Add(int64(len(p))) > w.downloader.options.maxTotalBytes {
		w.downloader.usedBytes.Add(-int64(len(p)))
		return 0, errWebpageTotalLimit
	}
	w.accounted += int64(len(p))
	written, err := w.file.Write(p)
	if written < len(p) {
		// Only the bytes that reached disk stay in the budget.
		over := int64(len(p) - written)
		w.downloader.usedBytes.Add(-over)
		w.accounted -= over
	}
	return written, err
}

func urlPath(raw string) string {
	parsed, err := url.Parse(raw)
	if err != nil {
		return ""
	}
	return parsed.Path
}

// webpageNameAllocator hands out collision-free file names inside
// assets/. Comparison is case-insensitive so names stay unique on
// Windows and macOS file systems too.
type webpageNameAllocator struct {
	mu   sync.Mutex
	used map[string]bool
}

func newWebpageNameAllocator() *webpageNameAllocator {
	return &webpageNameAllocator{used: map[string]bool{}}
}

func (a *webpageNameAllocator) allocate(desired string) string {
	a.mu.Lock()
	defer a.mu.Unlock()
	candidate := desired
	ext := path.Ext(desired)
	stem := strings.TrimSuffix(desired, ext)
	for i := 2; a.used[strings.ToLower(candidate)]; i++ {
		candidate = fmt.Sprintf("%s-%d%s", stem, i, ext)
	}
	a.used[strings.ToLower(candidate)] = true
	return candidate
}

var webpageReservedNames = map[string]bool{
	"con": true, "prn": true, "aux": true, "nul": true,
	"com1": true, "com2": true, "com3": true, "com4": true, "com5": true,
	"com6": true, "com7": true, "com8": true, "com9": true,
	"lpt1": true, "lpt2": true, "lpt3": true, "lpt4": true, "lpt5": true,
	"lpt6": true, "lpt7": true, "lpt8": true, "lpt9": true,
}

func webpageResourceFileName(rawURL, mediaType string) string {
	name := ""
	if parsed, err := url.Parse(rawURL); err == nil {
		name = path.Base(parsed.Path)
		if unescaped, unescapeErr := url.PathUnescape(name); unescapeErr == nil {
			name = unescaped
		}
	}
	name = sanitizePathElement(name)
	if name == "" || name == "." || name == "/" {
		name = "resource"
	}
	if path.Ext(name) == "" {
		if ext := webpageExtensionForMediaType(mediaType); ext != "" {
			name += ext
		}
	}
	stem := strings.TrimSuffix(name, path.Ext(name))
	if webpageReservedNames[strings.ToLower(stem)] {
		name = "_" + name
	}
	return truncateRunes(name, 100)
}

func webpageExtensionForMediaType(mediaType string) string {
	switch mediaType {
	case "text/css":
		return ".css"
	case "text/javascript", "application/javascript", "application/x-javascript":
		return ".js"
	case "text/html":
		return ".html"
	case "image/png":
		return ".png"
	case "image/jpeg":
		return ".jpg"
	case "image/gif":
		return ".gif"
	case "image/webp":
		return ".webp"
	case "image/svg+xml":
		return ".svg"
	case "image/avif":
		return ".avif"
	case "image/x-icon", "image/vnd.microsoft.icon":
		return ".ico"
	case "font/woff2":
		return ".woff2"
	case "font/woff":
		return ".woff"
	case "font/ttf":
		return ".ttf"
	case "application/json":
		return ".json"
	case "video/mp4":
		return ".mp4"
	case "video/webm":
		return ".webm"
	case "audio/mpeg":
		return ".mp3"
	case "audio/ogg":
		return ".ogg"
	}
	if extensions, err := mime.ExtensionsByType(mediaType); err == nil && len(extensions) > 0 {
		return extensions[0]
	}
	return ""
}

func truncateRunes(value string, max int) string {
	if utf8.RuneCountInString(value) <= max && len(value) <= 200 {
		return value
	}
	ext := path.Ext(value)
	if ext == value || len(ext) > 20 {
		ext = ""
	}
	stem := []rune(strings.TrimSuffix(value, ext))
	keep := max - utf8.RuneCountInString(ext)
	if keep < 1 {
		keep = 1
	}
	if len(stem) > keep {
		stem = stem[:keep]
	}
	result := strings.TrimSpace(string(stem)) + ext
	// Some file systems limit names to 255 bytes, not characters.
	for len(result) > 200 && len(stem) > 1 {
		stem = stem[:len(stem)-1]
		result = strings.TrimSpace(string(stem)) + ext
	}
	return result
}
