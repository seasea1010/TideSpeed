import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

import '../theme/app_design_tokens.dart';
import '../theme/app_palette.dart';
import 'native_liquid_glass.dart';

/// Whether Liquid Glass surfaces are enabled for this window.
///
/// Provided once near the app root from the appearance settings. Widgets
/// that render floating surfaces (rail, bottom navigation, dialogs) read
/// it through [AppGlassScope.of]; when it is off they fall back to the
/// plain opaque look.
class AppGlassScope extends InheritedWidget {
  const AppGlassScope({super.key, required this.enabled, this.nativeGlass = false, required super.child});

  final bool enabled;

  /// True when the genuine macOS 26 Liquid Glass material is in use:
  /// slabs are native NSGlassEffectViews and the window is transparent,
  /// so the backdrop goes translucent and lets the desktop through.
  final bool nativeGlass;

  static bool of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppGlassScope>()?.enabled ?? true;
  }

  static bool nativeOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppGlassScope>();
    return (scope?.enabled ?? true) && (scope?.nativeGlass ?? false);
  }

  /// Top inset desktop content must add while glass is on, matching the
  /// floating sidebar slabs' margin so content headers line up with the
  /// headers inside the slabs. Zero when glass is off (flush sidebar).
  static double contentTopInset(BuildContext context) => of(context) ? AppDesignTokens.glassFloatingInset : 0;

  @override
  bool updateShouldNotify(AppGlassScope oldWidget) =>
      enabled != oldWidget.enabled || nativeGlass != oldWidget.nativeGlass;
}

/// Saturation lift (about 1.65x) applied to whatever shows through the
/// glass, matching the vibrancy of Apple's regular Liquid Glass. Over a
/// uniform dark background this alone does nothing visible, which is why
/// the surface itself also lifts its tint and carries a specular rim.
const _saturationMatrix = <double>[
  1.420, -0.300, -0.120, 0, 0, //
  -0.180, 1.300, -0.120, 0, 0, //
  -0.180, -0.300, 1.480, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// Ambient backdrop painted behind the whole window while glass is on.
///
/// Liquid Glass only reads as glass when there is something behind it to
/// blur and refract. Over this app's uniform near-black background the
/// slabs were indistinguishable from flat opaque panels, however
/// translucent they were. So while glass is on, the window background
/// carries a few very soft, wide pools of the brand colors (deep navy,
/// cyan, a hint of brand green) for the glass to pick up. Deliberately
/// subtle: no visible gradient edges or glow, just enough color
/// variation that the slabs show blurred color moving under them and
/// the rim has something to catch. With glass off this is the plain
/// palette background, exactly as before.
class AppGlassBackdrop extends StatelessWidget {
  const AppGlassBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (!AppGlassScope.of(context)) {
      return ColoredBox(color: palette.bg);
    }
    final dark = palette.bg.computeLuminance() < 0.2;
    // With the native material the window is transparent: the backdrop
    // itself goes translucent so the desktop shows through the content
    // area and the glass slabs refract what is behind the window. The
    // alpha stays high enough that text contrast is untouched.
    final native = AppGlassScope.nativeOf(context);
    // Wide radial pools anchored off-window so only their soft falloff
    // is visible. Cyan top-left (behind the rail), brand green lower
    // left, deep blue top-right; light themes use the same hues at a
    // whisper so text contrast is untouched.
    Widget pool(Alignment center, double radius, Color color, double alpha) {
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: radius,
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      );
    }

    return ColoredBox(
      color: native ? palette.bg.withValues(alpha: dark ? 0.68 : 0.76) : palette.bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          pool(const Alignment(-1.15, -0.85), 1.15, const Color(0xFF2EC5D3), dark ? 0.20 : 0.13),
          pool(const Alignment(-1.25, 0.95), 1.05, palette.brand, dark ? 0.13 : 0.10),
          pool(const Alignment(1.2, -1.0), 1.25, const Color(0xFF1D4E89), dark ? 0.22 : 0.10),
          pool(const Alignment(0.35, 1.25), 1.1, const Color(0xFF146B7D), dark ? 0.12 : 0.07),
        ],
      ),
    );
  }
}

/// A Liquid Glass surface: a floating slab of glass, after Apple's
/// material. The parts that make it read as glass, in order of how much
/// they matter over a plain dark background:
///
/// - the slab floats: callers pass [floatingMargin] so the surface sits
///   inset from the window edge with a soft shadow under it, instead of
///   being a flush panel,
/// - the tint is lifted brighter than the background behind it (in dark
///   themes the old rail color was darker than the content background,
///   so translucency was invisible),
/// - a specular rim: the top and left edges catch light with a bright
///   1px highlight that fades out toward the corners, the bottom edge
///   gets a faint reflected line — the cheap stand-in for refraction
///   bending light at the edge of the slab,
/// - a diagonal inner sheen and a saturation-boosted backdrop blur.
///
/// Performance rules, so this stays cheap:
/// - only floating elements use it (rail, sidebar, bottom navigation,
///   dialogs via the shadcn surface blur); never full-screen or items,
/// - the blur radius is modest ([AppDesignTokens.glassBlur]) and
///   clipped to the surface, so the filtered area is just the element,
/// - the surface sits behind a [RepaintBoundary], so scrolling content
///   behind it does not repaint the glass layer itself,
/// - with the settings toggle off, no filter or margin is applied and
///   the surface renders opaquely, flush, exactly like before.
class AppGlassSurface extends StatelessWidget {
  const AppGlassSurface({
    super.key,
    required this.child,
    this.color,
    this.borderRadius = BorderRadius.zero,
    this.border,
    this.opacity = 0.40,
    this.shadow = true,
    this.floatingMargin,
  });

  final Widget child;

  /// Base tint; defaults to the palette rail background. While glass is
  /// on it is lifted toward white and tinted with a whisper of the brand
  /// color so the slab reads brighter than what is behind it.
  final Color? color;
  final BorderRadius borderRadius;
  final Border? border;

  /// Tint opacity while glass is on. Kept fairly high so text on top
  /// stays readable over busy content behind it.
  final double opacity;
  final bool shadow;

  /// Inset that makes the surface float as a slab. Only applied while
  /// glass is on; with the toggle off the surface is flush and opaque.
  final EdgeInsets? floatingMargin;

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
    if (AppGlassScope.nativeOf(context)) {
      // The genuine material: AppKit renders the glass (blur,
      // refraction, rim, light adaptation) in a platform view under
      // the Flutter content. No tint wash, blur filter or painted rim
      // on top — that would be glass on glass. Only the slab shadow
      // stays, painted behind the native view.
      final radius = floatingMargin != null && borderRadius == BorderRadius.zero
          ? BorderRadius.circular(AppDesignTokens.glassRadius)
          : borderRadius;
      final tint = Color.alphaBlend(palette.brand.withValues(alpha: dark ? 0.10 : 0.05), base);
      final surface = Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: shadow
                    ? [
                        BoxShadow(
                          color: const Color(0xFF000000).withValues(alpha: dark ? 0.35 : 0.14),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ]
                    : null,
              ),
            ),
          ),
          Positioned.fill(
            child: NativeLiquidGlassView(cornerRadius: radius.topLeft.x, tint: tint.withValues(alpha: 0.35)),
          ),
          child,
        ],
      );
      final margin = floatingMargin;
      if (margin == null) return surface;
      return Padding(padding: margin, child: surface);
    }
    // Lift the tint above the background: in dark themes blend toward
    // white so the slab is visibly lighter than the content behind it,
    // in light themes keep it near the surface color. A hint of brand
    // makes the glass feel lit by the app's own accent.
    final lifted = Color.alphaBlend(const Color(0xFFFFFFFF).withValues(alpha: dark ? 0.16 : 0.35), base);
    final tint = Color.alphaBlend(palette.brand.withValues(alpha: dark ? 0.08 : 0.04), lifted);
    final effectiveOpacity = (opacity + (dark ? -0.06 : 0.04)).clamp(0.0, 1.0);
    final radius = floatingMargin != null && borderRadius == BorderRadius.zero
        ? BorderRadius.circular(AppDesignTokens.glassRadius)
        : borderRadius;
    final surface = RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: shadow
              ? [
                  // Contact shadow plus a wider ambient one: together
                  // they sell the slab hovering above the content.
                  BoxShadow(
                    color: const Color(0xFF000000).withValues(alpha: dark ? 0.45 : 0.16),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: const Color(0xFF0B2E3F).withValues(alpha: dark ? 0.30 : 0.10),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            // Regular-variant glass: blur plus a saturation lift, the
            // way Apple's material keeps colors behind it vivid instead
            // of washing them out. Composed into the same filter pass.
            filter: ImageFilter.compose(
              outer: ImageFilter.blur(sigmaX: AppDesignTokens.glassBlur, sigmaY: AppDesignTokens.glassBlur),
              inner: const ColorFilter.matrix(_saturationMatrix),
            ),
            child: Stack(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    // Inner sheen: light falls off diagonally from the
                    // top-left, where the rim catches it, toward a
                    // slightly deeper tone at the bottom-right.
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.alphaBlend(
                          const Color(0xFFFFFFFF).withValues(alpha: dark ? 0.20 : 0.30),
                          tint,
                        ).withValues(alpha: effectiveOpacity),
                        tint.withValues(alpha: effectiveOpacity),
                        Color.alphaBlend(
                          palette.bg.withValues(alpha: dark ? 0.30 : 0.10),
                          tint,
                        ).withValues(alpha: effectiveOpacity),
                      ],
                      stops: const [0, 0.45, 1],
                    ),
                  ),
                  child: child,
                ),
                // Specular rim and sheen sit above the content, like
                // light on the surface of the glass itself.
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _GlassSpecularPainter(radius: radius, dark: dark),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final margin = floatingMargin;
    if (margin == null) return surface;
    return Padding(padding: margin, child: surface);
  }
}

/// Paints the light on the slab: a bright specular line along the top
/// and left edges that fades toward the corners, a faint reflected line
/// along the bottom, and a soft diagonal sheen across the upper area.
/// This edge light is most of what separates "glass slab" from "flat
/// translucent panel" when the background behind is uniform.
class _GlassSpecularPainter extends CustomPainter {
  const _GlassSpecularPainter({required this.radius, required this.dark});

  final BorderRadius radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = radius.resolve(TextDirection.ltr).toRRect(rect.deflate(0.5));
    final corner = radius.topLeft.x;

    // Refraction band: just inside the edge the backdrop bends, which
    // in the real material shows as a brighter, more saturated rim
    // zone. A wide, soft inner stroke in a cyan-white does that job.
    final bandPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = const Color(0xFFBDEFF5).withValues(alpha: dark ? 0.10 : 0.16)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawRRect(radius.resolve(TextDirection.ltr).toRRect(rect.deflate(3.5)), bandPaint);

    // Double rim, the thickness cue: a bright outer line where light
    // enters the slab, and a darker inner line a couple of pixels in
    // where it exits. One line alone reads as a border; the pair
    // reads as the edge of a thick piece of glass.
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFFFFFFFF).withValues(alpha: dark ? 0.42 : 0.85);
    canvas.drawRRect(rrect, rimPaint);
    final innerRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFF000000).withValues(alpha: dark ? 0.38 : 0.14);
    canvas.drawRRect(radius.resolve(TextDirection.ltr).toRRect(rect.deflate(2.2)), innerRimPaint);

    // Diagonal sheen: a soft band of light across the top-left.
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFFFFFFFF).withValues(alpha: dark ? 0.13 : 0.20),
          const Color(0xFFFFFFFF).withValues(alpha: 0),
        ],
        stops: const [0, 0.55],
      ).createShader(rect);
    canvas.drawRRect(rrect, sheenPaint);

    void edgeLine(Offset from, Offset to, double peakAlpha, {bool glow = false}) {
      final shader = LinearGradient(
        colors: [
          const Color(0xFFFFFFFF).withValues(alpha: 0),
          const Color(0xFFFFFFFF).withValues(alpha: peakAlpha),
          const Color(0xFFFFFFFF).withValues(alpha: peakAlpha * 0.85),
          const Color(0xFFFFFFFF).withValues(alpha: 0),
        ],
        stops: const [0, 0.18, 0.82, 1],
      ).createShader(Rect.fromPoints(from, to));
      if (glow) {
        // Blurred copy under the crisp line: light bleeding a little
        // into the glass next to the edge, like refraction.
        canvas.drawLine(
          from,
          to,
          Paint()
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round
            ..shader = shader
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
        );
      }
      canvas.drawLine(
        from,
        to,
        Paint()
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..shader = shader,
      );
    }

    final inset = corner * 0.55;
    // Top edge: strongest specular.
    edgeLine(Offset(inset, 0.7), Offset(size.width - inset, 0.7), dark ? 0.90 : 1.0, glow: true);
    // Left edge: slightly weaker, light comes from the upper left.
    edgeLine(Offset(0.7, inset), Offset(0.7, size.height - inset), dark ? 0.65 : 0.90, glow: true);
    // Bottom edge: faint reflection bouncing back up.
    edgeLine(Offset(inset, size.height - 0.6), Offset(size.width - inset, size.height - 0.6), dark ? 0.30 : 0.50);
    // Right edge: barely there, just enough to close the slab.
    edgeLine(Offset(size.width - 0.6, inset), Offset(size.width - 0.6, size.height - inset), dark ? 0.22 : 0.42);
  }

  @override
  bool shouldRepaint(_GlassSpecularPainter oldDelegate) => radius != oldDelegate.radius || dark != oldDelegate.dark;
}
