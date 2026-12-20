class AppWindowAppearance {
  const AppWindowAppearance({
    required this.themeMode,
    required this.themeColor,
    required this.locale,
    this.uiScalePercent = 100,
    this.fontFamily = '',
    this.fontSource = '',
    this.fontFile = '',
    this.fontLabel = '',
  });

  const AppWindowAppearance.defaults()
    : themeMode = 'system',
      themeColor = 'green',
      locale = '',
      uiScalePercent = 100,
      fontFamily = '',
      fontSource = '',
      fontFile = '',
      fontLabel = '';

  factory AppWindowAppearance.fromJson(Map<String, dynamic> json) {
    return AppWindowAppearance(
      themeMode: (json['themeMode'] ?? 'system').toString(),
      themeColor: (json['themeColor'] ?? 'green').toString(),
      locale: (json['locale'] ?? '').toString(),
      uiScalePercent: (json['uiScalePercent'] as num?)?.round() ?? 100,
      fontFamily: (json['fontFamily'] ?? '').toString(),
      fontSource: (json['fontSource'] ?? '').toString(),
      fontFile: (json['fontFile'] ?? '').toString(),
      fontLabel: (json['fontLabel'] ?? '').toString(),
    );
  }

  final String themeMode;
  final String themeColor;
  final String locale;

  /// Interface scale in percent, shared with the main window.
  final int uiScalePercent;

  /// Font family for the whole UI; empty means the system default.
  final String fontFamily;
  final String fontSource;
  final String fontFile;
  final String fontLabel;

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode,
    'themeColor': themeColor,
    'locale': locale,
    'uiScalePercent': uiScalePercent,
    'fontFamily': fontFamily,
    'fontSource': fontSource,
    'fontFile': fontFile,
    'fontLabel': fontLabel,
  };

  @override
  bool operator ==(Object other) {
    return other is AppWindowAppearance &&
        other.themeMode == themeMode &&
        other.themeColor == themeColor &&
        other.locale == locale &&
        other.uiScalePercent == uiScalePercent &&
        other.fontFamily == fontFamily &&
        other.fontSource == fontSource &&
        other.fontFile == fontFile &&
        other.fontLabel == fontLabel;
  }

  @override
  int get hashCode =>
      Object.hash(themeMode, themeColor, locale, uiScalePercent, fontFamily, fontSource, fontFile, fontLabel);
}
