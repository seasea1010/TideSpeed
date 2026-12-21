package virustotal

import (
	"context"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

const testHash = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"

func TestLookupHash(t *testing.T) {
	var gotKey, gotPath string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		gotKey = r.Header.Get("x-apikey")
		gotPath = r.URL.Path
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `{"data":{"id":"`+testHash+`","attributes":{
			"meaningful_name":"evil.exe",
			"last_analysis_date":1700000000,
			"last_analysis_stats":{"malicious":2,"suspicious":1,"harmless":60,"undetected":10,"timeout":1},
			"last_analysis_results":{
				"EngineB":{"category":"malicious","result":"Trojan.B"},
				"EngineA":{"category":"suspicious","result":"Heur.A"},
				"EngineC":{"category":"harmless","result":null}
			}}}}`)
	}))
	defer server.Close()

	client := &Client{APIKey: "secret-key", BaseURL: server.URL}
	report, err := client.LookupHash(context.Background(), strings.ToUpper(testHash))
	if err != nil {
		t.Fatal(err)
	}
	if gotKey != "secret-key" || gotPath != "/files/"+testHash {
		t.Fatalf("key=%q path=%q", gotKey, gotPath)
	}
	if !report.Found || report.Malicious != 2 || report.Suspicious != 1 || report.Total != 74 {
		t.Fatalf("report=%+v", report)
	}
	if report.Detected() != 3 || len(report.Detections) != 2 ||
		report.Detections[0].Engine != "EngineA" || report.Detections[1].Result != "Trojan.B" {
		t.Fatalf("detections=%+v", report.Detections)
	}
	if report.LastAnalysisDate != 1700000000 || report.MeaningfulName != "evil.exe" {
		t.Fatalf("report=%+v", report)
	}
}

func TestLookupHashErrors(t *testing.T) {
	cases := []struct {
		status int
		want   error
	}{
		{http.StatusNotFound, ErrNotFound},
		{http.StatusTooManyRequests, ErrRateLimited},
		{http.StatusUnauthorized, ErrUnauthorized},
	}
	for _, tc := range cases {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(tc.status)
			_, _ = io.WriteString(w, `{"error":{"code":"x","message":"nope"}}`)
		}))
		client := &Client{APIKey: "k", BaseURL: server.URL}
		_, err := client.LookupHash(context.Background(), testHash)
		server.Close()
		if !errors.Is(err, tc.want) {
			t.Fatalf("status %d: err=%v want %v", tc.status, err, tc.want)
		}
		if err != nil && strings.Contains(err.Error(), "secret") {
			t.Fatalf("error leaks key material: %v", err)
		}
	}

	client := &Client{BaseURL: "http://127.0.0.1:1"}
	if _, err := client.LookupHash(context.Background(), testHash); !errors.Is(err, ErrNoAPIKey) {
		t.Fatalf("err=%v want ErrNoAPIKey", err)
	}
}

func writeTempFile(t *testing.T, size int) string {
	t.Helper()
	path := filepath.Join(t.TempDir(), "sample.bin")
	if err := os.WriteFile(path, make([]byte, size), 0o644); err != nil {
		t.Fatal(err)
	}
	return path
}

func TestUploadSmallFileAndWait(t *testing.T) {
	var uploadedName string
	analysisCalls := 0
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch {
		case r.Method == http.MethodPost && r.URL.Path == "/files":
			if err := r.ParseMultipartForm(1 << 20); err != nil {
				t.Error(err)
			}
			file, header, err := r.FormFile("file")
			if err != nil {
				t.Error(err)
			} else {
				uploadedName = header.Filename
				data, _ := io.ReadAll(file)
				if len(data) != 4 {
					t.Errorf("uploaded %d bytes", len(data))
				}
				file.Close()
			}
			_, _ = io.WriteString(w, `{"data":{"id":"analysis-1"}}`)
		case r.URL.Path == "/analyses/analysis-1":
			analysisCalls++
			status := "queued"
			if analysisCalls > 1 {
				status = "completed"
			}
			_, _ = io.WriteString(w, `{"data":{"attributes":{"status":"`+status+`"}}}`)
		case r.URL.Path == "/files/"+testHash:
			_, _ = io.WriteString(w, `{"data":{"attributes":{"last_analysis_stats":{"malicious":0,"harmless":70,"undetected":3}}}}`)
		default:
			t.Errorf("unexpected %s %s", r.Method, r.URL.Path)
			w.WriteHeader(http.StatusNotFound)
		}
	}))
	defer server.Close()

	client := &Client{APIKey: "k", BaseURL: server.URL, PollInterval: time.Millisecond, PollTimeout: 5 * time.Second}
	report, err := client.UploadAndWait(context.Background(), writeTempFile(t, 4), testHash)
	if err != nil {
		t.Fatal(err)
	}
	if uploadedName != "sample.bin" || !report.Found || report.Total != 73 {
		t.Fatalf("name=%q report=%+v", uploadedName, report)
	}
}

func TestUploadLargeFileUsesUploadURL(t *testing.T) {
	// Sparse file just over the direct limit; the handler drains the body.
	path := filepath.Join(t.TempDir(), "big.bin")
	file, err := os.Create(path)
	if err != nil {
		t.Fatal(err)
	}
	if err := file.Truncate(DirectUploadLimit + 1); err != nil {
		t.Fatal(err)
	}
	file.Close()

	var sawUploadURL, sawDirectPost bool
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/files/upload_url":
			sawUploadURL = true
			_, _ = io.WriteString(w, `{"data":"`+serverURL(r)+`/upload-target"}`)
		case "/upload-target":
			_, _ = io.Copy(io.Discard, r.Body)
			_, _ = io.WriteString(w, `{"data":{"id":"analysis-big"}}`)
		case "/files":
			sawDirectPost = true
			w.WriteHeader(http.StatusBadRequest)
		default:
			w.WriteHeader(http.StatusNotFound)
		}
	}))
	defer server.Close()

	client := &Client{APIKey: "k", BaseURL: server.URL}
	id, err := client.UploadFile(context.Background(), path)
	if err != nil {
		t.Fatal(err)
	}
	if id != "analysis-big" || !sawUploadURL || sawDirectPost {
		t.Fatalf("id=%q uploadURL=%v direct=%v", id, sawUploadURL, sawDirectPost)
	}
}

func serverURL(r *http.Request) string {
	return "http://" + r.Host
}

func TestValidateUploadURL(t *testing.T) {
	prod := &Client{APIKey: "k"} // default base URL
	for _, raw := range []string{
		"https://www.virustotal.com/api/v3/files/upload",
		"https://upload.virustotal.com/files",
	} {
		if err := prod.validateUploadURL(raw); err != nil {
			t.Errorf("validateUploadURL(%q) = %v, want ok", raw, err)
		}
	}
	for _, raw := range []string{
		"http://www.virustotal.com/files",       // downgrade
		"https://evil.example.com/files",        // foreign host gets key+file
		"https://virustotal.com.evil.com/files", // suffix trick
		"https://user@www.virustotal.com/files", // userinfo
		"not a url",
	} {
		if err := prod.validateUploadURL(raw); err == nil {
			t.Errorf("validateUploadURL(%q) = nil, want error", raw)
		}
	}
	custom := &Client{APIKey: "k", BaseURL: "http://127.0.0.1:9999/api"}
	if err := custom.validateUploadURL("http://127.0.0.1:9999/upload"); err != nil {
		t.Errorf("custom base same host: %v", err)
	}
	if err := custom.validateUploadURL("http://127.0.0.1:8888/upload"); err == nil {
		t.Error("custom base different host accepted")
	}
}
