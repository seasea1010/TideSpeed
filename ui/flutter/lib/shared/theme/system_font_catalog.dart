import 'package:flutter/foundation.dart';

import 'system_font_catalog_stub.dart' if (dart.library.io) 'system_font_catalog_io.dart' as platform;

/// Candidate families offered when the platform cannot enumerate its
/// installed fonts (macOS, Android, iOS, Web), and merged into the list on
/// platforms that can. Japanese families first, since the UI is Japanese.
const List<String> kCandidateFontFamilies = [
  'Yu Gothic UI',
  'Yu Gothic',
  'Meiryo',
  'Meiryo UI',
  'MS PGothic',
  'MS Gothic',
  'MS PMincho',
  'MS Mincho',
  'BIZ UDPGothic',
  'BIZ UDGothic',
  'BIZ UDPMincho',
  'UD Digi Kyokasho NK-R',
  'Hiragino Sans',
  'Hiragino Kaku Gothic ProN',
  'Hiragino Mincho ProN',
  'Noto Sans JP',
  'Noto Sans CJK JP',
  'Noto Serif JP',
  'Noto Serif CJK JP',
  'Source Han Sans JP',
  'IPAexGothic',
  'IPAexMincho',
  'M PLUS 1p',
  'M PLUS Rounded 1c',
  'Kosugi Maru',
  'Segoe UI',
  'Segoe UI Variable Text',
  'Arial',
  'Helvetica Neue',
  'Roboto',
  'Inter',
  'Consolas',
  'Cascadia Code',
  'JetBrains Mono',
];

/// Google Fonts families offered as candidates. The user can also type any
/// other family name; it is fetched from the official Google Fonts API.
const List<String> kGoogleFontCandidates = [
  'Noto Sans JP',
  'Noto Serif JP',
  'M PLUS 1p',
  'M PLUS 1',
  'M PLUS Rounded 1c',
  'Zen Kaku Gothic New',
  'Zen Maru Gothic',
  'Shippori Mincho',
  'Kosugi Maru',
  'Kosugi',
  'Sawarabi Gothic',
  'Sawarabi Mincho',
  'Kaisei Decol',
  'Yusei Magic',
  'DotGothic16',
  'Inter',
  'Roboto',
  'Open Sans',
  'Lato',
  'Montserrat',
  'Poppins',
  'JetBrains Mono',
  'Fira Code',
  'Source Code Pro',
];

List<String>? _cached;

/// Installed font families on this system, merged with [kCandidateFontFamilies]
/// and sorted. Windows reads the registry font list, Linux uses fontconfig
/// (`fc-list`) when available; other platforms get the candidate list only.
/// The result is cached for the lifetime of the process.
Future<List<String>> loadSystemFontFamilies() async {
  final cached = _cached;
  if (cached != null) return cached;
  var installed = const <String>[];
  if (!kIsWeb) {
    try {
      installed = await platform.enumerateInstalledFontFamilies();
    } catch (_) {
      installed = const [];
    }
  }
  final merged = mergeFontFamilies(installed, kCandidateFontFamilies);
  _cached = merged;
  return merged;
}

/// Deduplicates (case-insensitively, keeping the first spelling), drops
/// blanks and private/hidden families (leading '.'), and sorts by name.
List<String> mergeFontFamilies(Iterable<String> primary, Iterable<String> secondary) {
  final seen = <String>{};
  final result = <String>[];
  for (final family in [...primary, ...secondary]) {
    final name = family.trim();
    if (name.isEmpty || name.startsWith('.')) continue;
    if (seen.add(name.toLowerCase())) result.add(name);
  }
  result.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return result;
}

/// Parses one Windows registry font value name, e.g.
/// `Yu Gothic UI & Yu Gothic UI Semibold (TrueType)` or
/// `Meiryo & Meiryo Italic & Meiryo UI & Meiryo UI Italic (TrueType)`,
/// into the family names it registers. Style suffixes are stripped so the
/// list shows families, not faces.
List<String> parseWindowsRegistryFontName(String valueName) {
  var name = valueName.trim();
  name = name.replaceAll(RegExp(r'\s*\((TrueType|OpenType|All res)\)\s*$'), '');
  final families = <String>[];
  for (final part in name.split('&')) {
    final family = stripFontStyleSuffix(part.trim());
    if (family.isNotEmpty && !families.contains(family)) families.add(family);
  }
  return families;
}

const _styleSuffixes = [
  ' Semibold Italic',
  ' Bold Italic',
  ' Semilight Italic',
  ' Light Italic',
  ' Medium Italic',
  ' Black Italic',
  ' Thin Italic',
  ' ExtraLight Italic',
  ' ExtraBold Italic',
  ' DemiBold Italic',
  ' Italic',
  ' Oblique',
  ' Semibold',
  ' DemiBold',
  ' ExtraBold',
  ' ExtraLight',
  ' Semilight',
  ' Medium',
  ' Light',
  ' Black',
  ' Heavy',
  ' Thin',
  ' Bold',
  ' Regular',
  ' Book',
];

/// Removes a trailing face style (` Bold`, ` Italic`, ...) from a font name,
/// leaving the family. Names that are only a style word are kept as-is.
String stripFontStyleSuffix(String name) {
  for (final suffix in _styleSuffixes) {
    if (name.length > suffix.length && name.endsWith(suffix)) {
      return name.substring(0, name.length - suffix.length).trim();
    }
  }
  return name;
}

/// Parses `fc-list : family` output: one line per face, comma-separated
/// family aliases per line. The first alias is the primary family name.
List<String> parseFcListFamilies(String output) {
  final families = <String>[];
  for (final line in output.split('\n')) {
    final first = line.split(',').first.trim();
    if (first.isNotEmpty) families.add(first);
  }
  return families;
}
