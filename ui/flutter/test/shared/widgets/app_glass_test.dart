import 'package:flutter/material.dart';
import 'package:gopeed/shared/theme/app_palette.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/shared/widgets/app_glass.dart';
import 'package:gopeed/shared/widgets/native_liquid_glass.dart';

void main() {
  Widget wrap(bool enabled) {
    return MaterialApp(
      theme: ThemeData(extensions: const [AppPalette.light]),
      home: Center(
        child: AppGlassScope(
          enabled: enabled,
          child: const AppGlassSurface(floatingMargin: EdgeInsets.all(10), child: SizedBox(width: 100, height: 50)),
        ),
      ),
    );
  }

  testWidgets('glass on renders a backdrop filter', (tester) async {
    await tester.pumpWidget(wrap(true));
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('glass off renders opaque without a filter', (tester) async {
    await tester.pumpWidget(wrap(false));
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('glass on floats with margin and specular rim', (tester) async {
    await tester.pumpWidget(wrap(true));
    expect(find.byType(CustomPaint), findsWidgets);
    // 100x50 child plus 10px margin on every side.
    expect(tester.getSize(find.byType(AppGlassSurface)), const Size(120, 70));
  });

  testWidgets('backdrop paints ambient pools only while glass is on', (tester) async {
    Widget backdrop(bool enabled) {
      return MaterialApp(
        theme: ThemeData(extensions: [AppPalette.dark]),
        home: AppGlassScope(enabled: enabled, child: const AppGlassBackdrop()),
      );
    }

    await tester.pumpWidget(backdrop(true));
    expect(find.byType(Stack), findsOneWidget);
    await tester.pumpWidget(backdrop(false));
    expect(find.byType(Stack), findsNothing);
  });

  testWidgets('native glass uses the platform view, no flutter filter', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.light]),
        home: const Center(
          child: AppGlassScope(
            enabled: true,
            nativeGlass: true,
            child: AppGlassSurface(floatingMargin: EdgeInsets.all(10), child: SizedBox(width: 100, height: 50)),
          ),
        ),
      ),
    );
    expect(find.byType(NativeLiquidGlassView), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.getSize(find.byType(AppGlassSurface)), const Size(120, 70));
  });

  testWidgets('glass off is flush with no floating margin', (tester) async {
    await tester.pumpWidget(wrap(false));
    expect(tester.getSize(find.byType(AppGlassSurface)), const Size(100, 50));
  });
}
