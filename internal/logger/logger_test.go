package logger

import (
	"bytes"
	"os"
	"strings"
	"testing"
)

func TestNewLogger(t *testing.T) {
	logger := NewLogger(false, "")
	logger.Info().Msg("test")
}

func TestNewLoggerFile(t *testing.T) {
	logPath := "./testdata/test.log"
	logger := NewLogger(true, logPath)
	defer func() {
		logger.CLose()
		os.Remove(logPath)
	}()
	logger.Info().Msg("test")

	// read log file, if not exist or empty, test fail.
	file, err := os.Open(logPath)
	if err != nil {
		t.Fatal(err)
	}
	defer file.Close()
	stat, err := file.Stat()
	if err != nil {
		t.Fatal(err)
	}
	if stat.Size() == 0 {
		t.Fatal("log file is empty")
	}
}

func TestRedactingWriterMasksSecrets(t *testing.T) {
	var out bytes.Buffer
	writer := RedactingWriter(&out)
	// Split across writes: masking happens per completed line.
	if _, err := writer.Write([]byte("GET https://cdn.example.com/file.zip?sig=abc")); err != nil {
		t.Fatal(err)
	}
	if out.Len() != 0 {
		t.Fatalf("partial line must be buffered, got %q", out.String())
	}
	if _, err := writer.Write([]byte("123 failed\nCookie: session=secret\nplain line\n")); err != nil {
		t.Fatal(err)
	}
	got := out.String()
	for _, secret := range []string{"abc123", "session=secret"} {
		if strings.Contains(got, secret) {
			t.Errorf("log output %q still contains %q", got, secret)
		}
	}
	if !strings.Contains(got, "plain line") {
		t.Errorf("ordinary log line lost: %q", got)
	}
}

func TestLoggerCloseWithoutFile(t *testing.T) {
	logger := NewLogger(false, "")
	logger.CLose() // must not panic when logging to stdout
}
