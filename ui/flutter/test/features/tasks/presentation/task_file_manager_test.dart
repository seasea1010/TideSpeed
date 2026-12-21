import 'package:path/path.dart' as path;
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/api/model/task.dart' as api;
import 'package:gopeed/features/tasks/domain/task_record.dart';
import 'package:gopeed/features/tasks/presentation/widgets/task_file_manager.dart';
import 'package:gopeed/shared/theme/app_theme.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;
import 'package:flutter/services.dart';

api.Task fixture(String id, {required String directory, String name = 'episode #2?.txt', bool folder = false}) =>
    api.Task.fromJson({
      'id': id,
      'name': folder ? 'nested-torrent' : name,
      'group': {'id': 'group', 'name': 'folder', 'path': '/downloads/folder', 'createdAt': '2026-01-01T00:00:00Z'},
      'parentId': 'group',
      'protocol': 'http',
      'status': 'done',
      'uploading': false,
      'createdAt': '2026-01-01T00:00:00Z',
      'updatedAt': '2026-01-01T00:00:00Z',
      'meta': {
        'req': {'url': 'https://example.com/file'},
        'opts': {'path': directory, 'name': folder ? 'nested-torrent' : name, 'size': 100},
        'res': {
          'name': folder ? 'nested-torrent' : '',
          'size': 100,
          'files': [
            {'name': name, 'path': folder ? 'subdir' : '', 'size': 100},
          ],
        },
      },
      'progress': {'used': 0, 'speed': 0, 'downloaded': 100, 'uploadSpeed': 0, 'uploaded': 0},
    });
void main() {
  for (final folder in [false, true]) {
    testWidgets('local group actions use member path folder=$folder', (tester) async {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const channel = MethodChannel('dev.fluttercommunity.plus/share');
      List<dynamic>? shared;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        shared = (call.arguments as Map)['paths'] as List<dynamic>;
        return 'dev.fluttercommunity.plus/share/unavailable';
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      final memberRoot = path.style == path.Style.windows ? r'D:\Other' : '/elsewhere';
      final group = taskRecordsFromApi([fixture('child', directory: memberRoot, folder: folder)]).single;
      final expected = folder
          ? path.join(memberRoot, 'nested-torrent', 'subdir', 'episode #2?.txt')
          : path.join(memberRoot, 'episode #2?.txt');
      expect(group.files.single.localPath, expected);
      await tester.pumpWidget(
        shad.ShadcnApp(
          theme: AppTheme.light(),
          materialTheme: AppTheme.materialLight(),
          home: TaskFileManagerView(task: group, desktopActions: false),
        ),
      );
      await tester.pumpAndSettle();
      var current = '';
      for (final segment in group.files.single.path.split('/').where((s) => s.isNotEmpty)) {
        current += '/$segment';
        await tester.tap(find.byKey(ValueKey('managed-file-$current')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.share_outlined));
      await tester.pumpAndSettle();
      expect(shared, [expected]);
      expect(tester.takeException(), isNull);
    });
  }
}
