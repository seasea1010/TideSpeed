import 'package:shadcn_flutter/shadcn_flutter.dart' hide Row, Expanded;

import '../../../../l10n/l10n.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../tasks/domain/task_record.dart';
import '../../domain/task_tags.dart';

/// Edits a task's tags as comma-separated text. Returns the new tag list,
/// or null when cancelled.
Future<List<String>?> showTagEditorDialog(BuildContext context, TaskRecord task) async {
  final controller = TextEditingController(text: task.tags.join(', '));
  final result = await showAppDialog<List<String>>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      barrierColor: Colors.transparent,
      title: Text(dialogContext.l10n.editTags),
      content: SizedBox(
        width: (MediaQuery.sizeOf(dialogContext).width - 64).clamp(240.0, 360.0),
        child: AppTextField(controller: controller, autofocus: true, placeholder: Text(dialogContext.l10n.tagsHint)),
      ),
      actions: [
        SecondaryButton(onPressed: () => closeOverlay(dialogContext), child: Text(dialogContext.l10n.cancel)),
        PrimaryButton(
          onPressed: () => closeOverlay(dialogContext, parseTaskTags(controller.text)),
          child: Text(dialogContext.l10n.save),
        ),
      ],
    ),
  ).future;
  controller.dispose();
  return result;
}
