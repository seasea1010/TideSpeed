import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/features/browser/presentation/pages/browser_page.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('browser is unsupported on Linux', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(browserPageSupported, isFalse);
  });

  test('wheel scroll script targets element under cursor with deltas', () {
    final script = browserWheelScrollScript(dx: 0, dy: 100, x: 320.5, y: 240);
    expect(script, contains('elementFromPoint(320.50, 240.00)'));
    expect(script, contains('var dx = 0.00, dy = 100.00;'));
    expect(script, contains('window.scrollBy(dx, dy)'));
  });

  test('browser is supported on Windows/macOS/Android/iOS', () {
    for (final platform in [TargetPlatform.windows, TargetPlatform.macOS, TargetPlatform.android, TargetPlatform.iOS]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(browserPageSupported, isTrue, reason: '$platform');
    }
  });
}
