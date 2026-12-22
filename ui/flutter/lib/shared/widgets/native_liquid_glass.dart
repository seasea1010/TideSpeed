import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Bridge to the native macOS 26 Liquid Glass material.
///
/// On macOS 26 (Tahoe) the floating slabs are real `NSGlassEffectView`
/// platform views (see macos/Runner/LiquidGlass.swift) laid under the
/// Flutter content, instead of the in-Flutter imitation. Everywhere
/// else — older macOS, other platforms — [isSupported] is false and
/// callers keep the existing Flutter glass.
class NativeLiquidGlass {
  NativeLiquidGlass._();

  static const _channel = MethodChannel('tidespeed/liquid_glass');
  static const viewType = 'tidespeed/liquid_glass_view';

  static Future<bool>? _supported;

  static bool get _isMacOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  /// Whether the genuine material is available on this machine.
  /// Queried once and cached; any channel failure means "no".
  static Future<bool> isSupported() {
    if (!_isMacOS) return Future.value(false);
    return _supported ??= _channel
        .invokeMethod<bool>('isSupported')
        .then((value) => value ?? false)
        .catchError((Object _) => false);
  }

  /// Makes the window transparent (desktop visible through the
  /// translucent backdrop, glass refracting what is behind the window)
  /// or restores the stock opaque window. No-op off macOS.
  static Future<void> setWindowGlass(bool enabled) async {
    if (!_isMacOS) return;
    try {
      await _channel.invokeMethod<void>('setWindowGlass', enabled);
    } on PlatformException {
      // The glass views still render over the opaque backdrop.
    } on MissingPluginException {
      // Older native side; nothing to do.
    }
  }
}

/// The native glass slab itself, sized by its parent. Paints nothing in
/// Flutter: AppKit renders the material in the platform view, and the
/// widget content stacked above it is composited over the glass.
/// Hit testing is transparent so clicks reach the Flutter UI.
class NativeLiquidGlassView extends StatelessWidget {
  const NativeLiquidGlassView({super.key, required this.cornerRadius, required this.tint});

  final double cornerRadius;

  /// Tint composited into the glass material by AppKit.
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return AppKitView(
      // Recreate the platform view when the tint or radius changes
      // (theme switch), since creation params are one-shot.
      key: ValueKey('native-glass-${tint.toARGB32()}-$cornerRadius'),
      viewType: NativeLiquidGlass.viewType,
      layoutDirection: TextDirection.ltr,
      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
      creationParams: <String, dynamic>{'cornerRadius': cornerRadius, 'tintARGB': tint.toARGB32()},
      creationParamsCodec: const StandardMessageCodec(),
    );
  }
}
