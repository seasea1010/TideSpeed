import 'dart:io';

import 'package:win32_registry/win32_registry.dart';

import 'system_font_catalog.dart';

/// Enumerates installed font families where the platform allows it:
/// Windows via the registry font list, Linux via fontconfig. macOS,
/// Android, and iOS return an empty list and the caller falls back to the
/// candidate list plus custom input.
Future<List<String>> enumerateInstalledFontFamilies() async {
  if (Platform.isWindows) return _windowsRegistryFamilies();
  if (Platform.isLinux) return _fontconfigFamilies();
  return const [];
}

List<String> _windowsRegistryFamilies() {
  final families = <String>[];
  for (final hive in [LOCAL_MACHINE, CURRENT_USER]) {
    RegistryKey? key;
    try {
      key = hive.open(r'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts');
      for (final value in key.values) {
        families.addAll(parseWindowsRegistryFontName(value.name));
      }
    } catch (_) {
      // A missing hive/key just means fewer families; candidates cover it.
    } finally {
      key?.close();
    }
  }
  return families;
}

Future<List<String>> _fontconfigFamilies() async {
  try {
    final result = await Process.run('fc-list', [':', 'family']).timeout(const Duration(seconds: 5));
    if (result.exitCode != 0) return const [];
    return parseFcListFamilies(result.stdout.toString());
  } catch (_) {
    return const [];
  }
}
