import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Encrypts small secrets the app itself persists (browser state, future
/// tokens).
///
/// On Windows this uses a non-exportable RSA key held in the TPM via the
/// Microsoft Platform Crypto Provider, falling back to DPAPI when no TPM
/// is available. Ciphertext is tagged (`tpm1:` / `dpapi1:` + base64).
///
/// Note: WebView2's own cookie store cannot be re-encrypted by the app;
/// the OS already encrypts it with DPAPI. This only covers data the app
/// saves itself.
///
/// On other platforms [encrypt] returns null and callers keep their
/// existing storage.
class SecureStorage {
  SecureStorage._();

  static const _channel = MethodChannel('tidespeed/secure_storage');

  static bool get isSupported => !kIsWeb && Platform.isWindows;

  static Future<bool> isTpmAvailable() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('isTpmAvailable') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Returns tagged ciphertext, or null when unsupported/failed.
  static Future<String?> encrypt(String plaintext) async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<String>('encrypt', {
        'data': base64Encode(utf8.encode(plaintext)),
      });
    } catch (_) {
      return null;
    }
  }

  /// Decrypts tagged ciphertext from [encrypt]. Returns null on failure
  /// (e.g. TPM cleared, different machine, corrupted data).
  static Future<String?> decrypt(String tagged) async {
    if (!isSupported) return null;
    if (!tagged.startsWith('tpm1:') && !tagged.startsWith('dpapi1:')) {
      return null;
    }
    try {
      final result = await _channel.invokeMethod<String>('decrypt', {'data': tagged});
      if (result == null || result.isEmpty) return null;
      return utf8.decode(base64Decode(result));
    } catch (_) {
      return null;
    }
  }
}
