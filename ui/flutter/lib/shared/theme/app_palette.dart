import 'package:flutter/material.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import 'app_theme_color.dart';

class AppPalette extends ThemeExtension<AppPalette> {
  Color get dialogBackdrop => Color.alphaBlend(textPrimary.withValues(alpha: 0.08), bg).withValues(alpha: 0.5);

  const AppPalette({
    required this.bg,
    required this.railBg,
    required this.sideBg,
    required this.cardBg,
    required this.cardHoverBg,
    required this.surfaceSoft,
    required this.inputBg,
    required this.footerBg,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primaryActionBg,
    required this.primaryActionForeground,
    required this.primaryActionHoverBg,
    required this.brand,
    required this.brandForeground,
    required this.brandSoft,
    required this.brandTrack,
    required this.brandProgress,
    required this.accent,
    required this.accentOn,
    required this.error,
    required this.success,
    required this.toggleBg,
    required this.toggleIcon,
    required this.itemActiveBg,
    required this.filterActiveBg,
    required this.progressTrack,
    required this.taskCardSelectedBorder,
    required this.taskCardHoverBg,
    required this.taskCardAction,
    required this.taskCardProgressFill,
    required this.taskCardIconBg,
    required this.taskCardFailedIconBg,
    required this.taskMeta,
    required this.taskMetaSubtle,
    required this.taskErrorMeta,
    required this.searchHint,
    required this.headerDivider,
    required this.captionButtonHover,
    required this.captionButtonCloseHover,
  });

  static const Color lightAccent = Color(0xFF79C476);

  // Neutral, flat surfaces; the brand green is reserved for accents and
  // progress. Secondary/muted text keeps a WCAG contrast ratio of at least
  // 4.5:1 against bg, sideBg, cardBg, and inputBg.
  static const light = AppPalette(
    bg: Color(0xFFF7F7F5),
    railBg: Color(0xFFECECEA),
    sideBg: Color(0xFFF1F1EF),
    cardBg: Color(0xFFFFFFFF),
    cardHoverBg: Color(0xFFF4F4F2),
    surfaceSoft: Color(0xFFEDEDEB),
    inputBg: Color(0xFFE9E9E7),
    footerBg: Color(0xFFF2F2F0),
    border: Color(0xFFD6D6D2),
    textPrimary: Color(0xFF1A1A1A),
    textSecondary: Color(0xFF454545),
    textMuted: Color(0xFF5F5F5F),
    primaryActionBg: Color(0xFF1A1A1A),
    primaryActionForeground: Color(0xFFFFFFFF),
    primaryActionHoverBg: Color(0xFF333333),
    brand: lightAccent,
    // Dark text on the light brand green; white only reached ~2.1:1.
    brandForeground: Color(0xFF0E2E12),
    brandSoft: Color(0x1479C476),
    brandTrack: Color(0x2679C476),
    brandProgress: Color(0xFF79C476),
    accent: Color(0xFFE9E9E7),
    accentOn: Color(0xFFF7F7F5),
    error: Color(0xFFBA1A1A),
    success: Color(0xFF276B2B),
    toggleBg: Color(0xFFFFFFFF),
    toggleIcon: Color(0xFF454545),
    itemActiveBg: Color(0x141A1A1A),
    filterActiveBg: Color(0x4079C476),
    progressTrack: Color(0xFFDDDCD8),
    taskCardSelectedBorder: Color(0x401A1A1A),
    taskCardHoverBg: Color(0xFFF0F0EE),
    taskCardAction: Color(0xFF454545),
    taskCardProgressFill: Color(0xFF79C476),
    taskCardIconBg: Color(0xFFF1F1EF),
    taskCardFailedIconBg: Color(0x14BA1A1A),
    taskMeta: Color(0xFF4D4D4D),
    taskMetaSubtle: Color(0xFF5F5F5F),
    taskErrorMeta: Color(0xFFB42318),
    searchHint: Color(0xFF595959),
    headerDivider: Color(0xFFCFCFCA),
    captionButtonHover: Color(0x141A1A1A),
    captionButtonCloseHover: Color(0xFFE81123),
  );

  // Layered neutrals so rail/side/card read as separate surfaces, with
  // visible borders and muted text at 4.5:1 or better on every surface.
  static final dark = AppPalette(
    bg: const Color(0xFF101012),
    railBg: const Color(0xFF0A0A0C),
    sideBg: const Color(0xFF17171A),
    cardBg: const Color(0xFF1A1A1E),
    cardHoverBg: const Color(0xFF222228),
    surfaceSoft: const Color(0xFF26262C),
    inputBg: const Color(0xFF1E1E22),
    footerBg: const Color(0xFF0D0D0F),
    border: const Color(0xFF33333A),
    textPrimary: const Color(0xFFF5F5F5),
    textSecondary: const Color(0xFFC4C4CC),
    textMuted: const Color(0xFFA8A8B3),
    primaryActionBg: const Color(0xFFFAFAFA),
    primaryActionForeground: const Color(0xFF18181B),
    primaryActionHoverBg: const Color(0xFFE4E4E7),
    brand: const Color(0xFFA7F5A2),
    brandForeground: const Color(0xFF07310B),
    brandSoft: const Color(0x1AA7F5A2),
    brandTrack: const Color(0x2CA7F5A2),
    brandProgress: const Color(0xFFA7F5A2),
    accent: const Color(0xFF1E1E22),
    accentOn: const Color(0xFF101012),
    error: const Color(0xFFFFB4AB),
    success: const Color(0xFF81C784),
    toggleBg: Colors.white.withValues(alpha: 0.10),
    toggleIcon: const Color(0xFFC4C4CC),
    itemActiveBg: Colors.white.withValues(alpha: 0.10),
    filterActiveBg: const Color(0x3DA7F5A2),
    progressTrack: const Color(0xFF34343C),
    taskCardSelectedBorder: const Color(0xFF4A4A54),
    taskCardHoverBg: const Color(0xFF232329),
    taskCardAction: const Color(0xFFD4D4D8),
    taskCardProgressFill: const Color(0xFFA7F5A2),
    taskCardIconBg: const Color(0xFF26262C),
    taskCardFailedIconBg: const Color(0xFF2E2121),
    taskMeta: const Color(0xFFBDBDC6),
    taskMetaSubtle: const Color(0xFFA8A8B3),
    taskErrorMeta: const Color(0xFFE0A79F),
    searchHint: const Color(0xFFA3A3AD),
    headerDivider: const Color(0xFF2C2C33),
    captionButtonHover: const Color(0x1AFFFFFF),
    captionButtonCloseHover: const Color(0xFFE81123),
  );

  static AppPalette lightFor(AppThemeColor themeColor) {
    if (themeColor == AppThemeColor.green) return light;
    return _withThemeColor(light, color: themeColor.light, foreground: themeColor.lightForeground, dark: false);
  }

  static AppPalette darkFor(AppThemeColor themeColor) {
    if (themeColor == AppThemeColor.green) return dark;
    return _withThemeColor(dark, color: themeColor.dark, foreground: themeColor.darkForeground, dark: true);
  }

  static AppPalette _withThemeColor(
    AppPalette palette, {
    required Color color,
    required Color foreground,
    required bool dark,
  }) {
    return palette.copyWith(
      brand: color,
      brandForeground: foreground,
      brandSoft: color.withValues(alpha: dark ? 0.10 : 0.08),
      brandTrack: color.withValues(alpha: dark ? 0.17 : 0.15),
      brandProgress: color,
      filterActiveBg: color.withValues(alpha: dark ? 0.24 : 0.20),
      taskCardProgressFill: color,
    );
  }

  final Color bg;
  final Color railBg;
  final Color sideBg;
  final Color cardBg;
  final Color cardHoverBg;
  final Color surfaceSoft;
  final Color inputBg;
  final Color footerBg;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color primaryActionBg;
  final Color primaryActionForeground;
  final Color primaryActionHoverBg;
  final Color brand;
  final Color brandForeground;
  final Color brandSoft;
  final Color brandTrack;
  final Color brandProgress;
  final Color accent;
  final Color accentOn;
  final Color error;
  final Color success;
  final Color toggleBg;
  final Color toggleIcon;
  final Color itemActiveBg;
  final Color filterActiveBg;
  final Color progressTrack;
  final Color taskCardSelectedBorder;
  final Color taskCardHoverBg;
  final Color taskCardAction;
  final Color taskCardProgressFill;
  final Color taskCardIconBg;
  final Color taskCardFailedIconBg;
  final Color taskMeta;
  final Color taskMetaSubtle;
  final Color taskErrorMeta;
  final Color searchHint;
  final Color headerDivider;
  final Color captionButtonHover;
  final Color captionButtonCloseHover;

  static AppPalette of(BuildContext context) {
    final extension = Theme.of(context).extension<AppPalette>();
    if (extension != null) {
      return extension;
    }
    return shad.Theme.of(context).brightness == Brightness.light ? light : dark;
  }

  @override
  AppPalette copyWith({
    Color? bg,
    Color? railBg,
    Color? sideBg,
    Color? cardBg,
    Color? cardHoverBg,
    Color? surfaceSoft,
    Color? inputBg,
    Color? footerBg,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? primaryActionBg,
    Color? primaryActionForeground,
    Color? primaryActionHoverBg,
    Color? brand,
    Color? brandForeground,
    Color? brandSoft,
    Color? brandTrack,
    Color? brandProgress,
    Color? accent,
    Color? accentOn,
    Color? error,
    Color? success,
    Color? toggleBg,
    Color? toggleIcon,
    Color? itemActiveBg,
    Color? filterActiveBg,
    Color? progressTrack,
    Color? taskCardSelectedBorder,
    Color? taskCardHoverBg,
    Color? taskCardAction,
    Color? taskCardProgressFill,
    Color? taskCardIconBg,
    Color? taskCardFailedIconBg,
    Color? taskMeta,
    Color? taskMetaSubtle,
    Color? taskErrorMeta,
    Color? searchHint,
    Color? headerDivider,
    Color? captionButtonHover,
    Color? captionButtonCloseHover,
  }) {
    return AppPalette(
      bg: bg ?? this.bg,
      railBg: railBg ?? this.railBg,
      sideBg: sideBg ?? this.sideBg,
      cardBg: cardBg ?? this.cardBg,
      cardHoverBg: cardHoverBg ?? this.cardHoverBg,
      surfaceSoft: surfaceSoft ?? this.surfaceSoft,
      inputBg: inputBg ?? this.inputBg,
      footerBg: footerBg ?? this.footerBg,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      primaryActionBg: primaryActionBg ?? this.primaryActionBg,
      primaryActionForeground: primaryActionForeground ?? this.primaryActionForeground,
      primaryActionHoverBg: primaryActionHoverBg ?? this.primaryActionHoverBg,
      brand: brand ?? this.brand,
      brandForeground: brandForeground ?? this.brandForeground,
      brandSoft: brandSoft ?? this.brandSoft,
      brandTrack: brandTrack ?? this.brandTrack,
      brandProgress: brandProgress ?? this.brandProgress,
      accent: accent ?? this.accent,
      accentOn: accentOn ?? this.accentOn,
      error: error ?? this.error,
      success: success ?? this.success,
      toggleBg: toggleBg ?? this.toggleBg,
      toggleIcon: toggleIcon ?? this.toggleIcon,
      itemActiveBg: itemActiveBg ?? this.itemActiveBg,
      filterActiveBg: filterActiveBg ?? this.filterActiveBg,
      progressTrack: progressTrack ?? this.progressTrack,
      taskCardSelectedBorder: taskCardSelectedBorder ?? this.taskCardSelectedBorder,
      taskCardHoverBg: taskCardHoverBg ?? this.taskCardHoverBg,
      taskCardAction: taskCardAction ?? this.taskCardAction,
      taskCardProgressFill: taskCardProgressFill ?? this.taskCardProgressFill,
      taskCardIconBg: taskCardIconBg ?? this.taskCardIconBg,
      taskCardFailedIconBg: taskCardFailedIconBg ?? this.taskCardFailedIconBg,
      taskMeta: taskMeta ?? this.taskMeta,
      taskMetaSubtle: taskMetaSubtle ?? this.taskMetaSubtle,
      taskErrorMeta: taskErrorMeta ?? this.taskErrorMeta,
      searchHint: searchHint ?? this.searchHint,
      headerDivider: headerDivider ?? this.headerDivider,
      captionButtonHover: captionButtonHover ?? this.captionButtonHover,
      captionButtonCloseHover: captionButtonCloseHover ?? this.captionButtonCloseHover,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) {
      return this;
    }
    return AppPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      railBg: Color.lerp(railBg, other.railBg, t)!,
      sideBg: Color.lerp(sideBg, other.sideBg, t)!,
      cardBg: Color.lerp(cardBg, other.cardBg, t)!,
      cardHoverBg: Color.lerp(cardHoverBg, other.cardHoverBg, t)!,
      surfaceSoft: Color.lerp(surfaceSoft, other.surfaceSoft, t)!,
      inputBg: Color.lerp(inputBg, other.inputBg, t)!,
      footerBg: Color.lerp(footerBg, other.footerBg, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      primaryActionBg: Color.lerp(primaryActionBg, other.primaryActionBg, t)!,
      primaryActionForeground: Color.lerp(primaryActionForeground, other.primaryActionForeground, t)!,
      primaryActionHoverBg: Color.lerp(primaryActionHoverBg, other.primaryActionHoverBg, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandForeground: Color.lerp(brandForeground, other.brandForeground, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      brandTrack: Color.lerp(brandTrack, other.brandTrack, t)!,
      brandProgress: Color.lerp(brandProgress, other.brandProgress, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentOn: Color.lerp(accentOn, other.accentOn, t)!,
      error: Color.lerp(error, other.error, t)!,
      success: Color.lerp(success, other.success, t)!,
      toggleBg: Color.lerp(toggleBg, other.toggleBg, t)!,
      toggleIcon: Color.lerp(toggleIcon, other.toggleIcon, t)!,
      itemActiveBg: Color.lerp(itemActiveBg, other.itemActiveBg, t)!,
      filterActiveBg: Color.lerp(filterActiveBg, other.filterActiveBg, t)!,
      progressTrack: Color.lerp(progressTrack, other.progressTrack, t)!,
      taskCardSelectedBorder: Color.lerp(taskCardSelectedBorder, other.taskCardSelectedBorder, t)!,
      taskCardHoverBg: Color.lerp(taskCardHoverBg, other.taskCardHoverBg, t)!,
      taskCardAction: Color.lerp(taskCardAction, other.taskCardAction, t)!,
      taskCardProgressFill: Color.lerp(taskCardProgressFill, other.taskCardProgressFill, t)!,
      taskCardIconBg: Color.lerp(taskCardIconBg, other.taskCardIconBg, t)!,
      taskCardFailedIconBg: Color.lerp(taskCardFailedIconBg, other.taskCardFailedIconBg, t)!,
      taskMeta: Color.lerp(taskMeta, other.taskMeta, t)!,
      taskMetaSubtle: Color.lerp(taskMetaSubtle, other.taskMetaSubtle, t)!,
      taskErrorMeta: Color.lerp(taskErrorMeta, other.taskErrorMeta, t)!,
      searchHint: Color.lerp(searchHint, other.searchHint, t)!,
      headerDivider: Color.lerp(headerDivider, other.headerDivider, t)!,
      captionButtonHover: Color.lerp(captionButtonHover, other.captionButtonHover, t)!,
      captionButtonCloseHover: Color.lerp(captionButtonCloseHover, other.captionButtonCloseHover, t)!,
    );
  }
}
