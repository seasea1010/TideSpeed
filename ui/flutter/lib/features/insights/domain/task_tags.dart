import '../../tasks/domain/task_record.dart';

/// Tags live in the existing request-labels map under one key, comma-joined,
/// so no schema change is needed on either side.
const taskTagsLabel = 'tidespeed.tags'; // mirrors Request.tagsLabel

List<String> parseTaskTags(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  final seen = <String>{};
  return [
    for (final part in raw.split(','))
      if (part.trim().isNotEmpty && seen.add(part.trim())) part.trim(),
  ];
}

String encodeTaskTags(Iterable<String> tags) => parseTaskTags(tags.join(',')).join(',');

/// A named, condition-based view over the task list. Conditions combine
/// with AND; a null condition matches everything.
class SmartFolder {
  const SmartFolder({required this.id, this.status, this.tag, this.minBytes, this.extension});

  final String id;
  final TaskStatus? status;
  final String? tag;
  final int? minBytes;
  final String? extension;

  bool matches(TaskRecord task) {
    if (status != null && task.status != status) return false;
    if (tag != null && !task.tags.contains(tag)) return false;
    if (minBytes != null && (task.totalBytes ?? task.downloadedBytes ?? 0) < minBytes!) return false;
    if (extension != null && !task.name.toLowerCase().endsWith('.$extension')) return false;
    return true;
  }
}

/// Built-in smart folders shown above the task list.
const builtinSmartFolders = <SmartFolder>[
  SmartFolder(id: 'large', minBytes: 1024 * 1024 * 1024),
  SmartFolder(id: 'archives', extension: 'zip'),
  SmartFolder(id: 'untagged'),
];

bool isUntaggedFolder(SmartFolder folder) => folder.id == 'untagged';

bool smartFolderMatches(SmartFolder folder, TaskRecord task) =>
    isUntaggedFolder(folder) ? task.tags.isEmpty : folder.matches(task);
