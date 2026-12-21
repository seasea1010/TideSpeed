import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import '../../../../l10n/l10n.dart';
import '../../../../shared/theme/app_design_tokens.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../../shared/widgets/app_filter_chip.dart';
import '../../../../shared/widgets/app_tooltip.dart';
import '../../../tasks/domain/task_record.dart';
import '../../application/clipboard_watcher.dart';
import '../../domain/task_tags.dart';
import '../pages/stats_page.dart';

/// Tag / smart-folder filter chips plus stats and clipboard-watch toggles,
/// shown above the task list on desktop and mobile alike. The clipboard
/// toggle stays desktop-only ([clipboardWatchSupported] hides it elsewhere).
class LibraryBar extends ConsumerWidget {
  const LibraryBar({
    super.key,
    required this.tasks,
    required this.selectedTag,
    required this.selectedFolder,
    required this.onTagSelected,
    required this.onFolderSelected,
    this.padding = const EdgeInsets.fromLTRB(
      AppDesignTokens.space32,
      AppDesignTokens.space4,
      AppDesignTokens.space32,
      AppDesignTokens.space4,
    ),
  });

  final List<TaskRecord> tasks;
  final String? selectedTag;
  final SmartFolder? selectedFolder;
  final ValueChanged<String?> onTagSelected;
  final ValueChanged<SmartFolder?> onFolderSelected;

  /// Outer padding. Defaults to the desktop page padding; the mobile task
  /// list passes its narrower 16px gutter so the chips line up with the
  /// cards below them.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final l10n = context.l10n;
    final tags = <String>{for (final t in tasks) ...t.tags}.toList()..sort();
    final watchEnabled = ref.watch(clipboardWatchProvider).value ?? false;

    String folderLabel(SmartFolder f) => switch (f.id) {
      'large' => l10n.smartFolderLarge,
      'archives' => l10n.smartFolderArchives,
      _ => l10n.smartFolderUntagged,
    };

    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final folder in builtinSmartFolders) ...[
                    AppFilterChip(
                      label: '${folderLabel(folder)} (${tasks.where((t) => smartFolderMatches(folder, t)).length})',
                      icon: Icons.folder_special_outlined,
                      selected: selectedFolder?.id == folder.id,
                      onPressed: () => onFolderSelected(selectedFolder?.id == folder.id ? null : folder),
                    ),
                    const SizedBox(width: AppDesignTokens.space8),
                  ],
                  for (final tag in tags) ...[
                    AppFilterChip(
                      label: tag,
                      icon: Icons.label_outline_rounded,
                      selected: selectedTag == tag,
                      onPressed: () => onTagSelected(selectedTag == tag ? null : tag),
                    ),
                    const SizedBox(width: AppDesignTokens.space8),
                  ],
                ],
              ),
            ),
          ),
          if (clipboardWatchSupported)
            AppTooltip(
              message: l10n.clipboardWatch,
              child: shad.GhostButton(
                density: shad.ButtonDensity.icon,
                onPressed: () => ref.read(clipboardWatchProvider.notifier).setEnabled(!watchEnabled),
                child: Icon(
                  watchEnabled ? Icons.content_paste_search_rounded : Icons.content_paste_off_rounded,
                  size: 18,
                  color: watchEnabled ? palette.brand : palette.textSecondary,
                ),
              ),
            ),
          AppTooltip(
            message: l10n.downloadStats,
            child: shad.GhostButton(
              density: shad.ButtonDensity.icon,
              onPressed: () =>
                  Navigator.of(context).push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const StatsPage())),
              child: Icon(Icons.bar_chart_rounded, size: 18, color: palette.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
