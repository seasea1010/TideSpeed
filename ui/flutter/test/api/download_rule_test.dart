import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/api/model/downloader_config.dart';
import 'package:gopeed/api/model/resolve_result.dart';

void main() {
  test('download rule config round trips', () {
    final json = DownloaderConfig().toJson();
    json['rules'] = [
      {
        'name': 'big zip',
        'enabled': true,
        'extensions': ['zip'],
        'host': 'github.com',
        'minSize': 104857600,
        'action': {'category': 'Games', 'connections': 8, 'startPaused': true},
      },
    ];
    final config = DownloaderConfig.fromJson(json);
    expect(config.rules, hasLength(1));
    expect(config.rules.single.extensions, ['zip']);
    expect(config.rules.single.action.startPaused, isTrue);
    final restored = DownloaderConfig.fromJson(config.toJson());
    expect(restored.rules.single.name, 'big zip');
    expect(restored.rules.single.action.connections, 8);
  });

  test('config without rules defaults to empty', () {
    final json = DownloaderConfig().toJson()..remove('rules');
    expect(DownloaderConfig.fromJson(json).rules, isEmpty);
  });

  test('resolve result carries duplicate warnings', () {
    final result = ResolveResult.fromJson({
      'id': 'x',
      'res': {'name': '', 'size': 10, 'range': true, 'files': []},
      'duplicates': [
        {'taskId': 't1', 'taskName': 'a.zip', 'reason': 'url'},
      ],
    });
    expect(result.duplicates.single.taskName, 'a.zip');
  });
}
