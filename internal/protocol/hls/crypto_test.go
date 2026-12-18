package hls

import (
	"bytes"
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"io"
	"testing"
	"testing/iotest"
)

func pkcs7Pad(data []byte, blockSize int) []byte {
	pad := blockSize - len(data)%blockSize
	return append(data, bytes.Repeat([]byte{byte(pad)}, pad)...)
}

func encryptForTest(plain, key, iv []byte) []byte {
	padded := pkcs7Pad(plain, aes.BlockSize)
	block, _ := aes.NewCipher(key)
	encrypted := make([]byte, len(padded))
	cipher.NewCBCEncrypter(block, iv).CryptBlocks(encrypted, padded)
	return encrypted
}

func decryptStreamForTest(t *testing.T, src io.Reader, key, iv []byte) ([]byte, error) {
	t.Helper()
	var out bytes.Buffer
	n, err := decryptAES128Stream(&out, src, key, iv)
	if err == nil && n != int64(out.Len()) {
		t.Errorf("reported written %d, buffer holds %d", n, out.Len())
	}
	return out.Bytes(), err
}

func TestDecryptAES128StreamRoundtrip(t *testing.T) {
	key := make([]byte, 16)
	iv := make([]byte, 16)
	if _, err := rand.Read(key); err != nil {
		t.Fatal(err)
	}
	if _, err := rand.Read(iv); err != nil {
		t.Fatal(err)
	}
	plain := []byte("hello hls segment payload, padded to block size!")
	encrypted := encryptForTest(plain, key, iv)

	got, err := decryptStreamForTest(t, bytes.NewReader(encrypted), key, iv)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(got, plain) {
		t.Errorf("roundtrip mismatch: %q", got)
	}

	// One byte at a time: block boundaries must not depend on read sizes.
	got, err = decryptStreamForTest(t, iotest.OneByteReader(bytes.NewReader(encrypted)), key, iv)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(got, plain) {
		t.Errorf("one-byte-reader roundtrip mismatch: %q", got)
	}
}

func TestDecryptAES128StreamLarge(t *testing.T) {
	key := []byte("0123456789abcdef")
	iv := []byte("fedcba9876543210")
	// Larger than the internal 64 KiB chunk and not block aligned, so the
	// held-back final block and padding strip cross chunk boundaries.
	plain := make([]byte, 300_001)
	for i := range plain {
		plain[i] = byte(i * 31)
	}
	encrypted := encryptForTest(plain, key, iv)
	got, err := decryptStreamForTest(t, bytes.NewReader(encrypted), key, iv)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(got, plain) {
		t.Error("large stream roundtrip mismatch")
	}
}

func TestDecryptAES128StreamInvalidInput(t *testing.T) {
	key := make([]byte, 16)
	iv := make([]byte, 16)
	if _, err := decryptStreamForTest(t, bytes.NewReader([]byte{1, 2, 3}), key, iv); err == nil {
		t.Error("non-block-aligned data should fail")
	}
	if _, err := decryptStreamForTest(t, bytes.NewReader(nil), key, iv); err == nil {
		t.Error("empty data should fail")
	}
	if _, err := decryptStreamForTest(t, bytes.NewReader(make([]byte, 16)), make([]byte, 15), iv); err == nil {
		t.Error("short key should fail")
	}
	if _, err := decryptStreamForTest(t, bytes.NewReader(make([]byte, 16)), key, make([]byte, 15)); err == nil {
		t.Error("short IV should fail")
	}
	if _, err := decryptStreamForTest(t, bytes.NewReader(make([]byte, 16)), key, iv); err == nil {
		t.Error("all-zero block has invalid padding and should fail")
	}
	// Truncated ciphertext: a valid prefix cut mid-block must fail instead
	// of silently producing partial plaintext as success.
	encrypted := encryptForTest([]byte("hello hls segment payload, padded to block size!"), key, iv)
	if _, err := decryptStreamForTest(t, bytes.NewReader(encrypted[:len(encrypted)-1]), key, iv); err == nil {
		t.Error("truncated data should fail")
	}
}

func TestSequenceIV(t *testing.T) {
	iv := sequenceIV(1)
	if len(iv) != 16 || iv[15] != 1 {
		t.Errorf("sequence 1 IV wrong: %v", iv)
	}
	iv = sequenceIV(0x0102030405060708)
	for i, want := range []byte{1, 2, 3, 4, 5, 6, 7, 8} {
		if iv[8+i] != want {
			t.Errorf("sequence IV byte %d: want %d got %d", i, want, iv[8+i])
		}
	}
}
