import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import 'package:gopeed/features/settings/presentation/widgets/settings_font_control.dart';
import 'package:gopeed/l10n/l10n.dart';
import 'package:gopeed/shared/theme/app_component_themes.dart';
import 'package:gopeed/shared/theme/app_theme.dart';
import 'package:gopeed/shared/theme/font_service.dart';

Widget _wrap(Widget child) => shad.ShadcnApp(
  theme: AppTheme.light(),
  materialTheme: AppTheme.materialLight(),
  locale: const Locale('ja'),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: AppComponentThemes(
    child: SingleChildScrollView(
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  ),
);

void main() {
  testWidgets('the four font sources are offered and standard is the default', (tester) async {
    FontChoice? applied;
    var applyCount = 0;
    await tester.pumpWidget(
      _wrap(
        SettingsFontControl(
          fontFamily: '',
          fontSource: '',
          fontLabel: '',
          onApply: (choice) {
            applied = choice;
            applyCount++;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('システム標準'), findsWidgets);
    expect(find.text('システムフォント'), findsOneWidget);
    expect(find.text('ファイル'), findsOneWidget);
    expect(find.text('Google Fonts'), findsOneWidget);
    expect(find.textContaining('OS標準のフォント'), findsOneWidget);

    // Switching to Google Fonts shows the privacy note before any fetch.
    await tester.tap(find.byKey(const ValueKey('settings-font-mode-google')));
    await tester.pumpAndSettle();
    expect(find.textContaining('fonts.googleapis.com'), findsOneWidget);
    expect(find.text('Noto Sans JP'), findsOneWidget);
    expect(applyCount, 0);

    // Switching back to standard applies the default immediately.
    await tester.tap(find.byKey(const ValueKey('settings-font-mode-standard')));
    await tester.pumpAndSettle();
    expect(applyCount, 1);
    expect(applied, isNull);
  });

  testWidgets('a stored google font opens in google mode with its name', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SettingsFontControl(
          fontFamily: 'Noto Sans JP',
          fontSource: 'google',
          fontLabel: 'Noto Sans JP',
          onApply: _ignore,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('現在: Noto Sans JP'), findsOneWidget);
  });

  testWidgets('file mode explains the copy is kept in the app', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SettingsFontControl(
          fontFamily: 'TidespeedFileFont-abc',
          fontSource: 'file',
          fontLabel: 'MyFont.ttf',
          onApply: _ignore,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('フォントファイルを選ぶ'), findsOneWidget);
    expect(find.textContaining('現在: MyFont.ttf'), findsOneWidget);
    expect(find.textContaining('アプリ内にコピー'), findsOneWidget);
  });
}

void _ignore(FontChoice? choice) {}
