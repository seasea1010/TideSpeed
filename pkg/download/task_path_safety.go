package download

import (
	"errors"
	"fmt"
	"path/filepath"
	"strings"

	"github.com/GopeedLab/gopeed/internal/fetcher"
	"github.com/GopeedLab/gopeed/pkg/util"
)

// sanitizeTaskNames neutralizes path traversal in every name that later
// becomes a filesystem path: the user supplied rename, the resource
// (folder) name and each file name. Names come from servers, torrents and
// extension onResolve results, none of which may point outside the
// download directory ("../..", absolute paths, "a/b"). Directory
// components are stripped, keeping only the final element. A file's
// relative subdirectory (FileInfo.Path) is kept only when it stays inside
// the download directory; otherwise it is dropped.
//
// This runs at creation time. Tasks persisted before this check (or with
// hand-edited state) are still guarded at deletion time by
// validatedForceDeleteTarget.
func sanitizeTaskNames(meta *fetcher.FetcherMeta) {
	if meta == nil {
		return
	}
	if meta.Opts != nil {
		meta.Opts.Name = sanitizePathElement(meta.Opts.Name)
	}
	if meta.Res == nil {
		return
	}
	if meta.Res.Name != "" {
		// An empty resource name means "single file"; a traversal-only
		// folder name must not silently change that meaning.
		meta.Res.Name = sanitizePathElement(meta.Res.Name)
		if meta.Res.Name == "" {
			meta.Res.Name = "download"
		}
	}
	for _, file := range meta.Res.Files {
		if file == nil {
			continue
		}
		file.Name = sanitizePathElement(file.Name)
		if file.Name == "" {
			file.Name = "download"
		}
		file.Path = sanitizeRelativeDir(file.Path)
	}
}

// sanitizePathElement reduces a name to a single path element. Both slash
// spellings are treated as separators on every platform, so a name crafted
// for Windows cannot traverse on Linux or vice versa. "." and ".." become
// empty; callers that require a name fall back to their own default.
func sanitizePathElement(name string) string {
	name = strings.ReplaceAll(name, "\\", "/")
	if idx := strings.LastIndex(name, "/"); idx >= 0 {
		name = name[idx+1:]
	}
	name = strings.TrimSpace(name)
	if name == "." || name == ".." {
		return ""
	}
	return util.ReplaceInvalidFilename(name)
}

// sanitizeRelativeDir keeps a relative subdirectory only when it cannot
// escape its parent: no absolute paths, no ".." segments.
func sanitizeRelativeDir(dir string) string {
	dir = strings.ReplaceAll(strings.TrimSpace(dir), "\\", "/")
	if dir == "" || strings.HasPrefix(dir, "/") || filepath.IsAbs(dir) {
		return ""
	}
	parts := make([]string, 0)
	for _, part := range strings.Split(dir, "/") {
		part = strings.TrimSpace(part)
		if part == "" || part == "." {
			continue
		}
		if part == ".." {
			return ""
		}
		parts = append(parts, util.ReplaceInvalidFilename(part))
	}
	return strings.Join(parts, "/")
}

// validatedForceDeleteTarget returns the path a force delete may remove
// for this task, or an error when the recorded paths do not provably stay
// inside the task's download directory. The check runs on resolved paths
// (symlinks included) and requires the target to be strictly below the
// download directory: the directory itself, its parent, or anything
// reached through ".." or a symlink pointing out is refused, so a crafted
// task record can never turn force delete into an arbitrary RemoveAll.
func validatedForceDeleteTarget(task *Task) (target string, isDir bool, err error) {
	meta := task.Meta
	if meta == nil || meta.Opts == nil || meta.Res == nil {
		return "", false, errors.New("task metadata is incomplete, refusing to delete files")
	}
	downloadDir := strings.TrimSpace(meta.Opts.Path)
	if downloadDir == "" {
		return "", false, errors.New("task download directory is empty, refusing to delete files")
	}
	if meta.Res.Name != "" {
		target, isDir = meta.FolderPath(), true
	} else {
		if len(meta.Res.Files) == 0 || meta.Res.Files[0] == nil {
			return "", false, errors.New("task has no files, refusing to delete files")
		}
		target = meta.SingleFilepath()
	}
	if !isStrictlyWithinDir(downloadDir, target) {
		return "", false, fmt.Errorf("refusing to delete %q: outside the task download directory %q", target, downloadDir)
	}
	return target, isDir, nil
}

// isStrictlyWithinDir reports whether target resolves to a path strictly
// below dir (dir itself does not count).
func isStrictlyWithinDir(dir, target string) bool {
	resolvedDir, err := resolveDownloadPath(dir)
	if err != nil {
		return false
	}
	if filepath.Dir(resolvedDir) == resolvedDir {
		// The download directory is a filesystem root; everything is
		// "inside" it, which proves nothing.
		return false
	}
	resolvedTarget, err := resolveDownloadPath(target)
	if err != nil {
		return false
	}
	relative, err := filepath.Rel(foldPathForCompare(resolvedDir), foldPathForCompare(resolvedTarget))
	return err == nil && relative != "." && filepath.IsLocal(relative)
}
