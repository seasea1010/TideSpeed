import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_handler/share_handler.dart';
import 'package:window_manager/window_manager.dart';

import '../../api/model/create_task.dart';
import '../../api/model/install_extension.dart';
import '../../api/model/request.dart';
import '../../core/entry/app_startup_options.dart';
import '../../core/utils/content_uri_resolver.dart';
import '../../features/extensions/application/pending_extension_install.dart';
import '../../util/log_util.dart';
import '../../util/util.dart';
import '../router/app_router.dart';
import 'app_runtime_controller.dart';

final appDeepLinkControllerProvider = AsyncNotifierProvider<AppDeepLinkController, AppDeepLinkState>(
  AppDeepLinkController.new,
);

class AppDeepLinkState {
  const AppDeepLinkState({this.started = false});

  final bool started;
}

class AppDeepLinkController extends AsyncNotifier<AppDeepLinkState> {
  StreamSubscription<Uri>? _subscription;
  StreamSubscription<SharedMedia>? _sharedMediaSubscription;
  bool _started = false;

  @override
  Future<AppDeepLinkState> build() async {
    if (_started || kIsWeb) {
      return AppDeepLinkState(started: _started);
    }
    // Deep-link handling depends on the runtime being ready, but it must not
    // rebuild whenever runtime settings change. A rebuild disposes the active
    // platform subscriptions while `_started` remains true, leaving Android
    // unable to receive later browser takeover intents (for example after the
    // API server is started or stopped from Settings).
    await ref.read(appRuntimeControllerProvider.future);
    _started = true;
    final appLinks = AppLinks();
    // The stream delivers the cold-start link to its first listener as well
    // as later links, so the initial link must not be read again through
    // getInitialLink(), that would handle it twice (for example two create
    // task windows and duplicate tasks for one magnet link).
    _subscription = appLinks.uriLinkStream.listen(
      (uri) {
        unawaited(_guarded(() => _handleUri(uri)));
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint(redactLogText('Deep link stream error: $error\n$stackTrace'));
      },
    );
    if (Util.isMobile()) {
      final shareHandler = ShareHandlerPlatform.instance;
      _sharedMediaSubscription = shareHandler.sharedMediaStream.listen(
        (media) {
          unawaited(_guarded(() => _handleSharedMedia(media, ignoreContentUri: true)));
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint(redactLogText('Shared media stream error: $error\n$stackTrace'));
        },
      );
      try {
        final media = await shareHandler.getInitialSharedMedia();
        if (media != null) {
          await _handleSharedMedia(media);
        }
      } catch (error, stackTrace) {
        debugPrint(redactLogText('Initial shared media error: $error\n$stackTrace'));
      }
    }
    ref.onDispose(() {
      _subscription?.cancel();
      _sharedMediaSubscription?.cancel();
    });
    return const AppDeepLinkState(started: true);
  }

  Future<void> _handleSharedMedia(SharedMedia media, {bool ignoreContentUri = false}) async {
    final uri = sharedMediaUri(media);
    if (uri == null || (ignoreContentUri && uri.scheme == 'content')) return;
    await _handleUri(uri);
  }

  Future<void> _handleUri(Uri uri) async {
    if (uri.scheme == 'tidespeed' || uri.scheme == 'gopeed') {
      await _handleGopeedUri(uri);
      return;
    }
    final createTask = CreateTask(req: Request(url: await _uriToTaskUrl(uri)));
    await _openCreate(createTask);
  }

  Future<void> _handleGopeedUri(Uri uri) async {
    if (isSilentGopeedWakeUri(uri)) {
      return;
    }
    final route = gopeedDeepLinkRoute(uri);
    if (route == '/create') {
      final params = uri.queryParameters['params'];
      if (params?.isNotEmpty == true) {
        await _openCreate(CreateTask.fromJson(_decodeParams(params!)));
        return;
      }
      await _openCreate(null);
      return;
    }

    if (route == '/extension') {
      final params = uri.queryParameters['params'];
      if (params?.isNotEmpty == true) {
        final install = InstallExtension.fromJson(_decodeParams(params!));
        // A deep link must never enable developer mode: only the user can
        // turn that on inside the app. Installation itself also waits for
        // the user to confirm in the extensions page.
        ref.read(pendingExtensionInstallProvider.notifier).set(InstallExtension(url: install.url));
      }
      await _go('/extensions');
      return;
    }

    await _go('/');
  }

  Future<void> _openCreate(CreateTask? createTask) => AppRouter.openCreateTask(createTask: createTask);

  Future<void> _go(String route) async {
    if (Util.isDesktop()) {
      await windowManager.show();
      await windowManager.focus();
    }
    final context = AppRouter.rootNavigatorKey.currentContext;
    if (context != null && context.mounted) {
      context.go(route);
    }
  }

  /// Runs a deep-link handler so malformed links (bad base64, non-object
  /// JSON, unsupported schemes) are logged instead of surfacing as uncaught
  /// async errors that silently kill the link.
  Future<void> _guarded(Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stackTrace) {
      debugPrint(redactLogText('Ignoring malformed deep link: $error\n$stackTrace'));
    }
  }

  Map<String, dynamic> _decodeParams(String params) {
    final safeParams = params.replaceAll('"', '').replaceAll(' ', '+');
    final paramsJson = utf8.decode(base64Decode(base64.normalize(safeParams)));
    final decoded = jsonDecode(paramsJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Deep link params must be a JSON object');
    }
    return decoded;
  }

  Future<String> _uriToTaskUrl(Uri uri) async {
    if (uri.scheme == 'magnet' || uri.scheme == 'http' || uri.scheme == 'https') {
      return uri.toString();
    }
    if (uri.scheme == 'file') {
      return Util.isWindows() ? Uri.decodeFull(uri.path.substring(1)) : uri.path;
    }
    if (uri.scheme == 'content' && Util.isAndroid()) {
      return ContentUriResolver.copyToCache(uri);
    }
    throw ArgumentError.value(uri, 'uri', 'Unsupported task URI scheme');
  }
}

/// Picks the actionable URI from content received through the platform share UI.
///
/// File attachments take precedence over an optional text caption. Both the
/// Android and iOS share-handler implementations expose attachments as local
/// paths that are ready for the app to read.
Uri? sharedMediaUri(SharedMedia media) {
  final attachments = media.attachments;
  if (attachments != null) {
    for (final attachment in attachments) {
      final path = attachment?.path.trim();
      if (path != null && path.isNotEmpty) return Uri.file(path);
    }
  }

  final content = media.content?.trim();
  if (content == null || content.isEmpty) return null;
  return Uri.tryParse(content);
}

/// Tidespeed links use `tidespeed:///create`, where the action is the URI
/// path. The legacy `gopeed:///` form is still accepted for compatibility.
/// Do not interpret the URI host as an action: the host-style
/// `tidespeed://create` form is intentionally unsupported.
String gopeedDeepLinkRoute(Uri uri) {
  return uri.path;
}
