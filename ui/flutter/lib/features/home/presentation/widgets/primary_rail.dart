import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/window/app_window_chrome.dart';
import '../../../../shared/theme/app_design_tokens.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../../shared/widgets/app_glass.dart';
import '../../../../shared/widgets/app_tooltip.dart';
import '../../../../shared/widgets/gopeed_app_mark.dart';
import '../../../../l10n/l10n.dart';

enum RailSection { tasks, browser, extensions, speedTest, siteDownload, settings }

class PrimaryRail extends StatelessWidget {
  const PrimaryRail({super.key, this.activeSection = RailSection.tasks});

  final RailSection activeSection;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return AppGlassSurface(
      color: palette.railBg,
      floatingMargin: const EdgeInsets.fromLTRB(
        AppDesignTokens.glassFloatingInset,
        AppDesignTokens.glassFloatingInset,
        4,
        AppDesignTokens.glassFloatingInset,
      ),
      child: Container(
        width: AppDesignTokens.railWidth,
        padding: EdgeInsets.only(top: AppWindowChrome.reservesHeaderInset ? AppDesignTokens.windowHeaderHeight : 0),
        child: Column(
          children: [
            SizedBox(
              height: AppDesignTokens.contentHeaderHeight,
              child: Center(
                child: AppTooltip(
                  message: context.l10n.task,
                  child: Semantics(
                    label: context.l10n.task,
                    button: true,
                    child: GhostButton(
                      key: const ValueKey('primary-rail-home-button'),
                      density: ButtonDensity.icon,
                      onPressed: () => context.go('/'),
                      child: const ExcludeSemantics(child: TidespeedAppMark(key: ValueKey('primary-rail-app-mark'))),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppDesignTokens.space8),
            _RailItem(
              key: const ValueKey('primary-rail-tasks-item'),
              icon: Icons.download_rounded,
              label: context.l10n.task,
              active: activeSection == RailSection.tasks,
              onTap: () => context.go('/'),
            ),
            const SizedBox(height: 28),
            _RailItem(
              key: const ValueKey('primary-rail-browser-item'),
              icon: Icons.language_rounded,
              label: context.l10n.browser,
              active: activeSection == RailSection.browser,
              onTap: () => context.go('/browser'),
            ),
            const SizedBox(height: 28),
            _RailItem(
              icon: Icons.extension_outlined,
              label: context.l10n.extensions,
              active: activeSection == RailSection.extensions,
              onTap: () => context.go('/extensions'),
            ),
            const SizedBox(height: 28),
            _RailItem(
              key: const ValueKey('primary-rail-speed-test-item'),
              icon: Icons.speed_rounded,
              label: context.l10n.connectionTest,
              active: activeSection == RailSection.speedTest,
              onTap: () => context.go('/speed-test'),
            ),
            const SizedBox(height: 28),
            _RailItem(
              key: const ValueKey('primary-rail-site-download-item'),
              icon: Icons.web_asset_rounded,
              label: context.l10n.siteDownload,
              active: activeSection == RailSection.siteDownload,
              onTap: () => context.go('/site-download'),
            ),
            const SizedBox(height: 28),
            _RailItem(
              icon: Icons.settings_outlined,
              label: context.l10n.setting,
              active: activeSection == RailSection.settings,
              onTap: () => context.go('/settings'),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class PrimaryBottomNavigation extends StatelessWidget {
  const PrimaryBottomNavigation({super.key, this.activeSection = RailSection.tasks});

  final RailSection activeSection;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return AppGlassSurface(
      color: palette.railBg,
      borderRadius: BorderRadius.circular(24),
      floatingMargin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Expanded(
                  child: _BottomNavItem(
                    icon: Icons.download_rounded,
                    label: context.l10n.task,
                    active: activeSection == RailSection.tasks,
                    onTap: () => context.go('/'),
                  ),
                ),
                Expanded(
                  child: _BottomNavItem(
                    icon: Icons.language_rounded,
                    label: context.l10n.browser,
                    active: activeSection == RailSection.browser,
                    onTap: () => context.go('/browser'),
                  ),
                ),
                Expanded(
                  child: _BottomNavItem(
                    icon: Icons.extension_outlined,
                    label: context.l10n.extensions,
                    active: activeSection == RailSection.extensions,
                    onTap: () => context.go('/extensions'),
                  ),
                ),
                Expanded(
                  child: _BottomNavItem(
                    icon: Icons.speed_rounded,
                    label: context.l10n.connectionTest,
                    active: activeSection == RailSection.speedTest,
                    onTap: () => context.go('/speed-test'),
                  ),
                ),
                Expanded(
                  child: _BottomNavItem(
                    icon: Icons.web_asset_rounded,
                    label: context.l10n.siteDownload,
                    active: activeSection == RailSection.siteDownload,
                    onTap: () => context.go('/site-download'),
                  ),
                ),
                Expanded(
                  child: _BottomNavItem(
                    icon: Icons.settings_outlined,
                    label: context.l10n.setting,
                    active: activeSection == RailSection.settings,
                    onTap: () => context.go('/settings'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({super.key, required this.icon, required this.label, required this.onTap, this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return AppTooltip(
      message: label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: AppDesignTokens.railWidth,
            height: 24,
            child: Stack(
              children: [
                if (active)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      key: const ValueKey('primary-rail-active-indicator'),
                      width: 3,
                      height: 24,
                      decoration: BoxDecoration(color: palette.brand, borderRadius: BorderRadius.circular(999)),
                    ),
                  ),
                Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    width: 40,
                    height: 24,
                    decoration: BoxDecoration(
                      color: active ? palette.itemActiveBg : const Color(0x00000000),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Icon(icon, size: 18, color: active ? palette.textPrimary : palette.textMuted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({required this.icon, required this.label, required this.onTap, this.active = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                decoration: BoxDecoration(
                  color: active ? palette.itemActiveBg : const Color(0x00000000),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Icon(icon, size: 19, color: active ? palette.textPrimary : palette.textMuted),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: active ? palette.textPrimary : palette.textMuted,
                  fontSize: 10,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
