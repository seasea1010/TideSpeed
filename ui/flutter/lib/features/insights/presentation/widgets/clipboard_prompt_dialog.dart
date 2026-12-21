import 'package:shadcn_flutter/shadcn_flutter.dart' hide Row, Expanded;

import '../../../../l10n/l10n.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../../shared/widgets/app_dialog.dart';

Future<bool?> showClipboardPromptDialog(BuildContext context, String url) {
  return showAppDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final palette = AppPalette.of(dialogContext);
      return AlertDialog(
        title: Text(dialogContext.l10n.clipboardUrlDetected),
        content: SizedBox(
          width: (MediaQuery.sizeOf(dialogContext).width - 64).clamp(240.0, 400.0),
          child: Text(url, style: TextStyle(color: palette.textSecondary, fontSize: 13)),
        ),
        actions: [
          SecondaryButton(onPressed: () => closeOverlay(dialogContext, false), child: Text(dialogContext.l10n.cancel)),
          PrimaryButton(
            onPressed: () => closeOverlay(dialogContext, true),
            child: Text(dialogContext.l10n.clipboardDownload),
          ),
        ],
      );
    },
  ).future;
}
