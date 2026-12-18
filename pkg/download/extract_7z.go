package download

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"github.com/bodgit/sevenzip"
)

// extractSevenZipMultiPart extracts a multi-part 7z archive using bodgit/sevenzip directly
// The mholt/archives wrapper doesn't properly handle multi-part 7z files because it uses
// io.SectionReader which can only see the first part. The bodgit/sevenzip library's
// OpenReaderWithPassword function handles multi-part files automatically when given the .001 file path.
//
// The same safety rules as extractFile apply: existing files are never
// overwritten (renamed on collision), total size and entry count are capped,
// modes are masked to plain permission bits, symlink/special entries are
// skipped, and extraction never writes through an existing symlink.
func extractSevenZipMultiPart(firstPartPath string, destDir string, password string, progressCallback ExtractProgressCallback) error {
	// Use bodgit/sevenzip directly - it automatically handles .001, .002, etc. files
	var reader *sevenzip.ReadCloser
	var err error

	if password != "" {
		reader, err = sevenzip.OpenReaderWithPassword(firstPartPath, password)
	} else {
		reader, err = sevenzip.OpenReader(firstPartPath)
	}
	if err != nil {
		return err
	}
	defer reader.Close()

	// Create destination directory
	if err := os.MkdirAll(destDir, 0755); err != nil {
		return err
	}

	limiter := newExtractLimiter(sevenZipArchiveSize(firstPartPath))

	// Count total files for progress (only entries that will be extracted)
	totalFiles := 0
	for _, f := range reader.File {
		if isExtractableSevenZipFile(f) {
			totalFiles++
		}
	}

	// Extract files with progress tracking
	extractedFiles := 0
	for _, f := range reader.File {
		if err := limiter.addEntry(); err != nil {
			return err
		}
		relPath, ok := safeRelPath(f.Name)
		if !ok || relPath == "." {
			continue
		}
		mode := f.Mode()
		if mode&os.ModeSymlink != 0 {
			continue
		}
		if f.FileInfo().IsDir() {
			if err := ensureSafeDir(destDir, relPath, sanitizedDirPerm(mode)); err != nil {
				return err
			}
			continue
		}
		if !mode.IsRegular() {
			continue
		}
		destPath := filepath.Join(destDir, relPath)
		if err := ensureSafeDir(destDir, filepath.Dir(relPath), 0755); err != nil {
			return err
		}

		// Extract file - open, copy, close immediately (as recommended by bodgit/sevenzip)
		if err := extractSevenZipFile(f, destPath, limiter); err != nil {
			return err
		}

		extractedFiles++
		if progressCallback != nil && totalFiles > 0 {
			progress := int(float64(extractedFiles) / float64(totalFiles) * 100)
			progressCallback(extractedFiles, totalFiles, progress)
		}
	}

	return nil
}

func isExtractableSevenZipFile(f *sevenzip.File) bool {
	mode := f.Mode()
	return !f.FileInfo().IsDir() && mode&os.ModeSymlink == 0 && mode.IsRegular()
}

// sevenZipArchiveSize sums the sizes of consecutive volume files
// (name.7z.001, name.7z.002, ...) for the extraction size limit. It returns
// 0 when the size cannot be determined, meaning only the absolute cap applies.
func sevenZipArchiveSize(firstPartPath string) int64 {
	if !strings.HasSuffix(firstPartPath, ".001") {
		if info, err := os.Stat(firstPartPath); err == nil {
			return info.Size()
		}
		return 0
	}
	base := strings.TrimSuffix(firstPartPath, "001")
	var total int64
	for i := 1; i <= 10000; i++ {
		info, err := os.Stat(fmt.Sprintf("%s%03d", base, i))
		if err != nil {
			break
		}
		total += info.Size()
	}
	return total
}

// extractSevenZipFile extracts a single file from a 7z archive
// This follows the bodgit/sevenzip recommended pattern of closing rc before processing the next file
func extractSevenZipFile(f *sevenzip.File, destPath string, limiter *extractLimiter) error {
	rc, err := f.Open()
	if err != nil {
		return err
	}
	defer rc.Close()

	perm := sanitizedFilePerm(f.Mode())
	outFile, actualPath, err := createFileExclusive(destPath, perm)
	if err != nil {
		return err
	}
	err = limiter.copyTo(outFile, rc)
	if closeErr := outFile.Close(); err == nil {
		err = closeErr
	}
	if err != nil {
		// Remove the partial file we created (never a pre-existing one).
		_ = os.Remove(actualPath)
		return err
	}
	return os.Chmod(actualPath, perm)
}
