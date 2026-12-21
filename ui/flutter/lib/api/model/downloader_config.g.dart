// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'downloader_config.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DownloaderConfig _$DownloaderConfigFromJson(Map<String, dynamic> json) =>
    DownloaderConfig(
        downloadDir: json['downloadDir'] as String? ?? '',
        maxRunning: (json['maxRunning'] as num?)?.toInt() ?? 0,
        autoStartTasks: json['autoStartTasks'] as bool? ?? false,
        autoDeleteMissingFileTasks:
            json['autoDeleteMissingFileTasks'] as bool? ?? false,
        categories:
            (json['categories'] as List<dynamic>?)
                ?.map(
                  (e) => DownloadCategory.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            const [],
        autoCategorize: json['autoCategorize'] as bool? ?? false,
        rules:
            (json['rules'] as List<dynamic>?)
                ?.map((e) => DownloadRule.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      )
      ..protocolConfig = ProtocolConfig.fromJson(
        json['protocolConfig'] as Map<String, dynamic>?,
      )
      ..extra = ExtraConfig.fromJson(json['extra'] as Map<String, dynamic>?)
      ..githubMirror = GithubMirrorConfig.fromJson(
        json['githubMirror'] as Map<String, dynamic>?,
      )
      ..proxy = ProxyConfig.fromJson(json['proxy'] as Map<String, dynamic>)
      ..webhook = WebhookConfig.fromJson(
        json['webhook'] as Map<String, dynamic>?,
      )
      ..script = ScriptConfig.fromJson(json['script'] as Map<String, dynamic>?)
      ..autoTorrent = AutoTorrentConfig.fromJson(
        json['autoTorrent'] as Map<String, dynamic>?,
      )
      ..archive = ArchiveConfig.fromJson(
        json['archive'] as Map<String, dynamic>?,
      )
      ..postDownload = PostDownloadConfig.fromJson(
        json['postDownload'] as Map<String, dynamic>?,
      )
      ..bandwidth = BandwidthConfig.fromJson(
        json['bandwidth'] as Map<String, dynamic>?,
      )
      ..virusTotal = VirusTotalConfig.fromJson(
        json['virusTotal'] as Map<String, dynamic>?,
      )
      ..api = ApiServerConfig.fromJson(json['api'] as Map<String, dynamic>?);

Map<String, dynamic> _$DownloaderConfigToJson(DownloaderConfig instance) =>
    <String, dynamic>{
      'downloadDir': instance.downloadDir,
      'maxRunning': instance.maxRunning,
      'protocolConfig': instance.protocolConfig.toJson(),
      'extra': instance.extra.toJson(),
      'githubMirror': instance.githubMirror.toJson(),
      'proxy': instance.proxy.toJson(),
      'webhook': instance.webhook.toJson(),
      'script': instance.script.toJson(),
      'autoTorrent': instance.autoTorrent.toJson(),
      'archive': instance.archive.toJson(),
      'postDownload': instance.postDownload.toJson(),
      'bandwidth': instance.bandwidth.toJson(),
      'virusTotal': instance.virusTotal.toJson(),
      'api': instance.api.toJson(),
      'autoStartTasks': instance.autoStartTasks,
      'autoDeleteMissingFileTasks': instance.autoDeleteMissingFileTasks,
      'categories': instance.categories.map((e) => e.toJson()).toList(),
      'autoCategorize': instance.autoCategorize,
      'rules': instance.rules.map((e) => e.toJson()).toList(),
    };

ApiServerConfig _$ApiServerConfigFromJson(Map<String, dynamic> json) =>
    ApiServerConfig(
      enable: json['enable'] as bool? ?? false,
      network: json['network'] as String? ?? 'tcp',
      address: json['address'] as String? ?? '127.0.0.1:9999',
      token: json['token'] as String? ?? '',
    );

Map<String, dynamic> _$ApiServerConfigToJson(ApiServerConfig instance) =>
    <String, dynamic>{
      'enable': instance.enable,
      'network': instance.network,
      'address': instance.address,
      'token': instance.token,
    };

ProtocolConfig _$ProtocolConfigFromJson(Map<String, dynamic> json) =>
    ProtocolConfig()
      ..http = HttpConfig.fromJson(json['http'] as Map<String, dynamic>)
      ..bt = BtConfig.fromJson(json['bt'] as Map<String, dynamic>)
      ..ed2k = Ed2kConfig.fromJson(json['ed2k'] as Map<String, dynamic>)
      ..hls = HlsConfig.fromJson(json['hls'] as Map<String, dynamic>)
      ..ftp = _ftpConfigFromJson(json['ftp'] as Map<String, dynamic>?);

Map<String, dynamic> _$ProtocolConfigToJson(ProtocolConfig instance) =>
    <String, dynamic>{
      'http': instance.http.toJson(),
      'bt': instance.bt.toJson(),
      'ed2k': instance.ed2k.toJson(),
      'hls': instance.hls.toJson(),
      'ftp': instance.ftp.toJson(),
    };

HlsConfig _$HlsConfigFromJson(Map<String, dynamic> json) => HlsConfig(
  segmentConnections: (json['segmentConnections'] as num?)?.toInt() ?? 0,
  maxRetries: (json['maxRetries'] as num?)?.toInt() ?? 0,
  timeoutSeconds: (json['timeoutSeconds'] as num?)?.toInt() ?? 0,
  prefetchContentLength: json['prefetchContentLength'] as bool? ?? false,
);

Map<String, dynamic> _$HlsConfigToJson(HlsConfig instance) => <String, dynamic>{
  'segmentConnections': instance.segmentConnections,
  'maxRetries': instance.maxRetries,
  'timeoutSeconds': instance.timeoutSeconds,
  'prefetchContentLength': instance.prefetchContentLength,
};

FtpConfig _$FtpConfigFromJson(Map<String, dynamic> json) =>
    FtpConfig(connections: (json['connections'] as num?)?.toInt() ?? 0);

Map<String, dynamic> _$FtpConfigToJson(FtpConfig instance) => <String, dynamic>{
  'connections': instance.connections,
};

HttpConfig _$HttpConfigFromJson(Map<String, dynamic> json) => HttpConfig(
  userAgent: json['userAgent'] as String? ?? '',
  connections: (json['connections'] as num?)?.toInt() ?? 0,
  useServerCtime: json['useServerCtime'] as bool? ?? false,
  maxRetries:
      (json['maxRetries'] as num?)?.toInt() ?? HttpConfig.defaultMaxRetries,
);

Map<String, dynamic> _$HttpConfigToJson(HttpConfig instance) =>
    <String, dynamic>{
      'userAgent': instance.userAgent,
      'connections': instance.connections,
      'useServerCtime': instance.useServerCtime,
      'maxRetries': instance.maxRetries,
    };

TrackerSubscriptionStatus _$TrackerSubscriptionStatusFromJson(
  Map<String, dynamic> json,
) => TrackerSubscriptionStatus(
  success: json['success'] as bool,
  trackerCount: (json['trackerCount'] as num).toInt(),
  lastFetchTime: DateTime.parse(json['lastFetchTime'] as String),
);

Map<String, dynamic> _$TrackerSubscriptionStatusToJson(
  TrackerSubscriptionStatus instance,
) => <String, dynamic>{
  'success': instance.success,
  'trackerCount': instance.trackerCount,
  'lastFetchTime': instance.lastFetchTime.toIso8601String(),
};

BtState _$BtStateFromJson(Map<String, dynamic> json) => BtState(
  trackerSources:
      (json['trackerSources'] as Map<String, dynamic>?)?.map(
        (k, e) =>
            MapEntry(k, (e as List<dynamic>).map((e) => e as String).toList()),
      ) ??
      const {},
  trackerSubscriptionStatuses:
      (json['trackerSubscriptionStatuses'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(
          k,
          TrackerSubscriptionStatus.fromJson(e as Map<String, dynamic>),
        ),
      ) ??
      const {},
  lastTrackerUpdateTime: _trackerUpdateTimeFromJson(
    json['lastTrackerUpdateTime'] as String?,
  ),
);

Map<String, dynamic> _$BtStateToJson(BtState instance) => <String, dynamic>{
  'trackerSources': instance.trackerSources,
  'trackerSubscriptionStatuses': instance.trackerSubscriptionStatuses.map(
    (k, e) => MapEntry(k, e.toJson()),
  ),
  'lastTrackerUpdateTime': ?instance.lastTrackerUpdateTime?.toIso8601String(),
};

BtConfig _$BtConfigFromJson(Map<String, dynamic> json) => BtConfig(
  trackerSubscribeUrls:
      (json['trackerSubscribeUrls'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  autoUpdateTrackers: json['autoUpdateTrackers'] as bool? ?? true,
  customTrackers:
      (json['customTrackers'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  listenPort: (json['listenPort'] as num?)?.toInt() ?? 0,
  seedKeep: json['seedKeep'] as bool? ?? false,
  seedRatio: (json['seedRatio'] as num?)?.toDouble() ?? 0,
  seedTime: (json['seedTime'] as num?)?.toInt() ?? 0,
  disableDht: json['disableDht'] as bool? ?? false,
  disablePex: json['disablePex'] as bool? ?? false,
)..state = BtState.fromJson(json['state'] as Map<String, dynamic>?);

Map<String, dynamic> _$BtConfigToJson(BtConfig instance) => <String, dynamic>{
  'state': instance.state.toJson(),
  'trackerSubscribeUrls': instance.trackerSubscribeUrls,
  'autoUpdateTrackers': instance.autoUpdateTrackers,
  'customTrackers': instance.customTrackers,
  'listenPort': instance.listenPort,
  'seedKeep': instance.seedKeep,
  'seedRatio': instance.seedRatio,
  'seedTime': instance.seedTime,
  'disableDht': instance.disableDht,
  'disablePex': instance.disablePex,
};

Ed2kConfig _$Ed2kConfigFromJson(Map<String, dynamic> json) => Ed2kConfig(
  listenPort: (json['listenPort'] as num?)?.toInt() ?? 0,
  udpPort: (json['udpPort'] as num?)?.toInt() ?? 0,
  serverAddr: json['serverAddr'] as String? ?? '',
  serverMet: json['serverMet'] as String? ?? '',
  nodesDat: json['nodesDat'] as String? ?? '',
);

Map<String, dynamic> _$Ed2kConfigToJson(Ed2kConfig instance) =>
    <String, dynamic>{
      'listenPort': instance.listenPort,
      'udpPort': instance.udpPort,
      'serverAddr': instance.serverAddr,
      'serverMet': instance.serverMet,
      'nodesDat': instance.nodesDat,
    };

ExtraConfig _$ExtraConfigFromJson(Map<String, dynamic> json) => ExtraConfig(
  themeMode: json['themeMode'] as String? ?? '',
  themeColor: json['themeColor'] as String? ?? 'green',
  uiScalePercent: (json['uiScalePercent'] as num?)?.toInt() ?? 100,
  liquidGlass: json['liquidGlass'] as bool? ?? true,
  browserProfileEncryption:
      json['browserProfileEncryption'] as bool? ?? true,
  fontFamily: json['fontFamily'] as String? ?? '',
  fontSource: json['fontSource'] as String? ?? '',
  fontFile: json['fontFile'] as String? ?? '',
  fontLabel: json['fontLabel'] as String? ?? '',
  locale: json['locale'] as String? ?? '',
  lastDeleteTaskKeep: json['lastDeleteTaskKeep'] as bool? ?? true,
  defaultDirectDownload: json['defaultDirectDownload'] as bool? ?? false,
  defaultBtClient: json['defaultBtClient'] as bool? ?? true,
  notifyWhenNewVersion: json['notifyWhenNewVersion'] as bool? ?? true,
  desktopNotification: json['desktopNotification'] as bool? ?? true,
  showDownloadProgressWindow:
      json['showDownloadProgressWindow'] as bool? ?? true,
  backgroundLocationKeepAlive:
      json['backgroundLocationKeepAlive'] as bool? ?? false,
  backgroundContinuedProcessing:
      json['backgroundContinuedProcessing'] as bool? ?? false,
  windowState: json['windowState'] == null
      ? null
      : WindowStateConfig.fromJson(
          json['windowState'] as Map<String, dynamic>?,
        ),
  bookmarks:
      (json['bookmarks'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, e as String),
      ) ??
      const {},
  createHistory:
      (json['createHistory'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  runAsMenubarApp: json['runAsMenubarApp'] as bool? ?? false,
  startupWindowMode: $enumDecodeNullable(
    _$StartupWindowModeEnumMap,
    json['startupWindowMode'],
    unknownValue: StartupWindowMode.normal,
  ),
);

Map<String, dynamic> _$ExtraConfigToJson(
  ExtraConfig instance,
) => <String, dynamic>{
  'themeMode': instance.themeMode,
  'themeColor': instance.themeColor,
  'uiScalePercent': instance.uiScalePercent,
  'liquidGlass': instance.liquidGlass,
  'browserProfileEncryption': instance.browserProfileEncryption,
  'fontFamily': instance.fontFamily,
  'fontSource': instance.fontSource,
  'fontFile': instance.fontFile,
  'fontLabel': instance.fontLabel,
  'locale': instance.locale,
  'lastDeleteTaskKeep': instance.lastDeleteTaskKeep,
  'defaultDirectDownload': instance.defaultDirectDownload,
  'defaultBtClient': instance.defaultBtClient,
  'notifyWhenNewVersion': instance.notifyWhenNewVersion,
  'desktopNotification': instance.desktopNotification,
  'showDownloadProgressWindow': instance.showDownloadProgressWindow,
  'backgroundLocationKeepAlive': instance.backgroundLocationKeepAlive,
  'backgroundContinuedProcessing': instance.backgroundContinuedProcessing,
  'windowState': instance.windowState.toJson(),
  'bookmarks': instance.bookmarks,
  'createHistory': instance.createHistory,
  'runAsMenubarApp': instance.runAsMenubarApp,
  'startupWindowMode': ?_$StartupWindowModeEnumMap[instance.startupWindowMode],
};

const _$StartupWindowModeEnumMap = {
  StartupWindowMode.normal: 'normal',
  StartupWindowMode.minimized: 'minimized',
  StartupWindowMode.tray: 'tray',
};

WindowStateConfig _$WindowStateConfigFromJson(Map<String, dynamic> json) =>
    WindowStateConfig(
      isMaximized: json['isMaximized'] as bool? ?? false,
      width: (json['width'] as num?)?.toDouble(),
      height: (json['height'] as num?)?.toDouble(),
    );

Map<String, dynamic> _$WindowStateConfigToJson(WindowStateConfig instance) =>
    <String, dynamic>{
      'isMaximized': instance.isMaximized,
      'width': ?instance.width,
      'height': ?instance.height,
    };

DownloadCategory _$DownloadCategoryFromJson(Map<String, dynamic> json) =>
    DownloadCategory(
      name: json['name'] as String,
      path: json['path'] as String,
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
      nameKey: json['nameKey'] as String?,
      isDeleted: json['isDeleted'] as bool? ?? false,
      extensions:
          (json['extensions'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
    );

Map<String, dynamic> _$DownloadCategoryToJson(DownloadCategory instance) =>
    <String, dynamic>{
      'name': instance.name,
      'path': instance.path,
      'isBuiltIn': instance.isBuiltIn,
      'nameKey': ?instance.nameKey,
      'isDeleted': instance.isDeleted,
      'extensions': instance.extensions,
    };

WebhookConfig _$WebhookConfigFromJson(Map<String, dynamic> json) =>
    WebhookConfig(
      enable: json['enable'] as bool? ?? false,
      urls:
          (json['urls'] as List<dynamic>?)?.map((e) => e as String).toList() ??
          const [],
    );

Map<String, dynamic> _$WebhookConfigToJson(WebhookConfig instance) =>
    <String, dynamic>{'enable': instance.enable, 'urls': instance.urls};

ScriptConfig _$ScriptConfigFromJson(Map<String, dynamic> json) => ScriptConfig(
  enable: json['enable'] as bool? ?? false,
  paths:
      (json['paths'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
);

Map<String, dynamic> _$ScriptConfigToJson(ScriptConfig instance) =>
    <String, dynamic>{'enable': instance.enable, 'paths': instance.paths};

ProxyConfig _$ProxyConfigFromJson(Map<String, dynamic> json) => ProxyConfig(
  enable: json['enable'] as bool? ?? false,
  system: json['system'] as bool? ?? false,
  scheme: json['scheme'] as String? ?? '',
  host: json['host'] as String? ?? '',
  usr: json['usr'] as String? ?? '',
  pwd: json['pwd'] as String? ?? '',
);

Map<String, dynamic> _$ProxyConfigToJson(ProxyConfig instance) =>
    <String, dynamic>{
      'enable': instance.enable,
      'system': instance.system,
      'scheme': instance.scheme,
      'host': instance.host,
      'usr': instance.usr,
      'pwd': instance.pwd,
    };

GithubMirror _$GithubMirrorFromJson(Map<String, dynamic> json) => GithubMirror(
  type: $enumDecode(_$GithubMirrorTypeEnumMap, json['type']),
  url: json['url'] as String,
  isBuiltIn: json['isBuiltIn'] as bool? ?? false,
  isDeleted: json['isDeleted'] as bool? ?? false,
);

Map<String, dynamic> _$GithubMirrorToJson(GithubMirror instance) =>
    <String, dynamic>{
      'type': _$GithubMirrorTypeEnumMap[instance.type]!,
      'url': instance.url,
      'isBuiltIn': instance.isBuiltIn,
      'isDeleted': instance.isDeleted,
    };

const _$GithubMirrorTypeEnumMap = {
  GithubMirrorType.jsdelivr: 'jsdelivr',
  GithubMirrorType.ghProxy: 'ghProxy',
};

GithubMirrorConfig _$GithubMirrorConfigFromJson(Map<String, dynamic> json) =>
    GithubMirrorConfig(
      enabled: json['enabled'] as bool? ?? true,
      mirrors:
          (json['mirrors'] as List<dynamic>?)
              ?.map((e) => GithubMirror.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      autoSwitchSlow: json['autoSwitchSlow'] as bool? ?? true,
    );

Map<String, dynamic> _$GithubMirrorConfigToJson(GithubMirrorConfig instance) =>
    <String, dynamic>{
      'enabled': instance.enabled,
      'mirrors': instance.mirrors.map((e) => e.toJson()).toList(),
      'autoSwitchSlow': instance.autoSwitchSlow,
    };

AutoTorrentConfig _$AutoTorrentConfigFromJson(Map<String, dynamic> json) =>
    AutoTorrentConfig(
      enable: json['enable'] as bool? ?? false,
      deleteAfterDownload: json['deleteAfterDownload'] as bool? ?? false,
    );

Map<String, dynamic> _$AutoTorrentConfigToJson(AutoTorrentConfig instance) =>
    <String, dynamic>{
      'enable': instance.enable,
      'deleteAfterDownload': instance.deleteAfterDownload,
    };

VirusTotalConfig _$VirusTotalConfigFromJson(Map<String, dynamic> json) =>
    VirusTotalConfig(
      apiKey: json['apiKey'] as String? ?? '',
      autoLookup: json['autoLookup'] as bool? ?? false,
    );

Map<String, dynamic> _$VirusTotalConfigToJson(VirusTotalConfig instance) =>
    <String, dynamic>{
      'apiKey': instance.apiKey,
      'autoLookup': instance.autoLookup,
    };

ArchiveConfig _$ArchiveConfigFromJson(Map<String, dynamic> json) =>
    ArchiveConfig(
      autoExtract: json['autoExtract'] as bool? ?? true,
      deleteAfterExtract: json['deleteAfterExtract'] as bool? ?? true,
    );

Map<String, dynamic> _$ArchiveConfigToJson(ArchiveConfig instance) =>
    <String, dynamic>{
      'autoExtract': instance.autoExtract,
      'deleteAfterExtract': instance.deleteAfterExtract,
    };

DownloadRule _$DownloadRuleFromJson(Map<String, dynamic> json) => DownloadRule(
  id: json['id'] as String? ?? '',
  name: json['name'] as String? ?? '',
  enabled: json['enabled'] as bool? ?? true,
  extensions:
      (json['extensions'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  nameContains: json['nameContains'] as String? ?? '',
  host: json['host'] as String? ?? '',
  minSize: (json['minSize'] as num?)?.toInt() ?? 0,
  maxSize: (json['maxSize'] as num?)?.toInt() ?? 0,
  protocol: json['protocol'] as String? ?? '',
  action: json['action'] == null
      ? null
      : DownloadRuleAction.fromJson(json['action'] as Map<String, dynamic>?),
);

Map<String, dynamic> _$DownloadRuleToJson(DownloadRule instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'enabled': instance.enabled,
      'extensions': instance.extensions,
      'nameContains': instance.nameContains,
      'host': instance.host,
      'minSize': instance.minSize,
      'maxSize': instance.maxSize,
      'protocol': instance.protocol,
      'action': instance.action.toJson(),
    };

DownloadRuleAction _$DownloadRuleActionFromJson(Map<String, dynamic> json) =>
    DownloadRuleAction(
      path: json['path'] as String? ?? '',
      category: json['category'] as String? ?? '',
      connections: (json['connections'] as num?)?.toInt() ?? 0,
      startPaused: json['startPaused'] as bool? ?? false,
      labels:
          (json['labels'] as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, e as String),
          ) ??
          const {},
    );

Map<String, dynamic> _$DownloadRuleActionToJson(DownloadRuleAction instance) =>
    <String, dynamic>{
      'path': instance.path,
      'category': instance.category,
      'connections': instance.connections,
      'startPaused': instance.startPaused,
      'labels': instance.labels,
    };

PostDownloadConfig _$PostDownloadConfigFromJson(Map<String, dynamic> json) =>
    PostDownloadConfig(
      defenderScan: json['defenderScan'] as bool? ?? false,
      openFolder: json['openFolder'] as bool? ?? false,
      command: json['command'] as String? ?? '',
    );

Map<String, dynamic> _$PostDownloadConfigToJson(PostDownloadConfig instance) =>
    <String, dynamic>{
      'defenderScan': instance.defenderScan,
      'openFolder': instance.openFolder,
      'command': instance.command,
    };

BandwidthRule _$BandwidthRuleFromJson(Map<String, dynamic> json) =>
    BandwidthRule(
      days:
          (json['days'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      startMinute: (json['startMinute'] as num?)?.toInt() ?? 0,
      endMinute: (json['endMinute'] as num?)?.toInt() ?? 0,
      limitKBps: (json['limitKBps'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$BandwidthRuleToJson(BandwidthRule instance) =>
    <String, dynamic>{
      'days': instance.days,
      'startMinute': instance.startMinute,
      'endMinute': instance.endMinute,
      'limitKBps': instance.limitKBps,
    };

BandwidthConfig _$BandwidthConfigFromJson(Map<String, dynamic> json) =>
    BandwidthConfig(
      manualLimitKBps: (json['manualLimitKBps'] as num?)?.toInt() ?? 0,
      scheduleEnabled: json['scheduleEnabled'] as bool? ?? false,
      rules:
          (json['rules'] as List<dynamic>?)
              ?.map((e) => BandwidthRule.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );

Map<String, dynamic> _$BandwidthConfigToJson(BandwidthConfig instance) =>
    <String, dynamic>{
      'manualLimitKBps': instance.manualLimitKBps,
      'scheduleEnabled': instance.scheduleEnabled,
      'rules': instance.rules.map((e) => e.toJson()).toList(),
    };
