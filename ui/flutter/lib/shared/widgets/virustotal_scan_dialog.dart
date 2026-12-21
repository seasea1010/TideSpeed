import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;
import 'package:url_launcher/url_launcher.dart';

import '../../api/api.dart' as api;
import '../../api/model/virustotal.dart';
import '../../l10n/l10n.dart';
import '../theme/app_design_tokens.dart';
import '../theme/app_palette.dart';
import 'app_dialog.dart';
import 'app_loading_button.dart';

/// VirusTotal scan dialog shared by tasks and extensions. It first does
/// a hash lookup only; uploading the file itself happens solely from
/// the explicit upload button shown after a not-found result, with the
/// sharing warning next to it.
Future<void> showVirusTotalTaskScan(BuildContext context, {required String taskId, required String name}) {
  return _show(
    context,
    name: name,
    load: (upload) async {
      final report = await api.scanTaskVirusTotal(taskId, upload: upload);
      return _VtView(report: report, needsUpload: !report.found);
    },
  );
}

Future<void> showVirusTotalExtensionScan(BuildContext context, {required String identity, required String name}) {
  return _show(
    context,
    name: name,
    load: (upload) async {
      final result = await api.scanExtensionVirusTotal(identity, upload: upload);
      return _VtView(extensionResult: result, needsUpload: result.needsUpload);
    },
  );
}

class _VtView {
  const _VtView({this.report, this.extensionResult, required this.needsUpload});

  final VirusTotalReport? report;
  final ExtensionVirusTotalResult? extensionResult;
  final bool needsUpload;
}

Future<void> _show(
  BuildContext context, {
  required String name,
  required Future<_VtView> Function(bool upload) load,
}) async {
  final dialog = showAppDialog<void>(
    context: context,
    builder: (dialogContext) => _VirusTotalScanDialog(name: name, load: load),
  );
  await dialog.future;
}

class _VirusTotalScanDialog extends StatefulWidget {
  const _VirusTotalScanDialog({required this.name, required this.load});

  final String name;
  final Future<_VtView> Function(bool upload) load;

  @override
  State<_VirusTotalScanDialog> createState() => _VirusTotalScanDialogState();
}

class _VirusTotalScanDialogState extends State<_VirusTotalScanDialog> {
  _VtView? _view;
  Object? _error;
  bool _loading = true;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _run(upload: false);
  }

  Future<void> _run({required bool upload}) async {
    setState(() {
      _loading = true;
      _uploading = upload;
      _error = null;
    });
    try {
      final view = await widget.load(upload);
      if (!mounted) return;
      setState(() {
        _view = view;
        _loading = false;
        _uploading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
        _uploading = false;
      });
    }
  }

  String _errorText(BuildContext context) {
    final message = _error.toString();
    if (message.contains('api key is not configured')) {
      return context.l10n.virusTotalNoApiKey;
    }
    if (message.contains('rate limit') || message.contains('429')) {
      return context.l10n.virusTotalRateLimited;
    }
    // Never surface the raw exception (it can carry URLs, status bodies
    // and other internals); a plain Japanese message is enough here.
    return context.l10n.virusTotalError;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final contentWidth = (MediaQuery.sizeOf(context).width - 128).clamp(180.0, 420.0);
    final view = _view;
    return shad.AlertDialog(
      barrierColor: shad.Colors.transparent,
      key: const ValueKey('virustotal-scan-dialog'),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: palette.surfaceSoft,
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Icon(Icons.shield_outlined, size: 20, color: palette.textPrimary),
      ),
      title: Text(context.l10n.virusTotalScan),
      content: SizedBox(
        width: contentWidth,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.textPrimary, fontSize: 14, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: AppDesignTokens.space12),
                if (_loading)
                  Row(
                    children: [
                      const SizedBox.square(dimension: 18, child: shad.CircularProgressIndicator()),
                      const SizedBox(width: AppDesignTokens.space12),
                      Expanded(child: Text(context.l10n.virusTotalScanning)),
                    ],
                  )
                else if (_error != null)
                  Text(_errorText(context), style: TextStyle(color: palette.error, fontSize: 13, height: 1.5))
                else if (view != null)
                  _VtResult(view: view),
                if (!_loading && view != null && view.needsUpload) ...[
                  const SizedBox(height: AppDesignTokens.space16),
                  Text(
                    context.l10n.virusTotalUploadConfirm,
                    style: TextStyle(color: palette.textSecondary, fontSize: 13, height: 1.5),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        shad.SecondaryButton(
          key: const ValueKey('virustotal-close-button'),
          // Always closable, including while the first lookup runs; the
          // in-flight request finishing later is ignored via mounted.
          onPressed: () => shad.closeOverlay(context),
          child: Text(context.l10n.close),
        ),
        if (!_loading && view != null && view.needsUpload)
          AppLoadingButton(
            key: const ValueKey('virustotal-upload-button'),
            loading: _uploading,
            variant: AppLoadingButtonVariant.primary,
            icon: const Icon(Icons.upload_outlined, size: 16),
            onPressed: () => _run(upload: true),
            child: Text(context.l10n.virusTotalUpload),
          ),
      ],
    );
  }
}

class _VtResult extends StatelessWidget {
  const _VtResult({required this.view});

  final _VtView view;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final children = <Widget>[];
    final report = view.report;
    if (report != null) {
      children.add(_ReportSummary(report: report));
    }
    final extension = view.extensionResult;
    if (extension != null) {
      for (final file in extension.files) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppDesignTokens.space8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  style: TextStyle(color: palette.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                _ReportSummary(report: file.report),
              ],
            ),
          ),
        );
      }
      if (extension.uploadReport != null) {
        children.add(_ReportSummary(report: extension.uploadReport!));
      }
      children.add(const SizedBox(height: AppDesignTokens.space8));
      if (extension.findings.isEmpty) {
        children.add(
          Text(
            context.l10n.virusTotalNoStaticFindings,
            style: TextStyle(color: palette.textSecondary, fontSize: 13, height: 1.5),
          ),
        );
      } else {
        children.add(
          Text(
            context.l10n.virusTotalStaticFindings(extension.findings.length),
            style: TextStyle(color: palette.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        );
        for (final finding in extension.findings.take(10)) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${finding.file}:${finding.line} ${finding.pattern}',
                style: TextStyle(color: palette.textSecondary, fontSize: 12.5, height: 1.4),
              ),
            ),
          );
        }
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

class _ReportSummary extends StatelessWidget {
  const _ReportSummary({required this.report});

  final VirusTotalReport report;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    if (!report.found) {
      return Text(
        context.l10n.virusTotalNotFound,
        style: TextStyle(color: palette.textSecondary, fontSize: 13, height: 1.5),
      );
    }
    final detected = report.detected;
    final children = <Widget>[
      Row(
        children: [
          Icon(
            detected > 0 ? Icons.warning_amber_outlined : Icons.check_circle_outline,
            size: 18,
            color: detected > 0 ? palette.error : palette.textPrimary,
          ),
          const SizedBox(width: AppDesignTokens.space8),
          Expanded(
            child: Text(
              detected > 0
                  ? context.l10n.virusTotalDetected(detected, report.total)
                  : context.l10n.virusTotalClean(report.total),
              style: TextStyle(
                color: detected > 0 ? palette.error : palette.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ];
    for (final detection in report.detections.take(5)) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 26),
          child: Text(
            '${detection.engine}: ${detection.result}',
            style: TextStyle(color: palette.textSecondary, fontSize: 12.5, height: 1.4),
          ),
        ),
      );
    }
    if (report.lastAnalysisDate > 0) {
      final date = DateTime.fromMillisecondsSinceEpoch(report.lastAnalysisDate * 1000).toLocal();
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: AppDesignTokens.space8),
          child: Text(
            context.l10n.virusTotalLastAnalysis(
              '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}',
            ),
            style: TextStyle(color: palette.textMuted, fontSize: 12.5),
          ),
        ),
      );
    }
    if (report.permalink.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: AppDesignTokens.space8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: shad.SecondaryButton(
              key: const ValueKey('virustotal-open-report-button'),
              onPressed: () => launchUrl(Uri.parse(report.permalink)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.open_in_new, size: 15),
                  const SizedBox(width: 7),
                  Text(context.l10n.virusTotalOpenReport),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}
