import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/features/tasks/domain/task_record.dart';
import 'package:gopeed/features/tasks/presentation/task_record_localizations.dart';
import 'package:gopeed/l10n/app_localizations_ja.dart';

void main() {
  test('remaining time and download duration share unit thresholds and rounding', () {
    final l10n = AppLocalizationsJa();
    final cases = <(int, String, String)>[
      (59, '残り59秒', '59秒'),
      (60, '残り1分', '1分'),
      (61, '残り2分', '2分'),
      (3599, '残り60分', '60分'),
      (3600, '残り1時間', '1時間'),
      (3723, '残り2時間', '2時間'),
    ];

    for (final (seconds, remaining, duration) in cases) {
      final runningTask = TaskRecord(
        id: 'running-$seconds',
        name: 'archive.zip',
        status: TaskStatus.downloading,
        downloaded: '1 MB',
        url: 'https://example.com/archive.zip',
        storagePath: '/downloads/archive.zip',
        files: const [],
        uploading: false,
        remainingSeconds: seconds,
      );
      final completedTask = TaskRecord(
        id: 'completed-$seconds',
        name: 'archive.zip',
        status: TaskStatus.completed,
        downloaded: '1 MB',
        url: 'https://example.com/archive.zip',
        storagePath: '/downloads/archive.zip',
        files: const [],
        uploading: false,
        downloadDuration: Duration(seconds: seconds),
      );

      expect(runningTask.localizedRemaining(l10n), remaining);
      expect(completedTask.localizedDownloadDuration(l10n), duration);
      expect(formatTaskDuration(l10n, Duration(seconds: seconds)), duration);
    }
  });
}
