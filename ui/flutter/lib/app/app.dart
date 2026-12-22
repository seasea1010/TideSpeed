import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import '../core/entry/app_startup_options.dart';
import '../core/window/app_window_bootstrap.dart';
import '../core/window/app_window_frame.dart';
import '../core/window/app_window_appearance.dart';
import '../core/window/window_capability_transport.dart';
import '../l10n/l10n.dart';
import '../shared/theme/app_component_themes.dart';
import '../shared/theme/app_theme.dart';
import '../shared/theme/font_service.dart';
import '../shared/widgets/app_glass.dart';
import '../shared/widgets/native_liquid_glass.dart';
import '../shared/widgets/app_ui_scale.dart';
import 'application/app_appearance_controller.dart';
import 'application/app_runtime_controller.dart';
import 'rpc/webview_rpc_overlay.dart';
import 'rpc/webview_rpc_service.dart';
import 'router/app_router.dart';

class GopeedApp extends ConsumerStatefulWidget {
  const GopeedApp({super.key});

  @override
  ConsumerState<GopeedApp> createState() => _GopeedAppState();
}

class _GopeedAppState extends ConsumerState<GopeedApp> with WidgetsBindingObserver {
  late final GoRouter _router;
  String? _loadedFontKey;

  /// Genuine macOS 26 Liquid Glass available on this machine.
  bool _nativeGlassSupported = false;

  /// Last window-transparency state sent to the native side.
  bool? _windowGlassSent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = AppRouter.build();
    unawaited(
      NativeLiquidGlass.isSupported().then((supported) {
        if (mounted && supported != _nativeGlassSupported) {
          setState(() => _nativeGlassSupported = supported);
        }
      }),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appRuntimeControllerProvider, (_, next) {
      if (next.hasError &&
          !next.hasValue &&
          AppWindowBootstrap.appliesStartupWindowMode &&
          !ref.read(appStartupOptionsProvider).hidden) {
        unawaited(AppWindowBootstrap.showAfterStartupError());
      }
      final runtime = next.value;
      if (runtime != null) {
        ref.read(appAppearanceControllerProvider.notifier).initialize(runtime.downloaderConfig.extra);
      }
    });
    final runtime = ref.watch(appRuntimeControllerProvider).value;
    if (runtime != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(appAppearanceControllerProvider.notifier).initialize(runtime.downloaderConfig.extra);
      });
    }

    final appearance = ref.watch(appAppearanceControllerProvider);
    final themeColor = appearance.themeColor;
    final isLightTheme = appearance.resolveIsLight(WidgetsBinding.instance.platformDispatcher.platformBrightness);
    final themeMode = switch (appearance.themeMode) {
      AppThemeMode.system => shad.ThemeMode.system,
      AppThemeMode.light => shad.ThemeMode.light,
      AppThemeMode.dark => shad.ThemeMode.dark,
    };
    AppWindowCapabilityHost.instance.updateAppearance(
      AppWindowAppearance(
        themeMode: appearance.themeMode.key,
        themeColor: appearance.themeColor.key,
        locale: runtime?.downloaderConfig.extra.locale ?? '',
        uiScalePercent: appearance.uiScalePercent,
        fontFamily: appearance.fontFamily,
        fontSource: appearance.fontSource,
        fontFile: appearance.fontFile,
        fontLabel: appearance.fontLabel,
      ),
    );
    // Register a file/Google font with the engine, then rebuild so text
    // picks it up. System fonts need no loading.
    final fontKey = '${appearance.fontSource}:${appearance.fontFamily}:${appearance.fontFile}';
    if (_loadedFontKey != fontKey) {
      _loadedFontKey = fontKey;
      unawaited(
        FontService.instance
            .ensureLoaded(family: appearance.fontFamily, source: appearance.fontSource, file: appearance.fontFile)
            .then((_) {
              if (mounted) setState(() {});
            }),
      );
    }

    return shad.ShadcnApp.router(
      debugShowCheckedModeBanner: false,
      disableBrowserContextMenu: false,
      title: 'Tidespeed',
      theme: AppTheme.light(themeColor, appearance.fontFamily, appearance.liquidGlass),
      darkTheme: AppTheme.dark(themeColor, appearance.fontFamily, appearance.liquidGlass),
      materialTheme: isLightTheme
          ? AppTheme.materialLight(themeColor, appearance.fontFamily)
          : AppTheme.materialDark(themeColor, appearance.fontFamily),
      themeMode: themeMode,
      locale: supportedLocaleFromConfig(runtime?.downloaderConfig.extra.locale ?? ''),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        final content = AppComponentThemes(child: AppWindowFrame(child: child ?? const SizedBox.shrink()));
        final window = WebViewRpcService.instance.supported
            ? Overlay(
                initialEntries: [
                  OverlayEntry(builder: (_) => content),
                  OverlayEntry(builder: (_) => const WebViewRpcOverlay()),
                ],
              )
            : content;
        // Scale the whole window root, so routes, dialogs, menus and the custom
        // title bar share one scale.
        // Native glass only while the toggle is on; flipping it off
        // restores the opaque window and the plain surfaces.
        final nativeGlass = _nativeGlassSupported && appearance.liquidGlass;
        if (_windowGlassSent != nativeGlass) {
          _windowGlassSent = nativeGlass;
          unawaited(NativeLiquidGlass.setWindowGlass(nativeGlass));
        }
        return AppGlassScope(
          enabled: appearance.liquidGlass,
          nativeGlass: nativeGlass,
          child: AppUiScale(
            percent: appearance.uiScalePercent,
            // Ambient backdrop behind everything: the glass slabs blur
            // and refract this, which is what makes them read as glass
            // instead of flat panels over a uniform background. Pages
            // use a transparent scaffold background while glass is on
            // so it shows through; with glass off it is the plain
            // palette background.
            child: Stack(fit: StackFit.expand, children: [const AppGlassBackdrop(), window]),
          ),
        );
      },
      routerConfig: _router,
    );
  }
}
