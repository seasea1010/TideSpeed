import 'package:flutter/foundation.dart';

import 'browser_extension_host_stub.dart' if (dart.library.io) 'entry/browser_extension_host_native.dart';

enum Browser { chrome }

/// Outcome of the native-host registration that runs at startup.
/// Surfaced in settings so a broken registration is visible on the
/// machine instead of only in the log.
class BrowserExtensionHostStatus {
  const BrowserExtensionHostStatus({this.registered, this.error});

  /// null = not attempted yet, true = manifest + registry in place.
  final bool? registered;
  final String? error;
}

final browserExtensionHostStatus = ValueNotifier<BrowserExtensionHostStatus>(const BrowserExtensionHostStatus());

/// Install host binary for browser extension. Returns the path the
/// manifest should point at (may be a fallback name/location).
Future<String> installHost() => doInstallHost();

/// Check if specified browser is installed
Future<bool> checkBrowserInstalled(Browser browser) => doCheckBrowserInstalled(browser);

/// Check if browser extension manifest is properly installed
Future<bool> checkManifestInstalled(Browser browser, {String? hostPath}) =>
    doCheckManifestInstalled(browser, hostPath: hostPath);

/// Install browser extension manifest
Future<void> installManifest(Browser browser, {String? hostPath}) => doInstallManifest(browser, hostPath: hostPath);
