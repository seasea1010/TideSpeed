import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import '../../../../api/model/downloader_config.dart';
import '../../../../core/utils/breakpoints.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/theme/app_design_tokens.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_path_picker_field.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_tooltip.dart';

/// Largest accepted connection count for a rule action.
const int maxRuleConnections = 256;

/// Largest accepted size condition, in MB (16 TiB).
const int maxRuleSizeMb = 16777216;

/// Protocols a rule condition can select, besides unspecified ('').
const List<String> downloadRuleProtocols = ['http', 'bt', 'ftp', 'hls', 'ed2k'];

/// Why a download rule dialog input was rejected.
enum DownloadRuleInputError { invalidConnections, invalidSize, sizeRange, invalidLabels }

/// Parses `key=value` label lines (one per line, blank lines ignored) into
/// a map, or returns null when a non-blank line has no `=` or an empty key.
Map<String, String>? parseRuleLabels(String text) {
  final labels = <String, String>{};
  for (final line in text.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    final separator = trimmed.indexOf('=');
    if (separator <= 0) return null;
    final key = trimmed.substring(0, separator).trim();
    if (key.isEmpty || key.contains(RegExp(r'\s'))) return null;
    labels[key] = trimmed.substring(separator + 1).trim();
  }
  return labels;
}

/// Validates the numeric and label inputs of the rule dialog, returning the
/// first problem found or null when the inputs can be saved. Empty numeric
/// fields mean "unspecified"; connections must be 1..[maxRuleConnections]
/// and sizes 0..[maxRuleSizeMb] MB with min not above max.
DownloadRuleInputError? validateDownloadRuleInput({
  required String connections,
  required String minSizeMb,
  required String maxSizeMb,
  required String labels,
}) {
  final connectionsText = connections.trim();
  if (connectionsText.isNotEmpty) {
    final value = int.tryParse(connectionsText);
    if (value == null || value < 1 || value > maxRuleConnections) {
      return DownloadRuleInputError.invalidConnections;
    }
  }
  int? parseSize(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    final value = int.tryParse(trimmed);
    return (value == null || value < 0 || value > maxRuleSizeMb) ? null : value;
  }

  final min = parseSize(minSizeMb);
  final max = parseSize(maxSizeMb);
  if (min == null || max == null) return DownloadRuleInputError.invalidSize;
  if (min > 0 && max > 0 && min > max) return DownloadRuleInputError.sizeRange;
  if (parseRuleLabels(labels) == null) return DownloadRuleInputError.invalidLabels;
  return null;
}

/// Rule list editor for the automation rules. The first matching enabled
/// rule wins at task creation; order here is the priority order.
class DownloadRulesControl extends StatelessWidget {
  const DownloadRulesControl({
    super.key,
    required this.rules,
    required this.onChanged,
    this.categories = const [],
    this.categoryDisplayName,
  });

  final List<DownloadRule> rules;
  final ValueChanged<List<DownloadRule>> onChanged;

  /// Configured download categories offered in the rule dialog.
  final List<DownloadCategory> categories;

  /// Localized display name for a category, as in the categories editor.
  final String Function(DownloadCategory category)? categoryDisplayName;

  void _move(int index, int delta) {
    final next = List<DownloadRule>.from(rules);
    final rule = next.removeAt(index);
    next.insert(index + delta, rule);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final palette = AppPalette.of(context);
    return SizedBox(
      key: const ValueKey('download-rules-editor'),
      width: desktop ? AppDesignTokens.settingsFormControlWidth : double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rules.isEmpty)
            Text(context.l10n.downloadRulesEmpty, style: TextStyle(color: palette.textSecondary, fontSize: 12)),
          for (var index = 0; index < rules.length; index++) ...[
            if (index > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: shad.Divider(color: palette.border, padding: EdgeInsets.zero),
              ),
            _RuleRow(
              key: ValueKey('download-rule-$index'),
              index: index,
              rule: rules[index],
              onMoveUp: index == 0 ? null : () => _move(index, -1),
              onMoveDown: index == rules.length - 1 ? null : () => _move(index, 1),
              onToggle: (enabled) {
                final next = List<DownloadRule>.from(rules);
                next[index] = _copyRule(rules[index], enabled: enabled);
                onChanged(next);
              },
              onEdit: () async {
                final edited = await showDownloadRuleDialog(
                  context,
                  rule: rules[index],
                  categories: categories,
                  categoryDisplayName: categoryDisplayName,
                );
                if (edited == null) return;
                final next = List<DownloadRule>.from(rules);
                next[index] = edited;
                onChanged(next);
              },
              onDelete: () => onChanged(List<DownloadRule>.from(rules)..removeAt(index)),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: desktop ? Alignment.centerRight : Alignment.centerLeft,
            child: shad.SecondaryButton(
              key: const ValueKey('add-download-rule'),
              onPressed: () async {
                final created = await showDownloadRuleDialog(
                  context,
                  categories: categories,
                  categoryDisplayName: categoryDisplayName,
                );
                if (created == null) return;
                onChanged([...rules, created]);
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add, size: 17),
                  const SizedBox(width: AppDesignTokens.space8),
                  Text(context.l10n.add),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

DownloadRule _copyRule(DownloadRule rule, {bool? enabled}) {
  return DownloadRule(
    id: rule.id,
    name: rule.name,
    enabled: enabled ?? rule.enabled,
    extensions: List.of(rule.extensions),
    nameContains: rule.nameContains,
    host: rule.host,
    minSize: rule.minSize,
    maxSize: rule.maxSize,
    protocol: rule.protocol,
    action: DownloadRuleAction(
      path: rule.action.path,
      category: rule.action.category,
      connections: rule.action.connections,
      startPaused: rule.action.startPaused,
      labels: Map.of(rule.action.labels),
    ),
  );
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    super.key,
    required this.index,
    required this.rule,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final int index;
  final DownloadRule rule;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _summary(BuildContext context) {
    final conditions = <String>[
      if (rule.extensions.isNotEmpty) rule.extensions.map((e) => '.$e').join(' '),
      if (rule.nameContains.isNotEmpty) '"${rule.nameContains}"',
      if (rule.host.isNotEmpty) rule.host,
      if (rule.protocol.isNotEmpty) rule.protocol,
      if (rule.minSize > 0) '>= ${_formatBytes(rule.minSize)}',
      if (rule.maxSize > 0) '<= ${_formatBytes(rule.maxSize)}',
    ];
    final actions = <String>[
      if (rule.action.path.isNotEmpty) rule.action.path,
      if (rule.action.category.isNotEmpty) rule.action.category,
      if (rule.action.connections > 0) '${rule.action.connections}',
      if (rule.action.labels.isNotEmpty)
        rule.action.labels.entries.map((entry) => '${entry.key}=${entry.value}').join(', '),
      if (rule.action.startPaused) context.l10n.ruleStartPaused,
    ];
    return '${conditions.isEmpty ? context.l10n.ruleConditionAll : conditions.join(' / ')} -> ${actions.join(' / ')}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rule.name.isEmpty ? context.l10n.downloadRule : rule.name,
                style: TextStyle(color: palette.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                _summary(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        shad.Switch(value: rule.enabled, onChanged: onToggle),
        AppTooltip(
          message: context.l10n.moveUp,
          child: shad.GhostButton(
            key: ValueKey('move-up-download-rule-$index'),
            density: shad.ButtonDensity.icon,
            onPressed: onMoveUp,
            child: const Icon(Icons.keyboard_arrow_up, size: 17),
          ),
        ),
        AppTooltip(
          message: context.l10n.moveDown,
          child: shad.GhostButton(
            key: ValueKey('move-down-download-rule-$index'),
            density: shad.ButtonDensity.icon,
            onPressed: onMoveDown,
            child: const Icon(Icons.keyboard_arrow_down, size: 17),
          ),
        ),
        shad.GhostButton(
          key: ValueKey('edit-download-rule-$index'),
          density: shad.ButtonDensity.icon,
          onPressed: onEdit,
          child: const Icon(Icons.edit_outlined, size: 17),
        ),
        shad.GhostButton(
          key: ValueKey('delete-download-rule-$index'),
          density: shad.ButtonDensity.icon,
          onPressed: onDelete,
          child: const Icon(Icons.delete_outline, size: 17),
        ),
      ],
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes >= 1 << 30) return '${(bytes / (1 << 30)).toStringAsFixed(1)} GB';
  if (bytes >= 1 << 20) return '${(bytes / (1 << 20)).toStringAsFixed(1)} MB';
  if (bytes >= 1 << 10) return '${(bytes / (1 << 10)).toStringAsFixed(1)} KB';
  return '$bytes B';
}

Future<DownloadRule?> showDownloadRuleDialog(
  BuildContext context, {
  DownloadRule? rule,
  List<DownloadCategory> categories = const [],
  String Function(DownloadCategory category)? categoryDisplayName,
}) async {
  final dialog = showAppDialog<DownloadRule>(
    context: context,
    barrierDismissable: false,
    builder: (_) => _DownloadRuleDialog(rule: rule, categories: categories, categoryDisplayName: categoryDisplayName),
  );
  return dialog.future;
}

class _DownloadRuleDialog extends StatefulWidget {
  const _DownloadRuleDialog({this.rule, this.categories = const [], this.categoryDisplayName});

  final DownloadRule? rule;
  final List<DownloadCategory> categories;
  final String Function(DownloadCategory category)? categoryDisplayName;

  @override
  State<_DownloadRuleDialog> createState() => _DownloadRuleDialogState();
}

class _DownloadRuleDialogState extends State<_DownloadRuleDialog> {
  late final _name = TextEditingController(text: widget.rule?.name ?? '');
  late final _extensions = TextEditingController(text: widget.rule?.extensions.join(', ') ?? '');
  late final _nameContains = TextEditingController(text: widget.rule?.nameContains ?? '');
  late final _host = TextEditingController(text: widget.rule?.host ?? '');
  late String _protocol = (widget.rule?.protocol ?? '').trim().toLowerCase();
  late final _minSizeMb = TextEditingController(
    text: (widget.rule?.minSize ?? 0) > 0 ? '${widget.rule!.minSize ~/ (1 << 20)}' : '',
  );
  late final _maxSizeMb = TextEditingController(
    text: (widget.rule?.maxSize ?? 0) > 0 ? '${widget.rule!.maxSize ~/ (1 << 20)}' : '',
  );
  late final _path = TextEditingController(text: widget.rule?.action.path ?? '');
  late String _category = widget.rule?.action.category ?? '';
  late final _connections = TextEditingController(
    text: (widget.rule?.action.connections ?? 0) > 0 ? '${widget.rule!.action.connections}' : '',
  );
  late final _labels = TextEditingController(
    text: (widget.rule?.action.labels ?? const <String, String>{}).entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('\n'),
  );
  late bool _startPaused = widget.rule?.action.startPaused ?? false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _extensions,
      _nameContains,
      _host,
      _minSizeMb,
      _maxSizeMb,
      _path,
      _connections,
      _labels,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Protocol options: unspecified, the known protocols, plus the rule's
  /// current value when it is not one of them so editing never drops it.
  List<String> get _protocolOptions => [
    '',
    ...downloadRuleProtocols,
    if (_protocol.isNotEmpty && !downloadRuleProtocols.contains(_protocol)) _protocol,
  ];

  /// Category options as value -> display label. The saved value is the
  /// category name, or its nameKey for built-ins without a name; the
  /// backend accepts both. A current value matching no configured
  /// category stays as its own option so editing never drops it.
  Map<String, String> _categoryOptions(BuildContext context) {
    final options = <String, String>{'': context.l10n.ruleUnspecified};
    for (final category in widget.categories) {
      if (category.isDeleted) continue;
      final value = category.name.isNotEmpty ? category.name : (category.nameKey ?? '');
      if (value.isEmpty) continue;
      options.putIfAbsent(
        value,
        () =>
            widget.categoryDisplayName?.call(category) ??
            (category.name.isNotEmpty ? category.name : category.nameKey!),
      );
    }
    if (_category.isNotEmpty) options.putIfAbsent(_category, () => _category);
    return options;
  }

  int _parseMb(String value) {
    final mb = int.tryParse(value.trim()) ?? 0;
    return mb <= 0 ? 0 : mb << 20;
  }

  void _submit() {
    final l10n = context.l10n;
    final error = validateDownloadRuleInput(
      connections: _connections.text,
      minSizeMb: _minSizeMb.text,
      maxSizeMb: _maxSizeMb.text,
      labels: _labels.text,
    );
    if (error != null) {
      setState(() {
        _error = switch (error) {
          DownloadRuleInputError.invalidConnections => l10n.ruleConnectionsInvalid(maxRuleConnections),
          DownloadRuleInputError.invalidSize => l10n.ruleSizeInvalid(maxRuleSizeMb),
          DownloadRuleInputError.sizeRange => l10n.ruleSizeRangeInvalid,
          DownloadRuleInputError.invalidLabels => l10n.ruleLabelsInvalid,
        };
      });
      return;
    }
    final rule = DownloadRule(
      id: widget.rule?.id ?? '',
      name: _name.text.trim(),
      enabled: widget.rule?.enabled ?? true,
      extensions: _extensions.text
          .split(RegExp(r'[,\s]+'))
          .map((e) => e.trim().replaceFirst(RegExp(r'^\.'), '').toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList(),
      nameContains: _nameContains.text.trim(),
      host: _host.text.trim(),
      minSize: _parseMb(_minSizeMb.text),
      maxSize: _parseMb(_maxSizeMb.text),
      protocol: _protocol,
      action: DownloadRuleAction(
        path: _path.text.trim(),
        category: _category,
        connections: int.tryParse(_connections.text.trim()) ?? 0,
        startPaused: _startPaused,
        labels: parseRuleLabels(_labels.text) ?? const {},
      ),
    );
    shad.closeOverlay(context, rule);
  }

  Widget _labeled(BuildContext context, String label, Widget child) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: TextStyle(color: palette.textSecondary, fontSize: 12)),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  Widget _field(
    BuildContext context,
    String label,
    TextEditingController controller, {
    String? hint,
    Key? fieldKey,
    int? maxLines,
  }) {
    return _labeled(
      context,
      label,
      AppTextField(key: fieldKey, controller: controller, hintText: hint, maxLines: maxLines),
    );
  }

  Widget _selectField(
    BuildContext context, {
    required String label,
    required Key selectKey,
    required String value,
    required Map<String, String> options,
    required ValueChanged<String> onChanged,
  }) {
    return _labeled(
      context,
      label,
      LayoutBuilder(
        builder: (context, constraints) => shad.Select<String>(
          key: selectKey,
          value: value,
          constraints: BoxConstraints.tightFor(width: constraints.maxWidth, height: 36),
          popupConstraints: const BoxConstraints(maxHeight: 240),
          itemBuilder: (context, selected) =>
              Text(options[selected] ?? selected, maxLines: 1, overflow: TextOverflow.ellipsis),
          popup: (context) => shad.SelectPopup<String>(
            items: shad.SelectItemList(
              children: [
                for (final entry in options.entries)
                  shad.SelectItemButton<String>(
                    value: entry.key,
                    child: Text(entry.value, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
              ],
            ),
          ),
          onChanged: (selected) {
            if (selected != null) onChanged(selected);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = AppPalette.of(context);
    return shad.AlertDialog(
      barrierColor: shad.Colors.transparent,
      title: Text(widget.rule == null ? l10n.addDownloadRule : l10n.editDownloadRule),
      content: SizedBox(
        key: const ValueKey('download-rule-dialog'),
        width: (MediaQuery.sizeOf(context).width - 64).clamp(260.0, 420.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(context, l10n.ruleName, _name),
              _field(context, l10n.ruleExtensions, _extensions, hint: 'zip, 7z'),
              _field(context, l10n.ruleNameContains, _nameContains),
              _field(context, l10n.ruleHost, _host, hint: 'github.com'),
              _selectField(
                context,
                label: l10n.ruleProtocol,
                selectKey: const ValueKey('download-rule-protocol-select'),
                value: _protocol,
                options: {
                  for (final protocol in _protocolOptions) protocol: protocol.isEmpty ? l10n.ruleUnspecified : protocol,
                },
                onChanged: (value) => setState(() => _protocol = value),
              ),
              _field(context, l10n.ruleMinSizeMb, _minSizeMb, fieldKey: const ValueKey('download-rule-min-size')),
              _field(context, l10n.ruleMaxSizeMb, _maxSizeMb, fieldKey: const ValueKey('download-rule-max-size')),
              _labeled(
                context,
                l10n.ruleSavePath,
                AppPathPickerField.downloadDirectory(
                  fieldKey: const ValueKey('download-rule-path'),
                  pickerKey: const ValueKey('download-rule-path-picker'),
                  controller: _path,
                  desktopWidth: AppDesignTokens.settingsFormControlWidth,
                  allowAndroidEditing: true,
                ),
              ),
              _selectField(
                context,
                label: l10n.ruleCategory,
                selectKey: const ValueKey('download-rule-category-select'),
                value: _category,
                options: _categoryOptions(context),
                onChanged: (value) => setState(() => _category = value),
              ),
              _field(
                context,
                l10n.ruleConnections,
                _connections,
                fieldKey: const ValueKey('download-rule-connections'),
              ),
              _field(
                context,
                l10n.ruleLabels,
                _labels,
                hint: l10n.ruleLabelsHint,
                fieldKey: const ValueKey('download-rule-labels'),
                maxLines: 3,
              ),
              Row(
                children: [
                  Expanded(child: Text(l10n.ruleStartPaused, style: const TextStyle(fontSize: 13))),
                  shad.Switch(value: _startPaused, onChanged: (value) => setState(() => _startPaused = value)),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  key: const ValueKey('download-rule-error'),
                  style: TextStyle(color: palette.error, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        shad.SecondaryButton(onPressed: () => shad.closeOverlay(context), child: Text(l10n.cancel)),
        AppPrimaryButton(onPressed: _submit, child: Text(l10n.save)),
      ],
    );
  }
}
