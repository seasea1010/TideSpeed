import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

import '../theme/app_design_tokens.dart';
import '../theme/app_palette.dart';

/// Whether Liquid Glass surfaces are enabled for this window.
///
/// Provided once near the app root from the appearance settings. Widgets
/// that render floating surfaces (rail, bottom navigation, dialogs) read
/// it through [AppGlassScope.of]; when it is off they fall back to the
/// plain opaque look.
class AppGlassScope extends InheritedWidget {
  const AppGlassScope({super.key, required this.enabled, required super.child});

  final bool enabled;

  static bool of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppGlassScope>()?.enabled ?? true;
  }

  @override
  bool updateShouldNotify(AppGlassScope oldWidget) => enabled != oldWidget.enabled;
}

/// A Liquid Glass surface: translucent tint over a modest backdrop blur,
/// a bright top edge and rim highlight, a soft inner sheen, and a gentle
/// shadow, after Apple's material.
///
/// Performance rules, so this stays cheap:
/// - only floating elements use it (rail, bottom navigation, dialogs via
///   the shadcn surface blur); never full-screen or list items,
/// - the blur radius is small ([AppDesignTokens.glassBlur]) and clipped
///   to the surface, so the filtered area is just the element itself,
/// - the surface sits behind a [RepaintBoundary], so scrolling content
///   behind it does not repaint the glass layer itself,
/// - with the settings toggle off, no filter is created at all and the
///   surface renders opaquely, exactly like before.
/// Saturation lift (about 1.25x) applied to whatever shows through the
/// glass, matching the vibrancy of Apple's regular Liquid Glass.
const _saturationMatrix = <double>[
  1.178, -0.135, -0.043, 0, 0, //
  -0.072, 1.115, -0.043, 0, 0, //
  -0.072, -0.135, 1.207, 0, 0, //
  0, 0, 0, 1, 0, //
];

class AppGlassSurface extends StatelessWidget {
  const AppGlassSurface({
    super.key,
    required this.child,
    this.color,
    this.borderRadius = BorderRadius.zero,
    this.border,
    this.opacity = 0.72,
    this.shadow = true,
  });

  final Widget child;

  /// Base tint; defaults to the palette rail background. A whisper of
  /// the brand color is blended in so the glass picks up the theme.
  final Color? color;
  final BorderRadius borderRadius;
  final Border? border;

  /// Tint opacity while glass is on. Kept fairly high so text on top
  /// stays readable over busy content behind it.
  final double opacity;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final base = color ?? palette.railBg;
    if (!AppGlassScope.of(context)) {
      return DecoratedBox(
        decoration: BoxDecoration(color: base, borderRadius: borderRadius, border: border),
        child: child,
      );
    }
    final dark = palette.bg.computeLuminance() < 0.2;
    // Tint: mostly the surface color, a hint of brand so the glass feels
    // lit by the app's own accent instead of plain gray.
    final tint = Color.alphaBlend(palette.brand.withValues(alpha: dark ? 0.06 : 0.05), base);
    // Rim highlight: brighter on the top edge, like light catching the
    // upper rim of a glass slab; the sides get a fainter line. This is
    // the cheap stand-in for refraction at the edge.
    final rimTop = const Color(0xFFFFFFFF).withValues(alpha: dark ? 0.28 : 0.75);
    final rimSide = const Color(0xFFFFFFFF).withValues(alpha: dark ? 0.10 : 0.35);
    final rim =
        border ??
        Border(
          top: BorderSide(color: rimTop),
          left: BorderSide(color: rimSide),
          right: BorderSide(color: rimSide),
          bottom: BorderSide(color: palette.border.withValues(alpha: dark ? 0.55 : 0.45)),
        );
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          boxShadow: shadow
              ? [
                  BoxShadow(
                    color: const Color(0xFF0B2E3F).withValues(alpha: dark ? 0.35 : 0.12),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: BackdropFilter(
            // Regular-variant glass: blur plus a saturation lift, the
            // way Apple's material keeps colors behind it vivid instead
            // of washing them out. Composed into the same filter pass.
            filter: ImageFilter.compose(
              outer: ImageFilter.blur(sigmaX: AppDesignTokens.glassBlur, sigmaY: AppDesignTokens.glassBlur),
              inner: const ColorFilter.matrix(_saturationMatrix),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                border: rim,
                // Inner sheen: a barely-there vertical light falloff,
                // brighter at the top where the rim catches light.
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(
                      const Color(0xFFFFFFFF).withValues(alpha: dark ? 0.07 : 0.16),
                      tint,
                    ).withValues(alpha: opacity),
                    tint.withValues(alpha: opacity),
                    Color.alphaBlend(palette.bg.withValues(alpha: 0.10), tint).withValues(alpha: opacity),
                  ],
                  stops: const [0, 0.45, 1],
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
