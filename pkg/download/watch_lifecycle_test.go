package download

import (
	"errors"
	"sync/atomic"
	"testing"
	"time"

	"github.com/GopeedLab/gopeed/internal/fetcher"
	"github.com/GopeedLab/gopeed/pkg/base"
)

// A fetcher whose Wait returns ErrPaused on pause must release the
// completion watcher instead of leaking it parked in Wait.
func TestWatchExitsOnErrPaused(t *testing.T) {
	manager := &generationTestManager{holdOpen: true}
	d := testBackendDownloader(t, manager)
	id, err := d.CreateDirect(&base.Request{URL: "generation://pause-watch"}, &base.Options{Path: t.TempDir()})
	if err != nil {
		t.Fatal(err)
	}
	waitForTaskStatus(t, d, id, base.DownloadStatusRunning, 2*time.Second)
	deadline := time.Now().Add(2 * time.Second)
	for {
		if _, watching := d.watchedTasks.Load(id); watching {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("watcher never started")
		}
		time.Sleep(10 * time.Millisecond)
	}
	task := d.GetTask(id)
	task.fetcher.(*generationTestFetcher).done <- fetcher.ErrPaused
	deadline = time.Now().Add(2 * time.Second)
	for {
		if _, watching := d.watchedTasks.Load(id); !watching {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("watcher leaked after ErrPaused")
		}
		time.Sleep(10 * time.Millisecond)
	}
}

// failSecondPreparedPutStorage fails the second prepared-task snapshot
// write: the first is preparation, the second is the save right after
// the fetcher started.
type failSecondPreparedPutStorage struct {
	Storage
	preparedPuts atomic.Int32
}

func (s *failSecondPreparedPutStorage) Put(bucket string, key string, value any) error {
	if bucket == bucketTask {
		if task, ok := value.(*Task); ok && !task.NeedsPreparation {
			if s.preparedPuts.Add(1) == 2 {
				return errors.New("started task snapshot write failed")
			}
		}
	}
	return s.Storage.Put(bucket, key, value)
}

// A save failure right after Start must not orphan the running
// download: watch still starts and observes completion.
func TestStartSaveFailureStillWatches(t *testing.T) {
	manager := &generationTestManager{holdOpen: true}
	storage := &failSecondPreparedPutStorage{Storage: NewMemStorage()}
	d := NewDownloader(&DownloaderConfig{
		Storage:       storage,
		StorageDir:    t.TempDir(),
		TempDir:       t.TempDir(),
		FetchManagers: []fetcher.FetcherManager{manager},
	})
	if err := d.Setup(); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = d.Close() })

	id, err := d.CreateDirect(&base.Request{URL: "generation://orphan"}, &base.Options{Path: t.TempDir()})
	if err != nil {
		t.Fatal(err)
	}
	waitForTaskStatus(t, d, id, base.DownloadStatusRunning, 2*time.Second)
	deadline := time.Now().Add(2 * time.Second)
	for {
		if _, watching := d.watchedTasks.Load(id); watching {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("watch never started after start-save failure; download orphaned")
		}
		time.Sleep(10 * time.Millisecond)
	}
	if storage.preparedPuts.Load() < 2 {
		t.Fatalf("prepared puts = %d, save failure was not exercised", storage.preparedPuts.Load())
	}
	task := d.GetTask(id)
	task.fetcher.(*generationTestFetcher).done <- nil
	waitForTaskStatus(t, d, id, base.DownloadStatusDone, 2*time.Second)
}
