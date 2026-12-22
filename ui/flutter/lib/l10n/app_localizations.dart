import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ja.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('ja')];

  /// No description provided for @unableOpenDownloadProgressWindow.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードの進捗ウィンドウを開けませんでした'**
  String get unableOpenDownloadProgressWindow;

  /// No description provided for @cancelDownload.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードをキャンセル'**
  String get cancelDownload;

  /// No description provided for @downloadProgressWindow.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードの進捗ウィンドウ'**
  String get downloadProgressWindow;

  /// No description provided for @downloadProgressTitle.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードの進捗'**
  String get downloadProgressTitle;

  /// No description provided for @downloadProgressWindowDescription.
  ///
  /// In ja, this message translates to:
  /// **'ブラウザーから受け取ったダウンロードだけ、進捗ウィンドウを自動で開きます。閉じてもダウンロードは続きます。'**
  String get downloadProgressWindowDescription;

  /// No description provided for @label.
  ///
  /// In ja, this message translates to:
  /// **'日本語'**
  String get label;

  /// No description provided for @error.
  ///
  /// In ja, this message translates to:
  /// **'エラー'**
  String get error;

  /// No description provided for @tip.
  ///
  /// In ja, this message translates to:
  /// **'ヒント'**
  String get tip;

  /// No description provided for @confirm.
  ///
  /// In ja, this message translates to:
  /// **'確認'**
  String get confirm;

  /// No description provided for @confirmDelete.
  ///
  /// In ja, this message translates to:
  /// **'削除しますか？'**
  String get confirmDelete;

  /// No description provided for @cancel.
  ///
  /// In ja, this message translates to:
  /// **'キャンセル'**
  String get cancel;

  /// No description provided for @on.
  ///
  /// In ja, this message translates to:
  /// **'オン'**
  String get on;

  /// No description provided for @off.
  ///
  /// In ja, this message translates to:
  /// **'オフ'**
  String get off;

  /// No description provided for @selectAll.
  ///
  /// In ja, this message translates to:
  /// **'すべてを選択'**
  String get selectAll;

  /// No description provided for @select.
  ///
  /// In ja, this message translates to:
  /// **'選択'**
  String get select;

  /// No description provided for @task.
  ///
  /// In ja, this message translates to:
  /// **'タスク'**
  String get task;

  /// No description provided for @downloading.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロード中'**
  String get downloading;

  /// No description provided for @downloaded.
  ///
  /// In ja, this message translates to:
  /// **'完了'**
  String get downloaded;

  /// No description provided for @setting.
  ///
  /// In ja, this message translates to:
  /// **'設定'**
  String get setting;

  /// No description provided for @donate.
  ///
  /// In ja, this message translates to:
  /// **'寄付'**
  String get donate;

  /// No description provided for @exit.
  ///
  /// In ja, this message translates to:
  /// **'終了'**
  String get exit;

  /// No description provided for @pressBackAgainToExit.
  ///
  /// In ja, this message translates to:
  /// **'もう一度戻るボタンを押すと終了します'**
  String get pressBackAgainToExit;

  /// No description provided for @create.
  ///
  /// In ja, this message translates to:
  /// **'タスクを作成'**
  String get create;

  /// No description provided for @createAction.
  ///
  /// In ja, this message translates to:
  /// **'作成'**
  String get createAction;

  /// No description provided for @directDownload.
  ///
  /// In ja, this message translates to:
  /// **'直接ダウンロード'**
  String get directDownload;

  /// No description provided for @advancedOptions.
  ///
  /// In ja, this message translates to:
  /// **'詳細オプション'**
  String get advancedOptions;

  /// No description provided for @followSettings.
  ///
  /// In ja, this message translates to:
  /// **'設定に従う'**
  String get followSettings;

  /// No description provided for @downloadLink.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードリンク'**
  String get downloadLink;

  /// No description provided for @downloadLinkValid.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードリンクを入力してください'**
  String get downloadLinkValid;

  /// No description provided for @downloadLinkHit.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードリンクを1行に1つ入力してください@append'**
  String get downloadLinkHit;

  /// No description provided for @downloadLinkHitDesktop.
  ///
  /// In ja, this message translates to:
  /// **'、または torrent ファイルをここにドラッグしてください'**
  String get downloadLinkHitDesktop;

  /// No description provided for @download.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロード'**
  String get download;

  /// No description provided for @noFileSelected.
  ///
  /// In ja, this message translates to:
  /// **'続行するには、ファイルを1つ以上選択してください'**
  String get noFileSelected;

  /// No description provided for @noStoragePermission.
  ///
  /// In ja, this message translates to:
  /// **'ストレージへのアクセス許可が必要です'**
  String get noStoragePermission;

  /// No description provided for @selectFile.
  ///
  /// In ja, this message translates to:
  /// **'ファイルを選択'**
  String get selectFile;

  /// No description provided for @rename.
  ///
  /// In ja, this message translates to:
  /// **'名前を変更'**
  String get rename;

  /// No description provided for @basic.
  ///
  /// In ja, this message translates to:
  /// **'基本'**
  String get basic;

  /// No description provided for @advanced.
  ///
  /// In ja, this message translates to:
  /// **'詳細'**
  String get advanced;

  /// No description provided for @general.
  ///
  /// In ja, this message translates to:
  /// **'全般'**
  String get general;

  /// No description provided for @downloadDir.
  ///
  /// In ja, this message translates to:
  /// **'保存先フォルダー'**
  String get downloadDir;

  /// No description provided for @rememberLastDownloadDir.
  ///
  /// In ja, this message translates to:
  /// **'既定の保存先フォルダーとして保存'**
  String get rememberLastDownloadDir;

  /// No description provided for @downloadDirValid.
  ///
  /// In ja, this message translates to:
  /// **'保存先フォルダーを選択してください'**
  String get downloadDirValid;

  /// No description provided for @connections.
  ///
  /// In ja, this message translates to:
  /// **'接続数'**
  String get connections;

  /// No description provided for @ftpTls.
  ///
  /// In ja, this message translates to:
  /// **'FTP暗号化'**
  String get ftpTls;

  /// No description provided for @ftpTlsNone.
  ///
  /// In ja, this message translates to:
  /// **'なし'**
  String get ftpTlsNone;

  /// No description provided for @ftpTlsExplicit.
  ///
  /// In ja, this message translates to:
  /// **'明示的TLS（FTPES）'**
  String get ftpTlsExplicit;

  /// No description provided for @ftpTlsImplicit.
  ///
  /// In ja, this message translates to:
  /// **'暗黙的TLS（FTPS）'**
  String get ftpTlsImplicit;

  /// No description provided for @maxRetries.
  ///
  /// In ja, this message translates to:
  /// **'最大再試行回数'**
  String get maxRetries;

  /// No description provided for @useServerCtime.
  ///
  /// In ja, this message translates to:
  /// **'ファイルの作成日時にサーバーの時刻を使う'**
  String get useServerCtime;

  /// No description provided for @unlimitedRetries.
  ///
  /// In ja, this message translates to:
  /// **'無制限に再試行'**
  String get unlimitedRetries;

  /// No description provided for @maxRetriesPerConnection.
  ///
  /// In ja, this message translates to:
  /// **'接続ごとの最大再試行回数'**
  String get maxRetriesPerConnection;

  /// No description provided for @httpRetriesDescription.
  ///
  /// In ja, this message translates to:
  /// **'接続ごとに個別に再試行します。ほかの接続がダウンロード中の再試行は回数に数えず、どれか1つの接続が成功すると、すべての接続の再試行回数がリセットされます。'**
  String get httpRetriesDescription;

  /// No description provided for @maxRunning.
  ///
  /// In ja, this message translates to:
  /// **'同時ダウンロード数'**
  String get maxRunning;

  /// No description provided for @defaultDirectDownload.
  ///
  /// In ja, this message translates to:
  /// **'既定で直接ダウンロードする'**
  String get defaultDirectDownload;

  /// No description provided for @autoStartTasks.
  ///
  /// In ja, this message translates to:
  /// **'起動時に未完了のタスクを自動で開始する'**
  String get autoStartTasks;

  /// No description provided for @autoTorrentEnable.
  ///
  /// In ja, this message translates to:
  /// **'.torrentファイルからBTタスクを自動で作成する'**
  String get autoTorrentEnable;

  /// No description provided for @autoTorrentDeleteAfterDownload.
  ///
  /// In ja, this message translates to:
  /// **'BTタスクの作成後に.torrentファイルを削除する'**
  String get autoTorrentDeleteAfterDownload;

  /// No description provided for @autoDeleteMissingFileTasks.
  ///
  /// In ja, this message translates to:
  /// **'ファイルが見つからないタスクを自動で削除する'**
  String get autoDeleteMissingFileTasks;

  /// No description provided for @items.
  ///
  /// In ja, this message translates to:
  /// **'{count}件'**
  String items(int count);

  /// No description provided for @subscribeTracker.
  ///
  /// In ja, this message translates to:
  /// **'トラッカーを購読'**
  String get subscribeTracker;

  /// No description provided for @subscribeFail.
  ///
  /// In ja, this message translates to:
  /// **'購読に失敗しました。ネットワークを確認するか、しばらくしてからもう一度お試しください'**
  String get subscribeFail;

  /// No description provided for @update.
  ///
  /// In ja, this message translates to:
  /// **'更新'**
  String get update;

  /// No description provided for @updateDaily.
  ///
  /// In ja, this message translates to:
  /// **'毎日更新'**
  String get updateDaily;

  /// No description provided for @lastUpdate.
  ///
  /// In ja, this message translates to:
  /// **'最終更新: @time'**
  String get lastUpdate;

  /// No description provided for @addTracker.
  ///
  /// In ja, this message translates to:
  /// **'トラッカーを追加'**
  String get addTracker;

  /// No description provided for @addTrackerHit.
  ///
  /// In ja, this message translates to:
  /// **'トラッカーサーバーのURLを1行に1つ入力してください'**
  String get addTrackerHit;

  /// No description provided for @ui.
  ///
  /// In ja, this message translates to:
  /// **'画面'**
  String get ui;

  /// No description provided for @theme.
  ///
  /// In ja, this message translates to:
  /// **'テーマ'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In ja, this message translates to:
  /// **'システムに合わせる'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In ja, this message translates to:
  /// **'ライト'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ja, this message translates to:
  /// **'ダーク'**
  String get themeDark;

  /// No description provided for @locale.
  ///
  /// In ja, this message translates to:
  /// **'言語'**
  String get locale;

  /// No description provided for @notifyWhenNewVersion.
  ///
  /// In ja, this message translates to:
  /// **'更新を通知する'**
  String get notifyWhenNewVersion;

  /// No description provided for @about.
  ///
  /// In ja, this message translates to:
  /// **'このアプリについて'**
  String get about;

  /// No description provided for @homepage.
  ///
  /// In ja, this message translates to:
  /// **'ホームページ'**
  String get homepage;

  /// No description provided for @version.
  ///
  /// In ja, this message translates to:
  /// **'バージョン'**
  String get version;

  /// No description provided for @protocol.
  ///
  /// In ja, this message translates to:
  /// **'プロトコル'**
  String get protocol;

  /// No description provided for @port.
  ///
  /// In ja, this message translates to:
  /// **'ポート'**
  String get port;

  /// No description provided for @apiToken.
  ///
  /// In ja, this message translates to:
  /// **'APIトークン'**
  String get apiToken;

  /// No description provided for @notSet.
  ///
  /// In ja, this message translates to:
  /// **'未設定'**
  String get notSet;

  /// No description provided for @set.
  ///
  /// In ja, this message translates to:
  /// **'設定'**
  String get set;

  /// No description provided for @portInUse.
  ///
  /// In ja, this message translates to:
  /// **'ポート[@port]は使用中です。別のポートに変更してください'**
  String get portInUse;

  /// No description provided for @effectAfterRestart.
  ///
  /// In ja, this message translates to:
  /// **'再起動後に反映されます'**
  String get effectAfterRestart;

  /// No description provided for @developer.
  ///
  /// In ja, this message translates to:
  /// **'開発者'**
  String get developer;

  /// No description provided for @logDirectory.
  ///
  /// In ja, this message translates to:
  /// **'ログフォルダー'**
  String get logDirectory;

  /// No description provided for @webhook.
  ///
  /// In ja, this message translates to:
  /// **'Webhook'**
  String get webhook;

  /// No description provided for @webhookEnable.
  ///
  /// In ja, this message translates to:
  /// **'Webhookを有効にする'**
  String get webhookEnable;

  /// No description provided for @webhookDesc.
  ///
  /// In ja, this message translates to:
  /// **'タスクが完了または失敗したときに、HTTP POSTで通知します'**
  String get webhookDesc;

  /// No description provided for @webhookUrlHint.
  ///
  /// In ja, this message translates to:
  /// **'WebhookのURLを入力'**
  String get webhookUrlHint;

  /// No description provided for @webhookTest.
  ///
  /// In ja, this message translates to:
  /// **'テスト'**
  String get webhookTest;

  /// No description provided for @webhookTestSuccess.
  ///
  /// In ja, this message translates to:
  /// **'Webhookのテストに成功しました'**
  String get webhookTestSuccess;

  /// No description provided for @webhookTestFail.
  ///
  /// In ja, this message translates to:
  /// **'Webhookのテストに失敗しました'**
  String get webhookTestFail;

  /// No description provided for @script.
  ///
  /// In ja, this message translates to:
  /// **'スクリプト'**
  String get script;

  /// No description provided for @scriptEnable.
  ///
  /// In ja, this message translates to:
  /// **'スクリプトを有効にする'**
  String get scriptEnable;

  /// No description provided for @scriptDesc.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードが正常に完了したときにカスタムスクリプトを実行します'**
  String get scriptDesc;

  /// No description provided for @scriptPathHint.
  ///
  /// In ja, this message translates to:
  /// **'スクリプトファイルのパスを入力（例: /path/to/script.sh）'**
  String get scriptPathHint;

  /// No description provided for @urlInvalid.
  ///
  /// In ja, this message translates to:
  /// **'有効なHTTPまたはHTTPSのURLを入力してください'**
  String get urlInvalid;

  /// No description provided for @required.
  ///
  /// In ja, this message translates to:
  /// **'入力が必要です'**
  String get required;

  /// No description provided for @show.
  ///
  /// In ja, this message translates to:
  /// **'表示'**
  String get show;

  /// No description provided for @continueAction.
  ///
  /// In ja, this message translates to:
  /// **'続行'**
  String get continueAction;

  /// No description provided for @pause.
  ///
  /// In ja, this message translates to:
  /// **'一時停止'**
  String get pause;

  /// No description provided for @startAll.
  ///
  /// In ja, this message translates to:
  /// **'すべて開始'**
  String get startAll;

  /// No description provided for @pauseAll.
  ///
  /// In ja, this message translates to:
  /// **'すべて一時停止'**
  String get pauseAll;

  /// No description provided for @deleteTask.
  ///
  /// In ja, this message translates to:
  /// **'@count件のタスクを削除'**
  String get deleteTask;

  /// No description provided for @deleteTaskTip.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードしたファイルも削除する'**
  String get deleteTaskTip;

  /// No description provided for @delete.
  ///
  /// In ja, this message translates to:
  /// **'削除'**
  String get delete;

  /// No description provided for @add.
  ///
  /// In ja, this message translates to:
  /// **'追加'**
  String get add;

  /// No description provided for @edit.
  ///
  /// In ja, this message translates to:
  /// **'編集'**
  String get edit;

  /// No description provided for @newVersionTitle.
  ///
  /// In ja, this message translates to:
  /// **'新しいバージョン @version があります'**
  String get newVersionTitle;

  /// No description provided for @newVersionUpdate.
  ///
  /// In ja, this message translates to:
  /// **'更新'**
  String get newVersionUpdate;

  /// No description provided for @newVersionLater.
  ///
  /// In ja, this message translates to:
  /// **'後で'**
  String get newVersionLater;

  /// No description provided for @extensions.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能'**
  String get extensions;

  /// No description provided for @extensionInstallUrl.
  ///
  /// In ja, this message translates to:
  /// **'インストールURL'**
  String get extensionInstallUrl;

  /// No description provided for @extensionInstallSuccess.
  ///
  /// In ja, this message translates to:
  /// **'インストールしました'**
  String get extensionInstallSuccess;

  /// No description provided for @extensionUpdateConfirm.
  ///
  /// In ja, this message translates to:
  /// **'「{name}」を最新バージョンに更新しますか？'**
  String extensionUpdateConfirm(String name);

  /// No description provided for @extensionUpdateSuccess.
  ///
  /// In ja, this message translates to:
  /// **'更新しました'**
  String get extensionUpdateSuccess;

  /// No description provided for @extensionDelete.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能を削除'**
  String get extensionDelete;

  /// No description provided for @extensionAlreadyLatest.
  ///
  /// In ja, this message translates to:
  /// **'すでに最新バージョンです'**
  String get extensionAlreadyLatest;

  /// No description provided for @extensionFind.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能を探す'**
  String get extensionFind;

  /// No description provided for @extensionDevelop.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能を開発する'**
  String get extensionDevelop;

  /// No description provided for @extensionStoreTitle.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能ストア'**
  String get extensionStoreTitle;

  /// No description provided for @extensionStoreSection.
  ///
  /// In ja, this message translates to:
  /// **'ストアの拡張機能'**
  String get extensionStoreSection;

  /// No description provided for @extensionInstalledSection.
  ///
  /// In ja, this message translates to:
  /// **'インストール済みの拡張機能'**
  String get extensionInstalledSection;

  /// No description provided for @extensionInstalledEmpty.
  ///
  /// In ja, this message translates to:
  /// **'インストール済みの拡張機能はまだありません'**
  String get extensionInstalledEmpty;

  /// No description provided for @extensionStoreEmpty.
  ///
  /// In ja, this message translates to:
  /// **'条件に合う拡張機能が見つかりませんでした'**
  String get extensionStoreEmpty;

  /// No description provided for @extensionSearchHint.
  ///
  /// In ja, this message translates to:
  /// **'名前・タイトル・説明・作者で検索'**
  String get extensionSearchHint;

  /// No description provided for @extensionSortStars.
  ///
  /// In ja, this message translates to:
  /// **'スター順'**
  String get extensionSortStars;

  /// No description provided for @extensionSortInstalls.
  ///
  /// In ja, this message translates to:
  /// **'インストール数順'**
  String get extensionSortInstalls;

  /// No description provided for @extensionSortUpdated.
  ///
  /// In ja, this message translates to:
  /// **'更新日順'**
  String get extensionSortUpdated;

  /// No description provided for @extensionSortToggle.
  ///
  /// In ja, this message translates to:
  /// **'並び順を切り替え'**
  String get extensionSortToggle;

  /// No description provided for @extensionLoadMore.
  ///
  /// In ja, this message translates to:
  /// **'もっと見る'**
  String get extensionLoadMore;

  /// No description provided for @extensionNoMore.
  ///
  /// In ja, this message translates to:
  /// **'これ以上の拡張機能はありません'**
  String get extensionNoMore;

  /// No description provided for @extensionInstalled.
  ///
  /// In ja, this message translates to:
  /// **'インストール済み'**
  String get extensionInstalled;

  /// No description provided for @extensionCanUpdate.
  ///
  /// In ja, this message translates to:
  /// **'更新あり'**
  String get extensionCanUpdate;

  /// No description provided for @extensionInstall.
  ///
  /// In ja, this message translates to:
  /// **'インストール'**
  String get extensionInstall;

  /// No description provided for @extensionInstallConfirmTitle.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能をインストールしますか？'**
  String get extensionInstallConfirmTitle;

  /// No description provided for @extensionUpdateConfirmTitle.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能を更新しますか？'**
  String get extensionUpdateConfirmTitle;

  /// No description provided for @extensionPermissionWarning.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能はJavaScriptを実行します。権限の申告や審査、署名の検証はないため、信頼できる作者のものだけをインストールしてください。次のことができます。'**
  String get extensionPermissionWarning;

  /// No description provided for @extensionPermissionInternet.
  ///
  /// In ja, this message translates to:
  /// **'インターネットへの通信'**
  String get extensionPermissionInternet;

  /// No description provided for @extensionPermissionFiles.
  ///
  /// In ja, this message translates to:
  /// **'ファイルの読み書き'**
  String get extensionPermissionFiles;

  /// No description provided for @extensionPermissionFfmpeg.
  ///
  /// In ja, this message translates to:
  /// **'ffmpegの利用'**
  String get extensionPermissionFfmpeg;

  /// No description provided for @extensionPermissionWebView.
  ///
  /// In ja, this message translates to:
  /// **'WebViewの利用'**
  String get extensionPermissionWebView;

  /// No description provided for @extensionLoadLocal.
  ///
  /// In ja, this message translates to:
  /// **'ローカルフォルダーからインストール'**
  String get extensionLoadLocal;

  /// No description provided for @extensionFilterAll.
  ///
  /// In ja, this message translates to:
  /// **'すべて'**
  String get extensionFilterAll;

  /// No description provided for @extensionFilterMarket.
  ///
  /// In ja, this message translates to:
  /// **'ストア'**
  String get extensionFilterMarket;

  /// No description provided for @extensionFilterInstalled.
  ///
  /// In ja, this message translates to:
  /// **'インストール済み'**
  String get extensionFilterInstalled;

  /// No description provided for @extensionManualInstall.
  ///
  /// In ja, this message translates to:
  /// **'手動でインストール'**
  String get extensionManualInstall;

  /// No description provided for @extensionInstallTools.
  ///
  /// In ja, this message translates to:
  /// **'インストール方法'**
  String get extensionInstallTools;

  /// No description provided for @history.
  ///
  /// In ja, this message translates to:
  /// **'履歴'**
  String get history;

  /// No description provided for @clearHistory.
  ///
  /// In ja, this message translates to:
  /// **'履歴を消去'**
  String get clearHistory;

  /// No description provided for @noHistoryFound.
  ///
  /// In ja, this message translates to:
  /// **'履歴がありません'**
  String get noHistoryFound;

  /// No description provided for @serviceTitle.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードサービス'**
  String get serviceTitle;

  /// No description provided for @serviceText.
  ///
  /// In ja, this message translates to:
  /// **'実行中'**
  String get serviceText;

  /// No description provided for @network.
  ///
  /// In ja, this message translates to:
  /// **'ネットワーク'**
  String get network;

  /// No description provided for @proxy.
  ///
  /// In ja, this message translates to:
  /// **'プロキシ'**
  String get proxy;

  /// No description provided for @noProxy.
  ///
  /// In ja, this message translates to:
  /// **'プロキシなし'**
  String get noProxy;

  /// No description provided for @systemProxy.
  ///
  /// In ja, this message translates to:
  /// **'システムのプロキシ'**
  String get systemProxy;

  /// No description provided for @customProxy.
  ///
  /// In ja, this message translates to:
  /// **'カスタムプロキシ'**
  String get customProxy;

  /// No description provided for @server.
  ///
  /// In ja, this message translates to:
  /// **'サーバー'**
  String get server;

  /// No description provided for @username.
  ///
  /// In ja, this message translates to:
  /// **'ユーザー名'**
  String get username;

  /// No description provided for @password.
  ///
  /// In ja, this message translates to:
  /// **'パスワード'**
  String get password;

  /// No description provided for @thanks.
  ///
  /// In ja, this message translates to:
  /// **'謝辞'**
  String get thanks;

  /// No description provided for @thanksDesc.
  ///
  /// In ja, this message translates to:
  /// **'Gopeedコミュニティの発展に貢献してくださったすべての方に感謝します！'**
  String get thanksDesc;

  /// No description provided for @browserExtension.
  ///
  /// In ja, this message translates to:
  /// **'ブラウザー拡張機能'**
  String get browserExtension;

  /// No description provided for @launchAtStartup.
  ///
  /// In ja, this message translates to:
  /// **'PCの起動時に自動で開始する'**
  String get launchAtStartup;

  /// No description provided for @startupWindow.
  ///
  /// In ja, this message translates to:
  /// **'起動時のウィンドウ'**
  String get startupWindow;

  /// No description provided for @startupWindowNormal.
  ///
  /// In ja, this message translates to:
  /// **'ウィンドウを表示'**
  String get startupWindowNormal;

  /// No description provided for @startupWindowMinimized.
  ///
  /// In ja, this message translates to:
  /// **'最小化して起動'**
  String get startupWindowMinimized;

  /// No description provided for @startupWindowTray.
  ///
  /// In ja, this message translates to:
  /// **'トレイに格納した状態で起動'**
  String get startupWindowTray;

  /// No description provided for @startupWindowMenuBar.
  ///
  /// In ja, this message translates to:
  /// **'メニューバーに格納した状態で起動'**
  String get startupWindowMenuBar;

  /// No description provided for @uiScale.
  ///
  /// In ja, this message translates to:
  /// **'画面の表示倍率'**
  String get uiScale;

  /// No description provided for @uiScaleDescription.
  ///
  /// In ja, this message translates to:
  /// **'文字・アイコン・コントロールをまとめて拡大縮小します。100%ではシステムの表示倍率に従います'**
  String get uiScaleDescription;

  /// No description provided for @font.
  ///
  /// In ja, this message translates to:
  /// **'フォント'**
  String get font;

  /// No description provided for @fontDescription.
  ///
  /// In ja, this message translates to:
  /// **'アプリ全体の文字のフォントを変更します'**
  String get fontDescription;

  /// No description provided for @fontSystemDefault.
  ///
  /// In ja, this message translates to:
  /// **'システム標準'**
  String get fontSystemDefault;

  /// No description provided for @fontSystem.
  ///
  /// In ja, this message translates to:
  /// **'システムフォント'**
  String get fontSystem;

  /// No description provided for @fontFile.
  ///
  /// In ja, this message translates to:
  /// **'ファイル'**
  String get fontFile;

  /// No description provided for @fontGoogle.
  ///
  /// In ja, this message translates to:
  /// **'Google Fonts'**
  String get fontGoogle;

  /// No description provided for @fontSystemDefaultDescription.
  ///
  /// In ja, this message translates to:
  /// **'OS標準のフォントを使います（日本語優先）'**
  String get fontSystemDefaultDescription;

  /// No description provided for @fontSearchPlaceholder.
  ///
  /// In ja, this message translates to:
  /// **'フォント名で検索'**
  String get fontSearchPlaceholder;

  /// No description provided for @fontCustomName.
  ///
  /// In ja, this message translates to:
  /// **'フォント名を直接入力'**
  String get fontCustomName;

  /// No description provided for @fontPickFile.
  ///
  /// In ja, this message translates to:
  /// **'フォントファイルを選ぶ'**
  String get fontPickFile;

  /// No description provided for @fontFileDescription.
  ///
  /// In ja, this message translates to:
  /// **'選んだファイル（.ttf / .otf / .ttc）はアプリ内にコピーして保持するので、元のファイルが消えても使えます'**
  String get fontFileDescription;

  /// No description provided for @fontCurrent.
  ///
  /// In ja, this message translates to:
  /// **'現在: {name}'**
  String fontCurrent(String name);

  /// No description provided for @fontGoogleDescription.
  ///
  /// In ja, this message translates to:
  /// **'Google Fontsからダウンロードしてアプリ内にキャッシュします。取得するときだけGoogle（fonts.googleapis.com / fonts.gstatic.com）へ通信します。選ばなければ何も送信しません'**
  String get fontGoogleDescription;

  /// No description provided for @fontGoogleApply.
  ///
  /// In ja, this message translates to:
  /// **'取得して適用'**
  String get fontGoogleApply;

  /// No description provided for @fontLoadFailed.
  ///
  /// In ja, this message translates to:
  /// **'フォントを読み込めませんでした。既定のフォントに戻します'**
  String get fontLoadFailed;

  /// No description provided for @fontGoogleFailed.
  ///
  /// In ja, this message translates to:
  /// **'Google Fontsから取得できませんでした。名前と通信環境を確認してください'**
  String get fontGoogleFailed;

  /// No description provided for @seedConfig.
  ///
  /// In ja, this message translates to:
  /// **'シード設定'**
  String get seedConfig;

  /// No description provided for @seedKeep.
  ///
  /// In ja, this message translates to:
  /// **'手動で停止するまでシードを続ける'**
  String get seedKeep;

  /// No description provided for @seedRatio.
  ///
  /// In ja, this message translates to:
  /// **'シード共有率'**
  String get seedRatio;

  /// No description provided for @seedTime.
  ///
  /// In ja, this message translates to:
  /// **'シード時間（分）'**
  String get seedTime;

  /// No description provided for @enableDht.
  ///
  /// In ja, this message translates to:
  /// **'DHTを有効にする'**
  String get enableDht;

  /// No description provided for @enablePex.
  ///
  /// In ja, this message translates to:
  /// **'PEXを有効にする'**
  String get enablePex;

  /// No description provided for @setAsDefaultBtClient.
  ///
  /// In ja, this message translates to:
  /// **'既定のBTクライアントにする'**
  String get setAsDefaultBtClient;

  /// No description provided for @taskDetail.
  ///
  /// In ja, this message translates to:
  /// **'タスクの詳細'**
  String get taskDetail;

  /// No description provided for @taskName.
  ///
  /// In ja, this message translates to:
  /// **'タスク名'**
  String get taskName;

  /// No description provided for @taskUrl.
  ///
  /// In ja, this message translates to:
  /// **'タスクURL'**
  String get taskUrl;

  /// No description provided for @downloadPath.
  ///
  /// In ja, this message translates to:
  /// **'保存先'**
  String get downloadPath;

  /// No description provided for @skipVerifyCert.
  ///
  /// In ja, this message translates to:
  /// **'証明書の検証をスキップする'**
  String get skipVerifyCert;

  /// No description provided for @archives.
  ///
  /// In ja, this message translates to:
  /// **'アーカイブ'**
  String get archives;

  /// No description provided for @autoExtract.
  ///
  /// In ja, this message translates to:
  /// **'アーカイブを自動で展開する'**
  String get autoExtract;

  /// No description provided for @archivePassword.
  ///
  /// In ja, this message translates to:
  /// **'アーカイブのパスワード'**
  String get archivePassword;

  /// No description provided for @archivePasswordHint.
  ///
  /// In ja, this message translates to:
  /// **'パスワードがない場合は空欄のままにしてください'**
  String get archivePasswordHint;

  /// No description provided for @checksumAlgorithm.
  ///
  /// In ja, this message translates to:
  /// **'チェックサムのアルゴリズム'**
  String get checksumAlgorithm;

  /// No description provided for @checksumHash.
  ///
  /// In ja, this message translates to:
  /// **'チェックサムのハッシュ'**
  String get checksumHash;

  /// No description provided for @checksumExpectedHint.
  ///
  /// In ja, this message translates to:
  /// **'照合するハッシュ（任意）'**
  String get checksumExpectedHint;

  /// No description provided for @checksumInvalidLength.
  ///
  /// In ja, this message translates to:
  /// **'{algorithm}のチェックサムの長さが正しくありません。{length}文字で入力してください'**
  String checksumInvalidLength(Object algorithm, Object length);

  /// No description provided for @checksumInvalidHex.
  ///
  /// In ja, this message translates to:
  /// **'チェックサムが正しくありません。16進数（0-9、a-f）で入力してください'**
  String get checksumInvalidHex;

  /// No description provided for @deleteAfterExtract.
  ///
  /// In ja, this message translates to:
  /// **'展開後にアーカイブを削除する'**
  String get deleteAfterExtract;

  /// No description provided for @extracting.
  ///
  /// In ja, this message translates to:
  /// **'展開中'**
  String get extracting;

  /// No description provided for @extractDone.
  ///
  /// In ja, this message translates to:
  /// **'展開が完了しました'**
  String get extractDone;

  /// No description provided for @extractError.
  ///
  /// In ja, this message translates to:
  /// **'展開に失敗しました'**
  String get extractError;

  /// No description provided for @waitingParts.
  ///
  /// In ja, this message translates to:
  /// **'分割ファイルが揃うのを待っています'**
  String get waitingParts;

  /// No description provided for @name.
  ///
  /// In ja, this message translates to:
  /// **'名前'**
  String get name;

  /// No description provided for @size.
  ///
  /// In ja, this message translates to:
  /// **'サイズ'**
  String get size;

  /// No description provided for @unknown.
  ///
  /// In ja, this message translates to:
  /// **'不明'**
  String get unknown;

  /// No description provided for @fileSelectedCount.
  ///
  /// In ja, this message translates to:
  /// **'ファイル: '**
  String get fileSelectedCount;

  /// No description provided for @fileSelectedSize.
  ///
  /// In ja, this message translates to:
  /// **'サイズ: '**
  String get fileSelectedSize;

  /// No description provided for @httpHeader.
  ///
  /// In ja, this message translates to:
  /// **'ヘッダー'**
  String get httpHeader;

  /// No description provided for @httpHeaderName.
  ///
  /// In ja, this message translates to:
  /// **'ヘッダー名'**
  String get httpHeaderName;

  /// No description provided for @httpHeaderValue.
  ///
  /// In ja, this message translates to:
  /// **'ヘッダー値'**
  String get httpHeaderValue;

  /// No description provided for @insertPlaceholder.
  ///
  /// In ja, this message translates to:
  /// **'プレースホルダーを挿入'**
  String get insertPlaceholder;

  /// No description provided for @placeholderYear.
  ///
  /// In ja, this message translates to:
  /// **'現在の年'**
  String get placeholderYear;

  /// No description provided for @placeholderMonth.
  ///
  /// In ja, this message translates to:
  /// **'現在の月（01-12）'**
  String get placeholderMonth;

  /// No description provided for @placeholderDay.
  ///
  /// In ja, this message translates to:
  /// **'現在の日（01-31）'**
  String get placeholderDay;

  /// No description provided for @placeholderDate.
  ///
  /// In ja, this message translates to:
  /// **'日付（YYYY-MM-DD）'**
  String get placeholderDate;

  /// No description provided for @example.
  ///
  /// In ja, this message translates to:
  /// **'例: @value'**
  String get example;

  /// No description provided for @downloadCategories.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードカテゴリ'**
  String get downloadCategories;

  /// No description provided for @categoryMusic.
  ///
  /// In ja, this message translates to:
  /// **'音楽'**
  String get categoryMusic;

  /// No description provided for @categoryVideo.
  ///
  /// In ja, this message translates to:
  /// **'動画'**
  String get categoryVideo;

  /// No description provided for @categoryDocument.
  ///
  /// In ja, this message translates to:
  /// **'ドキュメント'**
  String get categoryDocument;

  /// No description provided for @categoryProgram.
  ///
  /// In ja, this message translates to:
  /// **'プログラム'**
  String get categoryProgram;

  /// No description provided for @categoryArchive.
  ///
  /// In ja, this message translates to:
  /// **'アーカイブ'**
  String get categoryArchive;

  /// No description provided for @categoryImage.
  ///
  /// In ja, this message translates to:
  /// **'画像'**
  String get categoryImage;

  /// No description provided for @categoryName.
  ///
  /// In ja, this message translates to:
  /// **'カテゴリ名'**
  String get categoryName;

  /// No description provided for @categoryPath.
  ///
  /// In ja, this message translates to:
  /// **'カテゴリの保存先'**
  String get categoryPath;

  /// No description provided for @autoCategorizeByExtension.
  ///
  /// In ja, this message translates to:
  /// **'ファイルの種類で自動分類する'**
  String get autoCategorizeByExtension;

  /// No description provided for @autoCategorizeByExtensionDescription.
  ///
  /// In ja, this message translates to:
  /// **'既定の保存先フォルダーに保存するとき、ファイル名からカテゴリを判定してカテゴリフォルダーへ振り分けます'**
  String get autoCategorizeByExtensionDescription;

  /// No description provided for @categoryExtensions.
  ///
  /// In ja, this message translates to:
  /// **'対応する拡張子'**
  String get categoryExtensions;

  /// No description provided for @categoryExtensionsUsageHint.
  ///
  /// In ja, this message translates to:
  /// **'拡張子をカンマまたはスペースで区切り、Enterで追加します。'**
  String get categoryExtensionsUsageHint;

  /// No description provided for @categoryExtensionsEmptyHint.
  ///
  /// In ja, this message translates to:
  /// **'拡張子が未設定のカテゴリには、ファイルは自動で保存されません。'**
  String get categoryExtensionsEmptyHint;

  /// No description provided for @categoryExtensionsRestoreDefaults.
  ///
  /// In ja, this message translates to:
  /// **'既定の拡張子に戻す'**
  String get categoryExtensionsRestoreDefaults;

  /// No description provided for @categoryExtensionTaken.
  ///
  /// In ja, this message translates to:
  /// **'{extension}はすでに{category}で使われています'**
  String categoryExtensionTaken(String extension, String category);

  /// No description provided for @builtInCategory.
  ///
  /// In ja, this message translates to:
  /// **'組み込みカテゴリは削除できません'**
  String get builtInCategory;

  /// No description provided for @selectCategory.
  ///
  /// In ja, this message translates to:
  /// **'カテゴリを選択'**
  String get selectCategory;

  /// No description provided for @quickDirectories.
  ///
  /// In ja, this message translates to:
  /// **'よく使うフォルダー'**
  String get quickDirectories;

  /// No description provided for @githubMirror.
  ///
  /// In ja, this message translates to:
  /// **'GitHubミラー'**
  String get githubMirror;

  /// No description provided for @githubMirrorEnable.
  ///
  /// In ja, this message translates to:
  /// **'GitHubミラーを有効にする'**
  String get githubMirrorEnable;

  /// No description provided for @githubMirrorDesc.
  ///
  /// In ja, this message translates to:
  /// **'ミラーを使ってGitHubからのダウンロードを高速化します'**
  String get githubMirrorDesc;

  /// No description provided for @githubMirrorType.
  ///
  /// In ja, this message translates to:
  /// **'ミラーの種類'**
  String get githubMirrorType;

  /// No description provided for @githubMirrorUrl.
  ///
  /// In ja, this message translates to:
  /// **'ミラーURL'**
  String get githubMirrorUrl;

  /// No description provided for @githubMirrorUrlHint.
  ///
  /// In ja, this message translates to:
  /// **'ミラーURLを入力'**
  String get githubMirrorUrlHint;

  /// No description provided for @updateUrl.
  ///
  /// In ja, this message translates to:
  /// **'URLを更新'**
  String get updateUrl;

  /// No description provided for @updateUrlManual.
  ///
  /// In ja, this message translates to:
  /// **'手動で更新'**
  String get updateUrlManual;

  /// No description provided for @updateUrlListen.
  ///
  /// In ja, this message translates to:
  /// **'URLの更新を待ち受ける'**
  String get updateUrlListen;

  /// No description provided for @updateUrlListeningTip.
  ///
  /// In ja, this message translates to:
  /// **'URLの更新を待っています'**
  String get updateUrlListeningTip;

  /// No description provided for @updateUrlCancelListen.
  ///
  /// In ja, this message translates to:
  /// **'待ち受けをキャンセル'**
  String get updateUrlCancelListen;

  /// No description provided for @updateUrlDialogHint.
  ///
  /// In ja, this message translates to:
  /// **'新しいダウンロードURLを入力'**
  String get updateUrlDialogHint;

  /// No description provided for @pendingUpdateFound.
  ///
  /// In ja, this message translates to:
  /// **'URL更新待ちのタスクが見つかりました'**
  String get pendingUpdateFound;

  /// No description provided for @pendingUpdateConfirm.
  ///
  /// In ja, this message translates to:
  /// **'タスク「{name}」はURLの更新を待っています。新しいURLで更新しますか？'**
  String pendingUpdateConfirm(String name);

  /// No description provided for @pendingUpdateYes.
  ///
  /// In ja, this message translates to:
  /// **'タスクを更新'**
  String get pendingUpdateYes;

  /// No description provided for @pendingUpdateNo.
  ///
  /// In ja, this message translates to:
  /// **'新しいタスクを作成'**
  String get pendingUpdateNo;

  /// No description provided for @ed2k.
  ///
  /// In ja, this message translates to:
  /// **'ED2K'**
  String get ed2k;

  /// No description provided for @ed2kTcpPort.
  ///
  /// In ja, this message translates to:
  /// **'TCP待ち受けポート'**
  String get ed2kTcpPort;

  /// No description provided for @ed2kUdpPort.
  ///
  /// In ja, this message translates to:
  /// **'UDP待ち受けポート'**
  String get ed2kUdpPort;

  /// No description provided for @ed2kServerList.
  ///
  /// In ja, this message translates to:
  /// **'サーバーアドレス'**
  String get ed2kServerList;

  /// No description provided for @ed2kServerMet.
  ///
  /// In ja, this message translates to:
  /// **'server.metの取得元'**
  String get ed2kServerMet;

  /// No description provided for @ed2kNodesDat.
  ///
  /// In ja, this message translates to:
  /// **'nodes.datの取得元'**
  String get ed2kNodesDat;

  /// No description provided for @ed2kAutoPort.
  ///
  /// In ja, this message translates to:
  /// **'自動割り当て'**
  String get ed2kAutoPort;

  /// No description provided for @ed2kOnePerLine.
  ///
  /// In ja, this message translates to:
  /// **'1行に1件'**
  String get ed2kOnePerLine;

  /// No description provided for @ed2kServersHint.
  ///
  /// In ja, this message translates to:
  /// **'host:port（1行に1件）'**
  String get ed2kServersHint;

  /// No description provided for @ed2kServerMetHint.
  ///
  /// In ja, this message translates to:
  /// **'server.metのURL、またはed2kサーバーリストのリンク（1行に1件）'**
  String get ed2kServerMetHint;

  /// No description provided for @ed2kNodesDatHint.
  ///
  /// In ja, this message translates to:
  /// **'nodes.datのパスまたはURL（1行に1件）'**
  String get ed2kNodesDatHint;

  /// No description provided for @desktopNotification.
  ///
  /// In ja, this message translates to:
  /// **'デスクトップ通知'**
  String get desktopNotification;

  /// No description provided for @backgroundLocationKeepAlive.
  ///
  /// In ja, this message translates to:
  /// **'バックグラウンドダウンロード'**
  String get backgroundLocationKeepAlive;

  /// No description provided for @backgroundContinuedProcessing.
  ///
  /// In ja, this message translates to:
  /// **'継続処理（iOS 26以降）'**
  String get backgroundContinuedProcessing;

  /// No description provided for @notificationTaskDone.
  ///
  /// In ja, this message translates to:
  /// **'タスクが完了しました'**
  String get notificationTaskDone;

  /// No description provided for @notificationTaskError.
  ///
  /// In ja, this message translates to:
  /// **'タスクでエラーが発生しました'**
  String get notificationTaskError;

  /// No description provided for @appTitle.
  ///
  /// In ja, this message translates to:
  /// **'Tidespeed ダウンロードマネージャー'**
  String get appTitle;

  /// No description provided for @unsupportedWindowPayload.
  ///
  /// In ja, this message translates to:
  /// **'対応していないウィンドウ要求です'**
  String get unsupportedWindowPayload;

  /// No description provided for @runtimeInitializationFailed.
  ///
  /// In ja, this message translates to:
  /// **'Tidespeedのランタイムを初期化できませんでした。\n{error}'**
  String runtimeInitializationFailed(Object error);

  /// No description provided for @save.
  ///
  /// In ja, this message translates to:
  /// **'保存'**
  String get save;

  /// No description provided for @retry.
  ///
  /// In ja, this message translates to:
  /// **'再試行'**
  String get retry;

  /// No description provided for @close.
  ///
  /// In ja, this message translates to:
  /// **'閉じる'**
  String get close;

  /// No description provided for @back.
  ///
  /// In ja, this message translates to:
  /// **'戻る'**
  String get back;

  /// No description provided for @open.
  ///
  /// In ja, this message translates to:
  /// **'開く'**
  String get open;

  /// No description provided for @openFile.
  ///
  /// In ja, this message translates to:
  /// **'ファイルを開く'**
  String get openFile;

  /// No description provided for @openFolder.
  ///
  /// In ja, this message translates to:
  /// **'フォルダーを開く'**
  String get openFolder;

  /// No description provided for @share.
  ///
  /// In ja, this message translates to:
  /// **'共有'**
  String get share;

  /// No description provided for @copy.
  ///
  /// In ja, this message translates to:
  /// **'コピー'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In ja, this message translates to:
  /// **'コピーしました'**
  String get copied;

  /// No description provided for @refresh.
  ///
  /// In ja, this message translates to:
  /// **'更新'**
  String get refresh;

  /// No description provided for @status.
  ///
  /// In ja, this message translates to:
  /// **'状態'**
  String get status;

  /// No description provided for @createdAt.
  ///
  /// In ja, this message translates to:
  /// **'作成日時'**
  String get createdAt;

  /// No description provided for @doneAt.
  ///
  /// In ja, this message translates to:
  /// **'完了日時'**
  String get doneAt;

  /// No description provided for @speed.
  ///
  /// In ja, this message translates to:
  /// **'速度'**
  String get speed;

  /// No description provided for @uploadSpeed.
  ///
  /// In ja, this message translates to:
  /// **'アップロード速度'**
  String get uploadSpeed;

  /// No description provided for @remaining.
  ///
  /// In ja, this message translates to:
  /// **'残り'**
  String get remaining;

  /// No description provided for @downloadDuration.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードにかかった時間'**
  String get downloadDuration;

  /// No description provided for @progress.
  ///
  /// In ja, this message translates to:
  /// **'進捗'**
  String get progress;

  /// No description provided for @failed.
  ///
  /// In ja, this message translates to:
  /// **'失敗'**
  String get failed;

  /// No description provided for @completed.
  ///
  /// In ja, this message translates to:
  /// **'完了'**
  String get completed;

  /// No description provided for @waiting.
  ///
  /// In ja, this message translates to:
  /// **'待機中'**
  String get waiting;

  /// No description provided for @taskFailed.
  ///
  /// In ja, this message translates to:
  /// **'タスクが失敗しました'**
  String get taskFailed;

  /// No description provided for @downloadDiskFull.
  ///
  /// In ja, this message translates to:
  /// **'ディスクの空き容量が不足しています'**
  String get downloadDiskFull;

  /// No description provided for @unknownSize.
  ///
  /// In ja, this message translates to:
  /// **'サイズ不明'**
  String get unknownSize;

  /// No description provided for @secondsRemaining.
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, =1{残り1秒} other{残り{count}秒}}'**
  String secondsRemaining(int count);

  /// No description provided for @minutesRemaining.
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, =1{残り1分} other{残り{count}分}}'**
  String minutesRemaining(int count);

  /// No description provided for @hoursRemaining.
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, =1{残り1時間} other{残り{count}時間}}'**
  String hoursRemaining(int count);

  /// No description provided for @secondsDuration.
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, =1{1秒} other{{count}秒}}'**
  String secondsDuration(int count);

  /// No description provided for @minutesDuration.
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, =1{1分} other{{count}分}}'**
  String minutesDuration(int count);

  /// No description provided for @hoursDuration.
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, =1{1時間} other{{count}時間}}'**
  String hoursDuration(int count);

  /// No description provided for @followSystem.
  ///
  /// In ja, this message translates to:
  /// **'システムに従う'**
  String get followSystem;

  /// No description provided for @basicSettings.
  ///
  /// In ja, this message translates to:
  /// **'基本設定'**
  String get basicSettings;

  /// No description provided for @downloadSettings.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロード'**
  String get downloadSettings;

  /// No description provided for @advancedSettings.
  ///
  /// In ja, this message translates to:
  /// **'詳細設定'**
  String get advancedSettings;

  /// No description provided for @themeColor.
  ///
  /// In ja, this message translates to:
  /// **'アクセントカラー'**
  String get themeColor;

  /// No description provided for @themeColorDescription.
  ///
  /// In ja, this message translates to:
  /// **'アプリのアクセントカラーを変更します'**
  String get themeColorDescription;

  /// No description provided for @browserExtensionDescription.
  ///
  /// In ja, this message translates to:
  /// **'Chrome / Thorium / LumoなどChromium系ブラウザーにインストールすると、ダウンロードを直接Tidespeedへ送れます'**
  String get browserExtensionDescription;

  /// No description provided for @browserExtensionHostRegistered.
  ///
  /// In ja, this message translates to:
  /// **'接続用ホスト: 登録済み'**
  String get browserExtensionHostRegistered;

  /// No description provided for @browserExtensionHostFailed.
  ///
  /// In ja, this message translates to:
  /// **'接続用ホスト: 登録に失敗しました（{error}）'**
  String browserExtensionHostFailed(String error);

  /// No description provided for @desktopNotificationDescription.
  ///
  /// In ja, this message translates to:
  /// **'タスクが完了または失敗したときにシステム通知を表示します'**
  String get desktopNotificationDescription;

  /// No description provided for @backgroundLocationKeepAliveDescription.
  ///
  /// In ja, this message translates to:
  /// **'位置情報へのアクセスを使って、バックグラウンドでもダウンロードを続けます'**
  String get backgroundLocationKeepAliveDescription;

  /// No description provided for @backgroundContinuedProcessingDescription.
  ///
  /// In ja, this message translates to:
  /// **'iOSの継続処理とシステムのLive Activityを使って、位置情報を使わずにダウンロードを続けます'**
  String get backgroundContinuedProcessingDescription;

  /// No description provided for @backgroundContinuedProcessingUnsupported.
  ///
  /// In ja, this message translates to:
  /// **'継続処理にはiOS 26以降が必要です'**
  String get backgroundContinuedProcessingUnsupported;

  /// No description provided for @currentVersion.
  ///
  /// In ja, this message translates to:
  /// **'現在のバージョン {version}'**
  String currentVersion(Object version);

  /// No description provided for @contributors.
  ///
  /// In ja, this message translates to:
  /// **'貢献者'**
  String get contributors;

  /// No description provided for @viewContributors.
  ///
  /// In ja, this message translates to:
  /// **'貢献者を見る'**
  String get viewContributors;

  /// No description provided for @maxRunningDescription.
  ///
  /// In ja, this message translates to:
  /// **'同時にダウンロードできるタスクの最大数'**
  String get maxRunningDescription;

  /// No description provided for @defaultUserAgentDescription.
  ///
  /// In ja, this message translates to:
  /// **'HTTP・HTTPSダウンロードで使う既定のUser-Agent'**
  String get defaultUserAgentDescription;

  /// No description provided for @listenPort.
  ///
  /// In ja, this message translates to:
  /// **'待ち受けポート'**
  String get listenPort;

  /// No description provided for @onePerLine.
  ///
  /// In ja, this message translates to:
  /// **'1行に1件'**
  String get onePerLine;

  /// No description provided for @proxyProtocol.
  ///
  /// In ja, this message translates to:
  /// **'プロトコル'**
  String get proxyProtocol;

  /// No description provided for @restartRequired.
  ///
  /// In ja, this message translates to:
  /// **'この設定はアプリの再起動後に反映されます'**
  String get restartRequired;

  /// No description provided for @socketPath.
  ///
  /// In ja, this message translates to:
  /// **'ソケットパス'**
  String get socketPath;

  /// No description provided for @listenAddress.
  ///
  /// In ja, this message translates to:
  /// **'待ち受けアドレス'**
  String get listenAddress;

  /// No description provided for @currentConnection.
  ///
  /// In ja, this message translates to:
  /// **'現在のエンドポイント'**
  String get currentConnection;

  /// No description provided for @webhookPush.
  ///
  /// In ja, this message translates to:
  /// **'エンドポイント'**
  String get webhookPush;

  /// No description provided for @webhookPushDescription.
  ///
  /// In ja, this message translates to:
  /// **'タスクが完了または失敗したときに、これらのエンドポイントへHTTP POSTで通知します'**
  String get webhookPushDescription;

  /// No description provided for @scriptExecution.
  ///
  /// In ja, this message translates to:
  /// **'スクリプト'**
  String get scriptExecution;

  /// No description provided for @scriptExecutionDescription.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードが正常に完了した後に、これらのスクリプトを実行します'**
  String get scriptExecutionDescription;

  /// No description provided for @addWebhook.
  ///
  /// In ja, this message translates to:
  /// **'Webhookを追加'**
  String get addWebhook;

  /// No description provided for @editWebhook.
  ///
  /// In ja, this message translates to:
  /// **'Webhookを編集'**
  String get editWebhook;

  /// No description provided for @addScript.
  ///
  /// In ja, this message translates to:
  /// **'スクリプトを追加'**
  String get addScript;

  /// No description provided for @editScript.
  ///
  /// In ja, this message translates to:
  /// **'スクリプトを編集'**
  String get editScript;

  /// No description provided for @openDirectory.
  ///
  /// In ja, this message translates to:
  /// **'フォルダーを開く'**
  String get openDirectory;

  /// No description provided for @browseFiles.
  ///
  /// In ja, this message translates to:
  /// **'ファイルを参照'**
  String get browseFiles;

  /// No description provided for @updateEveryDay.
  ///
  /// In ja, this message translates to:
  /// **'毎日更新'**
  String get updateEveryDay;

  /// No description provided for @updateVersion.
  ///
  /// In ja, this message translates to:
  /// **'更新'**
  String get updateVersion;

  /// No description provided for @checkForUpdates.
  ///
  /// In ja, this message translates to:
  /// **'更新を確認'**
  String get checkForUpdates;

  /// No description provided for @updating.
  ///
  /// In ja, this message translates to:
  /// **'更新中…'**
  String get updating;

  /// No description provided for @colorGreen.
  ///
  /// In ja, this message translates to:
  /// **'緑'**
  String get colorGreen;

  /// No description provided for @colorRed.
  ///
  /// In ja, this message translates to:
  /// **'赤'**
  String get colorRed;

  /// No description provided for @colorRose.
  ///
  /// In ja, this message translates to:
  /// **'ローズ'**
  String get colorRose;

  /// No description provided for @colorOrange.
  ///
  /// In ja, this message translates to:
  /// **'オレンジ'**
  String get colorOrange;

  /// No description provided for @colorCyan.
  ///
  /// In ja, this message translates to:
  /// **'シアン'**
  String get colorCyan;

  /// No description provided for @colorBlue.
  ///
  /// In ja, this message translates to:
  /// **'青'**
  String get colorBlue;

  /// No description provided for @colorAmber.
  ///
  /// In ja, this message translates to:
  /// **'アンバー'**
  String get colorAmber;

  /// No description provided for @colorPurple.
  ///
  /// In ja, this message translates to:
  /// **'紫'**
  String get colorPurple;

  /// No description provided for @noExtensions.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能がありません'**
  String get noExtensions;

  /// No description provided for @searchExtensions.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能を検索…'**
  String get searchExtensions;

  /// No description provided for @extensionDeveloperGuide.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能の開発ガイド'**
  String get extensionDeveloperGuide;

  /// No description provided for @extensionInstallFromUrl.
  ///
  /// In ja, this message translates to:
  /// **'URLから拡張機能をインストール'**
  String get extensionInstallFromUrl;

  /// No description provided for @unableOpenExtensionDocs.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能の開発ガイドを開けませんでした'**
  String get unableOpenExtensionDocs;

  /// No description provided for @removeExtensionTitle.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能をアンインストールしますか？'**
  String get removeExtensionTitle;

  /// No description provided for @removeExtensionConfirm.
  ///
  /// In ja, this message translates to:
  /// **'「{name}」をアンインストールしますか？'**
  String removeExtensionConfirm(Object name);

  /// No description provided for @uninstall.
  ///
  /// In ja, this message translates to:
  /// **'アンインストール'**
  String get uninstall;

  /// No description provided for @unableLoadExtensions.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能を読み込めませんでした'**
  String get unableLoadExtensions;

  /// No description provided for @unableLoadExtensionDetails.
  ///
  /// In ja, this message translates to:
  /// **'拡張機能の詳細を読み込めませんでした'**
  String get unableLoadExtensionDetails;

  /// No description provided for @filters.
  ///
  /// In ja, this message translates to:
  /// **'フィルター'**
  String get filters;

  /// No description provided for @allTasks.
  ///
  /// In ja, this message translates to:
  /// **'すべてのタスク'**
  String get allTasks;

  /// No description provided for @searchDownloads.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードを検索…'**
  String get searchDownloads;

  /// No description provided for @searchHistory.
  ///
  /// In ja, this message translates to:
  /// **'履歴を検索…'**
  String get searchHistory;

  /// No description provided for @addTask.
  ///
  /// In ja, this message translates to:
  /// **'タスクを追加'**
  String get addTask;

  /// No description provided for @emptyTaskList.
  ///
  /// In ja, this message translates to:
  /// **'このリストにタスクはありません'**
  String get emptyTaskList;

  /// No description provided for @noMatchingTasks.
  ///
  /// In ja, this message translates to:
  /// **'条件に合うタスクが見つかりませんでした'**
  String get noMatchingTasks;

  /// No description provided for @taskList.
  ///
  /// In ja, this message translates to:
  /// **'タスク'**
  String get taskList;

  /// No description provided for @selectedCount.
  ///
  /// In ja, this message translates to:
  /// **'{selected} / {total}件を選択中'**
  String selectedCount(int selected, int total);

  /// No description provided for @unableOpenPath.
  ///
  /// In ja, this message translates to:
  /// **'{path} を開けませんでした'**
  String unableOpenPath(Object path);

  /// No description provided for @unableLocatePath.
  ///
  /// In ja, this message translates to:
  /// **'{path} が見つかりませんでした'**
  String unableLocatePath(Object path);

  /// No description provided for @clearSelection.
  ///
  /// In ja, this message translates to:
  /// **'選択を解除'**
  String get clearSelection;

  /// No description provided for @deselectTask.
  ///
  /// In ja, this message translates to:
  /// **'選択を解除'**
  String get deselectTask;

  /// No description provided for @selectTask.
  ///
  /// In ja, this message translates to:
  /// **'選択'**
  String get selectTask;

  /// No description provided for @updateManually.
  ///
  /// In ja, this message translates to:
  /// **'手動で更新'**
  String get updateManually;

  /// No description provided for @stopListening.
  ///
  /// In ja, this message translates to:
  /// **'待ち受けを停止'**
  String get stopListening;

  /// No description provided for @listenForUrl.
  ///
  /// In ja, this message translates to:
  /// **'URLを待ち受ける'**
  String get listenForUrl;

  /// No description provided for @waitingForReplacementUrl.
  ///
  /// In ja, this message translates to:
  /// **'置き換え用URLを待っています'**
  String get waitingForReplacementUrl;

  /// No description provided for @taskNotFound.
  ///
  /// In ja, this message translates to:
  /// **'タスクが見つかりません'**
  String get taskNotFound;

  /// No description provided for @storagePath.
  ///
  /// In ja, this message translates to:
  /// **'保存先パス'**
  String get storagePath;

  /// No description provided for @directory.
  ///
  /// In ja, this message translates to:
  /// **'フォルダー'**
  String get directory;

  /// No description provided for @mode.
  ///
  /// In ja, this message translates to:
  /// **'モード'**
  String get mode;

  /// No description provided for @keepOriginalName.
  ///
  /// In ja, this message translates to:
  /// **'元の名前のままにする'**
  String get keepOriginalName;

  /// No description provided for @enterCount.
  ///
  /// In ja, this message translates to:
  /// **'件数を入力'**
  String get enterCount;

  /// No description provided for @chooseDownloadDirectory.
  ///
  /// In ja, this message translates to:
  /// **'保存先フォルダーを選択'**
  String get chooseDownloadDirectory;

  /// No description provided for @applicationStorage.
  ///
  /// In ja, this message translates to:
  /// **'アプリ内ストレージ'**
  String get applicationStorage;

  /// No description provided for @applicationStorageDescription.
  ///
  /// In ja, this message translates to:
  /// **'確実に使えるアプリ内ストレージです。アプリをアンインストールするとファイルも削除されます'**
  String get applicationStorageDescription;

  /// No description provided for @publicDownloadsDescription.
  ///
  /// In ja, this message translates to:
  /// **'アンインストール後もファイルが残ります。使えるかどうかはAndroid端末によります'**
  String get publicDownloadsDescription;

  /// No description provided for @downloadsDirectoryUnavailable.
  ///
  /// In ja, this message translates to:
  /// **'この端末では、TidespeedからDownload/Tidespeedへ書き込めません'**
  String get downloadsDirectoryUnavailable;

  /// No description provided for @enterValue.
  ///
  /// In ja, this message translates to:
  /// **'値を入力'**
  String get enterValue;

  /// No description provided for @trackers.
  ///
  /// In ja, this message translates to:
  /// **'トラッカー'**
  String get trackers;

  /// No description provided for @oneTrackerPerLine.
  ///
  /// In ja, this message translates to:
  /// **'1行にトラッカーURLを1つ'**
  String get oneTrackerPerLine;

  /// No description provided for @pasteDownloadLinks.
  ///
  /// In ja, this message translates to:
  /// **'HTTP・HTTPS・MAGNETリンクを貼り付けるか、torrentファイルをここにドロップしてください'**
  String get pasteDownloadLinks;

  /// No description provided for @unableReadTorrent.
  ///
  /// In ja, this message translates to:
  /// **'torrentファイルを読み込めませんでした: {error}'**
  String unableReadTorrent(Object error);

  /// No description provided for @torrentOnly.
  ///
  /// In ja, this message translates to:
  /// **'.torrentファイルのみ対応しています'**
  String get torrentOnly;

  /// No description provided for @torrentDataEmpty.
  ///
  /// In ja, this message translates to:
  /// **'torrentファイルのデータが空です'**
  String get torrentDataEmpty;

  /// No description provided for @torrentPathUnavailable.
  ///
  /// In ja, this message translates to:
  /// **'torrentファイルのパスにアクセスできません'**
  String get torrentPathUnavailable;

  /// No description provided for @selectAtLeastOneFile.
  ///
  /// In ja, this message translates to:
  /// **'ファイルを1つ以上選択してください'**
  String get selectAtLeastOneFile;

  /// No description provided for @resolvedFiles.
  ///
  /// In ja, this message translates to:
  /// **'ファイル一覧'**
  String get resolvedFiles;

  /// No description provided for @waitingToResolve.
  ///
  /// In ja, this message translates to:
  /// **'解析待ち'**
  String get waitingToResolve;

  /// No description provided for @resolvingResource.
  ///
  /// In ja, this message translates to:
  /// **'リソースを解析中'**
  String get resolvingResource;

  /// No description provided for @resolvedFileCount.
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, =1{1件のファイルを解析しました} other{{count}件のファイルを解析しました}}'**
  String resolvedFileCount(int count);

  /// No description provided for @resolvedCategoryDirectory.
  ///
  /// In ja, this message translates to:
  /// **'{path} に保存されます'**
  String resolvedCategoryDirectory(String path);

  /// No description provided for @resourceHasNoFiles.
  ///
  /// In ja, this message translates to:
  /// **'このリソースには選択できるファイル一覧がありません'**
  String get resourceHasNoFiles;

  /// No description provided for @noFiles.
  ///
  /// In ja, this message translates to:
  /// **'ファイルがありません'**
  String get noFiles;

  /// No description provided for @historyLinks.
  ///
  /// In ja, this message translates to:
  /// **'履歴のリンク'**
  String get historyLinks;

  /// No description provided for @noHistory.
  ///
  /// In ja, this message translates to:
  /// **'履歴がありません'**
  String get noHistory;

  /// No description provided for @directDownloadDescription.
  ///
  /// In ja, this message translates to:
  /// **'解析を省略して、すぐにタスクを作成します'**
  String get directDownloadDescription;

  /// No description provided for @taskProgress.
  ///
  /// In ja, this message translates to:
  /// **'タスクの進捗'**
  String get taskProgress;

  /// No description provided for @updateAndResume.
  ///
  /// In ja, this message translates to:
  /// **'更新して再開'**
  String get updateAndResume;

  /// No description provided for @httpHeaders.
  ///
  /// In ja, this message translates to:
  /// **'HTTPヘッダー'**
  String get httpHeaders;

  /// No description provided for @piece.
  ///
  /// In ja, this message translates to:
  /// **'ピース {number}'**
  String piece(int number);

  /// No description provided for @pieceRange.
  ///
  /// In ja, this message translates to:
  /// **'ピース {start}–{end}'**
  String pieceRange(int start, int end);

  /// No description provided for @connectionStatus.
  ///
  /// In ja, this message translates to:
  /// **'接続状態'**
  String get connectionStatus;

  /// No description provided for @connectionCount.
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, =1{1接続} other{{count}接続}}'**
  String connectionCount(int count);

  /// No description provided for @retrying.
  ///
  /// In ja, this message translates to:
  /// **'再試行中'**
  String get retrying;

  /// No description provided for @connectionFailed.
  ///
  /// In ja, this message translates to:
  /// **'接続に失敗しました'**
  String get connectionFailed;

  /// No description provided for @connectionFailedRetries.
  ///
  /// In ja, this message translates to:
  /// **'{count}回再試行しましたが、接続に失敗しました'**
  String connectionFailedRetries(int count);

  /// No description provided for @retryingCount.
  ///
  /// In ja, this message translates to:
  /// **'再試行中 · {count}回目'**
  String retryingCount(int count);

  /// No description provided for @pieceStatus.
  ///
  /// In ja, this message translates to:
  /// **'ピースの状態'**
  String get pieceStatus;

  /// No description provided for @peers.
  ///
  /// In ja, this message translates to:
  /// **'ピア'**
  String get peers;

  /// No description provided for @seeders.
  ///
  /// In ja, this message translates to:
  /// **'シーダー'**
  String get seeders;

  /// No description provided for @leechers.
  ///
  /// In ja, this message translates to:
  /// **'リーチャー'**
  String get leechers;

  /// No description provided for @downloadedAmount.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロード済み'**
  String get downloadedAmount;

  /// No description provided for @uploadedAmount.
  ///
  /// In ja, this message translates to:
  /// **'アップロード済み'**
  String get uploadedAmount;

  /// No description provided for @shareRatio.
  ///
  /// In ja, this message translates to:
  /// **'共有率'**
  String get shareRatio;

  /// No description provided for @shareDuration.
  ///
  /// In ja, this message translates to:
  /// **'共有時間'**
  String get shareDuration;

  /// No description provided for @connectedPeers.
  ///
  /// In ja, this message translates to:
  /// **'{count}ピアが接続中'**
  String connectedPeers(int count);

  /// No description provided for @active.
  ///
  /// In ja, this message translates to:
  /// **'アクティブ'**
  String get active;

  /// No description provided for @completedPieces.
  ///
  /// In ja, this message translates to:
  /// **'完了したピース'**
  String get completedPieces;

  /// No description provided for @activePeers.
  ///
  /// In ja, this message translates to:
  /// **'{count}ピアがアクティブ'**
  String activePeers(int count);

  /// No description provided for @incomplete.
  ///
  /// In ja, this message translates to:
  /// **'未完了'**
  String get incomplete;

  /// No description provided for @address.
  ///
  /// In ja, this message translates to:
  /// **'アドレス'**
  String get address;

  /// No description provided for @client.
  ///
  /// In ja, this message translates to:
  /// **'クライアント'**
  String get client;

  /// No description provided for @pieces.
  ///
  /// In ja, this message translates to:
  /// **'ピース'**
  String get pieces;

  /// No description provided for @source.
  ///
  /// In ja, this message translates to:
  /// **'取得元'**
  String get source;

  /// No description provided for @fileRelevance.
  ///
  /// In ja, this message translates to:
  /// **'ファイルの関連度'**
  String get fileRelevance;

  /// No description provided for @taskDetails.
  ///
  /// In ja, this message translates to:
  /// **'タスクの詳細'**
  String get taskDetails;

  /// No description provided for @taskDetailsInfoTab.
  ///
  /// In ja, this message translates to:
  /// **'詳細'**
  String get taskDetailsInfoTab;

  /// No description provided for @taskDetailsFilesTab.
  ///
  /// In ja, this message translates to:
  /// **'ファイル'**
  String get taskDetailsFilesTab;

  /// No description provided for @taskDetailsStatsTab.
  ///
  /// In ja, this message translates to:
  /// **'統計'**
  String get taskDetailsStatsTab;

  /// No description provided for @noStatistics.
  ///
  /// In ja, this message translates to:
  /// **'統計情報がありません'**
  String get noStatistics;

  /// No description provided for @noPeers.
  ///
  /// In ja, this message translates to:
  /// **'接続がありません'**
  String get noPeers;

  /// No description provided for @deleteTasksTitle.
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, =1{タスクを削除しますか？} other{{count}件のタスクを削除しますか？}}'**
  String deleteTasksTitle(int count);

  /// No description provided for @keepFilesDescription.
  ///
  /// In ja, this message translates to:
  /// **'Tidespeedからタスクの記録だけを削除します'**
  String get keepFilesDescription;

  /// No description provided for @readingRuntimeStatus.
  ///
  /// In ja, this message translates to:
  /// **'実行状態を読み込み中…'**
  String get readingRuntimeStatus;

  /// No description provided for @apiConfigSaved.
  ///
  /// In ja, this message translates to:
  /// **'API設定を保存しました'**
  String get apiConfigSaved;

  /// No description provided for @apiConfigPendingApply.
  ///
  /// In ja, this message translates to:
  /// **'保存した設定は、実行中のサービスにまだ適用されていません'**
  String get apiConfigPendingApply;

  /// No description provided for @apiServerRunning.
  ///
  /// In ja, this message translates to:
  /// **'実行中'**
  String get apiServerRunning;

  /// No description provided for @apiServerStopped.
  ///
  /// In ja, this message translates to:
  /// **'停止しています'**
  String get apiServerStopped;

  /// No description provided for @apiServerFailed.
  ///
  /// In ja, this message translates to:
  /// **'エラー'**
  String get apiServerFailed;

  /// No description provided for @apiServerRuntimeStatus.
  ///
  /// In ja, this message translates to:
  /// **'実行状態'**
  String get apiServerRuntimeStatus;

  /// No description provided for @startApiServer.
  ///
  /// In ja, this message translates to:
  /// **'開始'**
  String get startApiServer;

  /// No description provided for @stopApiServer.
  ///
  /// In ja, this message translates to:
  /// **'停止'**
  String get stopApiServer;

  /// No description provided for @saveAndRestartApiServer.
  ///
  /// In ja, this message translates to:
  /// **'保存して再起動'**
  String get saveAndRestartApiServer;

  /// No description provided for @restartApiServerConfirm.
  ///
  /// In ja, this message translates to:
  /// **'REST APIサービスが実行中です。この設定を適用するとサービスが再起動し、既存のAPI接続は切断されます。'**
  String get restartApiServerConfirm;

  /// No description provided for @disableApiServerConfirm.
  ///
  /// In ja, this message translates to:
  /// **'REST APIサーバーを無効にしますか？既存のAPI接続は切断されます。'**
  String get disableApiServerConfirm;

  /// No description provided for @socketPathRequired.
  ///
  /// In ja, this message translates to:
  /// **'ソケットパスを入力してください'**
  String get socketPathRequired;

  /// No description provided for @serverRequired.
  ///
  /// In ja, this message translates to:
  /// **'サーバーを入力してください'**
  String get serverRequired;

  /// No description provided for @portRangeError.
  ///
  /// In ja, this message translates to:
  /// **'0〜65535の範囲でポートを入力してください'**
  String get portRangeError;

  /// No description provided for @portInUseValue.
  ///
  /// In ja, this message translates to:
  /// **'ポート{port}はすでに使用中です'**
  String portInUseValue(int port);

  /// No description provided for @backgroundLocationPermissionRequired.
  ///
  /// In ja, this message translates to:
  /// **'バックグラウンドダウンロードには、位置情報へのアクセスを「常に許可」にする必要があります'**
  String get backgroundLocationPermissionRequired;

  /// No description provided for @scriptPath.
  ///
  /// In ja, this message translates to:
  /// **'スクリプトのパス'**
  String get scriptPath;

  /// No description provided for @logDirectoryUnavailable.
  ///
  /// In ja, this message translates to:
  /// **'ログフォルダーが初期化されていません'**
  String get logDirectoryUnavailable;

  /// No description provided for @unableOpenExternalLink.
  ///
  /// In ja, this message translates to:
  /// **'外部リンクを開けませんでした'**
  String get unableOpenExternalLink;

  /// No description provided for @neverUpdated.
  ///
  /// In ja, this message translates to:
  /// **'未更新'**
  String get neverUpdated;

  /// No description provided for @lastUpdated.
  ///
  /// In ja, this message translates to:
  /// **'最終更新: {time}'**
  String lastUpdated(Object time);

  /// No description provided for @unableLoadSettings.
  ///
  /// In ja, this message translates to:
  /// **'設定を読み込めませんでした'**
  String get unableLoadSettings;

  /// No description provided for @fieldRequired.
  ///
  /// In ja, this message translates to:
  /// **'{field}を入力してください'**
  String fieldRequired(Object field);

  /// No description provided for @addGithubMirror.
  ///
  /// In ja, this message translates to:
  /// **'GitHubミラーを追加'**
  String get addGithubMirror;

  /// No description provided for @editGithubMirror.
  ///
  /// In ja, this message translates to:
  /// **'GitHubミラーを編集'**
  String get editGithubMirror;

  /// No description provided for @confirmDeleteTitle.
  ///
  /// In ja, this message translates to:
  /// **'削除しますか？'**
  String get confirmDeleteTitle;

  /// No description provided for @confirmDeleteNamed.
  ///
  /// In ja, this message translates to:
  /// **'「{name}」を削除しますか？'**
  String confirmDeleteNamed(Object name);

  /// No description provided for @categoryFieldsRequired.
  ///
  /// In ja, this message translates to:
  /// **'カテゴリ名と保存先を入力してください'**
  String get categoryFieldsRequired;

  /// No description provided for @addCategory.
  ///
  /// In ja, this message translates to:
  /// **'カテゴリを追加'**
  String get addCategory;

  /// No description provided for @editCategory.
  ///
  /// In ja, this message translates to:
  /// **'カテゴリを編集'**
  String get editCategory;

  /// No description provided for @deleteCategoryTitle.
  ///
  /// In ja, this message translates to:
  /// **'カテゴリを削除しますか？'**
  String get deleteCategoryTitle;

  /// No description provided for @updateFailed.
  ///
  /// In ja, this message translates to:
  /// **'更新に失敗しました。しばらくしてからもう一度お試しください'**
  String get updateFailed;

  /// No description provided for @updateVerificationFailed.
  ///
  /// In ja, this message translates to:
  /// **'更新パッケージの検証に失敗しました。インストールを中止しました。'**
  String get updateVerificationFailed;

  /// No description provided for @newVersionAvailable.
  ///
  /// In ja, this message translates to:
  /// **'新しいバージョンがあります'**
  String get newVersionAvailable;

  /// No description provided for @releaseNotes.
  ///
  /// In ja, this message translates to:
  /// **'リリースノート'**
  String get releaseNotes;

  /// No description provided for @noReleaseNotes.
  ///
  /// In ja, this message translates to:
  /// **'リリースノートがありません'**
  String get noReleaseNotes;

  /// No description provided for @preparingDownload.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードを準備中…'**
  String get preparingDownload;

  /// No description provided for @booleanValueHint.
  ///
  /// In ja, this message translates to:
  /// **'true / false'**
  String get booleanValueHint;

  /// No description provided for @androidForegroundServiceChannel.
  ///
  /// In ja, this message translates to:
  /// **'Tidespeed バックグラウンドサービス'**
  String get androidForegroundServiceChannel;

  /// No description provided for @androidForegroundNotificationTitle.
  ///
  /// In ja, this message translates to:
  /// **'Tidespeedが実行中です'**
  String get androidForegroundNotificationTitle;

  /// No description provided for @androidForegroundNotificationText.
  ///
  /// In ja, this message translates to:
  /// **'バックグラウンドでダウンロードを続けられます'**
  String get androidForegroundNotificationText;

  /// No description provided for @emptyTaskCreateHint.
  ///
  /// In ja, this message translates to:
  /// **'{action}をクリックしてダウンロードを開始'**
  String emptyTaskCreateHint(String action);

  /// No description provided for @emptyStateRetryHint.
  ///
  /// In ja, this message translates to:
  /// **'{action}をクリックして再試行'**
  String emptyStateRetryHint(String action);

  /// No description provided for @addTrackerSubscription.
  ///
  /// In ja, this message translates to:
  /// **'トラッカー購読を追加'**
  String get addTrackerSubscription;

  /// No description provided for @trackerSubscriptionUrl.
  ///
  /// In ja, this message translates to:
  /// **'購読URL'**
  String get trackerSubscriptionUrl;

  /// No description provided for @trackerSubscriptionFetchSuccess.
  ///
  /// In ja, this message translates to:
  /// **'成功'**
  String get trackerSubscriptionFetchSuccess;

  /// No description provided for @trackerSubscriptionFetchFailed.
  ///
  /// In ja, this message translates to:
  /// **'失敗'**
  String get trackerSubscriptionFetchFailed;

  /// No description provided for @trackerSubscriptionUpdateStatus.
  ///
  /// In ja, this message translates to:
  /// **'更新状態'**
  String get trackerSubscriptionUpdateStatus;

  /// No description provided for @trackerSubscriptionTrackerCount.
  ///
  /// In ja, this message translates to:
  /// **'トラッカー数'**
  String get trackerSubscriptionTrackerCount;

  /// No description provided for @trackerSubscriptionNotUpdated.
  ///
  /// In ja, this message translates to:
  /// **'未更新'**
  String get trackerSubscriptionNotUpdated;

  /// No description provided for @actions.
  ///
  /// In ja, this message translates to:
  /// **'操作'**
  String get actions;

  /// No description provided for @taskGroupDeleteImpact.
  ///
  /// In ja, this message translates to:
  /// **'{taskCount}件のダウンロードと{fileCount}件のファイルが対象です。'**
  String taskGroupDeleteImpact(int taskCount, int fileCount);

  /// No description provided for @runInBackground.
  ///
  /// In ja, this message translates to:
  /// **'バックグラウンドで実行'**
  String get runInBackground;

  /// No description provided for @downloadBackgroundHint.
  ///
  /// In ja, this message translates to:
  /// **'このウィンドウを閉じてもダウンロードは続きます。'**
  String get downloadBackgroundHint;

  /// No description provided for @browser.
  ///
  /// In ja, this message translates to:
  /// **'ブラウザ'**
  String get browser;

  /// No description provided for @browserBack.
  ///
  /// In ja, this message translates to:
  /// **'戻る'**
  String get browserBack;

  /// No description provided for @browserForward.
  ///
  /// In ja, this message translates to:
  /// **'進む'**
  String get browserForward;

  /// No description provided for @browserReload.
  ///
  /// In ja, this message translates to:
  /// **'再読み込み'**
  String get browserReload;

  /// No description provided for @browserAddressHint.
  ///
  /// In ja, this message translates to:
  /// **'URLまたは検索語を入力'**
  String get browserAddressHint;

  /// No description provided for @browserUnsupported.
  ///
  /// In ja, this message translates to:
  /// **'この環境ではブラウザを使えません'**
  String get browserUnsupported;

  /// No description provided for @liquidGlass.
  ///
  /// In ja, this message translates to:
  /// **'Liquid Glass'**
  String get liquidGlass;

  /// No description provided for @liquidGlassDescription.
  ///
  /// In ja, this message translates to:
  /// **'サイドバーやメニューを半透明のガラス質感にします。重い場合はオフにしてください'**
  String get liquidGlassDescription;

  /// No description provided for @browserUnsupportedWindows.
  ///
  /// In ja, this message translates to:
  /// **'Windows版では内蔵ブラウザを使えません（WebView2プラグインが不安定なため無効化中です）。外部ブラウザで開くか、URLを貼り付けてダウンロードを作成してください。'**
  String get browserUnsupportedWindows;

  /// No description provided for @browserOpenExternal.
  ///
  /// In ja, this message translates to:
  /// **'外部ブラウザで開く'**
  String get browserOpenExternal;

  /// No description provided for @browserCreateFromUrl.
  ///
  /// In ja, this message translates to:
  /// **'このURLでダウンロードを作成'**
  String get browserCreateFromUrl;

  /// No description provided for @browserLoadError.
  ///
  /// In ja, this message translates to:
  /// **'ページの読み込みに失敗しました'**
  String get browserLoadError;

  /// No description provided for @browserInitTimeout.
  ///
  /// In ja, this message translates to:
  /// **'ブラウザの初期化に失敗しました。再試行してください。'**
  String get browserInitTimeout;

  /// No description provided for @browserRetry.
  ///
  /// In ja, this message translates to:
  /// **'再試行'**
  String get browserRetry;

  /// No description provided for @downloadStats.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロード統計'**
  String get downloadStats;

  /// No description provided for @statsTotalDownloaded.
  ///
  /// In ja, this message translates to:
  /// **'累計ダウンロード量'**
  String get statsTotalDownloaded;

  /// No description provided for @statsTaskCount.
  ///
  /// In ja, this message translates to:
  /// **'タスク数'**
  String get statsTaskCount;

  /// No description provided for @statsMonthly.
  ///
  /// In ja, this message translates to:
  /// **'月別ダウンロード量'**
  String get statsMonthly;

  /// No description provided for @statsByDomain.
  ///
  /// In ja, this message translates to:
  /// **'ドメイン別'**
  String get statsByDomain;

  /// No description provided for @statsEmpty.
  ///
  /// In ja, this message translates to:
  /// **'まだデータがありません'**
  String get statsEmpty;

  /// No description provided for @statsDomainValue.
  ///
  /// In ja, this message translates to:
  /// **'{size} · {count}件'**
  String statsDomainValue(String size, int count);

  /// No description provided for @clipboardWatch.
  ///
  /// In ja, this message translates to:
  /// **'クリップボード監視'**
  String get clipboardWatch;

  /// No description provided for @clipboardUrlDetected.
  ///
  /// In ja, this message translates to:
  /// **'URLを検出しました'**
  String get clipboardUrlDetected;

  /// No description provided for @clipboardDownload.
  ///
  /// In ja, this message translates to:
  /// **'Tidespeedでダウンロード'**
  String get clipboardDownload;

  /// No description provided for @editTags.
  ///
  /// In ja, this message translates to:
  /// **'タグを編集'**
  String get editTags;

  /// No description provided for @tagsHint.
  ///
  /// In ja, this message translates to:
  /// **'例: 仕事, ゲーム'**
  String get tagsHint;

  /// No description provided for @smartFolderLarge.
  ///
  /// In ja, this message translates to:
  /// **'1GB以上'**
  String get smartFolderLarge;

  /// No description provided for @smartFolderArchives.
  ///
  /// In ja, this message translates to:
  /// **'zipアーカイブ'**
  String get smartFolderArchives;

  /// No description provided for @smartFolderUntagged.
  ///
  /// In ja, this message translates to:
  /// **'タグなし'**
  String get smartFolderUntagged;

  /// No description provided for @downloadRules.
  ///
  /// In ja, this message translates to:
  /// **'自動ルール'**
  String get downloadRules;

  /// No description provided for @downloadRulesDescription.
  ///
  /// In ja, this message translates to:
  /// **'条件に合うダウンロードへ保存先や接続数などを自動で適用します。上にあるルールが優先されます。'**
  String get downloadRulesDescription;

  /// No description provided for @downloadRulesEmpty.
  ///
  /// In ja, this message translates to:
  /// **'ルールはまだありません'**
  String get downloadRulesEmpty;

  /// No description provided for @downloadRule.
  ///
  /// In ja, this message translates to:
  /// **'ルール'**
  String get downloadRule;

  /// No description provided for @addDownloadRule.
  ///
  /// In ja, this message translates to:
  /// **'ルールを追加'**
  String get addDownloadRule;

  /// No description provided for @editDownloadRule.
  ///
  /// In ja, this message translates to:
  /// **'ルールを編集'**
  String get editDownloadRule;

  /// No description provided for @ruleName.
  ///
  /// In ja, this message translates to:
  /// **'名前'**
  String get ruleName;

  /// No description provided for @ruleExtensions.
  ///
  /// In ja, this message translates to:
  /// **'拡張子（カンマ区切り）'**
  String get ruleExtensions;

  /// No description provided for @ruleNameContains.
  ///
  /// In ja, this message translates to:
  /// **'ファイル名に含む文字列'**
  String get ruleNameContains;

  /// No description provided for @ruleHost.
  ///
  /// In ja, this message translates to:
  /// **'ドメイン'**
  String get ruleHost;

  /// No description provided for @ruleProtocol.
  ///
  /// In ja, this message translates to:
  /// **'プロトコル'**
  String get ruleProtocol;

  /// No description provided for @ruleMinSizeMb.
  ///
  /// In ja, this message translates to:
  /// **'最小サイズ（MB）'**
  String get ruleMinSizeMb;

  /// No description provided for @ruleMaxSizeMb.
  ///
  /// In ja, this message translates to:
  /// **'最大サイズ（MB）'**
  String get ruleMaxSizeMb;

  /// No description provided for @ruleSavePath.
  ///
  /// In ja, this message translates to:
  /// **'保存先フォルダー'**
  String get ruleSavePath;

  /// No description provided for @ruleCategory.
  ///
  /// In ja, this message translates to:
  /// **'カテゴリ'**
  String get ruleCategory;

  /// No description provided for @ruleConnections.
  ///
  /// In ja, this message translates to:
  /// **'接続数'**
  String get ruleConnections;

  /// No description provided for @ruleStartPaused.
  ///
  /// In ja, this message translates to:
  /// **'一時停止で作成'**
  String get ruleStartPaused;

  /// No description provided for @ruleConditionAll.
  ///
  /// In ja, this message translates to:
  /// **'すべて'**
  String get ruleConditionAll;

  /// No description provided for @ruleUnspecified.
  ///
  /// In ja, this message translates to:
  /// **'指定なし'**
  String get ruleUnspecified;

  /// No description provided for @ruleLabels.
  ///
  /// In ja, this message translates to:
  /// **'ラベル（key=value、1行に1件）'**
  String get ruleLabels;

  /// No description provided for @ruleLabelsHint.
  ///
  /// In ja, this message translates to:
  /// **'例: genre=video'**
  String get ruleLabelsHint;

  /// No description provided for @ruleConnectionsInvalid.
  ///
  /// In ja, this message translates to:
  /// **'接続数は1〜{max}の整数で入力してください（空欄で未指定）'**
  String ruleConnectionsInvalid(int max);

  /// No description provided for @ruleSizeInvalid.
  ///
  /// In ja, this message translates to:
  /// **'サイズは0〜{max} MBの整数で入力してください（空欄で未指定）'**
  String ruleSizeInvalid(int max);

  /// No description provided for @ruleSizeRangeInvalid.
  ///
  /// In ja, this message translates to:
  /// **'最小サイズは最大サイズ以下にしてください'**
  String get ruleSizeRangeInvalid;

  /// No description provided for @ruleLabelsInvalid.
  ///
  /// In ja, this message translates to:
  /// **'ラベルはkey=valueの形式で1行に1件入力してください'**
  String get ruleLabelsInvalid;

  /// No description provided for @moveUp.
  ///
  /// In ja, this message translates to:
  /// **'上へ移動'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In ja, this message translates to:
  /// **'下へ移動'**
  String get moveDown;

  /// No description provided for @duplicateDownloadWarning.
  ///
  /// In ja, this message translates to:
  /// **'同じダウンロードが既にあります: {name}'**
  String duplicateDownloadWarning(String name);

  /// No description provided for @resumeWarningTitle.
  ///
  /// In ja, this message translates to:
  /// **'サーバー側のファイルが変わっています'**
  String get resumeWarningTitle;

  /// No description provided for @postDownloadDefenderScan.
  ///
  /// In ja, this message translates to:
  /// **'完了後にWindows Defenderでスキャンする'**
  String get postDownloadDefenderScan;

  /// No description provided for @postDownloadDefenderScanDesc.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロードしたファイルをWindows Defenderで検査します（Windowsのみ）'**
  String get postDownloadDefenderScanDesc;

  /// No description provided for @postDownloadOpenFolder.
  ///
  /// In ja, this message translates to:
  /// **'完了後にフォルダーを開く'**
  String get postDownloadOpenFolder;

  /// No description provided for @postDownloadCommand.
  ///
  /// In ja, this message translates to:
  /// **'完了後にコマンドを実行する'**
  String get postDownloadCommand;

  /// No description provided for @postDownloadCommandDesc.
  ///
  /// In ja, this message translates to:
  /// **'シェルコマンドを実行します。タスク情報は環境変数 TIDESPEED_TASK_PATH などで渡されます'**
  String get postDownloadCommandDesc;

  /// No description provided for @postDownloadCommandHint.
  ///
  /// In ja, this message translates to:
  /// **'例: echo done'**
  String get postDownloadCommandHint;

  /// No description provided for @bandwidthManualLimit.
  ///
  /// In ja, this message translates to:
  /// **'全体の速度上限（KB/s）'**
  String get bandwidthManualLimit;

  /// No description provided for @bandwidthManualLimitDesc.
  ///
  /// In ja, this message translates to:
  /// **'0で無制限。スケジュールの時間帯ルールが一致する間はそちらが優先されます'**
  String get bandwidthManualLimitDesc;

  /// No description provided for @bandwidthScheduleEnable.
  ///
  /// In ja, this message translates to:
  /// **'時間帯スケジュールを有効にする'**
  String get bandwidthScheduleEnable;

  /// No description provided for @bandwidthScheduleDesc.
  ///
  /// In ja, this message translates to:
  /// **'曜日と時間帯ごとに速度上限を自動で切り替えます'**
  String get bandwidthScheduleDesc;

  /// No description provided for @bandwidthRules.
  ///
  /// In ja, this message translates to:
  /// **'時間帯ルール'**
  String get bandwidthRules;

  /// No description provided for @bandwidthRulesEmpty.
  ///
  /// In ja, this message translates to:
  /// **'ルールはまだありません'**
  String get bandwidthRulesEmpty;

  /// No description provided for @bandwidthRuleEveryDay.
  ///
  /// In ja, this message translates to:
  /// **'毎日'**
  String get bandwidthRuleEveryDay;

  /// No description provided for @bandwidthRuleUnlimited.
  ///
  /// In ja, this message translates to:
  /// **'無制限'**
  String get bandwidthRuleUnlimited;

  /// No description provided for @addBandwidthRule.
  ///
  /// In ja, this message translates to:
  /// **'時間帯ルールを追加'**
  String get addBandwidthRule;

  /// No description provided for @editBandwidthRule.
  ///
  /// In ja, this message translates to:
  /// **'時間帯ルールを編集'**
  String get editBandwidthRule;

  /// No description provided for @bandwidthRuleDays.
  ///
  /// In ja, this message translates to:
  /// **'曜日'**
  String get bandwidthRuleDays;

  /// No description provided for @bandwidthRuleStart.
  ///
  /// In ja, this message translates to:
  /// **'開始時刻'**
  String get bandwidthRuleStart;

  /// No description provided for @bandwidthRuleEnd.
  ///
  /// In ja, this message translates to:
  /// **'終了時刻'**
  String get bandwidthRuleEnd;

  /// No description provided for @bandwidthRuleLimit.
  ///
  /// In ja, this message translates to:
  /// **'速度上限（KB/s、0で無制限）'**
  String get bandwidthRuleLimit;

  /// No description provided for @bandwidthRuleTimeInvalid.
  ///
  /// In ja, this message translates to:
  /// **'開始時刻と終了時刻はHH:MM形式で入力してください'**
  String get bandwidthRuleTimeInvalid;

  /// No description provided for @bandwidthRuleTimeSame.
  ///
  /// In ja, this message translates to:
  /// **'開始時刻と終了時刻を同じにはできません'**
  String get bandwidthRuleTimeSame;

  /// No description provided for @bandwidthRuleLimitInvalid.
  ///
  /// In ja, this message translates to:
  /// **'速度上限は0〜{max} KB/sの整数で入力してください'**
  String bandwidthRuleLimitInvalid(int max);

  /// No description provided for @weekdaySun.
  ///
  /// In ja, this message translates to:
  /// **'日'**
  String get weekdaySun;

  /// No description provided for @weekdayMon.
  ///
  /// In ja, this message translates to:
  /// **'月'**
  String get weekdayMon;

  /// No description provided for @weekdayTue.
  ///
  /// In ja, this message translates to:
  /// **'火'**
  String get weekdayTue;

  /// No description provided for @weekdayWed.
  ///
  /// In ja, this message translates to:
  /// **'水'**
  String get weekdayWed;

  /// No description provided for @weekdayThu.
  ///
  /// In ja, this message translates to:
  /// **'木'**
  String get weekdayThu;

  /// No description provided for @weekdayFri.
  ///
  /// In ja, this message translates to:
  /// **'金'**
  String get weekdayFri;

  /// No description provided for @weekdaySat.
  ///
  /// In ja, this message translates to:
  /// **'土'**
  String get weekdaySat;

  /// No description provided for @githubMirrorAutoSwitchSlow.
  ///
  /// In ja, this message translates to:
  /// **'遅いときにミラーへ自動で切り替える'**
  String get githubMirrorAutoSwitchSlow;

  /// No description provided for @githubMirrorAutoSwitchSlowDesc.
  ///
  /// In ja, this message translates to:
  /// **'GitHubからのダウンロードが遅いままのとき、次のミラーへ自動で乗り換えます'**
  String get githubMirrorAutoSwitchSlowDesc;

  /// No description provided for @virusTotal.
  ///
  /// In ja, this message translates to:
  /// **'VirusTotal'**
  String get virusTotal;

  /// No description provided for @virusTotalApiKey.
  ///
  /// In ja, this message translates to:
  /// **'APIキー'**
  String get virusTotalApiKey;

  /// No description provided for @virusTotalApiKeyDesc.
  ///
  /// In ja, this message translates to:
  /// **'virustotal.comで取得したAPIキーを入力してください。ハッシュ照会だけならファイルは送信されません'**
  String get virusTotalApiKeyDesc;

  /// No description provided for @virusTotalAutoLookup.
  ///
  /// In ja, this message translates to:
  /// **'完了時に自動でハッシュ照会'**
  String get virusTotalAutoLookup;

  /// No description provided for @virusTotalAutoLookupDesc.
  ///
  /// In ja, this message translates to:
  /// **'ダウンロード完了時にSHA-256だけをVirusTotalへ照会します。ファイル自体はアップロードしません'**
  String get virusTotalAutoLookupDesc;

  /// No description provided for @virusTotalScan.
  ///
  /// In ja, this message translates to:
  /// **'VirusTotalでスキャン'**
  String get virusTotalScan;

  /// No description provided for @virusTotalScanning.
  ///
  /// In ja, this message translates to:
  /// **'VirusTotalで照会中…'**
  String get virusTotalScanning;

  /// No description provided for @virusTotalNoApiKey.
  ///
  /// In ja, this message translates to:
  /// **'VirusTotalのAPIキーが未設定です。設定→詳細設定→VirusTotalで入力してください'**
  String get virusTotalNoApiKey;

  /// No description provided for @virusTotalError.
  ///
  /// In ja, this message translates to:
  /// **'VirusTotalの照会に失敗しました。ネットワークとAPIキーを確認して、しばらくしてからもう一度お試しください'**
  String get virusTotalError;

  /// No description provided for @virusTotalDetected.
  ///
  /// In ja, this message translates to:
  /// **'{total}エンジン中{detected}件が検出しました'**
  String virusTotalDetected(int detected, int total);

  /// No description provided for @virusTotalClean.
  ///
  /// In ja, this message translates to:
  /// **'{total}エンジン中、検出はありませんでした'**
  String virusTotalClean(int total);

  /// No description provided for @virusTotalNotFound.
  ///
  /// In ja, this message translates to:
  /// **'このファイルはVirusTotalに登録されていません'**
  String get virusTotalNotFound;

  /// No description provided for @virusTotalUploadConfirm.
  ///
  /// In ja, this message translates to:
  /// **'ファイル自体をアップロードして解析しますか？ アップロードしたファイルはVirusTotalと共有されます'**
  String get virusTotalUploadConfirm;

  /// No description provided for @virusTotalUpload.
  ///
  /// In ja, this message translates to:
  /// **'アップロードして解析'**
  String get virusTotalUpload;

  /// No description provided for @virusTotalLastAnalysis.
  ///
  /// In ja, this message translates to:
  /// **'最終解析: {date}'**
  String virusTotalLastAnalysis(String date);

  /// No description provided for @virusTotalRateLimited.
  ///
  /// In ja, this message translates to:
  /// **'VirusTotalのレート制限に達しました。しばらく待ってから再試行してください'**
  String get virusTotalRateLimited;

  /// No description provided for @virusTotalOpenReport.
  ///
  /// In ja, this message translates to:
  /// **'VirusTotalで開く'**
  String get virusTotalOpenReport;

  /// No description provided for @virusTotalStaticFindings.
  ///
  /// In ja, this message translates to:
  /// **'コードの簡易チェック（{count}件）'**
  String virusTotalStaticFindings(int count);

  /// No description provided for @virusTotalNoStaticFindings.
  ///
  /// In ja, this message translates to:
  /// **'コードの簡易チェック: 危険パターンは見つかりませんでした'**
  String get virusTotalNoStaticFindings;

  /// No description provided for @virusTotalNotificationTitle.
  ///
  /// In ja, this message translates to:
  /// **'VirusTotalで検出がありました'**
  String get virusTotalNotificationTitle;

  /// No description provided for @virusTotalNotificationBody.
  ///
  /// In ja, this message translates to:
  /// **'{name}: {total}エンジン中{detected}件が検出しました'**
  String virusTotalNotificationBody(String name, int detected, int total);

  /// No description provided for @browserProfileEncryption.
  ///
  /// In ja, this message translates to:
  /// **'ブラウザのプロファイルを暗号化して保存'**
  String get browserProfileEncryption;

  /// No description provided for @browserProfileEncryptionDescription.
  ///
  /// In ja, this message translates to:
  /// **'アプリを閉じている間、内蔵ブラウザのCookie等をTPMの鍵で暗号化して保存します。実行中は平文になるため、ページファイルや休止状態の保護はBitLockerの有効化が前提です。'**
  String get browserProfileEncryptionDescription;

  /// No description provided for @browserProfileDecryptFailedTitle.
  ///
  /// In ja, this message translates to:
  /// **'ブラウザのプロファイルを復号できません'**
  String get browserProfileDecryptFailedTitle;

  /// No description provided for @browserProfileDecryptFailed.
  ///
  /// In ja, this message translates to:
  /// **'暗号化されたプロファイルを開けませんでした。TPMをクリアした場合や、別のPCからコピーした場合に起こります。暗号化ファイルは上書きせずに残します。'**
  String get browserProfileDecryptFailed;

  /// No description provided for @browserProfileUsePlain.
  ///
  /// In ja, this message translates to:
  /// **'既存の平文プロファイルを使う'**
  String get browserProfileUsePlain;

  /// No description provided for @browserProfileStartFresh.
  ///
  /// In ja, this message translates to:
  /// **'新規プロファイルで開く'**
  String get browserProfileStartFresh;

  /// No description provided for @browserProfileCrashLeftover.
  ///
  /// In ja, this message translates to:
  /// **'前回終了時に暗号化されなかったプロファイルを取り込みました'**
  String get browserProfileCrashLeftover;

  /// No description provided for @browserProfileSealFailed.
  ///
  /// In ja, this message translates to:
  /// **'ブラウザのプロファイルを暗号化できませんでした。次回起動時に取り込みます。'**
  String get browserProfileSealFailed;

  /// No description provided for @browserProfilePreparing.
  ///
  /// In ja, this message translates to:
  /// **'ブラウザのプロファイルを準備しています…'**
  String get browserProfilePreparing;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['ja'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ja':
      return AppLocalizationsJa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
