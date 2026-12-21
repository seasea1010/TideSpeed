import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/features/insights/presentation/pages/stats_page.dart';
import 'package:gopeed/features/tasks/application/tasks_controller.dart';
import 'package:gopeed/features/tasks/domain/task_record.dart';
import 'package:gopeed/l10n/l10n.dart';
import 'package:gopeed/shared/theme/app_design_tokens.dart';
import 'package:gopeed/shared/theme/app_theme.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

class _Tasks extends TasksController {
  @override
  Future<TasksState> build() async => TasksState(
    tasks: [
      TaskRecord(
        id: '1',
        name: 'file.zip',
        status: TaskStatus.completed,
        downloaded: '100',
        url: 'https://example.com/file.zip',
        storagePath: '/tmp/file.zip',
        files: const [],
        uploading: false,
        downloadedBytes: 100,
        totalBytes: 100,
        doneAt: DateTime(2026, 12, 1),
      ),
    ],
  );
}

Future<void> showStats(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [tasksControllerProvider.overrideWith(_Tasks.new)],
      child: shad.ShadcnApp(
        theme: AppTheme.light(),
        materialTheme: AppTheme.materialLight(),
        locale: const Locale('ja'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const StatsPage(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('stats page fits a phone width', (tester) async {
    await showStats(tester, const Size(390, 844));
    expect(find.text('ダウンロード統計'), findsOneWidget);
    expect(tester.getRect(find.text('ダウンロード統計')).left, lessThan(100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('stats content is capped and centered on a wide window', (tester) async {
    await showStats(tester, const Size(1400, 900));
    final title = tester.getRect(find.text('ダウンロード統計'));
    // Content column is settingsContentMaxWidth wide and centered, so the
    // title sits well in from the window edge instead of at page padding.
    expect(title.left, greaterThan((1400 - AppDesignTokens.settingsContentMaxWidth) / 2));
    expect(tester.takeException(), isNull);
  });
}
