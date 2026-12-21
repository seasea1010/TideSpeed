import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as shad;

import '../../../../l10n/l10n.dart';
import '../../../../shared/theme/app_palette.dart';
import '../../../../shared/widgets/app_dialog.dart';

/// Confirmation shown before any extension install or update.
///
/// Extensions run JavaScript with network, file, ffmpeg and WebView access
/// and there is no permission declaration, sandbox or signature check, so
/// the user must see that before anything is cloned or executed. Returns
/// true only when the user explicitly presses the install/update button.
Future<bool> showExtensionInstallConfirmDialog(
  BuildContext context, {
  String? name,
  String? author,
  String? version,
  String? source,
  bool isUpdate = false,
}) async {
  final overlay = showAppDialog<bool>(
    context: context,
    barrierDismissable: false,
    builder: (dialogContext) => shad.AlertDialog(
      barrierColor: shad.Colors.transparent,
      key: const ValueKey('extension-install-confirm-dialog'),
      title: Text(
        isUpdate ? dialogContext.l10n.extensionUpdateConfirmTitle : dialogContext.l10n.extensionInstallConfirmTitle,
      ),
      content: ExtensionPermissionWarning(name: name, author: author, version: version, source: source),
      actions: [
        shad.SecondaryButton(
          key: const ValueKey('cancel-install-extension-button'),
          onPressed: () => shad.closeOverlay(dialogContext, false),
          child: Text(dialogContext.l10n.cancel),
        ),
        shad.PrimaryButton(
          key: const ValueKey('confirm-install-extension-button'),
          onPressed: () => shad.closeOverlay(dialogContext, true),
          child: Text(isUpdate ? dialogContext.l10n.newVersionUpdate : dialogContext.l10n.extensionInstall),
        ),
      ],
    ),
  );
  return await overlay.future ?? false;
}

/// Formats an extension version with a single leading `v`, whether the
/// manifest stored `1.0.0` or `v1.0.0`.
String formatExtensionVersion(String version) {
  final trimmed = version.trim();
  final bare = trimmed.startsWith('v') || trimmed.startsWith('V') ? trimmed.substring(1).trim() : trimmed;
  return 'v$bare';
}

/// The permission warning body, shared by the confirm dialog, the update
/// dialog and the URL install popover (which deep links land in).
class ExtensionPermissionWarning extends StatelessWidget {
  const ExtensionPermissionWarning({super.key, this.name, this.author, this.version, this.source});

  final String? name;
  final String? author;
  final String? version;
  final String? source;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final l10n = context.l10n;
    final meta = [
      if ((author ?? '').trim().isNotEmpty) author!.trim(),
      if ((version ?? '').trim().isNotEmpty) formatExtensionVersion(version!),
    ].join(' · ');
    final permissions = [
      l10n.extensionPermissionInternet,
      l10n.extensionPermissionFiles,
      l10n.extensionPermissionFfmpeg,
      l10n.extensionPermissionWebView,
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((name ?? '').trim().isNotEmpty)
            Text(
              name!.trim(),
              style: TextStyle(color: palette.textPrimary, fontSize: 14, fontWeight: FontWeight.w700),
            ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(meta, style: TextStyle(color: palette.textSecondary, fontSize: 12)),
          ],
          if ((source ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(source!.trim(), style: TextStyle(color: palette.textSecondary, fontSize: 12)),
          ],
          const SizedBox(height: 12),
          Text(l10n.extensionPermissionWarning),
          const SizedBox(height: 8),
          for (final permission in permissions)
            Padding(padding: const EdgeInsets.only(left: 12, bottom: 2), child: Text('• $permission')),
        ],
      ),
    );
  }
}
