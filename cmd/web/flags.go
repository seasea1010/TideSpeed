package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"net"
	"os"
	"path/filepath"
	"reflect"
	"strconv"
	"strings"

	"github.com/GopeedLab/gopeed/pkg/base"
)

type args struct {
	TempDir           *string  `json:"tempDir"`
	Address           *string  `json:"address"`
	Port              *int     `json:"port"`
	Username          *string  `json:"username"`
	Password          *string  `json:"password"`
	ApiToken          *string  `json:"apiToken"`
	MCPEnable         bool     `json:"mcpEnable"`
	StorageDir        *string  `json:"storageDir"`
	WhiteDownloadDirs []string `json:"whiteDownloadDirs"`
	// DownloadConfig when the first time to start the server, it will be configured as initial value
	DownloadConfig *base.DownloaderStoreConfig `json:"downloadConfig"`

	configPath *string
}

func parse() *args {
	cfg := &args{}

	cliConfig := loadCliArgs()
	loadConfigFile(cfg, *cliConfig.configPath)
	loadEnvVars(cfg)
	// override with non-default command line arguments
	overrideWithCliArgs(cfg, cliConfig)
	// set default values
	setDefaults(cfg, cliConfig)
	return cfg
}

// validateBindSecurity refuses to expose the web UI and API beyond this
// machine without web authentication. Binding a non-loopback address
// (including the unspecified 0.0.0.0/:: and an empty address, which listen
// on every interface) requires both a username and a password, matching
// the condition under which web authentication is actually enabled.
func validateBindSecurity(cfg *args) error {
	address := ""
	if cfg.Address != nil {
		address = *cfg.Address
	}
	if isLoopbackAddress(address) {
		return nil
	}
	if cfg.Username != nil && *cfg.Username != "" &&
		cfg.Password != nil && *cfg.Password != "" {
		return nil
	}
	return fmt.Errorf("refusing to bind non-loopback address %q without web authentication: "+
		"set a username and password (-u/-p, config file, or TIDESPEED_USERNAME/TIDESPEED_PASSWORD), "+
		"or bind a loopback address such as 127.0.0.1", address)
}

// isLoopbackAddress reports whether a bind address only listens on this
// machine: the name localhost, any 127.0.0.0/8 address, or ::1. Anything
// else, including other hostnames (whose resolution could change) and the
// unspecified addresses, is treated as non-loopback.
func isLoopbackAddress(address string) bool {
	address = strings.TrimSpace(address)
	address = strings.TrimPrefix(address, "[")
	address = strings.TrimSuffix(address, "]")
	if strings.EqualFold(strings.TrimSuffix(address, "."), "localhost") {
		return true
	}
	ip := net.ParseIP(address)
	return ip != nil && ip.IsLoopback()
}

// loadCliArgs parses command line arguments and returns initial config
func loadCliArgs() *args {
	cfg := &args{}
	cfg.Address = flag.String("A", "127.0.0.1", "Bind Address (a non-loopback address requires a web authentication password)")
	flag.StringVar(cfg.Address, "address", "127.0.0.1", "Bind Address (a non-loopback address requires a web authentication password)")
	cfg.Port = flag.Int("P", 9999, "Bind Port")
	flag.IntVar(cfg.Port, "port", 9999, "Bind Port")
	cfg.Username = flag.String("u", "tidespeed", "Web Authentication Username")
	flag.StringVar(cfg.Username, "username", "tidespeed", "Web Authentication Username")
	cfg.Password = flag.String("p", "", "Web Authentication Password, if no password is set, web authentication will not be enabled")
	flag.StringVar(cfg.Password, "password", "", "Web Authentication Password, if no password is set, web authentication will not be enabled")
	cfg.ApiToken = flag.String("T", "", "API token (requires web authentication with username and password)")
	flag.StringVar(cfg.ApiToken, "api-token", "", "API token (requires web authentication with username and password)")
	flag.BoolVar(&cfg.MCPEnable, "mcp-enable", false, "Enable MCP endpoint")
	cfg.TempDir = flag.String("temp-dir", "", "Temporary directory (defaults to the OS temporary directory)")
	cfg.StorageDir = flag.String("d", "", "Storage directory")
	flag.StringVar(cfg.StorageDir, "storage-dir", "", "Storage directory")
	whiteDownloadDirs := flag.String("white-download-dirs", "", "White download directories, comma-separated")
	cfg.configPath = flag.String("c", "./config.json", "Config file path")
	flag.StringVar(cfg.configPath, "config", "./config.json", "Config file path")
	flag.Parse()

	// Parse white download directories from comma-separated string
	if whiteDownloadDirs != nil && *whiteDownloadDirs != "" {
		dirs := strings.Split(*whiteDownloadDirs, ",")
		for i := range dirs {
			dirs[i] = strings.TrimSpace(dirs[i])
		}
		cfg.WhiteDownloadDirs = dirs
	}

	return cfg
}

// overrideWithCliArgs overrides config with non-empty command line arguments
func overrideWithCliArgs(cfg *args, cliConfig *args) {
	flag.Visit(func(f *flag.Flag) {
		switch f.Name {
		case "A", "address":
			cfg.Address = cliConfig.Address
		case "P", "port":
			cfg.Port = cliConfig.Port
		case "u", "username":
			cfg.Username = cliConfig.Username
		case "p", "password":
			cfg.Password = cliConfig.Password
		case "T", "api-token":
			cfg.ApiToken = cliConfig.ApiToken
		case "mcp-enable":
			cfg.MCPEnable = cliConfig.MCPEnable
		case "temp-dir":
			cfg.TempDir = cliConfig.TempDir
		case "d", "storage-dir":
			cfg.StorageDir = cliConfig.StorageDir
		case "white-download-dirs":
			cfg.WhiteDownloadDirs = cliConfig.WhiteDownloadDirs
		case "c", "config":
			cfg.configPath = cliConfig.configPath
		}
	})
}

// setDefaults sets default values for any unset configuration fields
func setDefaults(cfg *args, cliConfig *args) {
	if cfg.TempDir == nil {
		cfg.TempDir = cliConfig.TempDir
	}
	if cfg.Address == nil {
		cfg.Address = cliConfig.Address
	}
	if cfg.Port == nil {
		cfg.Port = cliConfig.Port
	}
	if cfg.Username == nil {
		cfg.Username = cliConfig.Username
	}
	if cfg.Password == nil {
		cfg.Password = cliConfig.Password
	}
	if cfg.ApiToken == nil {
		cfg.ApiToken = cliConfig.ApiToken
	}
	if cfg.StorageDir == nil {
		cfg.StorageDir = cliConfig.StorageDir
	}
}

// loadConfigFile loads configuration from file
func loadConfigFile(cfg *args, configPath string) {
	if !filepath.IsAbs(configPath) {
		dir, err := os.Getwd()
		if err != nil {
			return
		}
		configPath = filepath.Join(dir, configPath)
	}

	file, err := os.ReadFile(configPath)
	if err != nil {
		if os.IsNotExist(err) {
			return
		}
		return
	}

	if err = json.Unmarshal(file, cfg); err != nil {
		return
	}
}

// loadEnvVars loads configuration from environment variables with prefix
// TIDESPEED_, falling back to the legacy GOPEED_ prefix for compatibility.
func loadEnvVars(cfg *args) {
	v := reflect.ValueOf(cfg).Elem()
	t := reflect.TypeOf(cfg).Elem()

	for i := 0; i < v.NumField(); i++ {
		field := v.Field(i)
		fieldType := t.Field(i)

		// Get json tag as environment variable suffix
		jsonTag := fieldType.Tag.Get("json")
		if jsonTag == "" || jsonTag == "-" {
			continue
		}

		// Remove options like omitempty
		if commaIdx := strings.Index(jsonTag, ","); commaIdx != -1 {
			jsonTag = jsonTag[:commaIdx]
		}

		// TIDESPEED_ takes priority; GOPEED_ remains as a compatibility
		// fallback. The API token also accepts the *_API_TOKEN spelling
		// used by MCP client configuration.
		suffix := strings.ToUpper(jsonTag)
		envKeys := []string{"TIDESPEED_" + suffix, "GOPEED_" + suffix}
		if jsonTag == "apiToken" {
			envKeys = []string{
				"TIDESPEED_API_TOKEN", "TIDESPEED_APITOKEN",
				"GOPEED_API_TOKEN", "GOPEED_APITOKEN",
			}
		}
		envValue := ""
		for _, envKey := range envKeys {
			if envValue = os.Getenv(envKey); envValue != "" {
				break
			}
		}

		if envValue == "" {
			continue
		}

		// Set value based on field type
		if field.Kind() == reflect.Ptr {
			if field.IsNil() {
				// Create new pointer instance
				newVal := reflect.New(field.Type().Elem())
				field.Set(newVal)
			}

			switch field.Type().Elem().Kind() {
			case reflect.String:
				field.Elem().SetString(envValue)
			case reflect.Int:
				if intVal, err := strconv.Atoi(envValue); err == nil {
					field.Elem().SetInt(int64(intVal))
				}
			default:
				// For complex types like DownloadConfig, try JSON unmarshaling
				if field.Type().Elem() == reflect.TypeOf(base.DownloaderStoreConfig{}) {
					var config base.DownloaderStoreConfig
					if err := json.Unmarshal([]byte(envValue), &config); err == nil {
						field.Set(reflect.ValueOf(&config))
					}
				}
			}
		} else if field.Kind() == reflect.Slice {
			// Handle non-pointer slice types (like []string for WhiteDownloadDirs)
			if field.Type().Elem().Kind() == reflect.String {
				dirs := strings.Split(envValue, ",")
				for i := range dirs {
					dirs[i] = strings.TrimSpace(dirs[i])
				}
				field.Set(reflect.ValueOf(dirs))
			}
		} else if field.Kind() == reflect.Bool {
			if boolVal, err := strconv.ParseBool(envValue); err == nil {
				field.SetBool(boolVal)
			}
		}
	}
}
