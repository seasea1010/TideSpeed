import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter/painting.dart' show TextStyle;
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import 'app_design_tokens.dart';
import 'app_palette.dart';
import 'app_theme_color.dart';

class AppTheme {
  const AppTheme._();

  // Flutter's automatic CJK fallback can select faces with mismatched weights
  // on Windows. Keep Geist for supported glyphs, but make the fallback
  // deterministic and Japanese-first: Yu Gothic UI / Meiryo render kanji with
  // Japanese glyph forms, whereas Microsoft YaHei UI (kept last for Chinese
  // text) would give Japanese text Chinese-style glyphs.
  static const _windowsFontFamilyFallback = <String>['Yu Gothic UI', 'Meiryo', 'Microsoft YaHei UI'];

  // Minimal Linux installs (arm64 Ubuntu images, containers) may not ship any
  // CJK font, so Flutter's automatic fallback renders CJK text as tofu boxes.
  // List the common Noto CJK, Source Han Sans, WenQuanYi, and Droid families
  // explicitly, Japanese first so kanji use Japanese glyph forms; the deb
  // package depends on fonts-noto-cjk so the first entry resolves on stock
  // Ubuntu.
  static const _linuxFontFamilyFallback = <String>[
    'Noto Sans CJK JP',
    'Noto Sans CJK SC',
    'Noto Sans CJK TC',
    'Noto Sans CJK HK',
    'Noto Sans CJK KR',
    'Source Han Sans JP',
    'Source Han Sans SC',
    'Source Han Sans CN',
    'WenQuanYi Zen Hei',
    'WenQuanYi Micro Hei',
    'Droid Sans Fallback',
  ];

  static List<String>? get _fontFamilyFallback {
    if (kIsWeb) return null;
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows => _windowsFontFamilyFallback,
      TargetPlatform.linux => _linuxFontFamilyFallback,
      _ => null,
    };
  }

  /// Fallback chain behind a user-chosen [fontFamily]: the current
  /// Japanese-first platform list, without repeating the chosen family.
  static List<String>? _fallbackBehind(String fontFamily) {
    final fallback = _fontFamilyFallback;
    if (fallback == null) return null;
    final rest = fallback.where((family) => family != fontFamily).toList();
    return rest.isEmpty ? null : rest;
  }

  static shad.Typography _typography(String fontFamily) {
    final chosen = fontFamily.trim();
    if (chosen.isNotEmpty) {
      // A user-chosen font (system, file, or Google Fonts) becomes the
      // primary family; the Japanese-first platform chain stays behind it
      // for glyphs the chosen font does not cover.
      return shad.Typography.geist().copyWith(
        sans: () => TextStyle(fontFamily: chosen, fontFamilyFallback: _fallbackBehind(chosen)),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android) return _androidTypography;

    const typography = shad.Typography.geist();
    final fallback = _fontFamilyFallback;
    if (fallback == null) return typography;

    return typography.copyWith(
      // Do not pass `package` here: Flutter prefixes every fallback family
      // with the package name when it is set, including system font names.
      sans: () => TextStyle(fontFamily: 'packages/shadcn_flutter/GeistSans', fontFamilyFallback: fallback),
    );
  }

  static shad.ThemeData light([
    AppThemeColor themeColor = AppThemeColor.green,
    String fontFamily = '',
    bool liquidGlass = true,
  ]) {
    return _buildTheme(
      palette: AppPalette.lightFor(themeColor),
      brightness: Brightness.light,
      fontFamily: fontFamily,
      liquidGlass: liquidGlass,
    );
  }

  static shad.ThemeData dark([
    AppThemeColor themeColor = AppThemeColor.green,
    String fontFamily = '',
    bool liquidGlass = true,
  ]) {
    return _buildTheme(
      palette: AppPalette.darkFor(themeColor),
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      liquidGlass: liquidGlass,
    );
  }

  static shad.ThemeData _buildTheme({
    required AppPalette palette,
    required Brightness brightness,
    String fontFamily = '',
    bool liquidGlass = true,
  }) {
    return shad.ThemeData(
      colorScheme: shad.ColorScheme.fromColors(
        brightness: brightness,
        colors: {
          'background': palette.bg,
          'foreground': palette.textPrimary,
          'card': palette.cardBg,
          'cardForeground': palette.textPrimary,
          'popover': palette.sideBg,
          'popoverForeground': palette.textPrimary,
          'primary': palette.brand,
          'primaryForeground': palette.brandForeground,
          'secondary': palette.surfaceSoft,
          'secondaryForeground': palette.textPrimary,
          'muted': palette.surfaceSoft,
          'mutedForeground': palette.textSecondary,
          'accent': palette.inputBg,
          'accentForeground': palette.textPrimary,
          'destructive': palette.error,
          'destructiveForeground': palette.bg,
          'border': palette.border,
          'input': palette.border,
          'ring': palette.brand,
          'chart1': palette.brand,
          'chart2': palette.textSecondary,
          'chart3': palette.textMuted,
          'chart4': palette.surfaceSoft,
          'chart5': palette.cardHoverBg,
        },
      ),
      typography: _typography(fontFamily),
      radius: 0.65,
      scaling: 1,
      // Liquid Glass for floating shadcn surfaces (menus, popovers,
      // dialogs): translucent with a modest blur. Off restores the
      // plain opaque surfaces.
      surfaceBlur: liquidGlass ? AppDesignTokens.glassBlur : 0,
      surfaceOpacity: liquidGlass ? 0.78 : 1,
      platform: defaultTargetPlatform,
    );
  }

  static const shad.Typography _androidTypography = shad.Typography.geist(
    sans: material.TextStyle(),
    mono: material.TextStyle(fontFamily: 'monospace'),
    inlineCode: material.TextStyle(fontFamily: 'monospace', fontSize: 14, fontWeight: material.FontWeight.w600),
  );

  static material.ThemeData materialLight([AppThemeColor themeColor = AppThemeColor.green, String fontFamily = '']) {
    return _buildMaterialTheme(
      palette: AppPalette.lightFor(themeColor),
      brightness: Brightness.light,
      fontFamily: fontFamily,
    );
  }

  static material.ThemeData materialDark([AppThemeColor themeColor = AppThemeColor.green, String fontFamily = '']) {
    return _buildMaterialTheme(
      palette: AppPalette.darkFor(themeColor),
      brightness: Brightness.dark,
      fontFamily: fontFamily,
    );
  }

  static material.ThemeData _buildMaterialTheme({
    required AppPalette palette,
    required Brightness brightness,
    String fontFamily = '',
  }) {
    final theme = material.ThemeData.from(
      colorScheme: material.ColorScheme.fromSeed(
        seedColor: palette.brand,
        brightness: brightness,
        surface: palette.bg,
        primary: palette.brand,
      ),
      useMaterial3: true,
    );
    final chosen = fontFamily.trim();
    final fallback = chosen.isEmpty ? _fontFamilyFallback : _fallbackBehind(chosen);
    material.TextTheme applyFont(material.TextTheme textTheme) {
      if (chosen.isEmpty && fallback == null) return textTheme;
      return textTheme.apply(fontFamily: chosen.isEmpty ? null : chosen, fontFamilyFallback: fallback);
    }

    return theme.copyWith(
      extensions: <material.ThemeExtension<dynamic>>[palette],
      textTheme: applyFont(theme.textTheme),
      primaryTextTheme: applyFont(theme.primaryTextTheme),
    );
  }
}
