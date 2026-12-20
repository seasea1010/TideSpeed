import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/features/browser/presentation/pages/browser_page.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('browser is unsupported on Windows (webview plugin disabled)', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(browserPageSupported, isFalse);
  });

  test('browser is unsupported on Linux', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(browserPageSupported, isFalse);
  });

  test('browser is supported on macOS/Android/iOS', () {
    for (final platform in [TargetPlatform.macOS, TargetPlatform.android, TargetPlatform.iOS]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(browserPageSupported, isTrue, reason: '$platform');
    }
  });
}
