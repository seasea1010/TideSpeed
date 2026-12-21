import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:gopeed/api/model/downloader_config.dart';
import 'package:gopeed/features/settings/presentation/widgets/bandwidth_schedule_setting.dart';
import 'package:gopeed/features/settings/presentation/widgets/download_rules_setting.dart';
import 'package:gopeed/l10n/l10n.dart';
import 'package:gopeed/shared/theme/app_component_themes.dart';
import 'package:gopeed/shared/theme/app_theme.dart';
import 'package:gopeed/shared/widgets/app_text_field.dart';

Widget _harness(Widget child) {
  return ShadcnApp(
    theme: AppTheme.light(),
    materialTheme: AppTheme.materialLight(),
    locale: const Locale('ja'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: AppComponentThemes(child: Center(child: child)),
  );
}

void main() {
  group('validateBandwidthRuleInput', () {
    test('accepts valid windows including overnight wrap and bounds', () {
      expect(validateBandwidthRuleInput(start: '09:00', end: '18:00', limit: '0'), isNull);
      expect(validateBandwidthRuleInput(start: '22:00', end: '06:00', limit: '1048576'), isNull);
      expect(validateBandwidthRuleInput(start: '09:00', end: '24:00', limit: '5120'), isNull);
    });

    test('rejects invalid times, equal start/end and bad limits', () {
      expect(validateBandwidthRuleInput(start: '25:00', end: '18:00', limit: '0'), BandwidthRuleInputError.invalidTime);
      expect(validateBandwidthRuleInput(start: '9', end: '18:00', limit: '0'), BandwidthRuleInputError.invalidTime);
      expect(
        validateBandwidthRuleInput(start: '09:00', end: '09:00', limit: '0'),
        BandwidthRuleInputError.sameStartAndEnd,
      );
      for (final limit in ['-1', 'abc', '1048577', '1.5', '']) {
        expect(
          validateBandwidthRuleInput(start: '09:00', end: '18:00', limit: limit),
          BandwidthRuleInputError.invalidLimit,
          reason: limit,
        );
      }
    });
  });

  group('validateDownloadRuleInput', () {
    DownloadRuleInputError? validate({
      String connections = '',
      String minSizeMb = '',
      String maxSizeMb = '',
      String labels = '',
    }) =>
        validateDownloadRuleInput(connections: connections, minSizeMb: minSizeMb, maxSizeMb: maxSizeMb, labels: labels);

    test('accepts empty (unspecified) and in-range values', () {
      expect(validate(), isNull);
      expect(validate(connections: '1'), isNull);
      expect(validate(connections: '256', minSizeMb: '10', maxSizeMb: '10'), isNull);
      expect(validate(minSizeMb: '100'), isNull);
    });

    test('rejects bad connections', () {
      for (final value in ['0', '-1', '257', 'abc', '1.5']) {
        expect(validate(connections: value), DownloadRuleInputError.invalidConnections, reason: value);
      }
    });

    test('rejects bad sizes and min above max', () {
      for (final value in ['-5', 'abc', '16777217']) {
        expect(validate(minSizeMb: value), DownloadRuleInputError.invalidSize, reason: value);
        expect(validate(maxSizeMb: value), DownloadRuleInputError.invalidSize, reason: value);
      }
      expect(validate(minSizeMb: '200', maxSizeMb: '100'), DownloadRuleInputError.sizeRange);
    });

    test('rejects malformed label lines', () {
      for (final value in ['genre', '=video', 'a b=video']) {
        expect(validate(labels: value), DownloadRuleInputError.invalidLabels, reason: value);
      }
      expect(validate(labels: 'genre=video\n\nquality=high'), isNull);
    });
  });

  test('parseRuleLabels ignores blank lines and keeps = in values', () {
    expect(parseRuleLabels('genre=video\n\nnote=a=b\n'), {'genre': 'video', 'note': 'a=b'});
    expect(parseRuleLabels(''), isEmpty);
    expect(parseRuleLabels('broken'), isNull);
  });

  testWidgets('same-name rules reorder with index keys and disabled ends', (tester) async {
    tester.view.physicalSize = const Size(1024, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    List<DownloadRule>? changed;
    await tester.pumpWidget(
      _harness(
        DownloadRulesControl(
          rules: [
            DownloadRule(name: '同じ名前', host: 'a.example.com'),
            DownloadRule(name: '同じ名前', host: 'b.example.com'),
          ],
          onChanged: (rules) => changed = rules,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('download-rule-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('download-rule-1')), findsOneWidget);
    final moveUpFirst = tester.widget<GhostButton>(find.byKey(const ValueKey('move-up-download-rule-0')));
    final moveDownLast = tester.widget<GhostButton>(find.byKey(const ValueKey('move-down-download-rule-1')));
    expect(moveUpFirst.onPressed, isNull);
    expect(moveDownLast.onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('move-down-download-rule-0')));
    await tester.pumpAndSettle();
    expect(changed!.map((rule) => rule.host), ['b.example.com', 'a.example.com']);
  });

  testWidgets('bandwidth rules reorder with index keys', (tester) async {
    tester.view.physicalSize = const Size(1024, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    List<BandwidthRule>? changed;
    await tester.pumpWidget(
      _harness(
        BandwidthRulesControl(
          rules: [
            BandwidthRule(startMinute: 9 * 60, endMinute: 18 * 60, limitKBps: 100),
            BandwidthRule(startMinute: 18 * 60, endMinute: 22 * 60, limitKBps: 200),
          ],
          onChanged: (rules) => changed = rules,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.widget<GhostButton>(find.byKey(const ValueKey('move-up-bandwidth-rule-0'))).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('move-up-bandwidth-rule-1')));
    await tester.pumpAndSettle();
    expect(changed!.map((rule) => rule.limitKBps), [200, 100]);
  });

  testWidgets('rule dialog shows validation errors and edits labels/category/protocol', (tester) async {
    tester.view.physicalSize = const Size(1024, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    List<DownloadRule>? changed;
    await tester.pumpWidget(
      _harness(
        DownloadRulesControl(
          rules: [
            DownloadRule(
              name: '動画ルール',
              protocol: 'https',
              action: DownloadRuleAction(category: '未知カテゴリ', labels: const {'genre': 'video'}),
            ),
          ],
          categories: [
            DownloadCategory(name: '動画', path: '/tmp/video'),
            DownloadCategory(name: '', path: '/tmp/music', isBuiltIn: true, nameKey: 'categoryMusic'),
          ],
          categoryDisplayName: (category) => category.name.isNotEmpty ? category.name : '音楽',
          onChanged: (rules) => changed = rules,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('edit-download-rule-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('download-rule-dialog')), findsOneWidget);
    // Unknown protocol/category values stay selected instead of vanishing.
    expect(find.text('https'), findsOneWidget);
    expect(find.text('未知カテゴリ'), findsOneWidget);
    expect(find.byKey(const ValueKey('download-rule-path-picker')), findsOneWidget);
    final labelsField = tester.widget<AppTextField>(find.byKey(const ValueKey('download-rule-labels')));
    expect(labelsField.controller!.text, 'genre=video');

    await tester.enterText(find.byKey(const ValueKey('download-rule-connections')), '-3');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('download-rule-error')), findsOneWidget);
    expect(find.byKey(const ValueKey('download-rule-dialog')), findsOneWidget);
    expect(changed, isNull);

    await tester.enterText(find.byKey(const ValueKey('download-rule-connections')), '8');
    await tester.enterText(find.byKey(const ValueKey('download-rule-labels')), 'genre=video\n\nquality=high');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(changed, isNotNull);
    final saved = changed!.single;
    expect(saved.action.connections, 8);
    expect(saved.action.labels, {'genre': 'video', 'quality': 'high'});
    expect(saved.action.category, '未知カテゴリ');
    expect(saved.protocol, 'https');
  });

  testWidgets('bandwidth dialog shows validation errors instead of silently refusing', (tester) async {
    tester.view.physicalSize = const Size(1024, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    List<BandwidthRule>? changed;
    await tester.pumpWidget(_harness(BandwidthRulesControl(rules: const [], onChanged: (rules) => changed = rules)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-bandwidth-rule')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('bandwidth-rule-limit')), '-10');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bandwidth-rule-error')), findsOneWidget);
    expect(find.byKey(const ValueKey('bandwidth-rule-dialog')), findsOneWidget);
    expect(changed, isNull);

    await tester.enterText(find.byKey(const ValueKey('bandwidth-rule-limit')), '5120');
    await tester.enterText(find.byKey(const ValueKey('bandwidth-rule-end')), '09:00');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bandwidth-rule-error')), findsOneWidget);
    expect(changed, isNull);

    await tester.enterText(find.byKey(const ValueKey('bandwidth-rule-end')), '18:00');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(changed!.single.limitKBps, 5120);
  });
}
