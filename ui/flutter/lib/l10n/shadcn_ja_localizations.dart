import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

/// Japanese localizations for shadcn_flutter.
///
/// The pinned shadcn_flutter (0.0.53) only ships an English
/// [shad.ShadcnLocalizations] delegate, so declaring the app locale as `ja`
/// makes Flutter warn that the locale is not supported by all delegates and
/// shadcn widgets fall back to English strings. This delegate supports `ja`
/// (and `en`, for safety) and returns Japanese strings, delegating anything
/// not translated here (date/time formatting, mime types, ...) to the
/// package's own English implementation.
class JaShadcnLocalizationsDelegate extends LocalizationsDelegate<shad.ShadcnLocalizations> {
  const JaShadcnLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ja' || locale.languageCode == 'en';

  @override
  Future<shad.ShadcnLocalizations> load(Locale locale) {
    // Synchronous on purpose, matching the upstream delegate: an async
    // load delays the first frame of every page by one frame.
    final fallback = shad.lookupShadcnLocalizations(const Locale('en'));
    return SynchronousFuture<shad.ShadcnLocalizations>(JaShadcnLocalizations(fallback));
  }

  @override
  bool shouldReload(JaShadcnLocalizationsDelegate old) => false;
}

const jaShadcnLocalizationsDelegate = JaShadcnLocalizationsDelegate();

class JaShadcnLocalizations extends shad.ShadcnLocalizations {
  JaShadcnLocalizations(this._fallback) : super('ja');

  final shad.ShadcnLocalizations _fallback;

  @override
  String get abbreviatedJanuary => '1月';
  @override
  String get abbreviatedFebruary => '2月';
  @override
  String get abbreviatedMarch => '3月';
  @override
  String get abbreviatedApril => '4月';
  @override
  String get abbreviatedMay => '5月';
  @override
  String get abbreviatedJune => '6月';
  @override
  String get abbreviatedJuly => '7月';
  @override
  String get abbreviatedAugust => '8月';
  @override
  String get abbreviatedSeptember => '9月';
  @override
  String get abbreviatedOctober => '10月';
  @override
  String get abbreviatedNovember => '11月';
  @override
  String get abbreviatedDecember => '12月';

  @override
  String get monthJanuary => '1月';
  @override
  String get monthFebruary => '2月';
  @override
  String get monthMarch => '3月';
  @override
  String get monthApril => '4月';
  @override
  String get monthMay => '5月';
  @override
  String get monthJune => '6月';
  @override
  String get monthJuly => '7月';
  @override
  String get monthAugust => '8月';
  @override
  String get monthSeptember => '9月';
  @override
  String get monthOctober => '10月';
  @override
  String get monthNovember => '11月';
  @override
  String get monthDecember => '12月';

  @override
  String get abbreviatedSunday => '日';
  @override
  String get abbreviatedMonday => '月';
  @override
  String get abbreviatedTuesday => '火';
  @override
  String get abbreviatedWednesday => '水';
  @override
  String get abbreviatedThursday => '木';
  @override
  String get abbreviatedFriday => '金';
  @override
  String get abbreviatedSaturday => '土';

  @override
  String get buttonCancel => 'キャンセル';
  String get buttonClose => '閉じる';
  @override
  String get buttonNext => '次へ';
  String get buttonOk => 'OK';
  @override
  String get buttonPrevious => '戻る';
  String get buttonReset => 'リセット';
  @override
  String get buttonSave => '保存';

  @override
  String get colorAlpha => 'アルファ';
  @override
  String get colorBlue => '青';
  @override
  String get colorGreen => '緑';
  @override
  String get colorHue => '色相';
  @override
  String get colorLightness => '明度';
  @override
  String get colorPickerTabHSL => 'HSL';
  @override
  String get colorPickerTabHSV => 'HSV';
  @override
  String get colorPickerTabRecent => '最近使った色';
  @override
  String get colorPickerTabRGB => 'RGB';
  @override
  String get colorPickerTabHEX => 'HEX';
  @override
  String get colorRed => '赤';
  @override
  String get colorSaturation => '彩度';
  @override
  String get colorValue => '明度';

  @override
  String get commandEmpty => '結果がありません';
  @override
  String get commandSearch => '検索...';
  @override
  String get commandMoveUp => '上へ移動';
  @override
  String get commandMoveDown => '下へ移動';
  @override
  String get commandActivate => '選択';

  @override
  String get dataTableColumns => '列';
  @override
  String get dataTableNext => '次へ';
  @override
  String get dataTablePrevious => '戻る';

  @override
  String dataTableSelectedRows(int count, int total) => '$total 件中 $count 件を選択中';

  @override
  String get datePickerSelectYear => '年を選択';

  String get emptyCountryList => '国が見つかりません';
  String get searchPlaceholderCountry => '国を検索...';

  @override
  String get formNotEmpty => '必須項目です';
  @override
  String get formPhoneNumberInvalid => '電話番号が正しくありません';
  @override
  String get formPhoneNumberEmpty => '電話番号を入力してください';
  @override
  String get formPasswordDigits => '数字を含めてください';
  @override
  String get formPasswordLowercase => '小文字を含めてください';
  @override
  String get formPasswordSpecial => '記号を含めてください';
  @override
  String get formPasswordUppercase => '大文字を含めてください';

  @override
  String formBetweenExclusively(double min, double max) => '${formatNumber(min)} より大きく ${formatNumber(max)} より小さい値を入力してください';

  @override
  String formBetweenInclusively(double min, double max) => '${formatNumber(min)} 以上 ${formatNumber(max)} 以下の値を入力してください';

  @override
  String formGreaterThan(double value) => '${formatNumber(value)} より大きい値を入力してください';

  @override
  String formGreaterThanOrEqualTo(double value) => '${formatNumber(value)} 以上の値を入力してください';

  @override
  String formLengthGreaterThan(int value) => '$value 文字より長くしてください';

  @override
  String formLengthLessThan(int value) => '$value 文字より短くしてください';

  @override
  String formLessThan(double value) => '${formatNumber(value)} より小さい値を入力してください';

  @override
  String formLessThanOrEqualTo(double value) => '${formatNumber(value)} 以下の値を入力してください';

  String formatNumber(double value) {
    if (value == value.truncateToDouble()) return value.toInt().toString();
    return value.toString();
  }

  @override
  String get invalidEmail => 'メールアドレスが正しくありません';
  @override
  String get invalidURL => 'URLが正しくありません';
  @override
  String get invalidValue => '値が正しくありません';

  @override
  String get menuCopy => 'コピー';
  @override
  String get menuCut => '切り取り';
  @override
  String get menuDelete => '削除';
  @override
  String get menuLiveTextInput => 'テキスト入力';
  @override
  String get menuPaste => '貼り付け';
  @override
  String get menuRedo => 'やり直し';
  @override
  String get menuSearchWeb => 'ウェブで検索';
  @override
  String get menuSelectAll => 'すべて選択';
  @override
  String get menuShare => '共有';
  @override
  String get menuUndo => '元に戻す';

  @override
  String get placeholderColorPicker => '色を選択';
  @override
  String get placeholderDurationPicker => '期間を選択';
  @override
  String get placeholderDatePicker => '日付を選択';
  @override
  String get placeholderTimePicker => '時刻を選択';

  @override
  String get refreshTriggerComplete => '完了しました';
  @override
  String get refreshTriggerPull => '引っ張って更新';
  @override
  String get refreshTriggerRefreshing => '更新しています...';
  @override
  String get refreshTriggerRelease => '離して更新';

  @override
  String get timeAM => '午前';
  @override
  String get timeHour => '時';
  @override
  String get timeMinute => '分';
  @override
  String get timePM => '午後';
  @override
  String get timeSecond => '秒';
  @override
  String get timeDaysAbbreviation => 'DD';
  @override
  String get timeHoursAbbreviation => 'HH';
  @override
  String get timeMinutesAbbreviation => 'MM';
  @override
  String get timeSecondsAbbreviation => 'SS';
  @override
  String get durationDay => '日';
  @override
  String get durationHour => '時間';
  @override
  String get durationMinute => '分';
  @override
  String get durationSecond => '秒';

  String get toastSnippetCopied => 'コピーしました';

  /// Anything not translated above (date/time formatting, date part order,
  /// mime types, and members added by newer package versions) is forwarded
  /// to the package's English implementation.
  @override
  dynamic noSuchMethod(Invocation invocation) {
    final fallback = _fallback as dynamic;
    final name = invocation.memberName;
    if (invocation.isGetter) {
      switch (name) {
        case #datePartsOrder:
          return fallback.datePartsOrder;
        case #localizedMimeTypes:
          return fallback.localizedMimeTypes;
        case #placeholderDurationPicker:
          return '期間を選択';
        default:
          return '';
      }
    }
    if (invocation.isMethod) {
      final args = invocation.positionalArguments;
      final named = invocation.namedArguments;
      switch (name) {
        case #datePartPlaceholder:
          return fallback.datePartPlaceholder(args[0]);
        case #formatDateTime:
          return fallback.formatDateTime(
            args[0],
            showDate: named[#showDate] ?? true,
            showTime: named[#showTime] ?? true,
            showSeconds: named[#showSeconds] ?? false,
            use24HourFormat: named[#use24HourFormat] ?? true,
          );
        case #formatTimeOfDay:
          return fallback.formatTimeOfDay(
            args[0],
            use24HourFormat: named[#use24HourFormat] ?? true,
            showSeconds: named[#showSeconds] ?? false,
          );
        case #formatDuration:
          return fallback.formatDuration(args[0]);
        case #getColorPickerMode:
          return fallback.getColorPickerMode(args[0]);
        default:
          return null;
      }
    }
    return super.noSuchMethod(invocation);
  }
}
