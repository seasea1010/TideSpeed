import 'dart:typed_data';

import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/api/model/downloader_config.dart';
import 'package:gopeed/shared/theme/app_theme.dart';
import 'package:gopeed/shared/theme/app_theme_color.dart';
import 'package:gopeed/shared/theme/font_service.dart';
import 'package:gopeed/shared/theme/system_font_catalog.dart';

void main() {
  group('system font catalog parsing', () {
    test('windows registry names split into families without styles', () {
      expect(parseWindowsRegistryFontName('Yu Gothic UI & Yu Gothic UI Semibold (TrueType)'), ['Yu Gothic UI']);
      expect(
        parseWindowsRegistryFontName('Meiryo & Meiryo Italic & Meiryo UI & Meiryo UI Italic (TrueType)'),
        ['Meiryo', 'Meiryo UI'],
      );
      expect(parseWindowsRegistryFontName('Arial (TrueType)'), ['Arial']);
      expect(parseWindowsRegistryFontName('BIZ UDPGothic Bold (TrueType)'), ['BIZ UDPGothic']);
    });

    test('fc-list output keeps the primary alias per line', () {
      expect(parseFcListFamilies('Noto Sans CJK JP,Noto Sans CJK JP Bold\nDejaVu Sans\n\n'), [
        'Noto Sans CJK JP',
        'DejaVu Sans',
      ]);
    });

    test('merge dedupes case-insensitively, drops hidden, sorts', () {
      expect(mergeFontFamilies(['Meiryo', '.Hidden', 'arial'], ['MEIRYO', 'Yu Gothic UI', '']), [
        'arial',
        'Meiryo',
        'Yu Gothic UI',
      ]);
    });
  });

  group('font service helpers', () {
    test('google css parsing keeps only fonts.gstatic.com and dedupes', () {
      const css = '''
@font-face { src: url(https://fonts.gstatic.com/s/notosansjp/v1/a.ttf) format('truetype'); }
@font-face { src: url(https://fonts.gstatic.com/s/notosansjp/v1/a.ttf) format('truetype'); }
@font-face { src: url(https://fonts.gstatic.com/s/notosansjp/v1/b.ttf) format('truetype'); }
@font-face { src: url(https://evil.example.com/c.ttf) format('truetype'); }
''';
      expect(parseGoogleFontsCss(css), [
        'https://fonts.gstatic.com/s/notosansjp/v1/a.ttf',
        'https://fonts.gstatic.com/s/notosansjp/v1/b.ttf',
      ]);
    });

    test('font magic bytes are recognized', () {
      expect(looksLikeFont(Uint8List.fromList([0, 1, 0, 0, 9, 9])), isTrue);
      expect(looksLikeFont(Uint8List.fromList('OTTOxxxx'.codeUnits)), isTrue);
      expect(looksLikeFont(Uint8List.fromList('ttcfxxxx'.codeUnits)), isTrue);
      expect(looksLikeFont(Uint8List.fromList('PK\x03\x04xxxx'.codeUnits)), isFalse);
      expect(looksLikeFont(Uint8List.fromList([0, 1])), isFalse);
    });

    test('google cache dir is sanitized', () {
      expect(FontService.googleCacheDir('Noto Sans JP'), 'google/noto-sans-jp');
      expect(FontService.googleCacheDir('M PLUS Rounded 1c'), 'google/m-plus-rounded-1c');
    });

    test('importing a non-font file is rejected', () async {
      final service = FontService();
      await expectLater(
        service.importFontFile(fileName: 'evil.ttf', bytes: Uint8List.fromList('not a font'.codeUnits)),
        throwsA(isA<FontServiceException>()),
      );
      await expectLater(
        service.importFontFile(fileName: 'font.woff2', bytes: Uint8List.fromList([0, 1, 0, 0])),
        throwsA(isA<FontServiceException>()),
      );
    });
  });

  group('theme font application', () {
    test('chosen font becomes primary with the platform fallback behind it', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        final shadTheme = AppTheme.light(AppThemeColor.green, 'Meiryo');
        expect(shadTheme.typography.sans.fontFamily, 'Meiryo');
        expect(shadTheme.typography.sans.fontFamilyFallback, const ['Yu Gothic UI', 'Microsoft YaHei UI']);

        final materialTheme = AppTheme.materialDark(AppThemeColor.green, 'BIZ UDPGothic');
        expect(materialTheme.textTheme.bodyMedium?.fontFamily, 'BIZ UDPGothic');
        expect(materialTheme.textTheme.bodyMedium?.fontFamilyFallback, const [
          'Yu Gothic UI',
          'Meiryo',
          'Microsoft YaHei UI',
        ]);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('empty font keeps the system default', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        final shadTheme = AppTheme.light();
        expect(shadTheme.typography.sans.fontFamily, 'packages/shadcn_flutter/GeistSans');
        expect(shadTheme.typography.sans.fontFamilyFallback, const ['Yu Gothic UI', 'Meiryo', 'Microsoft YaHei UI']);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('config persistence', () {
    test('font fields round-trip and old configs default to system', () {
      final config = ExtraConfig()
        ..fontFamily = 'TidespeedFileFont-abc'
        ..fontSource = 'file'
        ..fontFile = 'file-abc.ttf'
        ..fontLabel = 'MyFont.ttf';
      final restored = ExtraConfig.fromJson(config.toJson());
      expect(restored.fontFamily, 'TidespeedFileFont-abc');
      expect(restored.fontSource, 'file');
      expect(restored.fontFile, 'file-abc.ttf');
      expect(restored.fontLabel, 'MyFont.ttf');

      final legacy = ExtraConfig.fromJson({'themeMode': 'dark'});
      expect(legacy.fontFamily, '');
      expect(legacy.fontSource, '');
    });
  });
}
