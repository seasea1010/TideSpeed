import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../api/model/downloader_config.dart';
import '../../../app/application/app_runtime_controller.dart';
import '../../../core/capabilities/app_capabilities.dart';

final settingsControllerProvider = AsyncNotifierProvider.autoDispose<SettingsController, SettingsState>(
  SettingsController.new,
);

class SettingsState {
  const SettingsState({required this.config, this.saving = false});

  final DownloaderConfig config;
  final bool saving;

  SettingsState copyWith({DownloaderConfig? config, bool? saving}) {
    return SettingsState(config: config ?? this.config, saving: saving ?? this.saving);
  }
}

class SettingsSaveResult {
  const SettingsSaveResult({required this.btRestartRequired});

  final bool btRestartRequired;
}

class SettingsController extends AsyncNotifier<SettingsState> {
  Future<void> _saveTail = Future<void>.value();
  int _saveRevision = 0;

  @override
  Future<SettingsState> build() async {
    await ref.read(appRuntimeControllerProvider.future);
    final config = await ref.read(gopeedServiceProvider).getConfig();
    return SettingsState(config: config);
  }

  Future<void> reload({bool showLoading = true}) async {
    if (showLoading) state = const AsyncValue.loading();
    try {
      final config = await ref.read(gopeedServiceProvider).getConfig();
      if (!ref.mounted) return;
      state = AsyncValue.data(SettingsState(config: config));
    } catch (error, stackTrace) {
      // Surface the failure instead of leaving the page on a spinner forever.
      if (ref.mounted) state = AsyncValue.error(error, stackTrace);
      rethrow;
    }
  }

  Future<SettingsSaveResult> save(DownloaderConfig config) {
    final snapshot = DownloaderConfig.fromJson(config.toJson());
    final revision = ++_saveRevision;
    state = AsyncValue.data(SettingsState(config: config, saving: true));
    final keepAlive = ref.keepAlive();
    final result = _saveTail.then((_) => _save(snapshot, revision)).whenComplete(keepAlive.close);
    // A failed save must not prevent subsequent edits or retries from running.
    _saveTail = result.then((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<SettingsSaveResult> _save(DownloaderConfig config, int revision) async {
    try {
      final service = ref.read(gopeedServiceProvider);
      final latest = await service.getConfig();
      final previousBt = (
        latest.protocolConfig.bt.listenPort,
        latest.protocolConfig.bt.disableDht,
        latest.protocolConfig.bt.disablePex,
      );
      config.extra
        ..windowState = latest.extra.windowState
        ..bookmarks = latest.extra.bookmarks
        ..createHistory = latest.extra.createHistory
        ..lastDeleteTaskKeep = latest.extra.lastDeleteTaskKeep
        ..runAsMenubarApp = latest.extra.runAsMenubarApp
        // Keep the generated client ID while opted in; an explicit opt-out
        // clears it and must not be undone by this preservation.
        ..deviceId = config.extra.analyticsEnabled ? latest.extra.deviceId : config.extra.deviceId;
      // The API server section saves through its own draft, and the tracker
      // state is backend-owned: a settings snapshot taken before either
      // changed must not roll them back (lost update), least of all the
      // API token.
      config.api = latest.api;
      config.protocolConfig.bt.state = latest.protocolConfig.bt.state;
      // The backend preserves protocol-owned results and validates the whole PUT.
      await service.putConfig(config);
      final saved = await service.getConfig();
      if (ref.mounted) {
        ref.read(appRuntimeControllerProvider.notifier).replaceDownloaderConfig(saved);
        if (revision == _saveRevision) state = AsyncValue.data(SettingsState(config: saved));
      }
      final savedBt = (
        saved.protocolConfig.bt.listenPort,
        saved.protocolConfig.bt.disableDht,
        saved.protocolConfig.bt.disablePex,
      );
      return SettingsSaveResult(btRestartRequired: previousBt != savedBt);
    } finally {
      if (ref.mounted && revision == _saveRevision && state.value?.saving == true) {
        state = AsyncValue.data(state.requireValue.copyWith(saving: false));
      }
    }
  }

  Future<void> testWebhook(String url) async {
    await ref.read(gopeedServiceProvider).testWebhook(url);
  }
}
