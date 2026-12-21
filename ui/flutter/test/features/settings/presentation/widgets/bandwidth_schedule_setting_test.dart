import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:gopeed/api/model/downloader_config.dart';
import 'package:gopeed/features/settings/presentation/widgets/bandwidth_schedule_setting.dart';
import 'package:gopeed/l10n/l10n.dart';
import 'package:gopeed/shared/theme/app_component_themes.dart';
import 'package:gopeed/shared/theme/app_theme.dart';

void main() {
  testWidgets('bandwidth rules list shows summary and add dialog creates a rule', (tester) async {
    tester.view.physicalSize = const Size(1024, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    List<BandwidthRule>? changed;
    await tester.pumpWidget(
      ShadcnApp(
        theme: AppTheme.light(),
        materialTheme: AppTheme.materialLight(),
        locale: const Locale('ja'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AppComponentThemes(
          child: Center(
            child: BandwidthRulesControl(
              rules: [
                BandwidthRule(days: const [1, 2, 3, 4, 5], startMinute: 9 * 60, endMinute: 18 * 60, limitKBps: 5120),
              ],
              onChanged: (rules) => changed = rules,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('09:00-18:00'), findsOneWidget);
    expect(find.textContaining('5120 KB/s'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('add-bandwidth-rule')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bandwidth-rule-dialog')), findsOneWidget);

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(changed, isNotNull);
    expect(changed!.length, 2);
    expect(changed!.last.startMinute, 9 * 60);
    expect(changed!.last.endMinute, 18 * 60);
  });

  test('bandwidth and post-download config round trip', () {
    final original = DownloaderConfig(downloadDir: '/tmp', maxRunning: 5)
      ..postDownload = PostDownloadConfig(defenderScan: true, openFolder: true, command: 'echo done')
      ..bandwidth = BandwidthConfig(
        manualLimitKBps: 1024,
        scheduleEnabled: true,
        rules: [BandwidthRule(days: const [1, 2], startMinute: 540, endMinute: 1080, limitKBps: 5120)],
      );
    final config = DownloaderConfig.fromJson(original.toJson());
    expect(config.postDownload.defenderScan, isTrue);
    expect(config.postDownload.command, 'echo done');
    expect(config.bandwidth.manualLimitKBps, 1024);
    expect(config.bandwidth.rules.single.days, [1, 2]);
    // Older configs without autoSwitchSlow default to enabled.
    expect(config.githubMirror.autoSwitchSlow, isTrue);
    final json = config.toJson();
    expect((json['bandwidth'] as Map)['manualLimitKBps'], 1024);
    expect((json['postDownload'] as Map)['openFolder'], isTrue);
  });
}
