// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get unableOpenDownloadProgressWindow => 'ダウンロードの進捗ウィンドウを開けませんでした';

  @override
  String get cancelDownload => 'ダウンロードをキャンセル';

  @override
  String get downloadProgressWindow => 'ダウンロードの進捗ウィンドウ';

  @override
  String get downloadProgressTitle => 'ダウンロードの進捗';

  @override
  String get downloadProgressWindowDescription => 'ブラウザーから受け取ったダウンロードだけ、進捗ウィンドウを自動で開きます。閉じてもダウンロードは続きます。';

  @override
  String get label => '日本語';

  @override
  String get error => 'エラー';

  @override
  String get tip => 'ヒント';

  @override
  String get confirm => '確認';

  @override
  String get confirmDelete => '削除しますか？';

  @override
  String get cancel => 'キャンセル';

  @override
  String get on => 'オン';

  @override
  String get off => 'オフ';

  @override
  String get selectAll => 'すべてを選択';

  @override
  String get select => '選択';

  @override
  String get task => 'タスク';

  @override
  String get downloading => 'ダウンロード中';

  @override
  String get downloaded => '完了';

  @override
  String get setting => '設定';

  @override
  String get donate => '寄付';

  @override
  String get exit => '終了';

  @override
  String get pressBackAgainToExit => 'もう一度戻るボタンを押すと終了します';

  @override
  String get create => 'タスクを作成';

  @override
  String get createAction => '作成';

  @override
  String get directDownload => '直接ダウンロード';

  @override
  String get advancedOptions => '詳細オプション';

  @override
  String get followSettings => '設定に従う';

  @override
  String get downloadLink => 'ダウンロードリンク';

  @override
  String get downloadLinkValid => 'ダウンロードリンクを入力してください';

  @override
  String get downloadLinkHit => 'ダウンロードリンクを1行に1つ入力してください@append';

  @override
  String get downloadLinkHitDesktop => '、または torrent ファイルをここにドラッグしてください';

  @override
  String get download => 'ダウンロード';

  @override
  String get noFileSelected => '続行するには、ファイルを1つ以上選択してください';

  @override
  String get noStoragePermission => 'ストレージへのアクセス許可が必要です';

  @override
  String get selectFile => 'ファイルを選択';

  @override
  String get rename => '名前を変更';

  @override
  String get basic => '基本';

  @override
  String get advanced => '詳細';

  @override
  String get general => '全般';

  @override
  String get downloadDir => '保存先フォルダー';

  @override
  String get rememberLastDownloadDir => '既定の保存先フォルダーとして保存';

  @override
  String get downloadDirValid => '保存先フォルダーを選択してください';

  @override
  String get connections => '接続数';

  @override
  String get ftpTls => 'FTP暗号化';

  @override
  String get ftpTlsNone => 'なし';

  @override
  String get ftpTlsExplicit => '明示的TLS（FTPES）';

  @override
  String get ftpTlsImplicit => '暗黙的TLS（FTPS）';

  @override
  String get maxRetries => '最大再試行回数';

  @override
  String get useServerCtime => 'ファイルの作成日時にサーバーの時刻を使う';

  @override
  String get unlimitedRetries => '無制限に再試行';

  @override
  String get maxRetriesPerConnection => '接続ごとの最大再試行回数';

  @override
  String get httpRetriesDescription => '接続ごとに個別に再試行します。ほかの接続がダウンロード中の再試行は回数に数えず、どれか1つの接続が成功すると、すべての接続の再試行回数がリセットされます。';

  @override
  String get maxRunning => '同時ダウンロード数';

  @override
  String get defaultDirectDownload => '既定で直接ダウンロードする';

  @override
  String get autoStartTasks => '起動時に未完了のタスクを自動で開始する';

  @override
  String get autoTorrentEnable => '.torrentファイルからBTタスクを自動で作成する';

  @override
  String get autoTorrentDeleteAfterDownload => 'BTタスクの作成後に.torrentファイルを削除する';

  @override
  String get autoDeleteMissingFileTasks => 'ファイルが見つからないタスクを自動で削除する';

  @override
  String items(int count) {
    return '$count件';
  }

  @override
  String get subscribeTracker => 'トラッカーを購読';

  @override
  String get subscribeFail => '購読に失敗しました。ネットワークを確認するか、しばらくしてからもう一度お試しください';

  @override
  String get update => '更新';

  @override
  String get updateDaily => '毎日更新';

  @override
  String get lastUpdate => '最終更新: @time';

  @override
  String get addTracker => 'トラッカーを追加';

  @override
  String get addTrackerHit => 'トラッカーサーバーのURLを1行に1つ入力してください';

  @override
  String get ui => '画面';

  @override
  String get theme => 'テーマ';

  @override
  String get themeSystem => 'システムに合わせる';

  @override
  String get themeLight => 'ライト';

  @override
  String get themeDark => 'ダーク';

  @override
  String get locale => '言語';

  @override
  String get notifyWhenNewVersion => '更新を通知する';

  @override
  String get about => 'このアプリについて';

  @override
  String get homepage => 'ホームページ';

  @override
  String get version => 'バージョン';

  @override
  String get protocol => 'プロトコル';

  @override
  String get port => 'ポート';

  @override
  String get apiToken => 'APIトークン';

  @override
  String get notSet => '未設定';

  @override
  String get set => '設定';

  @override
  String get portInUse => 'ポート[@port]は使用中です。別のポートに変更してください';

  @override
  String get effectAfterRestart => '再起動後に反映されます';

  @override
  String get developer => '開発者';

  @override
  String get logDirectory => 'ログフォルダー';

  @override
  String get webhook => 'Webhook';

  @override
  String get webhookEnable => 'Webhookを有効にする';

  @override
  String get webhookDesc => 'タスクが完了または失敗したときに、HTTP POSTで通知します';

  @override
  String get webhookUrlHint => 'WebhookのURLを入力';

  @override
  String get webhookTest => 'テスト';

  @override
  String get webhookTestSuccess => 'Webhookのテストに成功しました';

  @override
  String get webhookTestFail => 'Webhookのテストに失敗しました';

  @override
  String get script => 'スクリプト';

  @override
  String get scriptEnable => 'スクリプトを有効にする';

  @override
  String get scriptDesc => 'ダウンロードが正常に完了したときにカスタムスクリプトを実行します';

  @override
  String get scriptPathHint => 'スクリプトファイルのパスを入力（例: /path/to/script.sh）';

  @override
  String get urlInvalid => '有効なHTTPまたはHTTPSのURLを入力してください';

  @override
  String get required => '入力が必要です';

  @override
  String get show => '表示';

  @override
  String get continueAction => '続行';

  @override
  String get pause => '一時停止';

  @override
  String get startAll => 'すべて開始';

  @override
  String get pauseAll => 'すべて一時停止';

  @override
  String get deleteTask => '@count件のタスクを削除';

  @override
  String get deleteTaskTip => 'ダウンロードしたファイルも削除する';

  @override
  String get delete => '削除';

  @override
  String get add => '追加';

  @override
  String get edit => '編集';

  @override
  String get newVersionTitle => '新しいバージョン @version があります';

  @override
  String get newVersionUpdate => '更新';

  @override
  String get newVersionLater => '後で';

  @override
  String get extensions => '拡張機能';

  @override
  String get extensionInstallUrl => 'インストールURL';

  @override
  String get extensionInstallSuccess => 'インストールしました';

  @override
  String extensionUpdateConfirm(String name) {
    return '「$name」を最新バージョンに更新しますか？';
  }

  @override
  String get extensionUpdateSuccess => '更新しました';

  @override
  String get extensionDelete => '拡張機能を削除';

  @override
  String get extensionAlreadyLatest => 'すでに最新バージョンです';

  @override
  String get extensionFind => '拡張機能を探す';

  @override
  String get extensionDevelop => '拡張機能を開発する';

  @override
  String get extensionStoreTitle => '拡張機能ストア';

  @override
  String get extensionStoreSection => 'ストアの拡張機能';

  @override
  String get extensionInstalledSection => 'インストール済みの拡張機能';

  @override
  String get extensionInstalledEmpty => 'インストール済みの拡張機能はまだありません';

  @override
  String get extensionStoreEmpty => '条件に合う拡張機能が見つかりませんでした';

  @override
  String get extensionSearchHint => '名前・タイトル・説明・作者で検索';

  @override
  String get extensionSortStars => 'スター順';

  @override
  String get extensionSortInstalls => 'インストール数順';

  @override
  String get extensionSortUpdated => '更新日順';

  @override
  String get extensionSortToggle => '並び順を切り替え';

  @override
  String get extensionLoadMore => 'もっと見る';

  @override
  String get extensionNoMore => 'これ以上の拡張機能はありません';

  @override
  String get extensionInstalled => 'インストール済み';

  @override
  String get extensionCanUpdate => '更新あり';

  @override
  String get extensionInstall => 'インストール';

  @override
  String get extensionInstallConfirmTitle => '拡張機能をインストールしますか？';

  @override
  String get extensionUpdateConfirmTitle => '拡張機能を更新しますか？';

  @override
  String get extensionPermissionWarning =>
      '拡張機能はJavaScriptを実行します。権限の申告や審査、署名の検証はないため、信頼できる作者のものだけをインストールしてください。次のことができます。';

  @override
  String get extensionPermissionInternet => 'インターネットへの通信';

  @override
  String get extensionPermissionFiles => 'ファイルの読み書き';

  @override
  String get extensionPermissionFfmpeg => 'ffmpegの利用';

  @override
  String get extensionPermissionWebView => 'WebViewの利用';

  @override
  String get extensionLoadLocal => 'ローカルフォルダーからインストール';

  @override
  String get extensionFilterAll => 'すべて';

  @override
  String get extensionFilterMarket => 'ストア';

  @override
  String get extensionFilterInstalled => 'インストール済み';

  @override
  String get extensionManualInstall => '手動でインストール';

  @override
  String get extensionInstallTools => 'インストール方法';

  @override
  String get history => '履歴';

  @override
  String get clearHistory => '履歴を消去';

  @override
  String get noHistoryFound => '履歴がありません';

  @override
  String get serviceTitle => 'ダウンロードサービス';

  @override
  String get serviceText => '実行中';

  @override
  String get network => 'ネットワーク';

  @override
  String get proxy => 'プロキシ';

  @override
  String get noProxy => 'プロキシなし';

  @override
  String get systemProxy => 'システムのプロキシ';

  @override
  String get customProxy => 'カスタムプロキシ';

  @override
  String get server => 'サーバー';

  @override
  String get username => 'ユーザー名';

  @override
  String get password => 'パスワード';

  @override
  String get thanks => '謝辞';

  @override
  String get thanksDesc => 'Gopeedコミュニティの発展に貢献してくださったすべての方に感謝します！';

  @override
  String get browserExtension => 'ブラウザー拡張機能';

  @override
  String get launchAtStartup => 'PCの起動時に自動で開始する';

  @override
  String get startupWindow => '起動時のウィンドウ';

  @override
  String get startupWindowNormal => 'ウィンドウを表示';

  @override
  String get startupWindowMinimized => '最小化して起動';

  @override
  String get startupWindowTray => 'トレイに格納した状態で起動';

  @override
  String get startupWindowMenuBar => 'メニューバーに格納した状態で起動';

  @override
  String get uiScale => '画面の表示倍率';

  @override
  String get uiScaleDescription => '文字・アイコン・コントロールをまとめて拡大縮小します。100%ではシステムの表示倍率に従います';

  @override
  String get font => 'フォント';

  @override
  String get fontDescription => 'アプリ全体の文字のフォントを変更します';

  @override
  String get fontSystemDefault => 'システム標準';

  @override
  String get fontSystem => 'システムフォント';

  @override
  String get fontFile => 'ファイル';

  @override
  String get fontGoogle => 'Google Fonts';

  @override
  String get fontSystemDefaultDescription => 'OS標準のフォントを使います（日本語優先）';

  @override
  String get fontSearchPlaceholder => 'フォント名で検索';

  @override
  String get fontCustomName => 'フォント名を直接入力';

  @override
  String get fontPickFile => 'フォントファイルを選ぶ';

  @override
  String get fontFileDescription => '選んだファイル（.ttf / .otf / .ttc）はアプリ内にコピーして保持するので、元のファイルが消えても使えます';

  @override
  String fontCurrent(String name) {
    return '現在: $name';
  }

  @override
  String get fontGoogleDescription =>
      'Google Fontsからダウンロードしてアプリ内にキャッシュします。取得するときだけGoogle（fonts.googleapis.com / fonts.gstatic.com）へ通信します。選ばなければ何も送信しません';

  @override
  String get fontGoogleApply => '取得して適用';

  @override
  String get fontLoadFailed => 'フォントを読み込めませんでした。既定のフォントに戻します';

  @override
  String get fontGoogleFailed => 'Google Fontsから取得できませんでした。名前と通信環境を確認してください';

  @override
  String get seedConfig => 'シード設定';

  @override
  String get seedKeep => '手動で停止するまでシードを続ける';

  @override
  String get seedRatio => 'シード共有率';

  @override
  String get seedTime => 'シード時間（分）';

  @override
  String get enableDht => 'DHTを有効にする';

  @override
  String get enablePex => 'PEXを有効にする';

  @override
  String get setAsDefaultBtClient => '既定のBTクライアントにする';

  @override
  String get taskDetail => 'タスクの詳細';

  @override
  String get taskName => 'タスク名';

  @override
  String get taskUrl => 'タスクURL';

  @override
  String get downloadPath => '保存先';

  @override
  String get skipVerifyCert => '証明書の検証をスキップする';

  @override
  String get archives => 'アーカイブ';

  @override
  String get autoExtract => 'アーカイブを自動で展開する';

  @override
  String get archivePassword => 'アーカイブのパスワード';

  @override
  String get archivePasswordHint => 'パスワードがない場合は空欄のままにしてください';

  @override
  String get checksumAlgorithm => 'チェックサムのアルゴリズム';

  @override
  String get checksumHash => 'チェックサムのハッシュ';

  @override
  String get checksumExpectedHint => '照合するハッシュ（任意）';

  @override
  String checksumInvalidLength(Object algorithm, Object length) {
    return '$algorithmのチェックサムの長さが正しくありません。$length文字で入力してください';
  }

  @override
  String get checksumInvalidHex => 'チェックサムが正しくありません。16進数（0-9、a-f）で入力してください';

  @override
  String get deleteAfterExtract => '展開後にアーカイブを削除する';

  @override
  String get extracting => '展開中';

  @override
  String get extractDone => '展開が完了しました';

  @override
  String get extractError => '展開に失敗しました';

  @override
  String get waitingParts => '分割ファイルが揃うのを待っています';

  @override
  String get name => '名前';

  @override
  String get size => 'サイズ';

  @override
  String get unknown => '不明';

  @override
  String get fileSelectedCount => 'ファイル: ';

  @override
  String get fileSelectedSize => 'サイズ: ';

  @override
  String get httpHeader => 'ヘッダー';

  @override
  String get httpHeaderName => 'ヘッダー名';

  @override
  String get httpHeaderValue => 'ヘッダー値';

  @override
  String get insertPlaceholder => 'プレースホルダーを挿入';

  @override
  String get placeholderYear => '現在の年';

  @override
  String get placeholderMonth => '現在の月（01-12）';

  @override
  String get placeholderDay => '現在の日（01-31）';

  @override
  String get placeholderDate => '日付（YYYY-MM-DD）';

  @override
  String get example => '例: @value';

  @override
  String get downloadCategories => 'ダウンロードカテゴリ';

  @override
  String get categoryMusic => '音楽';

  @override
  String get categoryVideo => '動画';

  @override
  String get categoryDocument => 'ドキュメント';

  @override
  String get categoryProgram => 'プログラム';

  @override
  String get categoryArchive => 'アーカイブ';

  @override
  String get categoryImage => '画像';

  @override
  String get categoryName => 'カテゴリ名';

  @override
  String get categoryPath => 'カテゴリの保存先';

  @override
  String get autoCategorizeByExtension => 'ファイルの種類で自動分類する';

  @override
  String get autoCategorizeByExtensionDescription => '既定の保存先フォルダーに保存するとき、ファイル名からカテゴリを判定してカテゴリフォルダーへ振り分けます';

  @override
  String get categoryExtensions => '対応する拡張子';

  @override
  String get categoryExtensionsUsageHint => '拡張子をカンマまたはスペースで区切り、Enterで追加します。';

  @override
  String get categoryExtensionsEmptyHint => '拡張子が未設定のカテゴリには、ファイルは自動で保存されません。';

  @override
  String get categoryExtensionsRestoreDefaults => '既定の拡張子に戻す';

  @override
  String categoryExtensionTaken(String extension, String category) {
    return '$extensionはすでに$categoryで使われています';
  }

  @override
  String get builtInCategory => '組み込みカテゴリは削除できません';

  @override
  String get selectCategory => 'カテゴリを選択';

  @override
  String get quickDirectories => 'よく使うフォルダー';

  @override
  String get githubMirror => 'GitHubミラー';

  @override
  String get githubMirrorEnable => 'GitHubミラーを有効にする';

  @override
  String get githubMirrorDesc => 'ミラーを使ってGitHubからのダウンロードを高速化します';

  @override
  String get githubMirrorType => 'ミラーの種類';

  @override
  String get githubMirrorUrl => 'ミラーURL';

  @override
  String get githubMirrorUrlHint => 'ミラーURLを入力';

  @override
  String get updateUrl => 'URLを更新';

  @override
  String get updateUrlManual => '手動で更新';

  @override
  String get updateUrlListen => 'URLの更新を待ち受ける';

  @override
  String get updateUrlListeningTip => 'URLの更新を待っています';

  @override
  String get updateUrlCancelListen => '待ち受けをキャンセル';

  @override
  String get updateUrlDialogHint => '新しいダウンロードURLを入力';

  @override
  String get pendingUpdateFound => 'URL更新待ちのタスクが見つかりました';

  @override
  String pendingUpdateConfirm(String name) {
    return 'タスク「$name」はURLの更新を待っています。新しいURLで更新しますか？';
  }

  @override
  String get pendingUpdateYes => 'タスクを更新';

  @override
  String get pendingUpdateNo => '新しいタスクを作成';

  @override
  String get ed2k => 'ED2K';

  @override
  String get ed2kTcpPort => 'TCP待ち受けポート';

  @override
  String get ed2kUdpPort => 'UDP待ち受けポート';

  @override
  String get ed2kServerList => 'サーバーアドレス';

  @override
  String get ed2kServerMet => 'server.metの取得元';

  @override
  String get ed2kNodesDat => 'nodes.datの取得元';

  @override
  String get ed2kAutoPort => '自動割り当て';

  @override
  String get ed2kOnePerLine => '1行に1件';

  @override
  String get ed2kServersHint => 'host:port（1行に1件）';

  @override
  String get ed2kServerMetHint => 'server.metのURL、またはed2kサーバーリストのリンク（1行に1件）';

  @override
  String get ed2kNodesDatHint => 'nodes.datのパスまたはURL（1行に1件）';

  @override
  String get desktopNotification => 'デスクトップ通知';

  @override
  String get backgroundLocationKeepAlive => 'バックグラウンドダウンロード';

  @override
  String get backgroundContinuedProcessing => '継続処理（iOS 26以降）';

  @override
  String get notificationTaskDone => 'タスクが完了しました';

  @override
  String get notificationTaskError => 'タスクでエラーが発生しました';

  @override
  String get appTitle => 'Tidespeed ダウンロードマネージャー';

  @override
  String get unsupportedWindowPayload => '対応していないウィンドウ要求です';

  @override
  String runtimeInitializationFailed(Object error) {
    return 'Tidespeedのランタイムを初期化できませんでした。\n$error';
  }

  @override
  String get save => '保存';

  @override
  String get retry => '再試行';

  @override
  String get close => '閉じる';

  @override
  String get back => '戻る';

  @override
  String get open => '開く';

  @override
  String get openFile => 'ファイルを開く';

  @override
  String get openFolder => 'フォルダーを開く';

  @override
  String get share => '共有';

  @override
  String get copy => 'コピー';

  @override
  String get copied => 'コピーしました';

  @override
  String get refresh => '更新';

  @override
  String get status => '状態';

  @override
  String get createdAt => '作成日時';

  @override
  String get doneAt => '完了日時';

  @override
  String get speed => '速度';

  @override
  String get uploadSpeed => 'アップロード速度';

  @override
  String get remaining => '残り';

  @override
  String get downloadDuration => 'ダウンロードにかかった時間';

  @override
  String get progress => '進捗';

  @override
  String get failed => '失敗';

  @override
  String get completed => '完了';

  @override
  String get waiting => '待機中';

  @override
  String get taskFailed => 'タスクが失敗しました';

  @override
  String get downloadDiskFull => 'ディスクの空き容量が不足しています';

  @override
  String get unknownSize => 'サイズ不明';

  @override
  String secondsRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '残り$count秒', one: '残り1秒');
    return '$_temp0';
  }

  @override
  String minutesRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '残り$count分', one: '残り1分');
    return '$_temp0';
  }

  @override
  String hoursRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '残り$count時間', one: '残り1時間');
    return '$_temp0';
  }

  @override
  String secondsDuration(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count秒', one: '1秒');
    return '$_temp0';
  }

  @override
  String minutesDuration(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count分', one: '1分');
    return '$_temp0';
  }

  @override
  String hoursDuration(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count時間', one: '1時間');
    return '$_temp0';
  }

  @override
  String get followSystem => 'システムに従う';

  @override
  String get basicSettings => '基本設定';

  @override
  String get downloadSettings => 'ダウンロード';

  @override
  String get advancedSettings => '詳細設定';

  @override
  String get themeColor => 'アクセントカラー';

  @override
  String get themeColorDescription => 'アプリのアクセントカラーを変更します';

  @override
  String get browserExtensionDescription => 'Chrome / Thorium / LumoなどChromium系ブラウザーにインストールすると、ダウンロードを直接Tidespeedへ送れます';

  @override
  String get browserExtensionHostRegistered => '接続用ホスト: 登録済み';

  @override
  String browserExtensionHostFailed(String error) {
    return '接続用ホスト: 登録に失敗しました（$error）';
  }

  @override
  String get desktopNotificationDescription => 'タスクが完了または失敗したときにシステム通知を表示します';

  @override
  String get backgroundLocationKeepAliveDescription => '位置情報へのアクセスを使って、バックグラウンドでもダウンロードを続けます';

  @override
  String get backgroundContinuedProcessingDescription => 'iOSの継続処理とシステムのLive Activityを使って、位置情報を使わずにダウンロードを続けます';

  @override
  String get backgroundContinuedProcessingUnsupported => '継続処理にはiOS 26以降が必要です';

  @override
  String currentVersion(Object version) {
    return '現在のバージョン $version';
  }

  @override
  String get contributors => '貢献者';

  @override
  String get viewContributors => '貢献者を見る';

  @override
  String get maxRunningDescription => '同時にダウンロードできるタスクの最大数';

  @override
  String get defaultUserAgentDescription => 'HTTP・HTTPSダウンロードで使う既定のUser-Agent';

  @override
  String get listenPort => '待ち受けポート';

  @override
  String get onePerLine => '1行に1件';

  @override
  String get proxyProtocol => 'プロトコル';

  @override
  String get restartRequired => 'この設定はアプリの再起動後に反映されます';

  @override
  String get socketPath => 'ソケットパス';

  @override
  String get listenAddress => '待ち受けアドレス';

  @override
  String get currentConnection => '現在のエンドポイント';

  @override
  String get webhookPush => 'エンドポイント';

  @override
  String get webhookPushDescription => 'タスクが完了または失敗したときに、これらのエンドポイントへHTTP POSTで通知します';

  @override
  String get scriptExecution => 'スクリプト';

  @override
  String get scriptExecutionDescription => 'ダウンロードが正常に完了した後に、これらのスクリプトを実行します';

  @override
  String get addWebhook => 'Webhookを追加';

  @override
  String get editWebhook => 'Webhookを編集';

  @override
  String get addScript => 'スクリプトを追加';

  @override
  String get editScript => 'スクリプトを編集';

  @override
  String get openDirectory => 'フォルダーを開く';

  @override
  String get browseFiles => 'ファイルを参照';

  @override
  String get updateEveryDay => '毎日更新';

  @override
  String get updateVersion => '更新';

  @override
  String get checkForUpdates => '更新を確認';

  @override
  String get updating => '更新中…';

  @override
  String get colorGreen => '緑';

  @override
  String get colorRed => '赤';

  @override
  String get colorRose => 'ローズ';

  @override
  String get colorOrange => 'オレンジ';

  @override
  String get colorCyan => 'シアン';

  @override
  String get colorBlue => '青';

  @override
  String get colorAmber => 'アンバー';

  @override
  String get colorPurple => '紫';

  @override
  String get noExtensions => '拡張機能がありません';

  @override
  String get searchExtensions => '拡張機能を検索…';

  @override
  String get extensionDeveloperGuide => '拡張機能の開発ガイド';

  @override
  String get extensionInstallFromUrl => 'URLから拡張機能をインストール';

  @override
  String get unableOpenExtensionDocs => '拡張機能の開発ガイドを開けませんでした';

  @override
  String get removeExtensionTitle => '拡張機能をアンインストールしますか？';

  @override
  String removeExtensionConfirm(Object name) {
    return '「$name」をアンインストールしますか？';
  }

  @override
  String get uninstall => 'アンインストール';

  @override
  String get unableLoadExtensions => '拡張機能を読み込めませんでした';

  @override
  String get unableLoadExtensionDetails => '拡張機能の詳細を読み込めませんでした';

  @override
  String get filters => 'フィルター';

  @override
  String get allTasks => 'すべてのタスク';

  @override
  String get searchDownloads => 'ダウンロードを検索…';

  @override
  String get searchHistory => '履歴を検索…';

  @override
  String get addTask => 'タスクを追加';

  @override
  String get emptyTaskList => 'このリストにタスクはありません';

  @override
  String get noMatchingTasks => '条件に合うタスクが見つかりませんでした';

  @override
  String get taskList => 'タスク';

  @override
  String selectedCount(int selected, int total) {
    return '$selected / $total件を選択中';
  }

  @override
  String unableOpenPath(Object path) {
    return '$path を開けませんでした';
  }

  @override
  String unableLocatePath(Object path) {
    return '$path が見つかりませんでした';
  }

  @override
  String get clearSelection => '選択を解除';

  @override
  String get deselectTask => '選択を解除';

  @override
  String get selectTask => '選択';

  @override
  String get updateManually => '手動で更新';

  @override
  String get stopListening => '待ち受けを停止';

  @override
  String get listenForUrl => 'URLを待ち受ける';

  @override
  String get waitingForReplacementUrl => '置き換え用URLを待っています';

  @override
  String get taskNotFound => 'タスクが見つかりません';

  @override
  String get storagePath => '保存先パス';

  @override
  String get directory => 'フォルダー';

  @override
  String get mode => 'モード';

  @override
  String get keepOriginalName => '元の名前のままにする';

  @override
  String get enterCount => '件数を入力';

  @override
  String get chooseDownloadDirectory => '保存先フォルダーを選択';

  @override
  String get applicationStorage => 'アプリ内ストレージ';

  @override
  String get applicationStorageDescription => '確実に使えるアプリ内ストレージです。アプリをアンインストールするとファイルも削除されます';

  @override
  String get publicDownloadsDescription => 'アンインストール後もファイルが残ります。使えるかどうかはAndroid端末によります';

  @override
  String get downloadsDirectoryUnavailable => 'この端末では、TidespeedからDownload/Tidespeedへ書き込めません';

  @override
  String get enterValue => '値を入力';

  @override
  String get trackers => 'トラッカー';

  @override
  String get oneTrackerPerLine => '1行にトラッカーURLを1つ';

  @override
  String get pasteDownloadLinks => 'HTTP・HTTPS・MAGNETリンクを貼り付けるか、torrentファイルをここにドロップしてください';

  @override
  String unableReadTorrent(Object error) {
    return 'torrentファイルを読み込めませんでした: $error';
  }

  @override
  String get torrentOnly => '.torrentファイルのみ対応しています';

  @override
  String get torrentDataEmpty => 'torrentファイルのデータが空です';

  @override
  String get torrentPathUnavailable => 'torrentファイルのパスにアクセスできません';

  @override
  String get selectAtLeastOneFile => 'ファイルを1つ以上選択してください';

  @override
  String get resolvedFiles => 'ファイル一覧';

  @override
  String get waitingToResolve => '解析待ち';

  @override
  String get resolvingResource => 'リソースを解析中';

  @override
  String resolvedFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件のファイルを解析しました',
      one: '1件のファイルを解析しました',
    );
    return '$_temp0';
  }

  @override
  String resolvedCategoryDirectory(String path) {
    return '$path に保存されます';
  }

  @override
  String get resourceHasNoFiles => 'このリソースには選択できるファイル一覧がありません';

  @override
  String get noFiles => 'ファイルがありません';

  @override
  String get historyLinks => '履歴のリンク';

  @override
  String get noHistory => '履歴がありません';

  @override
  String get directDownloadDescription => '解析を省略して、すぐにタスクを作成します';

  @override
  String get taskProgress => 'タスクの進捗';

  @override
  String get updateAndResume => '更新して再開';

  @override
  String get httpHeaders => 'HTTPヘッダー';

  @override
  String piece(int number) {
    return 'ピース $number';
  }

  @override
  String pieceRange(int start, int end) {
    return 'ピース $start–$end';
  }

  @override
  String get connectionStatus => '接続状態';

  @override
  String connectionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count接続', one: '1接続');
    return '$_temp0';
  }

  @override
  String get retrying => '再試行中';

  @override
  String get connectionFailed => '接続に失敗しました';

  @override
  String connectionFailedRetries(int count) {
    return '$count回再試行しましたが、接続に失敗しました';
  }

  @override
  String retryingCount(int count) {
    return '再試行中 · $count回目';
  }

  @override
  String get pieceStatus => 'ピースの状態';

  @override
  String get peers => 'ピア';

  @override
  String get seeders => 'シーダー';

  @override
  String get leechers => 'リーチャー';

  @override
  String get downloadedAmount => 'ダウンロード済み';

  @override
  String get uploadedAmount => 'アップロード済み';

  @override
  String get shareRatio => '共有率';

  @override
  String get shareDuration => '共有時間';

  @override
  String connectedPeers(int count) {
    return '$countピアが接続中';
  }

  @override
  String get active => 'アクティブ';

  @override
  String get completedPieces => '完了したピース';

  @override
  String activePeers(int count) {
    return '$countピアがアクティブ';
  }

  @override
  String get incomplete => '未完了';

  @override
  String get address => 'アドレス';

  @override
  String get client => 'クライアント';

  @override
  String get pieces => 'ピース';

  @override
  String get source => '取得元';

  @override
  String get fileRelevance => 'ファイルの関連度';

  @override
  String get taskDetails => 'タスクの詳細';

  @override
  String get taskDetailsInfoTab => '詳細';

  @override
  String get taskDetailsFilesTab => 'ファイル';

  @override
  String get taskDetailsStatsTab => '統計';

  @override
  String get noStatistics => '統計情報がありません';

  @override
  String get noPeers => '接続がありません';

  @override
  String deleteTasksTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count件のタスクを削除しますか？', one: 'タスクを削除しますか？');
    return '$_temp0';
  }

  @override
  String get keepFilesDescription => 'Tidespeedからタスクの記録だけを削除します';

  @override
  String get readingRuntimeStatus => '実行状態を読み込み中…';

  @override
  String get apiConfigSaved => 'API設定を保存しました';

  @override
  String get apiConfigPendingApply => '保存した設定は、実行中のサービスにまだ適用されていません';

  @override
  String get apiServerRunning => '実行中';

  @override
  String get apiServerStopped => '停止しています';

  @override
  String get apiServerFailed => 'エラー';

  @override
  String get apiServerRuntimeStatus => '実行状態';

  @override
  String get startApiServer => '開始';

  @override
  String get stopApiServer => '停止';

  @override
  String get saveAndRestartApiServer => '保存して再起動';

  @override
  String get restartApiServerConfirm => 'REST APIサービスが実行中です。この設定を適用するとサービスが再起動し、既存のAPI接続は切断されます。';

  @override
  String get disableApiServerConfirm => 'REST APIサーバーを無効にしますか？既存のAPI接続は切断されます。';

  @override
  String get socketPathRequired => 'ソケットパスを入力してください';

  @override
  String get serverRequired => 'サーバーを入力してください';

  @override
  String get portRangeError => '0〜65535の範囲でポートを入力してください';

  @override
  String portInUseValue(int port) {
    return 'ポート$portはすでに使用中です';
  }

  @override
  String get backgroundLocationPermissionRequired => 'バックグラウンドダウンロードには、位置情報へのアクセスを「常に許可」にする必要があります';

  @override
  String get scriptPath => 'スクリプトのパス';

  @override
  String get logDirectoryUnavailable => 'ログフォルダーが初期化されていません';

  @override
  String get unableOpenExternalLink => '外部リンクを開けませんでした';

  @override
  String get neverUpdated => '未更新';

  @override
  String lastUpdated(Object time) {
    return '最終更新: $time';
  }

  @override
  String get unableLoadSettings => '設定を読み込めませんでした';

  @override
  String fieldRequired(Object field) {
    return '$fieldを入力してください';
  }

  @override
  String get addGithubMirror => 'GitHubミラーを追加';

  @override
  String get editGithubMirror => 'GitHubミラーを編集';

  @override
  String get confirmDeleteTitle => '削除しますか？';

  @override
  String confirmDeleteNamed(Object name) {
    return '「$name」を削除しますか？';
  }

  @override
  String get categoryFieldsRequired => 'カテゴリ名と保存先を入力してください';

  @override
  String get addCategory => 'カテゴリを追加';

  @override
  String get editCategory => 'カテゴリを編集';

  @override
  String get deleteCategoryTitle => 'カテゴリを削除しますか？';

  @override
  String get updateFailed => '更新に失敗しました。しばらくしてからもう一度お試しください';

  @override
  String get updateVerificationFailed => '更新パッケージの検証に失敗しました。インストールを中止しました。';

  @override
  String get newVersionAvailable => '新しいバージョンがあります';

  @override
  String get releaseNotes => 'リリースノート';

  @override
  String get noReleaseNotes => 'リリースノートがありません';

  @override
  String get preparingDownload => 'ダウンロードを準備中…';

  @override
  String get booleanValueHint => 'true / false';

  @override
  String get androidForegroundServiceChannel => 'Tidespeed バックグラウンドサービス';

  @override
  String get androidForegroundNotificationTitle => 'Tidespeedが実行中です';

  @override
  String get androidForegroundNotificationText => 'バックグラウンドでダウンロードを続けられます';

  @override
  String emptyTaskCreateHint(String action) {
    return '$actionをクリックしてダウンロードを開始';
  }

  @override
  String emptyStateRetryHint(String action) {
    return '$actionをクリックして再試行';
  }

  @override
  String get addTrackerSubscription => 'トラッカー購読を追加';

  @override
  String get trackerSubscriptionUrl => '購読URL';

  @override
  String get trackerSubscriptionFetchSuccess => '成功';

  @override
  String get trackerSubscriptionFetchFailed => '失敗';

  @override
  String get trackerSubscriptionUpdateStatus => '更新状態';

  @override
  String get trackerSubscriptionTrackerCount => 'トラッカー数';

  @override
  String get trackerSubscriptionNotUpdated => '未更新';

  @override
  String get actions => '操作';

  @override
  String taskGroupDeleteImpact(int taskCount, int fileCount) {
    return '$taskCount件のダウンロードと$fileCount件のファイルが対象です。';
  }

  @override
  String get runInBackground => 'バックグラウンドで実行';

  @override
  String get downloadBackgroundHint => 'このウィンドウを閉じてもダウンロードは続きます。';

  @override
  String get browser => 'ブラウザ';

  @override
  String get browserBack => '戻る';

  @override
  String get browserForward => '進む';

  @override
  String get browserReload => '再読み込み';

  @override
  String get browserAddressHint => 'URLまたは検索語を入力';

  @override
  String get browserUnsupported => 'この環境ではブラウザを使えません';

  @override
  String get liquidGlass => 'Liquid Glass';

  @override
  String get liquidGlassDescription => 'サイドバーやメニューを半透明のガラス質感にします。重い場合はオフにしてください';

  @override
  String get browserUnsupportedWindows =>
      'Windows版では内蔵ブラウザを使えません（WebView2プラグインが不安定なため無効化中です）。外部ブラウザで開くか、URLを貼り付けてダウンロードを作成してください。';

  @override
  String get browserOpenExternal => '外部ブラウザで開く';

  @override
  String get browserCreateFromUrl => 'このURLでダウンロードを作成';

  @override
  String get browserLoadError => 'ページの読み込みに失敗しました';

  @override
  String get browserInitTimeout => 'ブラウザの初期化に失敗しました。再試行してください。';

  @override
  String get browserRetry => '再試行';

  @override
  String get downloadStats => 'ダウンロード統計';

  @override
  String get statsTotalDownloaded => '累計ダウンロード量';

  @override
  String get statsTaskCount => 'タスク数';

  @override
  String get statsMonthly => '月別ダウンロード量';

  @override
  String get statsByDomain => 'ドメイン別';

  @override
  String get statsEmpty => 'まだデータがありません';

  @override
  String statsDomainValue(String size, int count) {
    return '$size · $count件';
  }

  @override
  String get clipboardWatch => 'クリップボード監視';

  @override
  String get clipboardUrlDetected => 'URLを検出しました';

  @override
  String get clipboardDownload => 'Tidespeedでダウンロード';

  @override
  String get editTags => 'タグを編集';

  @override
  String get tagsHint => '例: 仕事, ゲーム';

  @override
  String get smartFolderLarge => '1GB以上';

  @override
  String get smartFolderArchives => 'zipアーカイブ';

  @override
  String get smartFolderUntagged => 'タグなし';

  @override
  String get downloadRules => '自動ルール';

  @override
  String get downloadRulesDescription => '条件に合うダウンロードへ保存先や接続数などを自動で適用します。上にあるルールが優先されます。';

  @override
  String get downloadRulesEmpty => 'ルールはまだありません';

  @override
  String get downloadRule => 'ルール';

  @override
  String get addDownloadRule => 'ルールを追加';

  @override
  String get editDownloadRule => 'ルールを編集';

  @override
  String get ruleName => '名前';

  @override
  String get ruleExtensions => '拡張子（カンマ区切り）';

  @override
  String get ruleNameContains => 'ファイル名に含む文字列';

  @override
  String get ruleHost => 'ドメイン';

  @override
  String get ruleProtocol => 'プロトコル';

  @override
  String get ruleMinSizeMb => '最小サイズ（MB）';

  @override
  String get ruleMaxSizeMb => '最大サイズ（MB）';

  @override
  String get ruleSavePath => '保存先フォルダー';

  @override
  String get ruleCategory => 'カテゴリ';

  @override
  String get ruleConnections => '接続数';

  @override
  String get ruleStartPaused => '一時停止で作成';

  @override
  String get ruleConditionAll => 'すべて';

  @override
  String get ruleUnspecified => '指定なし';

  @override
  String get ruleLabels => 'ラベル（key=value、1行に1件）';

  @override
  String get ruleLabelsHint => '例: genre=video';

  @override
  String ruleConnectionsInvalid(int max) {
    return '接続数は1〜$maxの整数で入力してください（空欄で未指定）';
  }

  @override
  String ruleSizeInvalid(int max) {
    return 'サイズは0〜$max MBの整数で入力してください（空欄で未指定）';
  }

  @override
  String get ruleSizeRangeInvalid => '最小サイズは最大サイズ以下にしてください';

  @override
  String get ruleLabelsInvalid => 'ラベルはkey=valueの形式で1行に1件入力してください';

  @override
  String get moveUp => '上へ移動';

  @override
  String get moveDown => '下へ移動';

  @override
  String duplicateDownloadWarning(String name) {
    return '同じダウンロードが既にあります: $name';
  }

  @override
  String get resumeWarningTitle => 'サーバー側のファイルが変わっています';

  @override
  String get postDownloadDefenderScan => '完了後にWindows Defenderでスキャンする';

  @override
  String get postDownloadDefenderScanDesc => 'ダウンロードしたファイルをWindows Defenderで検査します（Windowsのみ）';

  @override
  String get postDownloadOpenFolder => '完了後にフォルダーを開く';

  @override
  String get postDownloadCommand => '完了後にコマンドを実行する';

  @override
  String get postDownloadCommandDesc => 'シェルコマンドを実行します。タスク情報は環境変数 TIDESPEED_TASK_PATH などで渡されます';

  @override
  String get postDownloadCommandHint => '例: echo done';

  @override
  String get bandwidthManualLimit => '全体の速度上限（KB/s）';

  @override
  String get bandwidthManualLimitDesc => '0で無制限。スケジュールの時間帯ルールが一致する間はそちらが優先されます';

  @override
  String get bandwidthScheduleEnable => '時間帯スケジュールを有効にする';

  @override
  String get bandwidthScheduleDesc => '曜日と時間帯ごとに速度上限を自動で切り替えます';

  @override
  String get bandwidthRules => '時間帯ルール';

  @override
  String get bandwidthRulesEmpty => 'ルールはまだありません';

  @override
  String get bandwidthRuleEveryDay => '毎日';

  @override
  String get bandwidthRuleUnlimited => '無制限';

  @override
  String get addBandwidthRule => '時間帯ルールを追加';

  @override
  String get editBandwidthRule => '時間帯ルールを編集';

  @override
  String get bandwidthRuleDays => '曜日';

  @override
  String get bandwidthRuleStart => '開始時刻';

  @override
  String get bandwidthRuleEnd => '終了時刻';

  @override
  String get bandwidthRuleLimit => '速度上限（KB/s、0で無制限）';

  @override
  String get bandwidthRuleTimeInvalid => '開始時刻と終了時刻はHH:MM形式で入力してください';

  @override
  String get bandwidthRuleTimeSame => '開始時刻と終了時刻を同じにはできません';

  @override
  String bandwidthRuleLimitInvalid(int max) {
    return '速度上限は0〜$max KB/sの整数で入力してください';
  }

  @override
  String get weekdaySun => '日';

  @override
  String get weekdayMon => '月';

  @override
  String get weekdayTue => '火';

  @override
  String get weekdayWed => '水';

  @override
  String get weekdayThu => '木';

  @override
  String get weekdayFri => '金';

  @override
  String get weekdaySat => '土';

  @override
  String get githubMirrorAutoSwitchSlow => '遅いときにミラーへ自動で切り替える';

  @override
  String get githubMirrorAutoSwitchSlowDesc => 'GitHubからのダウンロードが遅いままのとき、次のミラーへ自動で乗り換えます';

  @override
  String get virusTotal => 'VirusTotal';

  @override
  String get virusTotalApiKey => 'APIキー';

  @override
  String get virusTotalApiKeyDesc => 'virustotal.comで取得したAPIキーを入力してください。ハッシュ照会だけならファイルは送信されません';

  @override
  String get virusTotalAutoLookup => '完了時に自動でハッシュ照会';

  @override
  String get virusTotalAutoLookupDesc => 'ダウンロード完了時にSHA-256だけをVirusTotalへ照会します。ファイル自体はアップロードしません';

  @override
  String get virusTotalScan => 'VirusTotalでスキャン';

  @override
  String get virusTotalScanning => 'VirusTotalで照会中…';

  @override
  String get virusTotalNoApiKey => 'VirusTotalのAPIキーが未設定です。設定→詳細設定→VirusTotalで入力してください';

  @override
  String get virusTotalError => 'VirusTotalの照会に失敗しました。ネットワークとAPIキーを確認して、しばらくしてからもう一度お試しください';

  @override
  String virusTotalDetected(int detected, int total) {
    return '$totalエンジン中$detected件が検出しました';
  }

  @override
  String virusTotalClean(int total) {
    return '$totalエンジン中、検出はありませんでした';
  }

  @override
  String get virusTotalNotFound => 'このファイルはVirusTotalに登録されていません';

  @override
  String get virusTotalUploadConfirm => 'ファイル自体をアップロードして解析しますか？ アップロードしたファイルはVirusTotalと共有されます';

  @override
  String get virusTotalUpload => 'アップロードして解析';

  @override
  String virusTotalLastAnalysis(String date) {
    return '最終解析: $date';
  }

  @override
  String get virusTotalRateLimited => 'VirusTotalのレート制限に達しました。しばらく待ってから再試行してください';

  @override
  String get virusTotalOpenReport => 'VirusTotalで開く';

  @override
  String virusTotalStaticFindings(int count) {
    return 'コードの簡易チェック（$count件）';
  }

  @override
  String get virusTotalNoStaticFindings => 'コードの簡易チェック: 危険パターンは見つかりませんでした';

  @override
  String get virusTotalNotificationTitle => 'VirusTotalで検出がありました';

  @override
  String virusTotalNotificationBody(String name, int detected, int total) {
    return '$name: $totalエンジン中$detected件が検出しました';
  }

  @override
  String get browserProfileEncryption => 'ブラウザのプロファイルを暗号化して保存';

  @override
  String get browserProfileEncryptionDescription =>
      'アプリを閉じている間、内蔵ブラウザのCookie等をTPMの鍵で暗号化して保存します。実行中は平文になるため、ページファイルや休止状態の保護はBitLockerの有効化が前提です。';

  @override
  String get browserProfileDecryptFailedTitle => 'ブラウザのプロファイルを復号できません';

  @override
  String get browserProfileDecryptFailed =>
      '暗号化されたプロファイルを開けませんでした。TPMをクリアした場合や、別のPCからコピーした場合に起こります。暗号化ファイルは上書きせずに残します。';

  @override
  String get browserProfileUsePlain => '既存の平文プロファイルを使う';

  @override
  String get browserProfileStartFresh => '新規プロファイルで開く';

  @override
  String get browserProfileCrashLeftover => '前回終了時に暗号化されなかったプロファイルを取り込みました';

  @override
  String get browserProfileSealFailed => 'ブラウザのプロファイルを暗号化できませんでした。次回起動時に取り込みます。';

  @override
  String get browserProfilePreparing => 'ブラウザのプロファイルを準備しています…';
}
