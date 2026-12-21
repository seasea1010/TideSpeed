import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../theme/app_design_tokens.dart';
import '../theme/app_palette.dart';

/// A toggle chip for filter rows and other pick-one-or-many choices: tag and
/// smart-folder filters in the library bar, weekday toggles in settings, and
/// the like. Selection reads the same everywhere — [AppPalette.itemActiveBg]
/// fill with a brand border — instead of each feature drawing its own chip.
///
/// Unlike a bare [GestureDetector], the chip is a real button for assistive
/// tech and the keyboard: it exposes button + selected semantics, takes
/// focus (Enter/Space activates), shows a focus ring, and hovers on desktop.
/// Touch platforms get a taller target through [AppDensity], matching the
/// navigation tabs.
class AppFilterChip extends StatefulWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.icon,
    this.borderRadius = 999,
  });

  final String label;

  /// Optional leading glyph, drawn at the label's color.
  final IconData? icon;

  final bool selected;

  /// Null disables the chip: no tap, no focus, muted colors.
  final VoidCallback? onPressed;

  /// Pill by default; pass [AppDesignTokens.controlRadius] where the
  /// surrounding controls are rectangular.
  final double borderRadius;

  @override
  State<AppFilterChip> createState() => _AppFilterChipState();
}

class _AppFilterChipState extends State<AppFilterChip> {
  bool _hovered = false;
  bool _focused = false;

  bool get _enabled => widget.onPressed != null;

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (!_enabled || event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      widget.onPressed!();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final touch = AppDensity.isTouchPlatform(defaultTargetPlatform);
    final selected = widget.selected;
    final foreground = !_enabled
        ? palette.textMuted
        : selected
        ? palette.textPrimary
        : palette.textSecondary;
    final background = selected
        ? palette.itemActiveBg
        : _hovered && _enabled
        ? palette.cardHoverBg
        : palette.cardBg;
    final borderColor = selected || (_focused && _enabled) ? palette.brand : palette.border;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      enabled: _enabled,
      label: widget.label,
      onTap: _enabled ? widget.onPressed : null,
      child: ExcludeSemantics(
        child: Focus(
          canRequestFocus: _enabled,
          onFocusChange: (focused) => setState(() => _focused = focused),
          onKeyEvent: _onKeyEvent,
          child: MouseRegion(
            cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onPressed,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                constraints: BoxConstraints(minHeight: touch ? 36 : 0),
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: touch ? 8 : 5),
                decoration: BoxDecoration(
                  color: background,
                  border: Border.all(color: borderColor),
                  borderRadius: BorderRadius.circular(widget.borderRadius),
                  // The focus ring paints outside the border so focusing the
                  // chip never shifts its content or its neighbours.
                  boxShadow: _focused && _enabled
                      ? [BoxShadow(color: palette.brand, blurRadius: 0, spreadRadius: 1)]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.icon != null) ...[
                      Icon(widget.icon, size: 13, color: foreground),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: foreground, fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
