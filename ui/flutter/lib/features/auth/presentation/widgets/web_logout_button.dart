import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/l10n.dart';
import '../../../../shared/widgets/app_loading_button.dart';
import '../../application/web_auth_controller.dart';

/// Logout button for the web UI. Only the web build has a server session
/// to invalidate, so this renders nothing on other platforms. Tapping it
/// calls POST /api/web/logout (via [WebAuthController.logout]) and returns
/// to the login page even if that request fails.
class WebLogoutButton extends ConsumerWidget {
  const WebLogoutButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!kIsWeb) return const SizedBox.shrink();
    final authController = ref.read(webAuthControllerProvider);
    return ListenableBuilder(
      listenable: authController,
      builder: (context, _) => AppLoadingButton(
        key: const ValueKey('web-logout-button'),
        onPressed: () => unawaited(authController.logout()),
        loading: authController.isLoggingOut,
        icon: const Icon(Icons.logout),
        child: Text(context.l10n.logout),
      ),
    );
  }
}
