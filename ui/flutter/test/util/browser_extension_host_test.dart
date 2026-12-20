import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/util/browser_extension_host/browser_extension_host.dart';
import 'package:gopeed/util/browser_extension_host/entry/browser_extension_host_native.dart';

void main() {
  test('Chrome uses the host name on all desktop platforms', () {
    expect(nativeManifestFileName(Browser.chrome, isWindows: true), 'com.seasea1010.tidespeed.json');
    expect(nativeManifestFileName(Browser.chrome, isWindows: false), 'com.seasea1010.tidespeed.json');
  });

  test('only Chrome is supported', () {
    expect(Browser.values, [Browser.chrome]);
  });
}
