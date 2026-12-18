package hls

import (
	"crypto/aes"
	"crypto/cipher"
	"errors"
	"fmt"
	"io"
)

// decryptAES128Stream decrypts an AES-128-CBC stream from src into dst
// without holding the whole segment in memory: only one read chunk plus the
// final block are buffered. The last block is held back until EOF because
// its PKCS7 padding can only be validated and stripped once the stream is
// known to be complete. Partial plaintext may already have been written to
// dst when an error is returned (truncated stream, bad padding, read or
// write failure); the caller must discard dst in that case.
func decryptAES128Stream(dst io.Writer, src io.Reader, key, iv []byte) (int64, error) {
	if len(key) != 16 {
		return 0, fmt.Errorf("invalid AES-128 key size %d", len(key))
	}
	if len(iv) != 16 {
		return 0, fmt.Errorf("invalid AES-128 IV size %d", len(iv))
	}
	block, err := aes.NewCipher(key)
	if err != nil {
		return 0, err
	}
	decrypter := cipher.NewCBCDecrypter(block, iv)

	var written, total int64
	buf := make([]byte, 0, 64<<10+aes.BlockSize)
	chunk := make([]byte, 64<<10)
	for {
		n, readErr := src.Read(chunk)
		if n > 0 {
			total += int64(n)
			buf = append(buf, chunk[:n]...)
			// Decrypt every complete block except the last one, which is
			// kept for the padding check at EOF.
			if decryptable := (len(buf)/aes.BlockSize - 1) * aes.BlockSize; decryptable > 0 {
				decrypter.CryptBlocks(buf[:decryptable], buf[:decryptable])
				if _, err := dst.Write(buf[:decryptable]); err != nil {
					return written, err
				}
				written += int64(decryptable)
				buf = append(buf[:0], buf[decryptable:]...)
			}
		}
		if readErr != nil {
			if errors.Is(readErr, io.EOF) {
				break
			}
			return written, readErr
		}
	}
	if total == 0 || total%aes.BlockSize != 0 {
		return written, fmt.Errorf("invalid AES-128 data size %d", total)
	}
	// total is block aligned and at most one block plus a partial block was
	// ever held back, so exactly the final block remains.
	if len(buf) != aes.BlockSize {
		return written, fmt.Errorf("invalid AES-128 data size %d", total)
	}
	decrypter.CryptBlocks(buf, buf)
	plain, err := pkcs7Unpad(buf, aes.BlockSize)
	if err != nil {
		return written, err
	}
	if _, err := dst.Write(plain); err != nil {
		return written, err
	}
	written += int64(len(plain))
	return written, nil
}

func pkcs7Unpad(data []byte, blockSize int) ([]byte, error) {
	if len(data) == 0 {
		return nil, fmt.Errorf("empty plaintext")
	}
	pad := int(data[len(data)-1])
	if pad == 0 || pad > blockSize || pad > len(data) {
		return nil, fmt.Errorf("invalid PKCS7 padding")
	}
	for _, b := range data[len(data)-pad:] {
		if int(b) != pad {
			return nil, fmt.Errorf("invalid PKCS7 padding")
		}
	}
	return data[:len(data)-pad], nil
}

// sequenceIV derives the default per-segment IV mandated by RFC 8216: the
// segment media sequence number as a 16-byte big-endian integer.
func sequenceIV(sequence int64) []byte {
	iv := make([]byte, 16)
	iv[8] = byte(sequence >> 56)
	iv[9] = byte(sequence >> 48)
	iv[10] = byte(sequence >> 40)
	iv[11] = byte(sequence >> 32)
	iv[12] = byte(sequence >> 24)
	iv[13] = byte(sequence >> 16)
	iv[14] = byte(sequence >> 8)
	iv[15] = byte(sequence)
	return iv
}
