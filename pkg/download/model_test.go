package download

import (
	"encoding/json"
	"testing"
	"time"

	"github.com/GopeedLab/gopeed/internal/fetcher"
	"github.com/GopeedLab/gopeed/pkg/base"
)

func TestTransferSpeedWithUnevenSamples(t *testing.T) {
	var task Task
	for _, sample := range []struct {
		bytes   int64
		seconds float64
	}{
		{1000, 1},
		{2000, 2},
		{4000, 4},
		{6000, 6},
	} {
		if got := task.updateSpeed(sample.bytes, sample.seconds); got != 1000 {
			t.Errorf("download speed after %v seconds = %d, want 1000", sample.seconds, got)
		}
		if got := task.updateUploadSpeed(sample.bytes, sample.seconds); got != 1000 {
			t.Errorf("upload speed after %v seconds = %d, want 1000", sample.seconds, got)
		}
	}
}

func TestCalcSpeedResetOnRollback(t *testing.T) {
	speedArr := []speedSample{{1024, 1}, {2048, 1}, {4096, 1}}

	if got := calcSpeed(&speedArr, -512, 1); got != 0 {
		t.Fatalf("calcSpeed() = %d, want 0 after rollback", got)
	}
	if len(speedArr) != 0 {
		t.Fatalf("speed window len = %d, want 0 after rollback", len(speedArr))
	}

	if got := calcSpeed(&speedArr, 1024, 1); got != 1024 {
		t.Fatalf("calcSpeed() = %d, want 1024 after reset", got)
	}
}

func TestSampleSecondsUsesThePreviousSuccessfulSample(t *testing.T) {
	start := time.Now()
	var last time.Time
	if got := sampleSeconds(&last, start); got != 0 {
		t.Fatalf("first sample elapsed = %v, want 0", got)
	}
	if got := sampleSeconds(&last, start.Add(1500*time.Millisecond)); got != 1.5 {
		t.Fatalf("elapsed after a delayed sample = %v, want 1.5", got)
	}
	if got := sampleSeconds(&last, start.Add(2*time.Second)); got != 0.5 {
		t.Fatalf("elapsed after the next sample = %v, want 0.5", got)
	}
}

func TestTaskNameGuards(t *testing.T) {
	var nilTask *Task
	cases := []struct {
		name string
		task *Task
		want string
	}{
		{"nil task", nilTask, "unknown"},
		{"nil meta", &Task{}, "unknown"},
		{"nil opts and req", &Task{Meta: &fetcher.FetcherMeta{}}, "unknown"},
		{"custom name", &Task{Meta: &fetcher.FetcherMeta{Opts: &base.Options{Name: "custom.bin"}}}, "custom.bin"},
		{"folder name", &Task{Meta: &fetcher.FetcherMeta{Res: &base.Resource{Name: "folder"}}}, "folder"},
		{"empty files", &Task{Meta: &fetcher.FetcherMeta{Res: &base.Resource{Files: []*base.FileInfo{}}}}, "unknown"},
		{"nil first file", &Task{Meta: &fetcher.FetcherMeta{Res: &base.Resource{Files: []*base.FileInfo{nil}}}}, "unknown"},
		{"empty first file name", &Task{Meta: &fetcher.FetcherMeta{Res: &base.Resource{Files: []*base.FileInfo{{}}}}}, "unknown"},
		{"first file", &Task{Meta: &fetcher.FetcherMeta{Res: &base.Resource{Files: []*base.FileInfo{{Name: "a.bin"}}}}}, "a.bin"},
	}
	for _, tt := range cases {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.task.Name(); got != tt.want {
				t.Fatalf("Name() = %q, want %q", got, tt.want)
			}
		})
	}
}

func TestTaskUnmarshalNullProgress(t *testing.T) {
	for _, raw := range []string{
		`{"id":"a","progress":null}`,
		`{"id":"b"}`,
	} {
		var task Task
		if err := json.Unmarshal([]byte(raw), &task); err != nil {
			t.Fatalf("Unmarshal(%s) error = %v", raw, err)
		}
		if task.Progress == nil {
			t.Fatalf("Unmarshal(%s) left Progress nil", raw)
		}
	}
	var task Task
	if err := json.Unmarshal([]byte(`{"id":"c","progress":{"used":42}}`), &task); err != nil {
		t.Fatal(err)
	}
	if task.Progress == nil || task.Progress.Used != 42 {
		t.Fatalf("Progress = %+v, want Used 42", task.Progress)
	}
	if NewTask().Progress == nil {
		t.Fatal("NewTask() left Progress nil")
	}
}
