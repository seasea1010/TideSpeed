import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../api/model/create_task.dart';
import '../../../../api/model/request.dart';
import '../../../../app/router/app_router.dart';
import '../../../../core/security/secure_storage.dart';
import '../../../../core/utils/breakpoints.dart';
import '../../../../core/window/app_window_chrome.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/theme/app_design_tokens.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/app_tooltip.dart';
import '../../../home/presentation/widgets/primary_rail.dart';

/// Whether the built-in browser can run on this platform.
///
/// Windows is intentionally excluded: the flutter_inappwebview Windows
/// plugin crashes deterministically on some machines during webview
/// creation (MSVCP140 access violation, upstream
/// flutter-inappwebview#2752/#2840), so the fork strips its platform
/// registration and the Windows webview runtime is disabled app-wide
/// (see pubspec.yaml and WebViewRpcService.supported). Creating an
/// InAppWebView on Windows therefore never initializes and leaves a
/// blank, frozen page. Until upstream fixes the crash, Windows gets
/// the unsupported fallback (external browser + URL task creation).
bool get browserPageSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

class BrowserPage extends ConsumerStatefulWidget {
  const BrowserPage({super.key});

  @override
  ConsumerState<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends ConsumerState<BrowserPage> {
  static const _profileId = 'tidespeed-browser';
  static const _homeUrl = 'https://github.com/';
  static String? _lastUrl;

  final _addressController = TextEditingController();
  InAppWebViewController? _controller;
  double _progress = 0;
  bool _canGoBack = false;
  bool _canGoForward = false;
  bool _handlingDownload = false;
  bool _webViewCreated = false;
  String? _webViewError;
  int _webViewGeneration = 0;
  Timer? _initWatchdog;

  @override
  void initState() {
    super.initState();
    _addressController.text = _lastUrl ?? _homeUrl;
    unawaited(_restoreLastUrl());
    _armInitWatchdog();
  }

  @override
  void dispose() {
    _initWatchdog?.cancel();
    _addressController.dispose();
    super.dispose();
  }

  /// If the platform webview never reports creation (missing runtime,
  /// unregistered plugin, native hang), surface an error with retry
  /// instead of leaving a blank page forever.
  void _armInitWatchdog() {
    _initWatchdog?.cancel();
    if (!browserPageSupported) return;
    _initWatchdog = Timer(const Duration(seconds: 10), () {
      if (!mounted || _webViewCreated) return;
      setState(() => _webViewError = 'timeout');
      showAppToast(context, context.l10n.browserInitTimeout, type: AppToastType.error);
    });
  }

  void _retryWebView() {
    setState(() {
      _webViewError = null;
      _webViewCreated = false;
      _controller = null;
      _progress = 0;
      _webViewGeneration++;
    });
    _armInitWatchdog();
  }

  Future<File> _lastUrlFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/browser_last_url.txt');
  }

  Future<File> _lastUrlEncryptedFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/browser_last_url.enc');
  }

  Future<void> _restoreLastUrl() async {
    if (_lastUrl != null) return;
    try {
      String? url;
      // Windows: state the app saves itself is encrypted with a TPM-held
      // key (DPAPI fallback). WebView2's cookie store is separate and is
      // already encrypted by the OS with DPAPI; the app cannot change it.
      final encrypted = await _lastUrlEncryptedFile();
      if (await encrypted.exists()) {
        url = await SecureStorage.decrypt((await encrypted.readAsString()).trim());
      }
      if (url == null || url.isEmpty) {
        // Legacy plaintext file (also the non-Windows format).
        final file = await _lastUrlFile();
        if (await file.exists()) url = (await file.readAsString()).trim();
      }
      if (url != null && url.isNotEmpty && mounted && _controller == null) {
        _lastUrl = url;
        _addressController.text = url;
        setState(() {});
      }
    } catch (_) {
      // Last URL is a convenience only.
    }
  }

  void _rememberUrl(String url) {
    if (url.isEmpty || url == 'about:blank') return;
    _lastUrl = url;
    unawaited(() async {
      try {
        final encrypted = await SecureStorage.encrypt(url);
        if (encrypted != null) {
          final file = await _lastUrlEncryptedFile();
          await file.writeAsString(encrypted);
          // Remove any legacy plaintext copy.
          final legacy = await _lastUrlFile();
          if (await legacy.exists()) await legacy.delete();
        } else {
          final file = await _lastUrlFile();
          await file.writeAsString(url);
        }
      } catch (_) {}
    }());
  }

  String _normalizeInput(String input) {
    final text = input.trim();
    if (text.isEmpty) return _homeUrl;
    final uri = Uri.tryParse(text);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty) {
      return text;
    }
    // Looks like a domain (contains a dot, no spaces).
    if (!text.contains(' ') && text.contains('.')) {
      return 'https://$text';
    }
    return 'https://www.google.com/search?q=${Uri.encodeQueryComponent(text)}';
  }

  Future<void> _navigate(String input) async {
    final url = _normalizeInput(input);
    _addressController.text = url;
    if (!browserPageSupported) {
      await _openExternal(url);
      return;
    }
    try {
      await _controller?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
    } catch (error) {
      if (mounted) showAppToast(context, error.toString(), type: AppToastType.error);
    }
  }

  Future<void> _openExternal(String url) async {
    try {
      final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        showAppToast(context, context.l10n.browserLoadError, type: AppToastType.error);
      }
    } catch (error) {
      if (mounted) showAppToast(context, error.toString(), type: AppToastType.error);
    }
  }

  Future<void> _refreshNavState() async {
    final controller = _controller;
    if (controller == null || !mounted) return;
    final back = await controller.canGoBack();
    final forward = await controller.canGoForward();
    if (!mounted) return;
    setState(() {
      _canGoBack = back;
      _canGoForward = forward;
    });
  }

  /// Turns a WebView download into a Tidespeed task, carrying cookies,
  /// user agent and referer so signed-in downloads (e.g. GitHub Actions
  /// artifacts) work.
  Future<void> _handleDownload(String url, {String? userAgent, String? suggestedFilename}) async {
    if (_handlingDownload || url.isEmpty) return;
    _handlingDownload = true;
    try {
      final headers = <String, String>{};
      try {
        final cookies = await CookieManager.instance().getCookies(url: WebUri(url));
        if (cookies.isNotEmpty) {
          headers['Cookie'] = cookies.map((c) => '${c.name}=${c.value}').join('; ');
        }
      } catch (_) {}
      final ua = userAgent ?? await _controller?.evaluateJavascript(source: 'navigator.userAgent') as String?;
      if (ua != null && ua.isNotEmpty) headers['User-Agent'] = ua;
      final current = await _controller?.getUrl();
      if (current != null) headers['Referer'] = current.toString();

      final createTask = CreateTask(
        req: Request(
          url: url,
          extra: ReqExtraHttp(header: headers).toJson(),
          labels: const {Request.browserCaptureLabel: 'webview'},
        ),
      );
      await AppRouter.openCreateTask(createTask: createTask);
    } catch (error) {
      if (mounted) showAppToast(context, error.toString(), type: AppToastType.error);
    } finally {
      _handlingDownload = false;
    }
  }

  bool _isDownloadLink(Uri uri) {
    // GitHub Actions artifact and release asset downloads redirect to a
    // signed URL; intercept before navigation so they become tasks even
    // where onDownloadStartRequest does not fire (Windows WebView2).
    if (uri.host == 'github.com') {
      if (RegExp(r'^/[^/]+/[^/]+/actions/runs/\d+/artifacts/\d+$').hasMatch(uri.path)) return true;
      if (RegExp(r'^/[^/]+/[^/]+/releases/download/').hasMatch(uri.path)) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isDesktop = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;

    final content = Column(
      children: [
        _buildToolbar(context, palette),
        if (_progress > 0 && _progress < 1)
          LinearProgressIndicator(value: _progress, minHeight: 2, color: palette.brand, backgroundColor: palette.border)
        else
          const SizedBox(height: 2),
        Expanded(child: browserPageSupported ? _buildWebView() : _buildUnsupported(context, palette)),
      ],
    );

    final body = ColoredBox(
      color: palette.bg,
      child: Row(
        children: [
          if (isDesktop) const PrimaryRail(activeSection: RailSection.browser),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                top: isDesktop && AppWindowChrome.reservesHeaderInset ? AppDesignTokens.windowHeaderHeight : 0,
              ),
              child: content,
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: palette.bg,
      child: isDesktop
          ? body
          : Column(
              children: [
                Expanded(child: SafeArea(bottom: false, child: body)),
                const PrimaryBottomNavigation(activeSection: RailSection.browser),
              ],
            ),
    );
  }

  Widget _buildToolbar(BuildContext context, AppPalette palette) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: palette.sideBg,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          _toolbarButton(
            context,
            icon: Icons.arrow_back_rounded,
            label: context.l10n.browserBack,
            enabled: _canGoBack,
            onPressed: () => _controller?.goBack(),
          ),
          _toolbarButton(
            context,
            icon: Icons.arrow_forward_rounded,
            label: context.l10n.browserForward,
            enabled: _canGoForward,
            onPressed: () => _controller?.goForward(),
          ),
          _toolbarButton(
            context,
            icon: Icons.refresh_rounded,
            label: context.l10n.browserReload,
            enabled: true,
            onPressed: () => _controller?.reload(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AppTextField(
              key: const ValueKey('browser-address-field'),
              controller: _addressController,
              placeholder: Text(context.l10n.browserAddressHint),
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.go,
              onSubmitted: _navigate,
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolbarButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    final palette = AppPalette.of(context);
    return AppTooltip(
      message: label,
      child: GhostButton(
        density: ButtonDensity.icon,
        onPressed: enabled ? onPressed : null,
        child: Icon(icon, size: 18, color: enabled ? palette.textPrimary : palette.textMuted),
      ),
    );
  }

  Widget _buildUnsupported(BuildContext context, AppPalette palette) {
    final isWindows = !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.language_rounded, size: 40, color: palette.textMuted),
              const SizedBox(height: 16),
              Text(
                isWindows ? context.l10n.browserUnsupportedWindows : context.l10n.browserUnsupported,
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.textMuted, height: 1.5),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  PrimaryButton(
                    onPressed: () => unawaited(_openExternal(_normalizeInput(_addressController.text))),
                    child: Text(context.l10n.browserOpenExternal),
                  ),
                  OutlineButton(
                    onPressed: () => unawaited(_handleDownload(_normalizeInput(_addressController.text))),
                    child: Text(context.l10n.browserCreateFromUrl),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWebViewError(BuildContext context, AppPalette palette) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, size: 40, color: palette.textMuted),
            const SizedBox(height: 16),
            Text(context.l10n.browserInitTimeout, textAlign: TextAlign.center, style: TextStyle(color: palette.textMuted)),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                PrimaryButton(onPressed: _retryWebView, child: Text(context.l10n.browserRetry)),
                OutlineButton(
                  onPressed: () => unawaited(_openExternal(_normalizeInput(_addressController.text))),
                  child: Text(context.l10n.browserOpenExternal),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWebView() {
    if (_webViewError != null) {
      return _buildWebViewError(context, AppPalette.of(context));
    }
    return InAppWebView(
      key: ValueKey('tidespeed-browser-webview-$_webViewGeneration'),
      initialUrlRequest: URLRequest(url: WebUri(_lastUrl ?? _homeUrl)),
      initialSettings: InAppWebViewSettings(
        // Dedicated persistent profile: cookies and login state survive
        // restarts, separate from extension WebViews.
        profileId: _profileId,
        javaScriptEnabled: true,
        useShouldOverrideUrlLoading: true,
        mediaPlaybackRequiresUserGesture: false,
      ),
      onWebViewCreated: (controller) {
        _controller = controller;
        _webViewCreated = true;
        _initWatchdog?.cancel();
      },
      onReceivedError: (controller, request, error) {
        if (request.isForMainFrame != true || !mounted) return;
        setState(() => _progress = 1);
        showAppToast(
          context,
          '${context.l10n.browserLoadError}: ${error.description}',
          type: AppToastType.error,
        );
      },
      onReceivedHttpError: (controller, request, errorResponse) {
        if (request.isForMainFrame != true || !mounted) return;
        final status = errorResponse.statusCode;
        if (status != null && status >= 400) {
          showAppToast(context, '${context.l10n.browserLoadError} (HTTP $status)', type: AppToastType.error);
        }
      },
      onLoadStart: (controller, url) {
        if (url != null && mounted) {
          _addressController.text = url.toString();
          setState(() => _progress = 0.1);
        }
      },
      onProgressChanged: (controller, progress) {
        if (mounted) setState(() => _progress = progress / 100);
      },
      onLoadStop: (controller, url) async {
        if (url != null) {
          _addressController.text = url.toString();
          _rememberUrl(url.toString());
        }
        if (mounted) setState(() => _progress = 1);
        await _refreshNavState();
      },
      onUpdateVisitedHistory: (controller, url, isReload) {
        if (url != null) {
          _addressController.text = url.toString();
          _rememberUrl(url.toString());
        }
        unawaited(_refreshNavState());
      },
      shouldOverrideUrlLoading: (controller, navigationAction) async {
        final uri = navigationAction.request.url;
        if (uri != null && _isDownloadLink(uri)) {
          unawaited(_handleDownload(uri.toString()));
          return NavigationActionPolicy.CANCEL;
        }
        return NavigationActionPolicy.ALLOW;
      },
      onDownloadStartRequest: (controller, downloadStartRequest) async {
        await _handleDownload(
          downloadStartRequest.url.toString(),
          userAgent: downloadStartRequest.userAgent,
          suggestedFilename: downloadStartRequest.suggestedFilename,
        );
      },
      onCreateWindow: (controller, createWindowAction) async {
        final url = createWindowAction.request.url;
        if (url != null) {
          await controller.loadUrl(urlRequest: URLRequest(url: url));
        }
        return true;
      },
    );
  }
}
