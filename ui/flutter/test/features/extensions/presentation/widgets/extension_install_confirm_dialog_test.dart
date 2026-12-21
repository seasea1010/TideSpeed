import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/features/extensions/presentation/widgets/extension_install_confirm_dialog.dart';
import 'package:gopeed/shared/theme/app_theme.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

void main() {
  test('formatExtensionVersion keeps a single leading v', () {
    expect(formatExtensionVersion('1.0.0'), 'v1.0.0');
    expect(formatExtensionVersion('v1.0.0'), 'v1.0.0');
    expect(formatExtensionVersion(' V1.0.0 '), 'v1.0.0');
  });

  Future<Future<bool>> pumpDialog(WidgetTester tester) async {
    late Future<bool> result;
    await tester.pumpWidget(
      shad.ShadcnApp(
        theme: AppTheme.light(),
        materialTheme: AppTheme.materialLight(),
        home: Builder(
          builder: (context) => shad.PrimaryButton(
            key: const ValueKey('open-confirm'),
            onPressed: () {
              result = showExtensionInstallConfirmDialog(
                context,
                name: 'テスト拡張',
                author: 'someone',
                version: '1.2.3',
                source: 'https://github.com/someone/repo',
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-confirm')));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('install confirm dialog shows identity and permission warning', (tester) async {
    await pumpDialog(tester);
    expect(find.byKey(const ValueKey('extension-install-confirm-dialog')), findsOneWidget);
    expect(find.text('拡張機能をインストールしますか？'), findsOneWidget);
    expect(find.text('テスト拡張'), findsOneWidget);
    expect(find.text('someone · v1.2.3'), findsOneWidget);
    expect(find.text('https://github.com/someone/repo'), findsOneWidget);
    expect(find.textContaining('信頼できる作者のものだけ'), findsOneWidget);
    expect(find.text('• インターネットへの通信'), findsOneWidget);
    expect(find.text('• ファイルの読み書き'), findsOneWidget);
    expect(find.text('• ffmpegの利用'), findsOneWidget);
    expect(find.text('• WebViewの利用'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancel returns false and install returns true', (tester) async {
    var result = await pumpDialog(tester);
    await tester.tap(find.byKey(const ValueKey('cancel-install-extension-button')));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
    expect(find.byKey(const ValueKey('extension-install-confirm-dialog')), findsNothing);

    result = await pumpDialog(tester);
    await tester.tap(find.byKey(const ValueKey('confirm-install-extension-button')));
    await tester.pumpAndSettle();
    expect(await result, isTrue);
  });
}
