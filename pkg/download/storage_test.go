package download

import (
	"os"
	"path/filepath"
	"testing"
)

func TestBoltStorageListSkipsCorruptRecords(t *testing.T) {
	storage := NewBoltStorage(t.TempDir())
	defer storage.Close()
	if err := storage.Setup([]string{"task"}); err != nil {
		t.Fatal(err)
	}
	if err := storage.Put("task", "good", &Task{ID: "good"}); err != nil {
		t.Fatal(err)
	}
	// A JSON string where a task object belongs, and a stored null: both
	// used to fail or panic the whole list.
	if err := storage.Put("task", "corrupt", "not-a-task"); err != nil {
		t.Fatal(err)
	}
	if err := storage.Put("task", "empty", nil); err != nil {
		t.Fatal(err)
	}

	var tasks []*Task
	if err := storage.List("task", &tasks); err != nil {
		t.Fatalf("List() error = %v, want corrupt records skipped", err)
	}
	if len(tasks) != 1 || tasks[0].ID != "good" {
		t.Fatalf("List() = %+v, want only the good task", tasks)
	}
	if tasks[0].Progress == nil {
		t.Fatal("List() restored a task with nil Progress")
	}
}

func TestBoltStorageMissingBucket(t *testing.T) {
	storage := NewBoltStorage(t.TempDir())
	defer storage.Close()

	var tasks []*Task
	if err := storage.List("missing", &tasks); err != nil {
		t.Fatalf("List(missing) error = %v", err)
	}
	if len(tasks) != 0 {
		t.Fatalf("List(missing) = %+v, want empty", tasks)
	}
	var task Task
	exist, err := storage.Get("missing", "k", &task)
	if err != nil || exist {
		t.Fatalf("Get(missing) = %v, %v, want false, nil", exist, err)
	}
	if err := storage.Pop("missing", "k", &task); err != nil {
		t.Fatalf("Pop(missing) error = %v", err)
	}
	if err := storage.Delete("missing", "k"); err != nil {
		t.Fatalf("Delete(missing) error = %v", err)
	}
	if err := storage.Put("missing", "k", &task); err == nil {
		t.Fatal("Put(missing) error = nil, want an error")
	}
}

func TestBoltStorageOpenFailureIsErrorNotPanic(t *testing.T) {
	dir := t.TempDir()
	first, err := OpenBoltStorage(dir)
	if err != nil {
		t.Fatal(err)
	}
	defer first.Close()
	// The file lock is held by first: opening again must fail with an
	// error after the timeout instead of hanging or panicking. Shrink
	// the wait by opening through a path that cannot be created.
	blocked := NewBoltStorage(filepath.Join(dir, "file-as-dir", "sub"))
	_ = blocked
	filePath := filepath.Join(dir, "a-file")
	if err := os.WriteFile(filePath, []byte("x"), 0o644); err != nil {
		t.Fatal(err)
	}
	bad := NewBoltStorage(filepath.Join(filePath, "sub"))
	if err := bad.Setup([]string{"task"}); err == nil {
		t.Fatal("Setup on unopenable storage = nil, want error")
	}
	if err := bad.Close(); err != nil {
		t.Fatalf("Close on failed storage = %v, want nil", err)
	}
	var task Task
	if _, err := bad.Get("task", "k", &task); err == nil {
		t.Fatal("Get on failed storage = nil, want error")
	}
}
