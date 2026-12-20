import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import '../../../../l10n/l10n.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../../shared/theme/font_service.dart';
import '../../../../shared/theme/system_font_catalog.dart';
import '../../../../shared/widgets/app_choice_segmented_control.dart';
import '../../../../shared/widgets/app_loading_button.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_toast.dart';

enum _FontMode { standard, system, file, google }

/// Font picker with four sources: system default, an installed system font,
/// a font file copied into the app data folder, and Google Fonts (fetched
/// only when the user picks one, then cached locally).
class SettingsFontControl extends StatefulWidget {
  const SettingsFontControl({
    super.key,
    required this.fontFamily,
    required this.fontSource,
    required this.fontLabel,
    required this.onApply,
  });

  final String fontFamily;
  final String fontSource;
  final String fontLabel;

  /// Called with the chosen font, or null for the system default.
  final ValueChanged<FontChoice?> onApply;

  @override
  State<SettingsFontControl> createState() => _SettingsFontControlState();
}

class _SettingsFontControlState extends State<SettingsFontControl> {
  late _FontMode _mode = _modeFor(widget.fontFamily, widget.fontSource);
  final _customController = TextEditingController();
  final _googleController = TextEditingController();
  bool _busy = false;

  static _FontMode _modeFor(String family, String source) {
    if (family.trim().isEmpty) return _FontMode.standard;
    return switch (source) {
      'file' => _FontMode.file,
      'google' => _FontMode.google,
      _ => _FontMode.system,
    };
  }

  @override
  void didUpdateWidget(SettingsFontControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fontFamily != widget.fontFamily || oldWidget.fontSource != widget.fontSource) {
      _mode = _modeFor(widget.fontFamily, widget.fontSource);
    }
  }

  @override
  void dispose() {
    _customController.dispose();
    _googleController.dispose();
    super.dispose();
  }

  void _selectMode(_FontMode mode) {
    setState(() => _mode = mode);
    if (mode == _FontMode.standard) {
      widget.onApply(null);
    }
  }

  Future<void> _pickFile() async {
    final picked = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: FontService.supportedExtensions);
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = await picked.readAsBytes();
      final choice = await FontService.instance.importFontFile(fileName: picked.name, bytes: bytes);
      if (!mounted) return;
      widget.onApply(choice);
    } catch (_) {
      if (mounted) showAppToast(context, context.l10n.fontLoadFailed, type: AppToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _applyGoogle(String family) async {
    final name = family.trim();
    if (name.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final choice = await FontService.instance.fetchGoogleFont(name);
      if (!mounted) return;
      widget.onApply(choice);
    } catch (_) {
      if (mounted) showAppToast(context, context.l10n.fontGoogleFailed, type: AppToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final l10n = context.l10n;
    final noteStyle = TextStyle(color: palette.textSecondary, fontSize: 12, height: 1.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppChoiceSegmentedControl<_FontMode>(
          value: _mode,
          buttonKeyPrefix: 'settings-font-mode',
          alignment: WrapAlignment.start,
          options: [
            AppChoiceOption(
              value: _FontMode.standard,
              key: 'standard',
              label: l10n.fontSystemDefault,
              icon: Icons.text_fields,
            ),
            AppChoiceOption(
              value: _FontMode.system,
              key: 'system',
              label: l10n.fontSystem,
              icon: Icons.font_download_outlined,
            ),
            AppChoiceOption(value: _FontMode.file, key: 'file', label: l10n.fontFile, icon: Icons.upload_file_outlined),
            AppChoiceOption(
              value: _FontMode.google,
              key: 'google',
              label: l10n.fontGoogle,
              icon: Icons.cloud_download_outlined,
            ),
          ],
          onChanged: _selectMode,
        ),
        const SizedBox(height: 12),
        switch (_mode) {
          _FontMode.standard => Text(l10n.fontSystemDefaultDescription, style: noteStyle),
          _FontMode.system => _systemPicker(context),
          _FontMode.file => _filePicker(context, noteStyle),
          _FontMode.google => _googlePicker(context, noteStyle),
        },
      ],
    );
  }

  Widget _systemPicker(BuildContext context) {
    final current = widget.fontSource == 'system' || widget.fontSource.isEmpty ? widget.fontFamily : '';
    return FutureBuilder<List<String>>(
      future: loadSystemFontFamilies(),
      builder: (context, snapshot) {
        final families = snapshot.data ?? kCandidateFontFamilies;
        final items = [if (current.isNotEmpty && !families.contains(current)) current, ...families];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            shad.Select<String>(
              key: const ValueKey('settings-font-system-select'),
              value: current.isEmpty ? null : current,
              placeholder: Text(context.l10n.fontSystem),
              constraints: const BoxConstraints.tightFor(width: 280, height: 36),
              itemBuilder: (context, selected) => Text(
                selected,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: selected),
              ),
              popup: (context) => shad.SelectPopup<String>.builder(
                searchPlaceholder: Text(context.l10n.fontSearchPlaceholder),
                builder: (context, searchQuery) {
                  final query = (searchQuery ?? '').trim().toLowerCase();
                  final visible = query.isEmpty
                      ? items
                      : items.where((family) => family.toLowerCase().contains(query)).toList();
                  return shad.SelectItemList(
                    children: [
                      for (final family in visible)
                        shad.SelectItemButton<String>(
                          value: family,
                          child: Text(family, style: TextStyle(fontFamily: family)),
                        ),
                    ],
                  );
                },
              ),
              onChanged: (selected) {
                if (selected != null) {
                  widget.onApply(FontChoice(family: selected, source: 'system', label: selected));
                }
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    key: const ValueKey('settings-font-custom-input'),
                    controller: _customController,
                    placeholder: Text(context.l10n.fontCustomName),
                  ),
                ),
                const SizedBox(width: 8),
                AppPrimaryButton(
                  onPressed: () {
                    final name = _customController.text.trim();
                    if (name.isNotEmpty) {
                      widget.onApply(FontChoice(family: name, source: 'system', label: name));
                    }
                  },
                  child: Text(context.l10n.confirm),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _filePicker(BuildContext context, TextStyle noteStyle) {
    final currentLabel = widget.fontSource == 'file' ? widget.fontLabel : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AppLoadingButton(
              key: const ValueKey('settings-font-pick-file'),
              onPressed: _busy ? null : _pickFile,
              loading: _busy,
              icon: const Icon(Icons.upload_file_outlined, size: 16),
              child: Text(context.l10n.fontPickFile),
            ),
            if (currentLabel.isNotEmpty) ...[
              const SizedBox(width: 12),
              Flexible(child: Text(context.l10n.fontCurrent(currentLabel), overflow: TextOverflow.ellipsis)),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(context.l10n.fontFileDescription, style: noteStyle),
      ],
    );
  }

  Widget _googlePicker(BuildContext context, TextStyle noteStyle) {
    final current = widget.fontSource == 'google' ? widget.fontFamily : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final family in kGoogleFontCandidates)
              shad.SecondaryButton(
                key: ValueKey('settings-font-google-$family'),
                onPressed: _busy ? null : () => _applyGoogle(family),
                child: Text(family, style: TextStyle(fontFamily: family == current ? family : null)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: AppTextField(
                key: const ValueKey('settings-font-google-input'),
                controller: _googleController,
                placeholder: Text(context.l10n.fontCustomName),
              ),
            ),
            const SizedBox(width: 8),
            AppLoadingButton(
              key: const ValueKey('settings-font-google-apply'),
              onPressed: _busy ? null : () => _applyGoogle(_googleController.text),
              loading: _busy,
              child: Text(context.l10n.fontGoogleApply),
            ),
          ],
        ),
        if (current.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(context.l10n.fontCurrent(current), style: TextStyle(fontFamily: current)),
        ],
        const SizedBox(height: 8),
        Text(context.l10n.fontGoogleDescription, style: noteStyle),
      ],
    );
  }
}
