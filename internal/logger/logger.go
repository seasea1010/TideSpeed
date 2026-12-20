package logger

import (
	"bytes"
	"io"
	"os"
	"path/filepath"
	"sync"

	"github.com/GopeedLab/gopeed/pkg/util"
	"github.com/rs/zerolog"
)

type Logger struct {
	zerolog.Logger
	logFile *os.File
}

func (l *Logger) CLose() {
	if l == nil || l.logFile == nil {
		return
	}
	l.logFile.Close()
}

// redactingWriter masks secrets (URL query strings, credentials,
// cookies, tokens; see util.RedactSecrets) in log output before it
// reaches the destination. Output is processed line by line so a secret
// split across Write calls is still caught; log writers terminate every
// event with a newline.
type redactingWriter struct {
	mu      sync.Mutex
	out     io.Writer
	pending []byte
}

// RedactingWriter wraps out so secrets are masked in anything written
// through it. Every log destination should go through this.
func RedactingWriter(out io.Writer) io.Writer {
	if out == nil {
		return io.Discard
	}
	return &redactingWriter{out: out}
}

func (w *redactingWriter) Write(data []byte) (int, error) {
	w.mu.Lock()
	defer w.mu.Unlock()
	w.pending = append(w.pending, data...)
	for {
		index := bytes.IndexByte(w.pending, '\n')
		if index < 0 {
			break
		}
		line := w.pending[:index+1]
		w.pending = w.pending[index+1:]
		if _, err := io.WriteString(w.out, util.RedactSecrets(string(line))); err != nil {
			return len(data), err
		}
	}
	// A single event without a newline must not buffer without bound.
	if len(w.pending) > 1<<20 {
		if _, err := io.WriteString(w.out, util.RedactSecrets(string(w.pending))); err != nil {
			return len(data), err
		}
		w.pending = w.pending[:0]
	}
	return len(data), nil
}

// NewLogger create a new logger
func NewLogger(logFile bool, logPath string) *Logger {
	var out io.Writer
	if logFile {
		// log to file
		logDir := filepath.Dir(logPath)
		if err := util.CreateDirIfNotExist(logDir); err != nil {
			panic(err)
		}
		var (
			logfile *os.File
			err     error
		)
		logfile, err = os.OpenFile(logPath, os.O_CREATE|os.O_WRONLY|os.O_APPEND, 0666)
		if err != nil {
			panic(err)
		}
		out = logfile
	} else {
		out = os.Stdout
	}

	logger := &Logger{}
	if logFile {
		logger.logFile = out.(*os.File)
	}
	logger.Logger = zerolog.New(zerolog.ConsoleWriter{
		NoColor:    true,
		Out:        RedactingWriter(out),
		TimeFormat: "2006-01-02 15:04:05",
	}).With().Timestamp().Logger()
	return logger
}
