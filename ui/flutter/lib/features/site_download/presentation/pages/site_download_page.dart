import 'dart:async';

import 'package:flutter/material.dart' show Icons, SelectableText;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import '../../../../api/model/webpage.dart';
import '../../../../core/capabilities/app_capabilities.dart';
import '../../../../core/utils/breakpoints.dart';
import '../../../../core/window/app_window_chrome.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/theme/app_design_tokens.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../../shared/widgets/app_choice_segmented_control.dart';
import '../../../../shared/widgets/app_form_row.dart';
import '../../../../shared/widgets/app_glass.dart';
import '../../../../shared/widgets/app_number_input.dart';
import '../../../../shared/widgets/app_path_picker_field.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../home/presentation/widgets/primary_rail.dart';

/// "Site download" page: saves a web page as one zip (HTML plus its
/// resources, or HTML only) through the engine's webpage job API.
class SiteDownloadPage extends ConsumerStatefulWidget {
  const SiteDownloadPage({super.key});

  @override
  ConsumerState<SiteDownloadPage> createState() => _SiteDownloadPageState();
}

class _SiteDownloadPageState extends ConsumerState<SiteDownloadPage> {
  final _urlController = TextEditingController();
  final _directoryController = TextEditingController();
  final _maxResourcesController = TextEditingController(text: '200');
  final _maxFileSizeController = TextEditingController(text: '32');
  final _maxTotalSizeController = TextEditingController(text: '256');
  final _concurrencyController = TextEditingController(text: '8');

  String _mode = 'full';
  final Set<String> _exclude = {};
  bool _sameDomainOnly = false;

  WebpageJob? _job;
  String? _error;
  Timer? _pollTimer;

  bool get _running => _job?.isRunning ?? false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDefaultDirectory());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _urlController.dispose();
    _directoryController.dispose();
    _maxResourcesController.dispose();
    _maxFileSizeController.dispose();
    _maxTotalSizeController.dispose();
    _concurrencyController.dispose();
    super.dispose();
  }

  Future<void> _loadDefaultDirectory() async {
    try {
      final config = await ref.read(gopeedServiceProvider).getConfig();
      if (!mounted || _directoryController.text.isNotEmpty) return;
      _directoryController.text = config.downloadDir;
    } catch (_) {
      // The field stays empty; the engine falls back to its configured
      // download directory when no directory is sent.
    }
  }

  Future<void> _start() async {
    if (_running) return;
    final url = _urlController.text.trim();
    final uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        url.contains(RegExp(r'\s'))) {
      setState(() => _error = context.l10n.siteDownloadInvalidUrl);
      return;
    }
    int megabytes(TextEditingController controller) => (int.tryParse(controller.text.trim()) ?? 0) * 1024 * 1024;
    final request = WebpageRequest(
      url: url,
      dir: _directoryController.text.trim(),
      mode: _mode,
      exclude: _exclude.toList(growable: false),
      sameDomainOnly: _sameDomainOnly,
      maxResources: int.tryParse(_maxResourcesController.text.trim()) ?? 0,
      maxResourceBytes: megabytes(_maxFileSizeController),
      maxTotalBytes: megabytes(_maxTotalSizeController),
      concurrency: int.tryParse(_concurrencyController.text.trim()) ?? 0,
    );
    setState(() {
      _error = null;
      _job = null;
    });
    try {
      final service = ref.read(gopeedServiceProvider);
      final id = await service.startWebpageDownload(request);
      if (!mounted) return;
      setState(() => _job = WebpageJob(id: id, url: url));
      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(const Duration(milliseconds: 500), (_) => unawaited(_poll(id)));
      await _poll(id);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _poll(String id) async {
    try {
      final job = await ref.read(gopeedServiceProvider).getWebpageJob(id);
      if (!mounted || _job?.id != id) return;
      setState(() => _job = job);
      if (!job.isRunning) {
        _pollTimer?.cancel();
        _pollTimer = null;
      }
    } catch (error) {
      if (!mounted || _job?.id != id) return;
      _pollTimer?.cancel();
      _pollTimer = null;
      setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isDesktop = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final body = ColoredBox(
      color: AppGlassScope.of(context) ? const Color(0x00000000) : palette.bg,
      child: Row(
        children: [
          if (isDesktop) const PrimaryRail(activeSection: RailSection.siteDownload),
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
                const PrimaryBottomNavigation(activeSection: RailSection.siteDownload),
              ],
            ),
    );
  }

  Widget _buildContent(BuildContext context, {required bool isDesktop}) {
    final palette = AppPalette.of(context);
    final l10n = context.l10n;
    final stacked = !isDesktop;
    final topInset = isDesktop
        ? (AppWindowChrome.reservesHeaderInset ? AppDesignTokens.windowHeaderHeight : 0) +
              AppGlassScope.contentTopInset(context)
        : 0.0;
    final fullMode = _mode == 'full';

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
                    l10n.siteDownload,
                    style: TextStyle(color: palette.textPrimary, fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppDesignTokens.space8),
                  Text(l10n.siteDownloadDescription, style: TextStyle(color: palette.textSecondary, fontSize: 13)),
                  const SizedBox(height: AppDesignTokens.space24),
                  AppFormRow(
                    direction: stacked ? Axis.vertical : Axis.horizontal,
                    label: l10n.siteDownloadUrl,
                    child: AppTextField(
                      key: const ValueKey('site-download-url-input'),
                      controller: _urlController,
                      hintText: l10n.siteDownloadUrlHint,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.go,
                      onSubmitted: (_) => unawaited(_start()),
                    ),
                  ),
                  const SizedBox(height: AppDesignTokens.space16),
                  AppFormRow(
                    direction: stacked ? Axis.vertical : Axis.horizontal,
                    label: l10n.directory,
                    child: AppPathPickerField.downloadDirectory(
                      key: const ValueKey('site-download-directory-component'),
                      fieldKey: const ValueKey('site-download-directory-input'),
                      pickerKey: const ValueKey('site-download-directory-picker'),
                      controller: _directoryController,
                      hintText: l10n.chooseDownloadDirectory,
                    ),
                  ),
                  const SizedBox(height: AppDesignTokens.space16),
                  AppFormRow(
                    direction: stacked ? Axis.vertical : Axis.horizontal,
                    label: l10n.siteDownloadMode,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppChoiceSegmentedControl<String>(
                          key: const ValueKey('site-download-mode'),
                          showIcons: !stacked,
                          value: _mode,
                          buttonKeyPrefix: 'site-download-mode',
                          alignment: WrapAlignment.start,
                          options: [
                            AppChoiceOption(
                              value: 'full',
                              key: 'full',
                              label: l10n.siteDownloadModeFull,
                              icon: Icons.folder_zip_outlined,
                            ),
                            AppChoiceOption(
                              value: 'html',
                              key: 'html',
                              label: l10n.siteDownloadModeHtml,
                              icon: Icons.html_outlined,
                            ),
                          ],
                          onChanged: (value) => setState(() => _mode = value),
                        ),
                        const SizedBox(height: AppDesignTokens.space8),
                        Text(
                          l10n.siteDownloadModeDescription,
                          style: TextStyle(color: palette.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDesignTokens.space16),
                  // Resource settings only apply to a full save; dim them
                  // in HTML-only mode instead of hiding them.
                  Opacity(
                    opacity: fullMode ? 1 : 0.45,
                    child: IgnorePointer(
                      ignoring: !fullMode,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppFormRow(
                            direction: stacked ? Axis.vertical : Axis.horizontal,
                            label: l10n.siteDownloadExclude,
                            child: Wrap(
                              spacing: AppDesignTokens.space16,
                              runSpacing: AppDesignTokens.space8,
                              children: [
                                for (final (category, label) in [
                                  ('images', l10n.siteDownloadExcludeImages),
                                  ('styles', l10n.siteDownloadExcludeStyles),
                                  ('scripts', l10n.siteDownloadExcludeScripts),
                                  ('fonts', l10n.siteDownloadExcludeFonts),
                                  ('media', l10n.siteDownloadExcludeMedia),
                                  ('frames', l10n.siteDownloadExcludeFrames),
                                  ('other', l10n.siteDownloadExcludeOther),
                                ])
                                  _ExcludeToggle(
                                    key: ValueKey('site-download-exclude-$category'),
                                    label: label,
                                    value: _exclude.contains(category),
                                    onChanged: (value) => setState(() {
                                      if (value) {
                                        _exclude.add(category);
                                      } else {
                                        _exclude.remove(category);
                                      }
                                    }),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppDesignTokens.space16),
                          AppFormRow(
                            direction: stacked ? Axis.vertical : Axis.horizontal,
                            label: l10n.siteDownloadSameDomainOnly,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _ExcludeToggle(
                                  key: const ValueKey('site-download-same-domain-only'),
                                  label: l10n.siteDownloadEnable,
                                  value: _sameDomainOnly,
                                  onChanged: (value) => setState(() => _sameDomainOnly = value),
                                ),
                                const SizedBox(height: AppDesignTokens.space4),
                                Text(
                                  l10n.siteDownloadSameDomainOnlyDescription,
                                  style: TextStyle(color: palette.textMuted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppDesignTokens.space16),
                          AppFormRow(
                            direction: stacked ? Axis.vertical : Axis.horizontal,
                            label: l10n.siteDownloadLimits,
                            child: Wrap(
                              spacing: AppDesignTokens.space16,
                              runSpacing: AppDesignTokens.space12,
                              children: [
                                _LimitField(
                                  label: l10n.siteDownloadMaxResources,
                                  controller: _maxResourcesController,
                                  fieldKey: const ValueKey('site-download-max-resources'),
                                  min: 1,
                                  max: 1000,
                                ),
                                _LimitField(
                                  label: l10n.siteDownloadMaxFileSize,
                                  controller: _maxFileSizeController,
                                  fieldKey: const ValueKey('site-download-max-file-size'),
                                  min: 1,
                                  max: 1024,
                                ),
                                _LimitField(
                                  label: l10n.siteDownloadMaxTotalSize,
                                  controller: _maxTotalSizeController,
                                  fieldKey: const ValueKey('site-download-max-total-size'),
                                  min: 1,
                                  max: 4096,
                                ),
                                _LimitField(
                                  label: l10n.siteDownloadConcurrency,
                                  controller: _concurrencyController,
                                  fieldKey: const ValueKey('site-download-concurrency'),
                                  min: 2,
                                  max: 32,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDesignTokens.space24),
                  if (_job != null) ...[_JobStatus(job: _job!), const SizedBox(height: AppDesignTokens.space16)],
                  if (_error != null) ...[
                    _MessageBox(
                      key: const ValueKey('site-download-error'),
                      text: l10n.siteDownloadError(_error!),
                      color: palette.error,
                    ),
                    const SizedBox(height: AppDesignTokens.space16),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: AppPrimaryButton(
                      key: const ValueKey('site-download-start-button'),
                      onPressed: _running ? null : () => unawaited(_start()),
                      leading: _running
                          ? shad.CircularProgressIndicator(color: palette.brandForeground)
                          : const Icon(Icons.download_rounded, size: 16),
                      child: Text(_running ? l10n.siteDownloadRunning : l10n.siteDownloadStart),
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

class _ExcludeToggle extends StatelessWidget {
  const _ExcludeToggle({super.key, required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          shad.Checkbox(
            state: value ? shad.CheckboxState.checked : shad.CheckboxState.unchecked,
            onChanged: (_) => onChanged(!value),
          ),
          const SizedBox(width: AppDesignTokens.space8),
          Text(label, style: TextStyle(color: palette.textSecondary, fontSize: 13)),
        ],
      ),
    );
  }
}

class _LimitField extends StatelessWidget {
  const _LimitField({
    required this.label,
    required this.controller,
    required this.fieldKey,
    required this.min,
    required this.max,
  });

  final String label;
  final TextEditingController controller;
  final Key fieldKey;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SizedBox(
      width: 180,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: palette.textMuted, fontSize: 12)),
          const SizedBox(height: AppDesignTokens.space4),
          AppNumberInput(fieldKey: fieldKey, controller: controller, min: min, max: max),
        ],
      ),
    );
  }
}

class _JobStatus extends StatelessWidget {
  const _JobStatus({required this.job});

  final WebpageJob job;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final l10n = context.l10n;
    final fraction = job.total == 0 ? (job.isDone ? 1.0 : 0.0) : (job.finished / job.total).clamp(0.0, 1.0);
    return AppGlassSurface(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(AppDesignTokens.cardRadius),
      border: Border.all(color: job.isError ? palette.error : palette.border),
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(AppDesignTokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (job.isError)
              Text(
                key: const ValueKey('site-download-job-error'),
                l10n.siteDownloadError(job.error),
                style: TextStyle(color: palette.error, fontSize: 13),
              )
            else if (job.isDone)
              Text(
                key: const ValueKey('site-download-done'),
                l10n.siteDownloadDone,
                style: TextStyle(color: palette.success, fontSize: 13, fontWeight: FontWeight.w600),
              )
            else
              Text(l10n.siteDownloadRunning, style: TextStyle(color: palette.textSecondary, fontSize: 13)),
            const SizedBox(height: AppDesignTokens.space12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 6,
                color: palette.progressTrack,
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: fraction,
                  child: Container(color: palette.brandProgress),
                ),
              ),
            ),
            const SizedBox(height: AppDesignTokens.space8),
            Text(
              key: const ValueKey('site-download-progress'),
              l10n.siteDownloadProgress(job.finished, job.total, job.completed, job.failed.length),
              style: TextStyle(color: palette.textMuted, fontSize: 12),
            ),
            if (job.isDone && job.file.isNotEmpty) ...[
              const SizedBox(height: AppDesignTokens.space8),
              SelectableText(
                key: const ValueKey('site-download-saved-to'),
                l10n.siteDownloadSavedTo(job.file),
                style: TextStyle(color: palette.textSecondary, fontSize: 12),
              ),
            ],
            if (job.failed.isNotEmpty) ...[
              const SizedBox(height: AppDesignTokens.space12),
              Text(
                l10n.siteDownloadFailedResources,
                style: TextStyle(color: palette.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: AppDesignTokens.space4),
              for (final failure in job.failed.take(100))
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: SelectableText(
                    '${failure.url} — ${failure.reason}',
                    style: TextStyle(color: palette.textMuted, fontSize: 12),
                  ),
                ),
              if (job.failed.length > 100)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    l10n.siteDownloadFailedMore(job.failed.length - 100),
                    style: TextStyle(color: palette.textMuted, fontSize: 12),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({super.key, required this.text, required this.color});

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
