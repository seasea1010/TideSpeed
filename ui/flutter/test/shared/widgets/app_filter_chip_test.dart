import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/shared/theme/app_palette.dart';
import 'package:gopeed/shared/widgets/app_filter_chip.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    theme: ThemeData(extensions: const [AppPalette.light]),
    home: Scaffold(body: Center(child: child)),
  );

  BoxDecoration decorationOf(WidgetTester tester) =>
      tester.widget<AnimatedContainer>(find.byType(AnimatedContainer)).decoration! as BoxDecoration;

  testWidgets('tap activates and selection uses the shared active colors', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(AppFilterChip(label: '仕事', icon: Icons.label_outline_rounded, selected: true, onPressed: () => taps++)),
    );
    expect(decorationOf(tester).color, AppPalette.light.itemActiveBg);
    expect((decorationOf(tester).border! as Border).top.color, AppPalette.light.brand);

    await tester.tap(find.byType(AppFilterChip));
    expect(taps, 1);
  });

  testWidgets('exposes button and selected semantics', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(wrap(AppFilterChip(label: '仕事', selected: true, onPressed: () {})));
    expect(
      tester.getSemantics(find.byType(AppFilterChip)),
      matchesSemantics(
        label: '仕事',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
        isEnabled: true,
        hasEnabledState: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('keyboard focus shows a ring and Enter/Space activate', (tester) async {
    var taps = 0;
    await tester.pumpWidget(wrap(AppFilterChip(label: '仕事', selected: false, onPressed: () => taps++)));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(decorationOf(tester).boxShadow, isNotNull);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(taps, 2);
  });

  testWidgets('hover paints the card hover background', (tester) async {
    await tester.pumpWidget(wrap(AppFilterChip(label: '仕事', selected: false, onPressed: () {})));
    expect(decorationOf(tester).color, AppPalette.light.cardBg);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(AppFilterChip)));
    await tester.pump();
    expect(decorationOf(tester).color, AppPalette.light.cardHoverBg);
  });

  testWidgets('disabled chip does not activate', (tester) async {
    await tester.pumpWidget(wrap(const AppFilterChip(label: '仕事', selected: false, onPressed: null)));
    await tester.tap(find.byType(AppFilterChip));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(decorationOf(tester).color, AppPalette.light.cardBg);
  });
}
