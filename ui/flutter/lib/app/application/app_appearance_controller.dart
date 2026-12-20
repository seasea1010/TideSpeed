import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/model/downloader_config.dart';
import '../../shared/theme/app_theme_color.dart';
import '../../shared/widgets/app_ui_scale.dart';

enum AppThemeMode {
  system('system'),
  light('light'),
  dark('dark');

  const AppThemeMode(this.key);

  final String key;

  static AppThemeMode fromKey(String? key) {
    return values.where((mode) => mode.key == key).firstOrNull ?? AppThemeMode.system;
  }
}

class AppAppearanceState {
  const AppAppearanceState({
    this.themeMode = AppThemeMode.system,
    this.themeColor = AppThemeColor.green,
    this.uiScalePercent = AppUiScaleLevels.system,
    this.fontFamily = '',
    this.fontSource = '',
    this.fontFile = '',
    this.fontLabel = '',
    this.liquidGlass = true,
  });

  final AppThemeMode themeMode;
  final AppThemeColor themeColor;

  /// Interface scale of the desktop windows, in percent.
  final int uiScalePercent;

  /// Font family for the whole UI; empty means the system default.
  final String fontFamily;

  /// 'system', 'file', or 'google'; empty means 'system'.
  final String fontSource;

  /// Copied font file basename for the 'file' source.
  final String fontFile;

  /// Display name for settings.
  final String fontLabel;

  /// Liquid Glass floating surfaces; on by default.
  final bool liquidGlass;

  bool resolveIsLight(Brightness systemBrightness) {
    return switch (themeMode) {
      AppThemeMode.system => systemBrightness == Brightness.light,
      AppThemeMode.light => true,
      AppThemeMode.dark => false,
    };
  }

  AppAppearanceState copyWith({
    AppThemeMode? themeMode,
    AppThemeColor? themeColor,
    int? uiScalePercent,
    String? fontFamily,
    String? fontSource,
    String? fontFile,
    String? fontLabel,
    bool? liquidGlass,
  }) {
    return AppAppearanceState(
      themeMode: themeMode ?? this.themeMode,
      themeColor: themeColor ?? this.themeColor,
      uiScalePercent: uiScalePercent ?? this.uiScalePercent,
      fontFamily: fontFamily ?? this.fontFamily,
      fontSource: fontSource ?? this.fontSource,
      fontFile: fontFile ?? this.fontFile,
      fontLabel: fontLabel ?? this.fontLabel,
      liquidGlass: liquidGlass ?? this.liquidGlass,
    );
  }
}

final appAppearanceControllerProvider = NotifierProvider<AppAppearanceController, AppAppearanceState>(
  AppAppearanceController.new,
);

class AppAppearanceController extends Notifier<AppAppearanceState> {
  bool _initialized = false;

  @override
  AppAppearanceState build() => const AppAppearanceState();

  void initialize(ExtraConfig config) {
    if (_initialized) return;
    _initialized = true;
    state = AppAppearanceState(
      themeMode: AppThemeMode.fromKey(config.themeMode),
      themeColor: AppThemeColor.fromKey(config.themeColor),
      uiScalePercent: AppUiScaleLevels.normalize(config.uiScalePercent),
      fontFamily: config.fontFamily.trim(),
      fontSource: config.fontSource.trim(),
      fontFile: config.fontFile.trim(),
      fontLabel: config.fontLabel.trim(),
      liquidGlass: config.liquidGlass,
    );
  }

  void setThemeMode(AppThemeMode mode) {
    _initialized = true;
    state = state.copyWith(themeMode: mode);
  }

  void setThemeColor(AppThemeColor color) {
    _initialized = true;
    state = state.copyWith(themeColor: color);
  }

  void setFont({required String fontFamily, String fontSource = '', String fontFile = '', String fontLabel = ''}) {
    _initialized = true;
    state = state.copyWith(
      fontFamily: fontFamily.trim(),
      fontSource: fontSource.trim(),
      fontFile: fontFile.trim(),
      fontLabel: fontLabel.trim(),
    );
  }

  void setLiquidGlass(bool enabled) {
    _initialized = true;
    state = state.copyWith(liquidGlass: enabled);
  }

  void setUiScalePercent(int percent) {
    _initialized = true;
    state = state.copyWith(uiScalePercent: AppUiScaleLevels.normalize(percent));
  }
}
