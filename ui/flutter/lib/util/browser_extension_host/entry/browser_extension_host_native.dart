import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:win32_registry/win32_registry.dart';

import 'package:path_provider/path_provider.dart';

import '../../util.dart';
import '../../win32.dart';
import '../browser_extension_host.dart';

final _hostExecName = 'host${Platform.isWindows ? '.exe' : ''}';

const _hostName = 'com.seasea1010.tidespeed';
const _chromeExtensionId = 'khccnlnalkhmljaeegcfckkjicjjfpdp';

List<String> get _debugExtensionIds {
  final envValue =
      Platform.environment['TIDESPEED_DEBUG_EXTENSION_IDS'] ?? Platform.environment['GOPEED_DEBUG_EXTENSION_IDS'] ?? '';
  if (envValue.isNotEmpty) {
    return envValue.split(',').map((id) => id.trim()).toList();
  }
  return [];
}

// Windows NativeMessagingHosts registry constants.
//
// Each Chromium-family browser only looks under its own product key, so
// registering just Google Chrome's leaves the extension unable to find the
// host in Chromium forks (Lumo, Thorium, Brave, Edge, ...), which surfaces
// as "Specified native messaging host not found" in the extension. Register
// under every known key; unused keys are harmless.
const windowsNativeHostsKeys = [
  r'Software\Google\Chrome\NativeMessagingHosts',
  r'Software\Chromium\NativeMessagingHosts',
  r'Software\Thorium\NativeMessagingHosts',
  r'Software\Lumo\NativeMessagingHosts',
  r'Software\BraveSoftware\Brave-Browser\NativeMessagingHosts',
  r'Software\Microsoft\Edge\NativeMessagingHosts',
  r'Software\Vivaldi\NativeMessagingHosts',
  r'Software\Arc\NativeMessagingHosts',
];

/// Install host binary for browser extension.
///
/// Returns the path the manifest should point at. Never let one failure
/// mode take the whole registration down with it:
/// - host.exe locked by a running instance -> keep the existing file,
///   or fall back to an alternate name next to the exe
/// - exe directory not writable -> app-support directory
/// Only a missing bundled asset (or every location failing) throws,
/// and the caller still registers the manifest in that case.
Future<String> doInstallHost() async {
  final assetPath = 'assets/exec/$_hostExecName';
  final primaryPath = await Util.homePathJoin(_hostExecName);
  Object? lastError;
  try {
    await Util.installAsset(assetPath, primaryPath, executable: true);
    return primaryPath;
  } catch (error) {
    lastError = error;
    // A locked-but-present host is still a working host.
    if (await File(primaryPath).exists()) return primaryPath;
  }
  final exeDir = path.dirname(primaryPath);
  for (final altName in [
    'host-alt${Platform.isWindows ? '.exe' : ''}',
    'host-alt2${Platform.isWindows ? '.exe' : ''}',
  ]) {
    final altPath = path.join(exeDir, altName);
    try {
      await Util.installAsset(assetPath, altPath, executable: true);
      return altPath;
    } catch (error) {
      lastError = error;
      if (await File(altPath).exists()) return altPath;
    }
  }
  try {
    final supportDir = await getApplicationSupportDirectory();
    final fallbackPath = path.join(supportDir.path, _hostExecName);
    await Util.installAsset(assetPath, fallbackPath, executable: true);
    return fallbackPath;
  } catch (error) {
    lastError = error;
  }
  throw StateError('host install failed: $lastError');
}

/// Check if specified browser is installed
Future<bool> doCheckBrowserInstalled(Browser browser) async {
  if (Platform.isWindows) {
    switch (browser) {
      case Browser.chrome:
        return await _checkWindowsRegistry(r'SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe') ||
            await _checkWindowsRegistry(r'SOFTWARE\WOW6432Node\Google\Chrome') ||
            await _checkWindowsExecutable(browser);
    }
  } else {
    return await _checkUnixExecutable(browser);
  }
}

/// Check if browser extension manifest is properly installed
Future<bool> doCheckManifestInstalled(Browser browser, {String? hostPath}) async {
  // On Windows the manifest is registered for every Chromium-family browser
  // (see windowsNativeHostsKeys), so do not gate on Google Chrome being
  // installed: a Lumo/Thorium-only machine still needs the registration.
  if (!Platform.isWindows && await checkBrowserInstalled(browser) == false) return false;

  final manifestPath = await _getManifestPath(browser);
  if (manifestPath == null) return false;

  if (Platform.isWindows) {
    for (final regKey in windowsNativeHostsKeys) {
      if (!checkRegistry('$regKey\\$_hostName', '', manifestPath)) {
        return false;
      }
    }
  }

  if (!await File(manifestPath).exists()) {
    return false;
  }

  final existingContent = await File(manifestPath).readAsString();
  final expectedContent = await _getManifestContent(browser, hostPath: hostPath);
  return existingContent == expectedContent;
}

/// Install browser extension manifest
Future<void> doInstallManifest(Browser browser, {String? hostPath}) async {
  if (!Platform.isWindows && await checkBrowserInstalled(browser) == false) return;
  if (await checkManifestInstalled(browser, hostPath: hostPath)) return;

  var manifestPath = (await _getManifestPath(browser))!;
  final manifestContent = await _getManifestContent(browser, hostPath: hostPath);
  try {
    await Directory(path.dirname(manifestPath)).create(recursive: true);
    await File(manifestPath).writeAsString(manifestContent);
  } catch (_) {
    // Exe directory not writable: put the manifest in app support and
    // point the registry there instead of giving up entirely.
    final supportDir = await getApplicationSupportDirectory();
    manifestPath = path.join(supportDir.path, nativeManifestFileName(browser, isWindows: Platform.isWindows));
    await File(manifestPath).writeAsString(manifestContent);
  }

  if (Platform.isWindows) {
    for (final regKey in windowsNativeHostsKeys) {
      upsertRegistry('$regKey\\$_hostName', '', manifestPath);
    }
  }
}

Future<bool> _checkWindowsExecutable(Browser browser) async {
  final paths = _getWindowsExecutablePaths(browser);
  for (var execPath in paths) {
    if (await File(execPath).exists()) {
      return true;
    }
  }
  return false;
}

List<String> _getWindowsExecutablePaths(Browser browser) {
  final programFiles = Platform.environment['PROGRAMFILES'];
  final programFilesX86 = Platform.environment['PROGRAMFILES(X86)'];
  final localAppData = Platform.environment['LOCALAPPDATA'];

  switch (browser) {
    case Browser.chrome:
      return [
        if (programFiles != null) path.join(programFiles, 'Google', 'Chrome', 'Application', 'chrome.exe'),
        if (programFilesX86 != null) path.join(programFilesX86, 'Google', 'Chrome', 'Application', 'chrome.exe'),
        if (localAppData != null) path.join(localAppData, 'Google', 'Chrome', 'Application', 'chrome.exe'),
      ];
  }
}

Future<bool> _checkUnixExecutable(Browser browser) async {
  final paths = _getUnixExecutablePaths(browser);
  for (var execPath in paths) {
    execPath = execPath.replaceAll('~', Platform.environment['HOME'] ?? '');
    if (await Directory(execPath).exists() || await File(execPath).exists()) {
      return true;
    }
  }
  return false;
}

List<String> _getUnixExecutablePaths(Browser browser) {
  if (Platform.isMacOS) {
    switch (browser) {
      case Browser.chrome:
        return [
          '/Applications/Google Chrome.app',
          '~/Applications/Google Chrome.app',
          '/Users/${Platform.environment['USER']}/Applications/Google Chrome.app',
        ];
    }
  } else {
    switch (browser) {
      case Browser.chrome:
        return [
          '/usr/bin/google-chrome',
          '/usr/bin/google-chrome-stable',
          '/usr/bin/chrome',
          '/snap/bin/google-chrome',
          '/opt/google/chrome/google-chrome',
        ];
    }
  }
}

String nativeManifestFileName(Browser browser, {required bool isWindows}) {
  return '$_hostName.json';
}

Future<String?> _getManifestPath(Browser browser) async {
  final manifestName = nativeManifestFileName(browser, isWindows: Platform.isWindows);
  if (Platform.isWindows) {
    return await Util.homePathJoin(manifestName);
  }

  final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
  if (home == null) return null;

  if (Platform.isMacOS) {
    switch (browser) {
      case Browser.chrome:
        return path.join(
          home,
          'Library',
          'Application Support',
          'Google',
          'Chrome',
          'NativeMessagingHosts',
          manifestName,
        );
    }
  } else if (Platform.isLinux) {
    switch (browser) {
      case Browser.chrome:
        return path.join(home, '.config', 'google-chrome', 'NativeMessagingHosts', manifestName);
    }
  }
  return null;
}

Future<bool> _checkWindowsRegistry(String keyPath) async {
  try {
    final key = LOCAL_MACHINE.open(keyPath);
    key.close();
    return true;
  } catch (e) {
    return false;
  }
}

Future<String> _getManifestContent(Browser browser, {String? hostPath}) async {
  hostPath ??= await Util.homePathJoin(_hostExecName);
  final manifest = {
    'name': _hostName,
    'description': 'Tidespeed browser extension host',
    'path': hostPath,
    'type': 'stdio',
    'allowed_origins': [
      'chrome-extension://$_chromeExtensionId/',
      ..._debugExtensionIds.map((id) => 'chrome-extension://$id/'),
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(manifest);
}
