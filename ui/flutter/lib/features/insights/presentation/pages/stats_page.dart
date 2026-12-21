import 'dart:math' as math;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import '../../../../core/utils/breakpoints.dart';
import '../../../../core/utils/byte_size_formatter.dart';
import '../../../../core/window/app_window_chrome.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/theme/app_design_tokens.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../tasks/application/tasks_controller.dart';
import '../../domain/download_stats.dart';

class StatsPage extends ConsumerWidget {
  const StatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = AppPalette.of(context);
    final tasks = ref.watch(tasksControllerProvider).value?.tasks ?? const [];
    final stats = aggregateDownloadStats(tasks);
    final l10n = context.l10n;

    return shad.Scaffold(
      backgroundColor: palette.bg,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Desktop pages reserve the window header themselves (see the
            // home page); the mobile gutter matches the task list's 16px.
            final horizontal = constraints.maxWidth >= Breakpoints.mobile
                ? AppDesignTokens.pagePadding.left
                : AppDesignTokens.space16;
            final topInset = AppWindowChrome.reservesHeaderInset ? AppDesignTokens.windowHeaderHeight : 0.0;
            return ListView(
              padding: EdgeInsets.fromLTRB(
                horizontal,
                topInset + AppDesignTokens.space24,
                horizontal,
                AppDesignTokens.space24,
              ),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppDesignTokens.settingsContentMaxWidth),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              shad.GhostButton(
                                density: shad.ButtonDensity.icon,
                                onPressed: () => Navigator.of(context).maybePop(),
                                child: const Icon(Icons.arrow_back_rounded, size: 18),
                              ),
                              const SizedBox(width: AppDesignTokens.space8),
                              Expanded(
                                child: Text(
                                  l10n.downloadStats,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppDesignTokens.space16),
                          _SummaryCards(
                            cards: [
                              (label: l10n.statsTotalDownloaded, value: ByteSizeFormatter.format(stats.totalBytes)),
                              (label: l10n.statsTaskCount, value: '${stats.totalCount}'),
                              (label: l10n.completed, value: '${stats.completedCount}'),
                            ],
                          ),
                          const SizedBox(height: AppDesignTokens.space24),
                          Text(
                            l10n.statsMonthly,
                            style: TextStyle(color: palette.textPrimary, fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: AppDesignTokens.space12),
                          SizedBox(height: 180, child: _MonthBarChart(months: stats.months)),
                          const SizedBox(height: AppDesignTokens.space24),
                          Text(
                            l10n.statsByDomain,
                            style: TextStyle(color: palette.textPrimary, fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: AppDesignTokens.space8),
                          if (stats.domains.isEmpty)
                            Text(l10n.statsEmpty, style: TextStyle(color: palette.textMuted, fontSize: 13)),
                          for (final domain in stats.domains)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: AppDesignTokens.space4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      domain.domain,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: palette.textPrimary, fontSize: 13),
                                    ),
                                  ),
                                  const SizedBox(width: AppDesignTokens.space12),
                                  Text(
                                    l10n.statsDomainValue(ByteSizeFormatter.format(domain.bytes), domain.count),
                                    style: TextStyle(color: palette.textSecondary, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Summary cards share the content width evenly — three across on desktop,
/// two (then one) on a phone — instead of a fixed 180px that strands a
/// single card on a narrow screen.
class _SummaryCards extends StatelessWidget {
  const _SummaryCards({required this.cards});

  final List<({String label, String value})> cards;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560
            ? 3
            : constraints.maxWidth >= 300
            ? 2
            : 1;
        final cardWidth = (constraints.maxWidth - AppDesignTokens.space12 * (columns - 1)) / columns;
        return Wrap(
          spacing: AppDesignTokens.space12,
          runSpacing: AppDesignTokens.space12,
          children: [
            for (final card in cards)
              SizedBox(
                width: cardWidth,
                child: _SummaryCard(label: card.label, value: card.value),
              ),
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(AppDesignTokens.space16),
      decoration: BoxDecoration(
        color: palette.cardBg,
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(AppDesignTokens.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.textMuted, fontSize: 12),
          ),
          const SizedBox(height: AppDesignTokens.space4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.textPrimary, fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _MonthBarChart extends StatelessWidget {
  const _MonthBarChart({required this.months});
  final List<MonthStat> months;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return CustomPaint(
      painter: _BarPainter(months: months, barColor: palette.brand, labelColor: palette.textMuted),
      size: Size.infinite,
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({required this.months, required this.barColor, required this.labelColor});
  final List<MonthStat> months;
  final Color barColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (months.isEmpty) return;
    const labelHeight = 20.0;
    final chartHeight = size.height - labelHeight;
    final maxBytes = months.map((m) => m.bytes).fold(0, math.max);
    final slot = size.width / months.length;
    final barWidth = math.min(28.0, slot * 0.55);
    final paint = Paint()..color = barColor;
    for (var i = 0; i < months.length; i++) {
      final m = months[i];
      final h = maxBytes == 0 ? 0.0 : chartHeight * m.bytes / maxBytes;
      final x = slot * i + (slot - barWidth) / 2;
      if (h > 0) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x, chartHeight - h, barWidth, h),
            topLeft: const Radius.circular(AppDesignTokens.space4),
            topRight: const Radius.circular(AppDesignTokens.space4),
          ),
          paint,
        );
      }
      final tp = TextPainter(
        text: TextSpan(
          text: '${m.month}',
          style: TextStyle(color: labelColor, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(slot * i + (slot - tp.width) / 2, chartHeight + 4));
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.months != months || old.barColor != barColor || old.labelColor != labelColor;
}
