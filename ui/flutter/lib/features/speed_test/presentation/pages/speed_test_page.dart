import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import '../../../../core/utils/breakpoints.dart';
import '../../../../core/window/app_window_chrome.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/theme/app_design_tokens.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../../shared/widgets/app_glass.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../home/presentation/widgets/primary_rail.dart';
import '../../application/fast_speed_test.dart';

class SpeedTestPage extends StatefulWidget {
  const SpeedTestPage({super.key, this.engine});

  /// Injectable for tests; production uses the real Fast.com engine.
  final FastSpeedTest? engine;

  @override
  State<SpeedTestPage> createState() => _SpeedTestPageState();
}

class _SpeedTestPageState extends State<SpeedTestPage> {
  late final FastSpeedTest _engine = widget.engine ?? FastSpeedTest();
  CancelToken? _cancelToken;
  SpeedTestProgress? _progress;
  SpeedTestResult? _result;
  SpeedTestException? _error;
  bool _cancelled = false;

  bool get _running => _cancelToken != null;

  @override
  void dispose() {
    _cancelToken?.cancel('page disposed');
    super.dispose();
  }

  Future<void> _start() async {
    if (_running) return;
    final token = CancelToken();
    setState(() {
      _cancelToken = token;
      _progress = const SpeedTestProgress(phase: SpeedTestPhase.discovering);
      _result = null;
      _error = null;
      _cancelled = false;
    });
    try {
      final result = await _engine.run(
        cancelToken: token,
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
      );
      if (!mounted) return;
      setState(() => _result = result);
    } on SpeedTestException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.code == SpeedTestErrorCode.cancelled) {
          _cancelled = true;
        } else {
          _error = error;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = SpeedTestException(SpeedTestErrorCode.serverDiscovery, '$error'));
    } finally {
      if (mounted) {
        setState(() {
          _cancelToken = null;
          if (_result != null || _error != null || _cancelled) _progress = null;
        });
      }
    }
  }

  void _cancel() => _cancelToken?.cancel('user');

  String _phaseLabel(BuildContext context, SpeedTestPhase phase) {
    final l10n = context.l10n;
    return switch (phase) {
      SpeedTestPhase.discovering => l10n.connectionTestDiscovering,
      SpeedTestPhase.ping => l10n.connectionTestPingPhase,
      SpeedTestPhase.download => l10n.connectionTestDownloadPhase,
      SpeedTestPhase.upload => l10n.connectionTestUploadPhase,
      SpeedTestPhase.done => l10n.connectionTestDone,
    };
  }

  String _errorLabel(BuildContext context, SpeedTestException error) {
    final l10n = context.l10n;
    final base = switch (error.code) {
      SpeedTestErrorCode.serverDiscovery => l10n.connectionTestErrorDiscovery,
      SpeedTestErrorCode.ping => l10n.connectionTestErrorPing,
      SpeedTestErrorCode.download => l10n.connectionTestErrorDownload,
      SpeedTestErrorCode.upload => l10n.connectionTestErrorUpload,
      SpeedTestErrorCode.cancelled => l10n.connectionTestCancelled,
    };
    final detail = error.detail;
    return detail == null || detail.isEmpty ? base : '$base\n${l10n.connectionTestErrorDetail(detail)}';
  }

  static String _formatMs(double? value) => value == null ? '—' : '${value.toStringAsFixed(value < 10 ? 1 : 0)} ms';

  static String _formatMbps(double? value) {
    if (value == null) return '—';
    final text = value >= 100
        ? value.toStringAsFixed(0)
        : value >= 10
        ? value.toStringAsFixed(1)
        : value.toStringAsFixed(2);
    return '$text Mbps';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isDesktop = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final body = ColoredBox(
      color: AppGlassScope.of(context) ? const Color(0x00000000) : palette.bg,
      child: Row(
        children: [
          if (isDesktop) const PrimaryRail(activeSection: RailSection.speedTest),
          Expanded(child: _buildContent(context, isDesktop: isDesktop)),
        ],
      ),
    );
    return shad.Scaffold(
      backgroundColor: AppGlassScope.of(context) ? const Color(0x00000000) : palette.bg,
      child: isDesktop
          ? body
          : Column(
              children: [
                Expanded(child: SafeArea(bottom: false, child: body)),
                const PrimaryBottomNavigation(activeSection: RailSection.speedTest),
              ],
            ),
    );
  }

  Widget _buildContent(BuildContext context, {required bool isDesktop}) {
    final palette = AppPalette.of(context);
    final l10n = context.l10n;
    final progress = _progress;
    final result = _result;
    final ping = result?.pingMs ?? progress?.pingMs;
    final jitter = result?.jitterMs ?? progress?.jitterMs;
    final download = result?.downloadMbps ?? progress?.downloadMbps;
    final upload = result?.uploadMbps ?? progress?.uploadMbps;
    final server = result?.serverLabel ?? progress?.serverLabel;
    final topInset = isDesktop
        ? (AppWindowChrome.reservesHeaderInset ? AppDesignTokens.windowHeaderHeight : 0) +
              AppGlassScope.contentTopInset(context)
        : 0.0;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? AppDesignTokens.pagePadding.left : AppDesignTokens.space16,
        topInset + AppDesignTokens.space24,
        isDesktop ? AppDesignTokens.pagePadding.right : AppDesignTokens.space16,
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
                  Text(
                    l10n.connectionTest,
                    style: TextStyle(color: palette.textPrimary, fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppDesignTokens.space8),
                  Text(l10n.connectionTestDescription, style: TextStyle(color: palette.textSecondary, fontSize: 13)),
                  const SizedBox(height: AppDesignTokens.space4),
                  Text(l10n.connectionTestPrivacy, style: TextStyle(color: palette.textMuted, fontSize: 12)),
                  const SizedBox(height: AppDesignTokens.space24),
                  _MetricCards(
                    cards: [
                      (
                        icon: Icons.timer_outlined,
                        label: l10n.connectionTestPing,
                        value: _formatMs(ping),
                        sub: jitter == null ? null : '${l10n.connectionTestJitter} ${_formatMs(jitter)}',
                        active: progress?.phase == SpeedTestPhase.ping,
                      ),
                      (
                        icon: Icons.arrow_downward_rounded,
                        label: l10n.connectionTestDownload,
                        value: _formatMbps(download),
                        sub: null,
                        active: progress?.phase == SpeedTestPhase.download,
                      ),
                      (
                        icon: Icons.arrow_upward_rounded,
                        label: l10n.connectionTestUpload,
                        value: _formatMbps(upload),
                        sub: null,
                        active: progress?.phase == SpeedTestPhase.upload,
                      ),
                    ],
                  ),
                  if (server != null) ...[
                    const SizedBox(height: AppDesignTokens.space12),
                    Text(
                      '${l10n.connectionTestServer}: $server',
                      style: TextStyle(color: palette.textMuted, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: AppDesignTokens.space24),
                  if (_running && progress != null) ...[
                    Row(
                      children: [
                        shad.CircularProgressIndicator(color: palette.brand),
                        const SizedBox(width: AppDesignTokens.space12),
                        Expanded(
                          child: Text(
                            _phaseLabel(context, progress.phase),
                            style: TextStyle(color: palette.textSecondary, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppDesignTokens.space16),
                  ],
                  if (_error != null) ...[
                    _MessageBox(text: _errorLabel(context, _error!), color: palette.error),
                    const SizedBox(height: AppDesignTokens.space16),
                  ] else if (_cancelled) ...[
                    _MessageBox(text: l10n.connectionTestCancelled, color: palette.textSecondary),
                    const SizedBox(height: AppDesignTokens.space16),
                  ] else if (result != null) ...[
                    _MessageBox(text: l10n.connectionTestDone, color: palette.success),
                    const SizedBox(height: AppDesignTokens.space16),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _running
                        ? shad.OutlineButton(
                            key: const ValueKey('speed-test-cancel-button'),
                            onPressed: _cancel,
                            child: Text(l10n.connectionTestCancel),
                          )
                        : AppPrimaryButton(
                            key: const ValueKey('speed-test-start-button'),
                            onPressed: _start,
                            leading: const Icon(Icons.speed_rounded, size: 16),
                            child: Text(
                              result == null && _error == null ? l10n.connectionTestStart : l10n.connectionTestAgain,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

typedef _Metric = ({IconData icon, String label, String value, String? sub, bool active});

class _MetricCards extends StatelessWidget {
  const _MetricCards({required this.cards});

  final List<_Metric> cards;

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
                child: _MetricCard(metric: card),
              ),
          ],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric});

  final _Metric metric;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return AppGlassSurface(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(AppDesignTokens.cardRadius),
      border: Border.all(color: metric.active ? palette.brand : palette.border),
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(AppDesignTokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(metric.icon, size: 16, color: metric.active ? palette.brand : palette.textMuted),
                const SizedBox(width: AppDesignTokens.space8),
                Expanded(
                  child: Text(
                    metric.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.textMuted, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDesignTokens.space8),
            Text(
              metric.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.textPrimary, fontSize: 24, fontWeight: FontWeight.w700),
            ),
            if (metric.sub != null) ...[
              const SizedBox(height: AppDesignTokens.space4),
              Text(metric.sub!, style: TextStyle(color: palette.textMuted, fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return AppGlassSurface(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(AppDesignTokens.cardRadius),
      border: Border.all(color: color),
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(AppDesignTokens.space16),
        child: Text(text, style: TextStyle(color: palette.textPrimary, fontSize: 13)),
      ),
    );
  }
}
