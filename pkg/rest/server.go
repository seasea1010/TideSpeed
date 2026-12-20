package rest

import (
	"crypto/subtle"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"path"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"

	goapi "github.com/GopeedLab/gopeed/pkg/api"
	"github.com/GopeedLab/gopeed/pkg/base"
	"github.com/GopeedLab/gopeed/pkg/download"
	"github.com/GopeedLab/gopeed/pkg/mcpserver"
	"github.com/GopeedLab/gopeed/pkg/rest/model"
	"github.com/GopeedLab/gopeed/pkg/util"
	"github.com/gorilla/mux"
	"github.com/pkg/errors"
)

var (
	runtimeMu sync.RWMutex

	Downloader *download.Downloader
	APIService *goapi.Service
)

func Start(startCfg *model.StartConfig) (port int, err error) {
	runtimeMu.Lock()
	defer runtimeMu.Unlock()

	// avoid repeat start
	if APIService != nil {
		return apiServer.runningPort, nil
	}
	if startCfg == nil {
		startCfg = &model.StartConfig{}
	}
	startCfg.Init()
	if err = startCfg.Validate(); err != nil {
		return 0, err
	}
	if err = initializeCore(startCfg); err != nil {
		return 0, err
	}
	if startCfg.NativeMode {
		storedConfig, configErr := Downloader.GetConfig()
		if configErr != nil {
			return 0, configErr
		}
		apiConfig := storedConfig.API
		if apiConfig == nil {
			apiConfig = (&base.APIServerConfig{}).Init()
		} else {
			apiConfig.Init()
		}
		startCfg.ApiEnable = &apiConfig.Enable
		startCfg.MCPEnable = apiConfig.MCPEnable
		startCfg.Network = apiConfig.Network
		startCfg.Address = apiConfig.Address
		startCfg.ApiToken = apiConfig.Token
	}
	if err := Downloader.ContinueOnStartup(); err != nil {
		Downloader.Logger.Warn().Err(err).Msg("auto-start tasks failed")
	}
	if !startCfg.APIEnabled() {
		return 0, nil
	}
	config := &base.APIServerConfig{
		Enable:    true,
		MCPEnable: startCfg.MCPEnable,
		Network:   startCfg.Network,
		Address:   startCfg.Address,
		Token:     startCfg.ApiToken,
	}
	port, startErr := apiServer.startWithConfigLocked(startCfg, config)
	if startErr != nil && startCfg.NativeMode {
		Downloader.Logger.Error().Err(startErr).Msg("optional API server failed to start")
		return 0, nil
	}
	return port, startErr
}

func Stop() {
	runtimeMu.Lock()
	defer runtimeMu.Unlock()
	if err := apiServer.stopLocked(); err != nil && Downloader != nil {
		Downloader.Logger.Warn().Err(err).Msg("shutdown server failed")
	}
	if APIService != nil {
		APIService.SubscribeTaskEvents(0, nil)
	}
	if Downloader != nil {
		if err := Downloader.Close(); err != nil {
			Downloader.Logger.Warn().Err(err).Msg("close downloader failed")
		}
	}
	APIService = nil
	apiServer = &apiServerManager{}
}

func BuildServer(startCfg *model.StartConfig) (*http.Server, net.Listener, error) {
	return buildServer(startCfg, true)
}

func buildServer(startCfg *model.StartConfig, continueOnStartup bool) (*http.Server, net.Listener, error) {
	if startCfg == nil {
		startCfg = &model.StartConfig{}
	}
	startCfg.Init()
	if err := startCfg.Validate(); err != nil {
		return nil, nil, err
	}

	if err := initializeCore(startCfg); err != nil {
		return nil, nil, err
	}

	if startCfg.Network == "unix" {
		util.SafeRemove(startCfg.Address)
	}

	listener, err := net.Listen(startCfg.Network, startCfg.Address)
	if err != nil {
		return nil, nil, err
	}
	if continueOnStartup {
		if err := Downloader.ContinueOnStartup(); err != nil {
			Downloader.Logger.Warn().Err(err).Msg("auto-start tasks failed")
		}
	}

	var r = mux.NewRouter()
	for _, route := range APIService.RouteSpecs() {
		route := route
		r.Methods(route.Method).Path(route.Pattern).HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			body, err := io.ReadAll(r.Body)
			if err != nil {
				writeBodyReadError(w, err)
				return
			}
			response := route.Handler(&goapi.Context{
				Method:     r.Method,
				Path:       r.URL.Path,
				Query:      r.URL.Query(),
				Body:       body,
				Headers:    r.Header,
				PathParams: mux.Vars(r),
			})
			WriteStatusJson(w, response.StatusCode, response.Body)
		})
	}
	if startCfg.MCPEnable {
		r.Path("/mcp").Handler(mcpserver.NewHandler(Downloader))
	} else {
		r.Path("/mcp").Handler(http.NotFoundHandler())
	}
	// Reserve the endpoint namespace so the web UI catch-all cannot serve it.
	r.PathPrefix("/mcp/").Handler(http.NotFoundHandler())

	enableApiToken := startCfg.ApiToken != ""
	enableWebAuth := startCfg.WebEnable && startCfg.WebAuth != nil
	var webSessions *webSessionStore
	var loginAttempts *loginLimiter
	if enableWebAuth {
		webSessions = newWebSessionStore()
		loginAttempts = newLoginLimiter()
	}
	if enableWebAuth {
		r.Methods(http.MethodPost).Path("/api/web/login").HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			client := clientAddress(r)
			if retryAfter, locked := loginAttempts.retryAfter(client); locked {
				writeLoginLocked(w, retryAfter)
				return
			}
			var loginReq model.WebAuth
			if !ReadJson(r, w, &loginReq) {
				// Malformed bodies count as failures too, so the
				// limiter cannot be bypassed by sending garbage.
				loginAttempts.recordFailure(client)
				return
			}
			if !webAuthCredentialsMatch(&loginReq, startCfg.WebAuth) {
				if retryAfter, locked := loginAttempts.recordFailure(client); locked {
					writeLoginLocked(w, retryAfter)
					return
				}
				WriteStatusJson(w, http.StatusUnauthorized, model.NewErrorResult("unauthorized", model.CodeUnauthorized))
				return
			}
			loginAttempts.recordSuccess(client)
			sessionID, expiresAt, err := webSessions.create()
			if err != nil {
				WriteJson(w, model.NewErrorResult(err.Error()))
				return
			}
			http.SetCookie(w, &http.Cookie{
				Name:     webAuthCookieName,
				Value:    sessionID,
				Path:     "/",
				MaxAge:   int(webAuthSessionTTL.Seconds()),
				Expires:  expiresAt,
				HttpOnly: true,
				Secure:   requestUsesHTTPS(r),
				SameSite: http.SameSiteLaxMode,
			})
			WriteJson(w, model.NewNilResult())
		})
		// Logout invalidates the session server-side and clears the
		// cookie. It is exempt from the auth middleware below so an
		// already-expired cookie can still be cleared; it only ever
		// deletes the session named by the caller's own cookie.
		r.Methods(http.MethodPost).Path("/api/web/logout").HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if cookie, err := r.Cookie(webAuthCookieName); err == nil {
				webSessions.delete(cookie.Value)
			}
			http.SetCookie(w, &http.Cookie{
				Name:     webAuthCookieName,
				Value:    "",
				Path:     "/",
				MaxAge:   -1,
				Expires:  time.Unix(0, 0),
				HttpOnly: true,
				Secure:   requestUsesHTTPS(r),
				SameSite: http.SameSiteLaxMode,
			})
			WriteJson(w, model.NewNilResult())
		})
	}
	// Reserve the API namespace before the web file handler, including unknown
	// endpoints and unsupported methods on otherwise known API paths.
	r.Path("/api").Handler(http.NotFoundHandler())
	r.PathPrefix("/api/").Handler(http.NotFoundHandler())
	if startCfg.WebEnable {
		r.PathPrefix("/fs/tasks").Handler(webFileHandler(new(taskFileSystem)))
		r.PathPrefix("/fs/extensions").Handler(webFileHandler(new(extensionFileSystem)))
		r.PathPrefix("/").Handler(newWebAssetsHandler(startCfg.WebFS, startCfg.WebFSImmutable))
	}
	if enableApiToken || enableWebAuth {
		writeUnauthorized := func(w http.ResponseWriter, r *http.Request) {
			WriteStatusJson(w, http.StatusUnauthorized, model.NewErrorResult("unauthorized", model.CodeUnauthorized))
		}

		r.Use(func(h http.Handler) http.Handler {
			return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				protectedPath := strings.HasPrefix(r.URL.Path, "/api/") || isProtectedWebFilePath(r.URL.Path) ||
					(startCfg.MCPEnable && isMCPPath(r.URL.Path))
				if r.URL.Path == "/api/web/login" || r.URL.Path == "/api/web/logout" || !protectedPath {
					h.ServeHTTP(w, r)
					return
				}

				if enableApiToken {
					// If an API token header is set, validate it before other authentication methods.
					if provided, valid := validateAPITokenHeaders(r, startCfg.ApiToken); provided {
						if valid {
							h.ServeHTTP(w, r)
							return
						}

						writeUnauthorized(w, r)
						return
					}
				}

				if enableWebAuth {
					cookie, err := r.Cookie(webAuthCookieName)
					if err != nil {
						writeUnauthorized(w, r)
						return
					}
					if !webSessions.valid(cookie.Value) {
						writeUnauthorized(w, r)
						return
					}

					h.ServeHTTP(w, r)
					return
				}
				writeUnauthorized(w, r)
			})
		})
	}

	// recover panic
	r.Use(func(h http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			tracked := &statusTrackingWriter{ResponseWriter: w}
			defer func() {
				if v := recover(); v != nil {
					err := errors.WithStack(fmt.Errorf("%v", v))
					if Downloader != nil {
						// Path only: the query string may carry secrets.
						Downloader.Logger.Error().Stack().Err(err).Msgf("http server panic: %s %s", r.Method, r.URL.Path)
					}
					if !tracked.wroteHeader {
						WriteJson(tracked, model.NewErrorResult(err.Error(), model.CodeError))
					}
				}
			}()
			h.ServeHTTP(tracked, r)
		})
	})

	// No CORS headers are emitted: the web UI is served from this same
	// origin, and non-browser API/MCP clients do not need CORS. Cross-origin
	// browser access is rejected instead of being allowed for every origin.
	//
	// ReadHeaderTimeout and IdleTimeout bound slow-loris style stalls.
	// ReadTimeout/WriteTimeout are deliberately unset: resolving,
	// installing extensions and serving downloaded files over /fs can
	// legitimately take far longer than any fixed whole-request budget.
	server := &http.Server{
		Handler:           protectHandler(startCfg.Network, startCfg.Address, r),
		ReadHeaderTimeout: 10 * time.Second,
		IdleTimeout:       2 * time.Minute,
		MaxHeaderBytes:    1 << 20,
	}
	return server, listener, nil
}

// statusTrackingWriter records whether a response header was already
// sent, so the panic handler does not write a second response.
type statusTrackingWriter struct {
	http.ResponseWriter
	wroteHeader bool
}

func (w *statusTrackingWriter) WriteHeader(statusCode int) {
	w.wroteHeader = true
	w.ResponseWriter.WriteHeader(statusCode)
}

func (w *statusTrackingWriter) Write(data []byte) (int, error) {
	w.wroteHeader = true
	return w.ResponseWriter.Write(data)
}

func (w *statusTrackingWriter) Flush() {
	w.wroteHeader = true
	if flusher, ok := w.ResponseWriter.(http.Flusher); ok {
		flusher.Flush()
	}
}

func (w *statusTrackingWriter) ReadFrom(reader io.Reader) (int64, error) {
	w.wroteHeader = true
	if readerFrom, ok := w.ResponseWriter.(io.ReaderFrom); ok {
		return readerFrom.ReadFrom(reader)
	}
	return io.Copy(struct{ io.Writer }{w.ResponseWriter}, reader)
}

// Unwrap lets http.ResponseController reach the underlying writer
// (flushing, deadlines) through this wrapper.
func (w *statusTrackingWriter) Unwrap() http.ResponseWriter {
	return w.ResponseWriter
}

func writeLoginLocked(w http.ResponseWriter, retryAfter time.Duration) {
	seconds := int(retryAfter.Round(time.Second).Seconds())
	if seconds < 1 {
		seconds = 1
	}
	w.Header().Set("Retry-After", strconv.Itoa(seconds))
	WriteStatusJson(w, http.StatusTooManyRequests,
		model.NewErrorResult("too many login attempts, try again later", model.CodeUnauthorized))
}

// maxRequestBodyBytes bounds request bodies per endpoint. The generous
// limits cover batch task creation (many URLs with headers) and config
// updates; everything else is small JSON. File downloads are responses,
// not request bodies, so they are unaffected.
func maxRequestBodyBytes(urlPath string) int64 {
	switch {
	case urlPath == "/api/web/login" || urlPath == "/api/web/logout":
		return 16 << 10
	case urlPath == "/api/v1/tasks/batch":
		return 32 << 20
	case urlPath == "/api/v1/tasks" || urlPath == "/api/v1/resolve" ||
		urlPath == "/api/v1/config" || strings.HasPrefix(urlPath, "/api/v1/tasks/"):
		// Generous: a resolve/create body can carry a .torrent file as
		// a base64 data URI.
		return 16 << 20
	case isMCPPath(urlPath):
		return 16 << 20
	case strings.HasPrefix(urlPath, "/api/"):
		return 4 << 20
	default:
		// Web assets and /fs files are GET-only in practice.
		return 64 << 10
	}
}

// limitRequestBody rejects oversized bodies early when the length is
// known and caps the stream otherwise.
func limitRequestBody(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		limit := maxRequestBodyBytes(r.URL.Path)
		if r.ContentLength > limit {
			WriteStatusJson(w, http.StatusRequestEntityTooLarge,
				model.NewErrorResult("request body too large", model.CodeInvalidParam))
			return
		}
		if r.Body != nil {
			r.Body = http.MaxBytesReader(w, r.Body, limit)
		}
		next.ServeHTTP(w, r)
	})
}

func writeBodyReadError(w http.ResponseWriter, err error) {
	var maxBytesErr *http.MaxBytesError
	if errors.As(err, &maxBytesErr) {
		WriteStatusJson(w, http.StatusRequestEntityTooLarge,
			model.NewErrorResult("request body too large", model.CodeInvalidParam))
		return
	}
	WriteJson(w, model.NewErrorResult(err.Error()))
}

// protectHandler guards the whole server (REST API, MCP, web UI and file
// routes) against cross-site browser requests and DNS rebinding:
//
//   - Host validation runs first. A rebinding site is same-origin from the
//     browser's point of view, so only an allowlist of Host values (loopback
//     names/addresses and the configured bind host) stops it.
//   - http.NewCrossOriginProtection then rejects non-safe cross-origin
//     requests (the same protection the MCP handler already applies to
//     itself). Requests without an Origin header, such as curl or other
//     non-browser API clients, are unaffected.
func protectHandler(network, address string, next http.Handler) http.Handler {
	return hostValidationHandler(network, address,
		http.NewCrossOriginProtection().Handler(limitRequestBody(next)))
}

func hostValidationHandler(network, address string, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if !isAllowedHost(network, address, r.Host) {
			WriteStatusJson(w, http.StatusForbidden,
				model.NewErrorResult("forbidden host", model.CodeError))
			return
		}
		next.ServeHTTP(w, r)
	})
}

// isAllowedHost reports whether a request Host header may reach a server
// bound to network/address. Loopback hosts are always allowed, as is the
// configured bind host itself. When the bind host is unspecified
// (0.0.0.0, :: or an empty host) the server is reachable through any
// interface, so IP-literal hosts are allowed as well; DNS names other than
// localhost are still rejected because a rebinding attack necessarily
// arrives under an attacker-controlled name, never under an IP literal.
// Unix sockets are exempt: browsers cannot connect to them, and filesystem
// permissions are the access boundary there.
func isAllowedHost(network, address, hostHeader string) bool {
	if network == "unix" {
		return true
	}
	host := normalizeHostname(hostHeader)
	if host == "" {
		return false
	}
	if isLoopbackHostname(host) {
		return true
	}
	bindHost := normalizeHostname(address)
	if bindHost == "" || isUnspecifiedHostname(bindHost) {
		return net.ParseIP(host) != nil
	}
	if host == bindHost {
		return true
	}
	// Compare IP literals semantically so equivalent spellings of the bind
	// address (e.g. IPv6 compression or IPv4-mapped forms) still match.
	hostIP, bindIP := net.ParseIP(host), net.ParseIP(bindHost)
	return hostIP != nil && bindIP != nil && hostIP.Equal(bindIP)
}

func isLoopbackHostname(host string) bool {
	if host == "localhost" {
		return true
	}
	ip := net.ParseIP(host)
	return ip != nil && ip.IsLoopback()
}

func isUnspecifiedHostname(host string) bool {
	ip := net.ParseIP(host)
	return ip != nil && ip.IsUnspecified()
}

// normalizeHostname extracts the hostname from a Host header value or a
// listen address: it strips any port, IPv6 brackets and zone, lowercases
// the result and removes a trailing dot. A value without a port is treated
// as a bare hostname.
func normalizeHostname(value string) string {
	value = strings.TrimSpace(value)
	if host, _, err := net.SplitHostPort(value); err == nil {
		value = host
	} else {
		value = strings.TrimPrefix(value, "[")
		value = strings.TrimSuffix(value, "]")
	}
	if zone := strings.Index(value, "%"); zone >= 0 {
		value = value[:zone]
	}
	return strings.TrimSuffix(strings.ToLower(value), ".")
}

func startConfigForAPIServer(config *base.APIServerConfig) *model.StartConfig {
	enabled := config.Enable
	return &model.StartConfig{
		Network:        config.Network,
		Address:        config.Address,
		ApiEnable:      &enabled,
		MCPEnable:      config.MCPEnable,
		ApiToken:       config.Token,
		NativeMode:     true,
		Storage:        model.StorageMem,
		WebEnable:      false,
		ProductionMode: true,
	}
}

func cloneAPIServerConfig(config *base.APIServerConfig) *base.APIServerConfig {
	if config == nil {
		return nil
	}
	cloned := *config
	return &cloned
}

func sameAPIServerConfig(left, right *base.APIServerConfig) bool {
	return left != nil && right != nil &&
		left.Enable == right.Enable && left.MCPEnable == right.MCPEnable && left.Network == right.Network &&
		left.Address == right.Address && left.Token == right.Token
}

func validateAPITokenHeaders(r *http.Request, expected string) (provided bool, valid bool) {
	for _, token := range r.Header.Values("X-Api-Token") {
		provided = true
		if constantTimeTokenEqual(strings.TrimSpace(token), expected) {
			valid = true
		}
	}
	for _, authorization := range r.Header.Values("Authorization") {
		parts := strings.Fields(authorization)
		if len(parts) == 0 || !strings.EqualFold(parts[0], "Bearer") {
			continue
		}
		provided = true
		if len(parts) == 2 && constantTimeTokenEqual(parts[1], expected) {
			valid = true
		}
	}
	return provided, valid
}

func constantTimeTokenEqual(actual, expected string) bool {
	return len(actual) == len(expected) && subtle.ConstantTimeCompare([]byte(actual), []byte(expected)) == 1
}

func initializeCore(startCfg *model.StartConfig) error {
	if APIService != nil {
		return nil
	}
	downloadCfg := &download.DownloaderConfig{
		ProductionMode:    startCfg.ProductionMode,
		RefreshInterval:   startCfg.RefreshInterval,
		WhiteDownloadDirs: startCfg.WhiteDownloadDirs,
		WebViewProvider:   startCfg.WebViewProvider,
	}
	if startCfg.Storage == model.StorageBolt {
		downloadCfg.Storage = download.NewBoltStorage(startCfg.StorageDir)
	} else {
		downloadCfg.Storage = download.NewMemStorage()
	}
	downloadCfg.StorageDir = startCfg.StorageDir
	downloadCfg.TempDir = startCfg.TempDir
	downloadCfg.Init()
	Downloader = download.NewDownloader(downloadCfg)
	if err := Downloader.Setup(); err != nil {
		return err
	}
	service, err := goapi.NewService(Downloader)
	if err != nil {
		_ = Downloader.Close()
		Downloader = nil
		return err
	}
	APIService = service
	return nil
}

func isProtectedWebFilePath(urlPath string) bool {
	return urlPath == "/fs" || strings.HasPrefix(urlPath, "/fs/")
}

func isMCPPath(urlPath string) bool {
	return urlPath == "/mcp" || strings.HasPrefix(urlPath, "/mcp/")
}

func requestUsesHTTPS(r *http.Request) bool {
	if r.TLS != nil {
		return true
	}
	forwardedProto := strings.TrimSpace(strings.Split(r.Header.Get("X-Forwarded-Proto"), ",")[0])
	return strings.EqualFold(forwardedProto, "https")
}

func resolvePath(urlPath string, prefix string) (identity string, path string, err error) {
	// remove prefix
	clearPath := strings.TrimPrefix(urlPath, prefix)
	// match extension identity, eg: /fs/extensions/identity/xxx
	reg := regexp.MustCompile(`^/([^/]+)/(.*)$`)
	if !reg.MatchString(clearPath) {
		err = os.ErrNotExist
		return
	}
	matched := reg.FindStringSubmatch(clearPath)
	if len(matched) != 3 {
		err = os.ErrNotExist
		return
	}
	return matched[1], matched[2], nil
}

// webFileHandler serves downloaded task files and extension files.
// The content is untrusted (it came from the network), so it is served
// sandboxed: a downloaded HTML file must not run script in the web UI's
// origin, where it could call the API with the session cookie.
func webFileHandler(fileSystem http.FileSystem) http.Handler {
	files := http.FileServer(fileSystem)
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Security-Policy", "default-src 'none'; sandbox")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		files.ServeHTTP(w, r)
	})
}

// openWithinRoot opens relPath (slash-separated, relative to rootDir)
// without ever leaving rootDir: os.OpenRoot rejects ".." escapes and
// symlinks that point outside the root, including races where a path
// component is swapped for a symlink after a check. Directories are
// refused so FileServer never renders a listing or an index.html from
// inside a download.
func openWithinRoot(rootDir, relPath string) (http.File, error) {
	if rootDir == "" {
		return nil, os.ErrNotExist
	}
	cleaned := strings.TrimPrefix(path.Clean("/"+relPath), "/")
	if cleaned == "" || cleaned == "." {
		return nil, os.ErrNotExist
	}
	root, err := os.OpenRoot(rootDir)
	if err != nil {
		return nil, os.ErrNotExist
	}
	file, err := root.Open(filepath.FromSlash(cleaned))
	if err != nil {
		// os.OpenRoot also rejects an absolute symlink whose target is
		// inside the root ("path escapes from parent"), so retry via the
		// fully resolved location when that location stays inside.
		file, err = openResolvedWithinRoot(root, rootDir, cleaned)
		if err != nil {
			root.Close()
			return nil, os.ErrNotExist
		}
	}
	info, err := file.Stat()
	if err != nil || info.IsDir() || !info.Mode().IsRegular() {
		file.Close()
		root.Close()
		return nil, os.ErrNotExist
	}
	return &rootFile{File: file, root: root}, nil
}

// openResolvedWithinRoot is the fallback for paths os.OpenRoot refuses
// outright, notably an absolute symlink pointing back inside the root.
// The target is fully resolved and must stay inside the resolved root;
// the file is then opened through root by its root-relative resolved
// path, so OpenRoot still enforces containment at open time: a component
// swapped for a symlink to outside after the check is rejected, and one
// swapped to somewhere else inside the root stays inside by definition.
func openResolvedWithinRoot(root *os.Root, rootDir, cleaned string) (*os.File, error) {
	resolvedRoot, err := filepath.EvalSymlinks(rootDir)
	if err != nil {
		return nil, err
	}
	resolvedTarget, err := filepath.EvalSymlinks(filepath.Join(rootDir, filepath.FromSlash(cleaned)))
	if err != nil {
		return nil, err
	}
	rel, err := filepath.Rel(resolvedRoot, resolvedTarget)
	if err != nil || rel == ".." || strings.HasPrefix(rel, ".."+string(filepath.Separator)) {
		return nil, os.ErrNotExist
	}
	return root.Open(rel)
}

type rootFile struct {
	*os.File
	root *os.Root
}

func (f *rootFile) Close() error {
	err := f.File.Close()
	if rootErr := f.root.Close(); err == nil {
		err = rootErr
	}
	return err
}

// handle task file resource
type taskFileSystem struct {
}

func (e *taskFileSystem) Open(name string) (http.File, error) {
	identity, relPath, err := resolvePath(name, "/fs/tasks")
	if err != nil {
		return nil, err
	}
	task := Downloader.GetTask(identity)
	if task == nil || task.Meta == nil || task.Meta.Res == nil || task.Meta.Opts == nil {
		return nil, os.ErrNotExist
	}
	return openWithinRoot(task.Meta.RootDirPath(), relPath)
}

// handle extension file resource
type extensionFileSystem struct {
}

func (e *extensionFileSystem) Open(name string) (http.File, error) {
	identity, relPath, err := resolvePath(name, "/fs/extensions")
	if err != nil {
		return nil, err
	}
	extension, err := Downloader.GetExtension(identity)
	if err != nil {
		return nil, os.ErrNotExist
	}
	return openWithinRoot(Downloader.ExtensionPath(extension), relPath)
}

func ReadJson(r *http.Request, w http.ResponseWriter, v any) bool {
	if err := json.NewDecoder(r.Body).Decode(v); err != nil {
		writeBodyReadError(w, err)
		return false
	}
	return true
}

func WriteJson(w http.ResponseWriter, v any) {
	WriteStatusJson(w, http.StatusOK, v)
}

func WriteStatusJson(w http.ResponseWriter, statusCode int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(statusCode)
	json.NewEncoder(w).Encode(v)
}
