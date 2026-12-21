import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/features/insights/application/clipboard_watcher.dart';
import 'package:gopeed/features/insights/domain/download_stats.dart';
import 'package:gopeed/features/insights/domain/task_tags.dart';
import 'package:gopeed/features/tasks/domain/task_record.dart';

TaskRecord task({
  String id = '1',
  String name = 'file.zip',
  String url = 'https://example.com/file.zip',
  TaskStatus status = TaskStatus.completed,
  int downloaded = 100,
  int? total = 100,
  DateTime? doneAt,
  List<String> tags = const [],
}) => TaskRecord(
  id: id,
  name: name,
  status: status,
  downloaded: '$downloaded',
  url: url,
  storagePath: '/tmp/$name',
  files: const [],
  uploading: false,
  downloadedBytes: downloaded,
  totalBytes: total,
  doneAt: doneAt,
  tags: tags,
);

void main() {
  group('tags', () {
    test('parse trims, dedupes, drops empties', () {
      expect(parseTaskTags(' 仕事, ゲーム ,仕事,,'), ['仕事', 'ゲーム']);
      expect(parseTaskTags(null), isEmpty);
      expect(encodeTaskTags(['a', ' a ', 'b']), 'a,b');
    });

    test('smart folders match by size, extension, untagged', () {
      final big = task(total: 2 * 1024 * 1024 * 1024);
      expect(smartFolderMatches(builtinSmartFolders[0], big), isTrue);
      expect(smartFolderMatches(builtinSmartFolders[0], task()), isFalse);
      expect(smartFolderMatches(builtinSmartFolders[1], task()), isTrue);
      expect(smartFolderMatches(builtinSmartFolders[2], task()), isTrue);
      expect(smartFolderMatches(builtinSmartFolders[2], task(tags: ['x'])), isFalse);
    });

    test('a group carrying member tags is not untagged and matches its tag', () {
      // Group records carry the union of member tags (see task_record), so
      // the same checks that run on single tasks work on groups.
      final group = task(id: 'group', name: 'bundle', tags: ['仕事', '動画']);
      expect(smartFolderMatches(builtinSmartFolders[2], group), isFalse);
      expect(const SmartFolder(id: 'work', tag: '仕事').matches(group), isTrue);
      expect(const SmartFolder(id: 'game', tag: 'ゲーム').matches(group), isFalse);
    });
  });

  group('stats', () {
    test('aggregates months and domains', () {
      final stats = aggregateDownloadStats([
        task(id: '1', downloaded: 300, doneAt: DateTime(2026, 12, 1)),
        task(id: '2', url: 'https://other.org/a', downloaded: 100, doneAt: DateTime(2026, 12, 2)),
        task(id: '3', url: 'magnet:?xt=urn:btih:abc', downloaded: 50, doneAt: DateTime(2026, 11, 1)),
      ], now: DateTime(2026, 12, 21));
      expect(stats.totalBytes, 450);
      expect(stats.totalCount, 3);
      expect(stats.months.last.bytes, 400);
      expect(stats.months.last.count, 2);
      expect(stats.months[10].bytes, 50);
      expect(stats.domains.first.domain, 'example.com');
      expect(stats.domains.map((d) => d.domain), contains('magnet'));
    });
  });

  group('clipboard url extraction', () {
    test('finds urls and trims punctuation', () {
      expect(extractDownloadUrl('これ https://example.com/a.zip。'), 'https://example.com/a.zip');
      expect(extractDownloadUrl('magnet:?xt=urn:btih:abc&dn=x'), 'magnet:?xt=urn:btih:abc&dn=x');
      expect(extractDownloadUrl('ed2k://|file|a|1|ABC|/'), 'ed2k://|file|a|1|ABC|/');
      expect(extractDownloadUrl('ただのテキスト'), isNull);
      expect(extractDownloadUrl(null), isNull);
    });
  });
}
