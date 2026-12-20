import 'package:flutter/material.dart';
import 'package:gopeed/shared/theme/app_palette.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/shared/widgets/app_glass.dart';

void main() {
  Widget wrap(bool enabled) {
    return MaterialApp(
      theme: ThemeData(extensions: const [AppPalette.light]),
      home: AppGlassScope(
        enabled: enabled,
        child: const AppGlassSurface(child: SizedBox(width: 100, height: 50)),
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
}
