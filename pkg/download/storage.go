package download

import (
	"encoding/json"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"reflect"
	"sync"
	"time"

	"go.etcd.io/bbolt"
)

type Storage interface {
	Setup(buckets []string) error
	Put(bucket string, key string, v any) error
	Get(bucket string, key string, v any) (bool, error)
	List(bucket string, v any) error
	Pop(bucket string, key string, v any) error
	Delete(bucket string, key string) error

	Close() error
	Clear() error
}

func changeValue(p any, v any) {
	if v == nil {
		return
	}
	rp := reflect.ValueOf(p)
	rv := reflect.ValueOf(v)
	if rv.Kind() == reflect.Slice {
		if rv.Len() == 0 {
			return
		}
		// get underlying type
		tp := reflect.TypeOf(p).Elem().Elem()
		for i := 0; i < rv.Len(); i++ {
			// convert to underlying type
			vv := rv.Index(i).Elem().Convert(tp)
			rp.Elem().Set(reflect.Append(rp.Elem(), vv))
		}
	} else if rv.Kind() == reflect.Ptr {
		rp.Elem().Set(rv.Elem())
	} else {
		rp.Elem().Set(rv)
	}
}

type MemStorage struct {
	lock *sync.RWMutex
	data map[string]map[string]any
}

func NewMemStorage() *MemStorage {
	return &MemStorage{
		lock: &sync.RWMutex{},
		data: make(map[string]map[string]any),
	}
}

func (n *MemStorage) Setup(buckets []string) error {
	n.lock.Lock()
	defer n.lock.Unlock()
	for _, bucket := range buckets {
		if _, ok := n.data[bucket]; !ok {
			n.data[bucket] = make(map[string]any)
		}
	}
	return nil
}

func (n *MemStorage) Put(bucket string, key string, v any) error {
	n.lock.Lock()
	defer n.lock.Unlock()
	if bucketData, ok := n.data[bucket]; ok {
		bucketData[key] = v
	}
	return nil
}

func (n *MemStorage) Get(bucket string, key string, v any) (bool, error) {
	n.lock.RLock()
	defer n.lock.RUnlock()
	if dv, ok := n.data[bucket][key]; ok {
		changeValue(v, dv)
		return true, nil
	}
	return false, nil
}

func (n *MemStorage) List(bucket string, v any) error {
	n.lock.RLock()
	defer n.lock.RUnlock()
	data := n.data[bucket]
	list := make([]any, 0)
	for _, v := range data {
		list = append(list, v)
	}
	changeValue(v, list)
	return nil
}

func (n *MemStorage) Pop(bucket string, key string, v any) error {
	n.lock.Lock()
	defer n.lock.Unlock()
	data := n.data[bucket]
	changeValue(v, data[key])
	delete(data, key)
	return nil
}

func (n *MemStorage) Delete(bucket string, key string) error {
	n.lock.Lock()
	defer n.lock.Unlock()
	delete(n.data[bucket], key)
	return nil
}

func (n *MemStorage) Close() error {
	return nil
}

func (n *MemStorage) Clear() error {
	n.lock.Lock()
	defer n.lock.Unlock()
	n.data = make(map[string]map[string]any)
	return nil
}

const (
	dbFile = "tidespeed.db"
)

type BoltStorage struct {
	db   *bbolt.DB
	path string
	// err records a failed open. It is returned by Setup (and every
	// other operation) instead of panicking in the constructor, so a
	// locked or corrupt database surfaces as a startup error.
	err error
}

// boltOpenTimeout bounds waiting for the database file lock: a second
// instance holding the lock must produce an error, not an endless hang.
const boltOpenTimeout = 5 * time.Second

// OpenBoltStorage opens the database and reports failure as an error.
func OpenBoltStorage(dir string) (*BoltStorage, error) {
	if err := os.MkdirAll(dir, 0755); err != nil {
		return nil, err
	}
	path := filepath.Join(dir, dbFile)
	db, err := bbolt.Open(path, 0600, &bbolt.Options{Timeout: boltOpenTimeout})
	if err != nil {
		return nil, err
	}
	return &BoltStorage{db: db, path: path}, nil
}

// NewBoltStorage keeps the historical constructor shape for callers
// that cannot handle an error here; a failed open is stored and
// returned by Setup and every other operation instead of panicking.
func NewBoltStorage(dir string) *BoltStorage {
	storage, err := OpenBoltStorage(dir)
	if err != nil {
		return &BoltStorage{path: filepath.Join(dir, dbFile), err: err}
	}
	return storage
}

func (b *BoltStorage) openErr() error {
	if b.err != nil {
		return b.err
	}
	if b.db == nil {
		return fmt.Errorf("storage is not open")
	}
	return nil
}

func (b *BoltStorage) Setup(buckets []string) error {
	if err := b.openErr(); err != nil {
		return err
	}
	return b.db.Update(func(tx *bbolt.Tx) error {
		for _, bucket := range buckets {
			_, err := tx.CreateBucketIfNotExists([]byte(bucket))
			if err != nil {
				return err
			}
		}
		return nil
	})
}

func (b *BoltStorage) Put(bucket string, key string, v any) error {
	if err := b.openErr(); err != nil {
		return err
	}
	buf, err := json.Marshal(v)
	if err != nil {
		return err
	}
	return b.db.Update(func(tx *bbolt.Tx) error {
		b := tx.Bucket([]byte(bucket))
		if b == nil {
			return fmt.Errorf("storage bucket %q does not exist", bucket)
		}
		return b.Put([]byte(key), buf)
	})
}

func (b *BoltStorage) Get(bucket string, key string, v any) (bool, error) {
	if err := b.openErr(); err != nil {
		return false, err
	}
	var data []byte
	err := b.db.View(func(tx *bbolt.Tx) error {
		b := tx.Bucket([]byte(bucket))
		if b == nil {
			return nil
		}
		// Copy out of the mmap: the slice is only valid inside the
		// transaction, and unmarshalling after it races with writers.
		if raw := b.Get([]byte(key)); raw != nil {
			data = append([]byte(nil), raw...)
		}
		return nil
	})
	if err != nil {
		return false, err
	}
	if data == nil {
		return false, nil
	}
	if err := json.Unmarshal(data, v); err != nil {
		return false, err
	}
	return true, nil
}

func (b *BoltStorage) List(bucket string, v any) error {
	if err := b.openErr(); err != nil {
		return err
	}
	list := make([]any, 0)
	tv := reflect.TypeOf(v).Elem().Elem()
	if err := b.db.View(func(tx *bbolt.Tx) error {
		b := tx.Bucket([]byte(bucket))
		if b == nil {
			// A bucket that was never created lists as empty instead of
			// panicking on a nil bucket.
			return nil
		}
		return b.ForEach(func(k, v []byte) error {
			data := reflect.New(tv.Elem()).Interface()
			if err := json.Unmarshal(v, &data); err != nil {
				// One corrupt record must not take down the whole list
				// (and with it startup): skip it and keep the rest. The
				// record is left in place so it can be inspected or
				// removed deliberately instead of being silently dropped.
				log.Printf("skip corrupt storage record bucket=%q key=%q: %v", bucket, string(k), err)
				return nil
			}
			if data == nil || (reflect.ValueOf(data).Kind() == reflect.Ptr && reflect.ValueOf(data).IsNil()) {
				// A stored JSON null decodes to a nil entry, which would
				// panic changeValue and every later consumer.
				log.Printf("skip empty storage record bucket=%q key=%q", bucket, string(k))
				return nil
			}
			list = append(list, data)
			return nil
		})
	}); err != nil {
		return err
	}
	changeValue(v, list)
	return nil
}

func (b *BoltStorage) Pop(bucket string, key string, v any) error {
	if err := b.openErr(); err != nil {
		return err
	}
	var data []byte
	err := b.db.Update(func(tx *bbolt.Tx) error {
		b := tx.Bucket([]byte(bucket))
		if b == nil {
			return nil
		}
		kb := []byte(key)
		// Copy before deleting: the mmap slice dies with the transaction.
		if raw := b.Get(kb); raw != nil {
			data = append([]byte(nil), raw...)
		}
		return b.Delete(kb)
	})
	if err != nil {
		return err
	}
	if len(data) == 0 {
		return nil
	}
	return json.Unmarshal(data, v)
}

func (b *BoltStorage) Delete(bucket string, key string) error {
	if err := b.openErr(); err != nil {
		return err
	}
	return b.db.Update(func(tx *bbolt.Tx) error {
		b := tx.Bucket([]byte(bucket))
		if b == nil {
			return nil
		}
		return b.Delete([]byte(key))
	})
}

func (b *BoltStorage) Close() error {
	if b.db == nil {
		return nil
	}
	return b.db.Close()
}

func (b *BoltStorage) Clear() error {
	if err := b.Close(); err != nil {
		return err
	}
	if err := os.Remove(b.path); err != nil {
		return err
	}
	return nil
}
