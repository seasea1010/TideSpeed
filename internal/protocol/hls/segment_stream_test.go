package hls

import (
	"bytes"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"sync/atomic"
	"testing"

	"github.com/GopeedLab/gopeed/pkg/base"
)

// lowerMaxSegmentSize shrinks the segment size cap for one test. Tests in
// this package do not run in parallel, so mutating the package var is safe
// as long as it is restored.
func lowerMaxSegmentSize(t *testing.T, limit int64) {
	t.Helper()
	old := maxSegmentSize
	maxSegmentSize = limit
	t.Cleanup(func() { maxSegmentSize = old })
}

func streamTestConfig() config {
	cfg := testConfig()
	cfg.PrefetchContentLength = false
	return cfg
}

// assertNoStagedSegment checks that a failed segment left neither a staged
// segment file nor a .part file behind, and produced no output.
func assertNoStagedSegment(t *testing.T, f *Fetcher) {
	t.Helper()
	entries, err := os.ReadDir(f.state.StagingDir)
	if err != nil && !os.IsNotExist(err) {
		t.Fatal(err)
	}
	for _, e := range entries {
		if e.Name() == "seg-0" || e.Name() == "seg-0.part" {
			t.Errorf("failed segment left %s behind in staging dir", e.Name())
		}
	}
	if _, err := os.Stat(f.meta.SingleFilepath()); !os.IsNotExist(err) {
		t.Errorf("failed download should not produce output, stat err: %v", err)
	}
}

func TestFetcherE2E_SegmentTooLarge(t *testing.T) {
	lowerMaxSegmentSize(t, 1024)
	payload := bytes.Repeat([]byte("x"), 4096)

	for _, tc := range []struct {
		name  string
		serve func(w http.ResponseWriter)
	}{
		{
			// No Content-Length: the cap must be enforced while streaming.
			name: "chunked",
			serve: func(w http.ResponseWriter) {
				w.Write(payload[:512])
				w.(http.Flusher).Flush()
				w.Write(payload[512:])
			},
		},
		{
			// Declared Content-Length over the cap: rejected up front.
			name: "content-length",
			serve: func(w http.ResponseWriter) {
				w.Header().Set("Content-Length", "4096")
				w.Write(payload)
			},
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var segmentRequests atomic.Int64
			mux := http.NewServeMux()
			mux.HandleFunc("/video.m3u8", func(w http.ResponseWriter, r *http.Request) {
				w.Write([]byte("#EXTM3U\n#EXTINF:4,\nseg-0.ts\n#EXT-X-ENDLIST\n"))
			})
			mux.HandleFunc("/seg-0.ts", func(w http.ResponseWriter, r *http.Request) {
				segmentRequests.Add(1)
				tc.serve(w)
			})
			server := httptest.NewServer(mux)
			defer server.Close()

			f := newTestFetcher(t, streamTestConfig())
			f.Meta().Opts = &base.Options{Path: t.TempDir()}
			if err := f.Resolve(&base.Request{URL: server.URL + "/video.m3u8"}); err != nil {
				t.Fatal(err)
			}
			if err := f.Start(); err != nil {
				t.Fatal(err)
			}
			if err := f.Wait(); err == nil {
				t.Fatal("oversized segment should fail the download")
			}
			if got := statsOf(t, f).SegmentsFailed; got != 1 {
				t.Errorf("want 1 failed segment, got %d", got)
			}
			// Retrying cannot shrink the segment, so exactly one request
			// must have been made despite MaxRetries > 0.
			if got := segmentRequests.Load(); got != 1 {
				t.Errorf("oversized segment must not be retried, got %d requests", got)
			}
			assertNoStagedSegment(t, f)
		})
	}
}

func TestFetcherE2E_SegmentAtSizeLimit(t *testing.T) {
	lowerMaxSegmentSize(t, 1024)
	payload := make([]byte, 1024)
	for i := range payload {
		payload[i] = byte(i)
	}
	mux := http.NewServeMux()
	mux.HandleFunc("/video.m3u8", func(w http.ResponseWriter, r *http.Request) {
		w.Write([]byte("#EXTM3U\n#EXTINF:4,\nseg-0.ts\n#EXT-X-ENDLIST\n"))
	})
	mux.HandleFunc("/seg-0.ts", func(w http.ResponseWriter, r *http.Request) {
		w.Write(payload[:512])
		w.(http.Flusher).Flush()
		w.Write(payload[512:])
	})
	server := httptest.NewServer(mux)
	defer server.Close()

	f := newTestFetcher(t, streamTestConfig())
	mustResolve(t, f, server.URL+"/video.m3u8", "")
	mustRun(t, f)
	if got := readOutput(t, f); !bytes.Equal(got, payload) {
		t.Error("segment exactly at the size limit should download intact")
	}
	if entries, _ := os.ReadDir(filepath.Dir(f.meta.SingleFilepath())); len(entries) != 1 {
		t.Errorf("staging dir should be cleaned up after merge, %d entries left", len(entries))
	}
}

func TestFetcherE2E_EncryptedSegmentTooLarge(t *testing.T) {
	lowerMaxSegmentSize(t, 1024)
	key := []byte("0123456789abcdef")
	plain := bytes.Repeat([]byte("y"), 2048)
	encrypted := encryptSegment(plain, key, sequenceIV(0))

	var segmentRequests atomic.Int64
	mux := http.NewServeMux()
	mux.HandleFunc("/video.m3u8", func(w http.ResponseWriter, r *http.Request) {
		w.Write([]byte("#EXTM3U\n#EXT-X-KEY:METHOD=AES-128,URI=\"key.bin\"\n#EXTINF:4,\nseg-0.ts\n#EXT-X-ENDLIST\n"))
	})
	mux.HandleFunc("/key.bin", func(w http.ResponseWriter, r *http.Request) {
		w.Write(key)
	})
	mux.HandleFunc("/seg-0.ts", func(w http.ResponseWriter, r *http.Request) {
		segmentRequests.Add(1)
		w.Write(encrypted[:512])
		w.(http.Flusher).Flush()
		w.Write(encrypted[512:])
	})
	server := httptest.NewServer(mux)
	defer server.Close()

	f := newTestFetcher(t, streamTestConfig())
	f.Meta().Opts = &base.Options{Path: t.TempDir()}
	if err := f.Resolve(&base.Request{URL: server.URL + "/video.m3u8"}); err != nil {
		t.Fatal(err)
	}
	if err := f.Start(); err != nil {
		t.Fatal(err)
	}
	if err := f.Wait(); err == nil {
		t.Fatal("oversized encrypted segment should fail the download")
	}
	if got := segmentRequests.Load(); got != 1 {
		t.Errorf("oversized encrypted segment must not be retried, got %d requests", got)
	}
	assertNoStagedSegment(t, f)
}

func TestFetcherE2E_ByterangeSegmentTooLarge(t *testing.T) {
	lowerMaxSegmentSize(t, 1024)
	var segmentRequests atomic.Int64
	mux := http.NewServeMux()
	mux.HandleFunc("/video.m3u8", func(w http.ResponseWriter, r *http.Request) {
		w.Write([]byte("#EXTM3U\n#EXT-X-BYTERANGE:4096@0\nblob.bin\n#EXT-X-ENDLIST\n"))
	})
	mux.HandleFunc("/blob.bin", func(w http.ResponseWriter, r *http.Request) {
		segmentRequests.Add(1)
		w.Write(bytes.Repeat([]byte("z"), 4096))
	})
	server := httptest.NewServer(mux)
	defer server.Close()

	f := newTestFetcher(t, streamTestConfig())
	f.Meta().Opts = &base.Options{Path: t.TempDir()}
	if err := f.Resolve(&base.Request{URL: server.URL + "/video.m3u8"}); err != nil {
		t.Fatal(err)
	}
	if err := f.Start(); err != nil {
		t.Fatal(err)
	}
	if err := f.Wait(); err == nil {
		t.Fatal("byterange segment over the cap should fail the download")
	}
	// The declared length alone proves it is oversized: no request at all.
	if got := segmentRequests.Load(); got != 0 {
		t.Errorf("declared oversized byterange must not be requested, got %d requests", got)
	}
	assertNoStagedSegment(t, f)
}

// TestFetcherE2E_LargeSegmentsStreamed exercises segments far larger than
// the streaming chunk size, plain and encrypted, through download, decrypt
// and merge.
func TestFetcherE2E_LargeSegmentsStreamed(t *testing.T) {
	key := []byte("0123456789abcdef")
	plain1 := make([]byte, 300_000)
	for i := range plain1 {
		plain1[i] = byte(i * 17)
	}
	plain2 := make([]byte, 300_001)
	for i := range plain2 {
		plain2[i] = byte(i*29 + 3)
	}
	// Segment 2 is encrypted with the sequence-derived IV (sequence 1).
	encrypted2 := encryptSegment(plain2, key, sequenceIV(1))

	mux := http.NewServeMux()
	mux.HandleFunc("/video.m3u8", func(w http.ResponseWriter, r *http.Request) {
		w.Write([]byte("#EXTM3U\n" +
			"#EXTINF:4,\nseg-0.ts\n" +
			"#EXT-X-KEY:METHOD=AES-128,URI=\"key.bin\"\n" +
			"#EXTINF:4,\nseg-1.ts\n" +
			"#EXT-X-ENDLIST\n"))
	})
	mux.HandleFunc("/key.bin", func(w http.ResponseWriter, r *http.Request) {
		w.Write(key)
	})
	mux.HandleFunc("/seg-0.ts", func(w http.ResponseWriter, r *http.Request) {
		w.Write(plain1)
	})
	mux.HandleFunc("/seg-1.ts", func(w http.ResponseWriter, r *http.Request) {
		w.Write(encrypted2)
	})
	server := httptest.NewServer(mux)
	defer server.Close()

	f := newTestFetcher(t, streamTestConfig())
	mustResolve(t, f, server.URL+"/video.m3u8", "")
	mustRun(t, f)
	want := append(append([]byte{}, plain1...), plain2...)
	if got := readOutput(t, f); !bytes.Equal(got, want) {
		t.Errorf("large streamed output mismatch: got %d bytes, want %d", len(got), len(want))
	}
	if got := statsOf(t, f).SegmentsDone; got != 2 {
		t.Errorf("want 2 done segments, got %d", got)
	}
}
