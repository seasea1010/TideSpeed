import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import '../../../../api/model/downloader_config.dart';
import '../../../../core/utils/breakpoints.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/theme/app_design_tokens.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_filter_chip.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_tooltip.dart';

/// Largest accepted bandwidth limit, in KB/s (1 GiB/s).
const int maxBandwidthLimitKBps = 1048576;

/// Why a bandwidth rule dialog input was rejected.
enum BandwidthRuleInputError { invalidTime, sameStartAndEnd, invalidLimit }

/// Parses an `HH:MM` time into minutes after midnight, or null when the
/// text is not a valid time of day. `24:00` is accepted as the end of day.
int? parseBandwidthMinute(String value) {
  final parts = value.trim().split(':');
  if (parts.length != 2) return null;
  final hour = int.tryParse(parts[0].trim());
  final minute = int.tryParse(parts[1].trim());
  if (hour == null || minute == null || hour < 0 || hour > 24 || minute < 0 || minute > 59) return null;
  if (hour == 24 && minute != 0) return null;
  return hour * 60 + minute;
}

/// Validates the bandwidth rule dialog inputs, returning the first problem
/// found or null when the inputs can be saved. The limit must be an integer
/// between 0 (unlimited) and [maxBandwidthLimitKBps].
BandwidthRuleInputError? validateBandwidthRuleInput({
  required String start,
  required String end,
  required String limit,
}) {
  final startMinute = parseBandwidthMinute(start);
  final endMinute = parseBandwidthMinute(end);
  if (startMinute == null || endMinute == null) return BandwidthRuleInputError.invalidTime;
  if (startMinute == endMinute) return BandwidthRuleInputError.sameStartAndEnd;
  final limitKBps = int.tryParse(limit.trim());
  if (limitKBps == null || limitKBps < 0 || limitKBps > maxBandwidthLimitKBps) {
    return BandwidthRuleInputError.invalidLimit;
  }
  return null;
}

/// Time-window rule list editor for the bandwidth schedule. Mirrors the
/// download rules editor's look: rows with move/edit/delete ghost buttons
/// and a secondary add button. The first matching rule wins, so the row
/// order is the priority order.
class BandwidthRulesControl extends StatelessWidget {
  const BandwidthRulesControl({super.key, required this.rules, required this.onChanged});

  final List<BandwidthRule> rules;
  final ValueChanged<List<BandwidthRule>> onChanged;

  void _move(int index, int delta) {
    final next = List<BandwidthRule>.from(rules);
    final rule = next.removeAt(index);
    next.insert(index + delta, rule);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final palette = AppPalette.of(context);
    return SizedBox(
      key: const ValueKey('bandwidth-rules-editor'),
      width: desktop ? AppDesignTokens.settingsFormControlWidth : double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rules.isEmpty)
            Text(context.l10n.bandwidthRulesEmpty, style: TextStyle(color: palette.textSecondary, fontSize: 12)),
          for (var index = 0; index < rules.length; index++) ...[
            if (index > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: shad.Divider(color: palette.border, padding: EdgeInsets.zero),
              ),
            _BandwidthRuleRow(
              key: ValueKey('bandwidth-rule-$index'),
              index: index,
              rule: rules[index],
              onMoveUp: index == 0 ? null : () => _move(index, -1),
              onMoveDown: index == rules.length - 1 ? null : () => _move(index, 1),
              onEdit: () async {
                final edited = await showBandwidthRuleDialog(context, rule: rules[index]);
                if (edited == null) return;
                final next = List<BandwidthRule>.from(rules);
                next[index] = edited;
                onChanged(next);
              },
              onDelete: () => onChanged(List<BandwidthRule>.from(rules)..removeAt(index)),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: desktop ? Alignment.centerRight : Alignment.centerLeft,
            child: shad.SecondaryButton(
              key: const ValueKey('add-bandwidth-rule'),
              onPressed: () async {
                final created = await showBandwidthRuleDialog(context);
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

String _formatMinute(int minute) {
  final m = minute.clamp(0, 24 * 60);
  final hour = (m ~/ 60) % 24;
  final min = m % 60;
  return '${hour.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}';
}

List<String> _weekdayLabels(BuildContext context) {
  final l10n = context.l10n;
  return [
    l10n.weekdaySun,
    l10n.weekdayMon,
    l10n.weekdayTue,
    l10n.weekdayWed,
    l10n.weekdayThu,
    l10n.weekdayFri,
    l10n.weekdaySat,
  ];
}

class _BandwidthRuleRow extends StatelessWidget {
  const _BandwidthRuleRow({
    super.key,
    required this.index,
    required this.rule,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onEdit,
    required this.onDelete,
  });

  final int index;
  final BandwidthRule rule;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _summary(BuildContext context) {
    final labels = _weekdayLabels(context);
    final days = rule.days.isEmpty
        ? context.l10n.bandwidthRuleEveryDay
        : (List<int>.from(rule.days)..sort()).map((d) => labels[d.clamp(0, 6)]).join('・');
    final limit = rule.limitKBps <= 0 ? context.l10n.bandwidthRuleUnlimited : '${rule.limitKBps} KB/s';
    return '$days ${_formatMinute(rule.startMinute)}-${_formatMinute(rule.endMinute)} / $limit';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            _summary(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.textPrimary, fontSize: 13),
          ),
        ),
        const SizedBox(width: 8),
        AppTooltip(
          message: context.l10n.moveUp,
          child: shad.GhostButton(
            key: ValueKey('move-up-bandwidth-rule-$index'),
            density: shad.ButtonDensity.icon,
            onPressed: onMoveUp,
            child: const Icon(Icons.keyboard_arrow_up, size: 17),
          ),
        ),
        AppTooltip(
          message: context.l10n.moveDown,
          child: shad.GhostButton(
            key: ValueKey('move-down-bandwidth-rule-$index'),
            density: shad.ButtonDensity.icon,
            onPressed: onMoveDown,
            child: const Icon(Icons.keyboard_arrow_down, size: 17),
          ),
        ),
        shad.GhostButton(
          key: ValueKey('edit-bandwidth-rule-$index'),
          density: shad.ButtonDensity.icon,
          onPressed: onEdit,
          child: const Icon(Icons.edit_outlined, size: 17),
        ),
        shad.GhostButton(
          key: ValueKey('delete-bandwidth-rule-$index'),
          density: shad.ButtonDensity.icon,
          onPressed: onDelete,
          child: const Icon(Icons.delete_outline, size: 17),
        ),
      ],
    );
  }
}

Future<BandwidthRule?> showBandwidthRuleDialog(BuildContext context, {BandwidthRule? rule}) async {
  final dialog = showAppDialog<BandwidthRule>(
    context: context,
    barrierDismissable: false,
    builder: (_) => _BandwidthRuleDialog(rule: rule),
  );
  return dialog.future;
}

class _BandwidthRuleDialog extends StatefulWidget {
  const _BandwidthRuleDialog({this.rule});

  final BandwidthRule? rule;

  @override
  State<_BandwidthRuleDialog> createState() => _BandwidthRuleDialogState();
}

class _BandwidthRuleDialogState extends State<_BandwidthRuleDialog> {
  late final Set<int> _days = {...?widget.rule?.days};
  late final _start = TextEditingController(text: _formatMinute(widget.rule?.startMinute ?? 9 * 60));
  late final _end = TextEditingController(text: _formatMinute(widget.rule?.endMinute ?? 18 * 60));
  late final _limit = TextEditingController(
    text: (widget.rule?.limitKBps ?? 0) > 0 ? '${widget.rule!.limitKBps}' : '0',
  );
  String? _error;

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    _limit.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = context.l10n;
    final error = validateBandwidthRuleInput(start: _start.text, end: _end.text, limit: _limit.text);
    if (error != null) {
      setState(() {
        _error = switch (error) {
          BandwidthRuleInputError.invalidTime => l10n.bandwidthRuleTimeInvalid,
          BandwidthRuleInputError.sameStartAndEnd => l10n.bandwidthRuleTimeSame,
          BandwidthRuleInputError.invalidLimit => l10n.bandwidthRuleLimitInvalid(maxBandwidthLimitKBps),
        };
      });
      return;
    }
    final rule = BandwidthRule(
      days: _days.toList()..sort(),
      startMinute: parseBandwidthMinute(_start.text)!,
      endMinute: parseBandwidthMinute(_end.text)!,
      limitKBps: int.parse(_limit.text.trim()),
    );
    shad.closeOverlay(context, rule);
  }

  Widget _field(BuildContext context, String label, TextEditingController controller, {String? hint, Key? fieldKey}) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: TextStyle(color: palette.textSecondary, fontSize: 12)),
          const SizedBox(height: 6),
          AppTextField(key: fieldKey, controller: controller, hintText: hint),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = AppPalette.of(context);
    final labels = _weekdayLabels(context);
    return shad.AlertDialog(
      barrierColor: shad.Colors.transparent,
      title: Text(widget.rule == null ? l10n.addBandwidthRule : l10n.editBandwidthRule),
      content: SizedBox(
        key: const ValueKey('bandwidth-rule-dialog'),
        width: (MediaQuery.sizeOf(context).width - 64).clamp(260.0, 420.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.bandwidthRuleDays, style: TextStyle(color: palette.textSecondary, fontSize: 12)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var day = 0; day < 7; day++)
                    AppFilterChip(
                      label: labels[day],
                      selected: _days.contains(day),
                      onPressed: () => setState(() {
                        if (!_days.remove(day)) _days.add(day);
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _field(
                context,
                l10n.bandwidthRuleStart,
                _start,
                hint: '09:00',
                fieldKey: const ValueKey('bandwidth-rule-start'),
              ),
              _field(
                context,
                l10n.bandwidthRuleEnd,
                _end,
                hint: '18:00',
                fieldKey: const ValueKey('bandwidth-rule-end'),
              ),
              _field(
                context,
                l10n.bandwidthRuleLimit,
                _limit,
                hint: '5120',
                fieldKey: const ValueKey('bandwidth-rule-limit'),
              ),
              if (_error != null)
                Text(
                  _error!,
                  key: const ValueKey('bandwidth-rule-error'),
                  style: TextStyle(color: palette.error, fontSize: 12),
                ),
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
