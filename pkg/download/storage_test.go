package download

import "testing"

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
