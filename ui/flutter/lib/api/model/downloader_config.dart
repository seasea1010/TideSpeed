import 'package:json_annotation/json_annotation.dart';
import 'package:path/path.dart' as path;

part 'downloader_config.g.dart';

@JsonSerializable(explicitToJson: true)
class DownloaderConfig {
  String downloadDir;
  int maxRunning;
  ProtocolConfig protocolConfig = ProtocolConfig();
  ExtraConfig extra = ExtraConfig();
  GithubMirrorConfig githubMirror = GithubMirrorConfig();
  ProxyConfig proxy = ProxyConfig();
  WebhookConfig webhook = WebhookConfig();
  ScriptConfig script = ScriptConfig();
  AutoTorrentConfig autoTorrent = AutoTorrentConfig();
  ArchiveConfig archive = ArchiveConfig();
  PostDownloadConfig postDownload = PostDownloadConfig();
  BandwidthConfig bandwidth = BandwidthConfig();
  VirusTotalConfig virusTotal = VirusTotalConfig();
  ApiServerConfig api = ApiServerConfig();
  bool autoStartTasks;
  bool autoDeleteMissingFileTasks;
  List<DownloadCategory> categories;
  bool autoCategorize;
  List<DownloadRule> rules;

  DownloaderConfig({
    this.downloadDir = '',
    this.maxRunning = 0,
    this.autoStartTasks = false,
    this.autoDeleteMissingFileTasks = false,
    this.categories = const [],
    this.autoCategorize = false,
    this.rules = const [],
  });

  factory DownloaderConfig.fromJson(Map<String, dynamic> json) => _$DownloaderConfigFromJson(json);

  Map<String, dynamic> toJson() => _$DownloaderConfigToJson(this);
}

@JsonSerializable()
class ApiServerConfig {
  bool enable;
  String network;
  String address;
  String token;

  ApiServerConfig({this.enable = false, this.network = 'tcp', this.address = '127.0.0.1:9999', this.token = ''});

  factory ApiServerConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? ApiServerConfig() : _$ApiServerConfigFromJson(json);

  Map<String, dynamic> toJson() => _$ApiServerConfigToJson(this);
}

@JsonSerializable(explicitToJson: true)
class ProtocolConfig {
  HttpConfig http = HttpConfig();
  BtConfig bt = BtConfig();
  Ed2kConfig ed2k = Ed2kConfig();
  HlsConfig hls = HlsConfig();

  /// A server without FTP support sends no `ftp` key; the defaults keep the rest of the config readable.
  @JsonKey(fromJson: _ftpConfigFromJson)
  FtpConfig ftp = FtpConfig();

  ProtocolConfig();

  factory ProtocolConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? ProtocolConfig() : _$ProtocolConfigFromJson(json);

  Map<String, dynamic> toJson() => _$ProtocolConfigToJson(this);
}

@JsonSerializable()
class HlsConfig {
  int segmentConnections;
  int maxRetries;
  int timeoutSeconds;
  bool prefetchContentLength;

  HlsConfig({
    this.segmentConnections = 0,
    this.maxRetries = 0,
    this.timeoutSeconds = 0,
    this.prefetchContentLength = false,
  });

  factory HlsConfig.fromJson(Map<String, dynamic> json) => _$HlsConfigFromJson(json);

  Map<String, dynamic> toJson() => _$HlsConfigToJson(this);
}

FtpConfig _ftpConfigFromJson(Map<String, dynamic>? json) => json == null ? FtpConfig() : FtpConfig.fromJson(json);

/// Global FTP defaults. It mirrors the `ftp` protocol config of the server.
@JsonSerializable()
class FtpConfig {
  int connections;

  FtpConfig({this.connections = 0});

  factory FtpConfig.fromJson(Map<String, dynamic> json) => _$FtpConfigFromJson(json);

  Map<String, dynamic> toJson() => _$FtpConfigToJson(this);
}

@JsonSerializable()
class HttpConfig {
  static const defaultMaxRetries = 10;
  static const unlimitedMaxRetries = -1;

  String userAgent;
  int connections;
  bool useServerCtime;
  int maxRetries;

  HttpConfig({
    this.userAgent = '',
    this.connections = 0,
    this.useServerCtime = false,
    this.maxRetries = HttpConfig.defaultMaxRetries,
  });

  factory HttpConfig.fromJson(Map<String, dynamic> json) => _$HttpConfigFromJson(json);

  Map<String, dynamic> toJson() => _$HttpConfigToJson(this);
}

DateTime? _trackerUpdateTimeFromJson(String? value) =>
    value == null || value.startsWith('0001-') ? null : DateTime.parse(value);

@JsonSerializable()
class TrackerSubscriptionStatus {
  final bool success;
  final int trackerCount;
  final DateTime lastFetchTime;

  TrackerSubscriptionStatus({required this.success, required this.trackerCount, required this.lastFetchTime});

  factory TrackerSubscriptionStatus.fromJson(Map<String, dynamic> json) => _$TrackerSubscriptionStatusFromJson(json);

  Map<String, dynamic> toJson() => _$TrackerSubscriptionStatusToJson(this);
}

@JsonSerializable(explicitToJson: true)
class BtState {
  Map<String, List<String>> trackerSources;
  Map<String, TrackerSubscriptionStatus> trackerSubscriptionStatuses;
  @JsonKey(fromJson: _trackerUpdateTimeFromJson)
  DateTime? lastTrackerUpdateTime;

  BtState({this.trackerSources = const {}, this.trackerSubscriptionStatuses = const {}, this.lastTrackerUpdateTime});

  factory BtState.fromJson(Map<String, dynamic>? json) => json == null ? BtState() : _$BtStateFromJson(json);

  Map<String, dynamic> toJson() => _$BtStateToJson(this);
}

@JsonSerializable(explicitToJson: true)
class BtConfig {
  BtState state = BtState();
  List<String> trackerSubscribeUrls;
  bool autoUpdateTrackers;
  List<String> customTrackers;
  int listenPort;
  bool seedKeep;
  double seedRatio;
  int seedTime;
  bool disableDht;
  bool disablePex;

  BtConfig({
    this.trackerSubscribeUrls = const [],
    this.autoUpdateTrackers = true,
    this.customTrackers = const [],
    this.listenPort = 0,
    this.seedKeep = false,
    this.seedRatio = 0,
    this.seedTime = 0,
    this.disableDht = false,
    this.disablePex = false,
  });

  factory BtConfig.fromJson(Map<String, dynamic> json) => _$BtConfigFromJson(json);

  Map<String, dynamic> toJson() => _$BtConfigToJson(this);
}

@JsonSerializable()
class Ed2kConfig {
  int listenPort;
  int udpPort;
  String serverAddr;
  String serverMet;
  String nodesDat;

  Ed2kConfig({this.listenPort = 0, this.udpPort = 0, this.serverAddr = '', this.serverMet = '', this.nodesDat = ''});

  factory Ed2kConfig.fromJson(Map<String, dynamic> json) => _$Ed2kConfigFromJson(json);

  Map<String, dynamic> toJson() => _$Ed2kConfigToJson(this);
}

/// How the desktop main window appears when the app is opened.
enum StartupWindowMode { normal, minimized, tray }

@JsonSerializable(explicitToJson: true)
class ExtraConfig {
  String themeMode;
  String themeColor;

  /// Interface scale of the desktop windows, in percent, one of
  /// `AppUiScaleLevels.values`. 100 means the platform density.
  int uiScalePercent;

  /// Liquid Glass surfaces (translucent blurred rail, menus, dialogs).
  /// On by default; off restores the plain opaque look and is cheaper
  /// on low-end GPUs.
  bool liquidGlass;

  /// Encrypt the built-in browser's WebView2 profile folder with a
  /// TPM-wrapped key while the app is not running (Windows only).
  /// On by default; off keeps the profile as plain files.
  bool browserProfileEncryption;

  /// Font family applied to the whole UI. Empty means the system default
  /// (the platform Japanese-first fallback chain).
  String fontFamily;

  /// Where [fontFamily] comes from: 'system', 'file', or 'google'.
  /// Empty is treated as 'system'.
  String fontSource;

  /// Basename of the copied font file inside the app data fonts folder,
  /// for the 'file' source.
  String fontFile;

  /// Human-readable name shown in settings (original file name for the
  /// 'file' source, family name otherwise).
  String fontLabel;
  String locale;
  bool lastDeleteTaskKeep;
  bool defaultDirectDownload;
  bool defaultBtClient;
  bool notifyWhenNewVersion;
  bool desktopNotification;
  bool showDownloadProgressWindow;
  bool backgroundLocationKeepAlive;
  bool backgroundContinuedProcessing;
  WindowStateConfig windowState;
  Map<String, String> bookmarks;
  List<String> createHistory;
  bool runAsMenubarApp;

  /// Null until the user picks one, see [resolveStartupWindowMode].
  @JsonKey(unknownEnumValue: StartupWindowMode.normal, includeIfNull: false)
  StartupWindowMode? startupWindowMode;

  ExtraConfig({
    this.themeMode = '',
    this.themeColor = 'green',
    this.uiScalePercent = 100,
    this.liquidGlass = true,
    this.browserProfileEncryption = true,
    this.fontFamily = '',
    this.fontSource = '',
    this.fontFile = '',
    this.fontLabel = '',
    this.locale = '',
    this.lastDeleteTaskKeep = true,
    this.defaultDirectDownload = false,
    this.defaultBtClient = true,
    this.notifyWhenNewVersion = true,
    this.desktopNotification = true,
    this.showDownloadProgressWindow = true,
    this.backgroundLocationKeepAlive = false,
    this.backgroundContinuedProcessing = false,
    WindowStateConfig? windowState,
    this.bookmarks = const {},
    this.createHistory = const [],
    this.runAsMenubarApp = false,
    this.startupWindowMode,
  }) : windowState = windowState ?? WindowStateConfig();

  /// The stored mode, or the one matching the former macOS "Run as menubar
  /// app" switch.
  StartupWindowMode resolveStartupWindowMode() =>
      startupWindowMode ?? (runAsMenubarApp ? StartupWindowMode.tray : StartupWindowMode.normal);

  factory ExtraConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? ExtraConfig() : _$ExtraConfigFromJson(json);

  Map<String, dynamic> toJson() => _$ExtraConfigToJson(this);
}

@JsonSerializable()
class WindowStateConfig {
  bool isMaximized;
  double? width;
  double? height;

  WindowStateConfig({this.isMaximized = false, this.width, this.height});

  factory WindowStateConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? WindowStateConfig() : _$WindowStateConfigFromJson(json);

  Map<String, dynamic> toJson() => _$WindowStateConfigToJson(this);
}

@JsonSerializable()
class DownloadCategory {
  String name;
  String path;
  bool isBuiltIn;
  String? nameKey; // i18n key for built-in categories (e.g., 'categoryMusic')
  bool isDeleted; // Mark built-in categories as deleted instead of removing them
  // File extensions routed to this category, without leading dots, e.g. ['exe', 'msi'].
  // An empty list means the category never matches automatically.
  List<String> extensions;

  DownloadCategory({
    required this.name,
    required this.path,
    this.isBuiltIn = false,
    this.nameKey,
    this.isDeleted = false,
    this.extensions = const [],
  });

  factory DownloadCategory.fromJson(Map<String, dynamic> json) => _$DownloadCategoryFromJson(json);

  Map<String, dynamic> toJson() => _$DownloadCategoryToJson(this);

  /// The effective extension list. The result is always normalized: split on
  /// commas/whitespace, trimmed, lowercased, without leading dots and without
  /// duplicates; the original order is preserved. An empty list means the
  /// category never matches automatically.
  List<String> effectiveExtensions() => normalizeCategoryExtensions(extensions);
}

/// Lowercases the ascii letters of [value] and leaves the rest alone. The
/// backend lowercases the same way, because the unicode case tables of the two
/// languages disagree for some code points and would let the two sides pick a
/// different category for the same file.
String asciiLower(String value) {
  final lowered = StringBuffer();
  for (final unit in value.codeUnits) {
    lowered.writeCharCode(unit >= 0x41 && unit <= 0x5A ? unit + 0x20 : unit);
  }
  return lowered.toString();
}

/// Normalizes free form extension input into tokens: splits on commas and
/// whitespace, trims, lowercases, strips leading dots, drops empties and
/// deduplicates while keeping the original input order.
List<String> normalizeCategoryExtensions(Iterable<String> raw) {
  final result = <String>{};
  for (final item in raw) {
    for (final part in item.split(RegExp(r'[,\s]+'))) {
      var extension = asciiLower(part.trim());
      while (extension.startsWith('.')) {
        extension = extension.substring(1);
      }
      if (extension.isNotEmpty) {
        result.add(extension);
      }
    }
  }
  return result.toList();
}

/// Default extension lists of the built-in categories, keyed by the i18n
/// nameKey. Used to seed the built-in categories on first launch and to offer
/// the restore-defaults action in the category dialog.
const kDefaultCategoryExtensions = <String, List<String>>{
  'categoryProgram': [
    'exe', 'msi', 'msix', 'apk', 'dmg', 'deb', 'rpm', 'pkg', 'appimage', 'iso', 'img', 'jar', 'appx', //
  ],
  'categoryVideo': [
    'mp4', 'mkv', 'avi', 'mov', 'wmv', 'flv', 'webm', 'm4v', 'mpg', 'mpeg', '3gp', 'ts', 'm2ts', 'ogv', 'rmvb', //
  ],
  'categoryMusic': ['mp3', 'flac', 'wav', 'aac', 'ogg', 'm4a', 'wma', 'ape', 'opus', 'mid', 'midi', 'aif', 'aiff'],
  'categoryDocument': [
    'pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'md', 'csv', 'epub', 'rtf', //
    'odt', 'ods', 'odp', 'azw3', 'mobi', 'chm',
  ],
  'categoryArchive': ['zip', '7z', 'rar', 'tar', 'gz', 'bz2', 'xz', 'zst', 'lz4', 'cab'],
  'categoryImage': ['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'svg', 'ico', 'heic', 'heif', 'avif', 'tiff'],
};

/// Default folder names of the built-in categories, keyed by the i18n nameKey.
/// The backend seeds every built-in category as a folder of that name under
/// the default download directory, keep both sides in sync.
const kDefaultCategoryDirNames = <String, String>{
  'categoryMusic': 'Music',
  'categoryVideo': 'Video',
  'categoryDocument': 'Document',
  'categoryProgram': 'Program',
  'categoryArchive': 'Archive',
  'categoryImage': 'Image',
};

/// Japanese display names of the built-in categories, keyed by the i18n
/// nameKey, matching `categoryMusic` and friends in app_ja.arb. A category
/// the user pointed at a folder named after the category itself (音楽 and
/// the like) directly under the download directory counts as still sitting
/// at its default folder, so [rebaseSeededBuiltinCategoryPaths] moves it
/// along and keeps that folder name instead of leaving it behind or
/// renaming it to the seeded English name.
const kJapaneseCategoryDirNames = <String, String>{
  'categoryMusic': '音楽',
  'categoryVideo': '動画',
  'categoryDocument': 'ドキュメント',
  'categoryProgram': 'プログラム',
  'categoryArchive': 'アーカイブ',
  'categoryImage': '画像',
};

/// Rebases built-in category paths that still live under [oldDir] onto
/// [newDir] after the default download directory changed. Categories the
/// user moved elsewhere, and user created categories, are left alone.
void rebaseBuiltinCategoryPaths(DownloaderConfig config, {required String oldDir, required String newDir}) {
  if (oldDir.trim().isEmpty || newDir.trim().isEmpty) {
    return;
  }
  // The backend seeds the categories with the separator of its platform, which
  // the path package of the client does not always understand, so both sides
  // are compared in the forward slash form.
  final from = _forwardSlash(oldDir);
  final to = _forwardSlash(newDir);
  if (path.equals(from, to)) {
    return;
  }
  for (final category in config.categories) {
    if (!category.isBuiltIn || category.isDeleted || category.path.trim().isEmpty) {
      continue;
    }
    final current = _forwardSlash(category.path);
    if (path.equals(current, from)) {
      category.path = to;
    } else if (path.isWithin(from, current)) {
      category.path = path.join(to, path.relative(current, from: from));
    }
  }
}

/// Moves the built-in categories that still sit at their original default
/// folder under [oldDir] to the same folder under [newDir]. Only the Android
/// Settings switch between App storage and `Download/Tidespeed` uses this rule:
/// it follows the folders the backend seeded, plus a folder named after the
/// category in Japanese (see [kJapaneseCategoryDirNames]) that the user
/// pointed the category at, keeping that folder name as is. A category the
/// user pointed somewhere else (nested ones included) and user created
/// categories are left untouched.
void rebaseSeededBuiltinCategoryPaths(DownloaderConfig config, {required String oldDir, required String newDir}) {
  if (oldDir.trim().isEmpty || newDir.trim().isEmpty) {
    return;
  }
  final from = _forwardSlash(oldDir);
  final to = _forwardSlash(newDir);
  if (path.equals(from, to)) {
    return;
  }
  for (final category in config.categories) {
    if (!category.isBuiltIn || category.isDeleted) {
      continue;
    }
    final dirName = kDefaultCategoryDirNames[category.nameKey];
    if (dirName == null) {
      continue;
    }
    // Keep whichever default folder name the category actually uses, so a
    // manually chosen 音楽 folder stays 音楽 under the new directory instead
    // of being left behind or renamed to the seeded Music.
    for (final candidate in [dirName, kJapaneseCategoryDirNames[category.nameKey]]) {
      if (candidate != null && path.equals(_forwardSlash(category.path), path.join(from, candidate))) {
        category.path = path.join(to, candidate);
        break;
      }
    }
  }
}

/// Rewrites the windows separator of [value] to the forward slash the path
/// package uses.
String _forwardSlash(String value) => value.replaceAll('\\', '/');

@JsonSerializable()
class WebhookConfig {
  bool enable;
  List<String> urls;

  WebhookConfig({this.enable = false, this.urls = const []});

  factory WebhookConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? WebhookConfig() : _$WebhookConfigFromJson(json);

  Map<String, dynamic> toJson() => _$WebhookConfigToJson(this);
}

@JsonSerializable()
class ScriptConfig {
  bool enable;
  List<String> paths;

  ScriptConfig({this.enable = false, this.paths = const []});

  factory ScriptConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? ScriptConfig() : _$ScriptConfigFromJson(json);

  Map<String, dynamic> toJson() => _$ScriptConfigToJson(this);
}

@JsonSerializable()
class ProxyConfig {
  bool enable;
  bool system;
  String scheme;
  String host;
  String usr;
  String pwd;

  ProxyConfig({
    this.enable = false,
    this.system = false,
    this.scheme = '',
    this.host = '',
    this.usr = '',
    this.pwd = '',
  });

  factory ProxyConfig.fromJson(Map<String, dynamic> json) => _$ProxyConfigFromJson(json);

  Map<String, dynamic> toJson() => _$ProxyConfigToJson(this);
}

enum GithubMirrorType { jsdelivr, ghProxy }

@JsonSerializable()
class GithubMirror {
  GithubMirrorType type;
  String url;
  bool isBuiltIn;
  bool isDeleted;

  GithubMirror({required this.type, required this.url, this.isBuiltIn = false, this.isDeleted = false});

  factory GithubMirror.fromJson(Map<String, dynamic> json) => _$GithubMirrorFromJson(json);

  Map<String, dynamic> toJson() => _$GithubMirrorToJson(this);
}

@JsonSerializable(explicitToJson: true)
class GithubMirrorConfig {
  bool enabled;
  List<GithubMirror> mirrors;

  /// Move a slow GitHub download to the next mirror automatically.
  /// Missing in older configs means enabled.
  @JsonKey(defaultValue: true)
  bool autoSwitchSlow;

  GithubMirrorConfig({this.enabled = true, this.mirrors = const [], this.autoSwitchSlow = true});

  factory GithubMirrorConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? GithubMirrorConfig() : _$GithubMirrorConfigFromJson(json);

  Map<String, dynamic> toJson() => _$GithubMirrorConfigToJson(this);
}

@JsonSerializable()
class AutoTorrentConfig {
  bool enable;
  bool deleteAfterDownload;

  AutoTorrentConfig({this.enable = false, this.deleteAfterDownload = false});

  factory AutoTorrentConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? AutoTorrentConfig() : _$AutoTorrentConfigFromJson(json);

  Map<String, dynamic> toJson() => _$AutoTorrentConfigToJson(this);
}

/// VirusTotal scan settings. The API key is a secret and is masked in
/// HTTP config responses like the API token. Auto lookup only sends the
/// SHA-256 hash of a finished file, never the file itself.
@JsonSerializable()
class VirusTotalConfig {
  String apiKey;
  bool autoLookup;

  VirusTotalConfig({this.apiKey = '', this.autoLookup = false});

  factory VirusTotalConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? VirusTotalConfig() : _$VirusTotalConfigFromJson(json);

  Map<String, dynamic> toJson() => _$VirusTotalConfigToJson(this);
}

@JsonSerializable()
class ArchiveConfig {
  bool autoExtract;
  bool deleteAfterExtract;

  ArchiveConfig({this.autoExtract = true, this.deleteAfterExtract = true});

  factory ArchiveConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? ArchiveConfig() : _$ArchiveConfigFromJson(json);

  Map<String, dynamic> toJson() => _$ArchiveConfigToJson(this);
}

/// One user automation rule evaluated at task creation. Every non-empty
/// condition must match; the first matching enabled rule applies.
@JsonSerializable(explicitToJson: true)
class DownloadRule {
  String id;
  String name;
  bool enabled;
  List<String> extensions;
  String nameContains;
  String host;
  int minSize;
  int maxSize;
  String protocol;
  DownloadRuleAction action;

  DownloadRule({
    this.id = '',
    this.name = '',
    this.enabled = true,
    this.extensions = const [],
    this.nameContains = '',
    this.host = '',
    this.minSize = 0,
    this.maxSize = 0,
    this.protocol = '',
    DownloadRuleAction? action,
  }) : action = action ?? DownloadRuleAction();

  factory DownloadRule.fromJson(Map<String, dynamic> json) => _$DownloadRuleFromJson(json);

  Map<String, dynamic> toJson() => _$DownloadRuleToJson(this);
}

@JsonSerializable()
class DownloadRuleAction {
  String path;
  String category;
  int connections;
  bool startPaused;
  Map<String, String> labels;

  DownloadRuleAction({
    this.path = '',
    this.category = '',
    this.connections = 0,
    this.startPaused = false,
    this.labels = const {},
  });

  factory DownloadRuleAction.fromJson(Map<String, dynamic>? json) =>
      json == null ? DownloadRuleAction() : _$DownloadRuleActionFromJson(json);

  Map<String, dynamic> toJson() => _$DownloadRuleActionToJson(this);
}

/// Actions run after a download completes, in order: automatic
/// extraction (ArchiveConfig), Defender scan, open folder, command.
@JsonSerializable()
class PostDownloadConfig {
  bool defenderScan;
  bool openFolder;
  String command;

  PostDownloadConfig({this.defenderScan = false, this.openFolder = false, this.command = ''});

  factory PostDownloadConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? PostDownloadConfig() : _$PostDownloadConfigFromJson(json);

  Map<String, dynamic> toJson() => _$PostDownloadConfigToJson(this);
}

/// One weekly bandwidth window. Days are Go weekday numbers
/// (0 = Sunday .. 6 = Saturday), empty means every day. Minutes are
/// after local midnight; end <= start wraps past midnight.
/// limitKBps is KiB/s, 0 = explicitly unlimited while matching.
@JsonSerializable()
class BandwidthRule {
  List<int> days;
  int startMinute;
  int endMinute;
  int limitKBps;

  BandwidthRule({this.days = const [], this.startMinute = 0, this.endMinute = 0, this.limitKBps = 0});

  factory BandwidthRule.fromJson(Map<String, dynamic> json) => _$BandwidthRuleFromJson(json);

  Map<String, dynamic> toJson() => _$BandwidthRuleToJson(this);
}

/// Global download rate limit. A matching schedule rule wins over the
/// manual limit; otherwise the manual limit applies. 0 = unlimited.
@JsonSerializable(explicitToJson: true)
class BandwidthConfig {
  int manualLimitKBps;
  bool scheduleEnabled;
  List<BandwidthRule> rules;

  BandwidthConfig({this.manualLimitKBps = 0, this.scheduleEnabled = false, this.rules = const []});

  factory BandwidthConfig.fromJson(Map<String, dynamic>? json) =>
      json == null ? BandwidthConfig() : _$BandwidthConfigFromJson(json);

  Map<String, dynamic> toJson() => _$BandwidthConfigToJson(this);
}
