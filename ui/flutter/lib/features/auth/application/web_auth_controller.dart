import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../api/api.dart' as api;
import '../../../api/model/login.dart';

final webAuthControllerProvider = Provider<WebAuthController>((ref) {
  final controller = WebAuthController();
  ref.onDispose(controller.dispose);
  return controller;
});

enum WebLoginFailure { credentials, network }

class WebAuthController extends ChangeNotifier {
  bool _loginRequired = false;
  bool _isLoggingIn = false;
  bool _isLoggingOut = false;

  bool get loginRequired => _loginRequired;
  bool get isLoggingIn => _isLoggingIn;
  bool get isLoggingOut => _isLoggingOut;

  void requireLogin() {
    if (_loginRequired) return;
    _loginRequired = true;
    notifyListeners();
  }

  Future<WebLoginFailure?> login({required String username, required String password}) async {
    if (_isLoggingIn) return null;
    _isLoggingIn = true;
    notifyListeners();
    try {
      await api.login(LoginReq(username: username, password: password));
      return null;
    } on api.ApiTimeoutException {
      return WebLoginFailure.network;
    } catch (_) {
      return WebLoginFailure.credentials;
    } finally {
      _isLoggingIn = false;
      notifyListeners();
    }
  }

  /// Logs out of the web UI: asks the server to invalidate the session
  /// (and clear the cookie), then drops the local authenticated state so
  /// the router sends the user back to the login page. A failed request
  /// must not trap the user in a logged-in UI, so local logout proceeds
  /// either way; the server session then expires on its own.
  Future<void> logout() async {
    if (_isLoggingOut) return;
    _isLoggingOut = true;
    notifyListeners();
    try {
      await api.logout();
    } catch (_) {
      // Best effort only; local logout below still runs.
    } finally {
      _isLoggingOut = false;
      _loginRequired = true;
      notifyListeners();
    }
  }

  void completeLogin() {
    if (!_loginRequired) return;
    _loginRequired = false;
    notifyListeners();
  }
}
