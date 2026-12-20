import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/util/browser_extension_host/browser_extension_host.dart';
import 'package:gopeed/util/browser_extension_host/entry/browser_extension_host_native.dart';

void main() {
  test('Firefox looks up the exact native host name on Linux and macOS', () {
    expect(nativeManifestFileName(Browser.firefox, isWindows: false), 'com.seasea1010.tidespeed.json');
  });

  test('Windows keeps a separate Firefox manifest', () {
    expect(nativeManifestFileName(Browser.firefox, isWindows: true), 'com.seasea1010.tidespeed.moz.json');
  });

  test('Chrome and Edge use the host name on all desktop platforms', () {
    for (final browser in [Browser.chrome, Browser.edge]) {
      expect(nativeManifestFileName(browser, isWindows: true), 'com.seasea1010.tidespeed.json');
      expect(nativeManifestFileName(browser, isWindows: false), 'com.seasea1010.tidespeed.json');
    }
  });
}
