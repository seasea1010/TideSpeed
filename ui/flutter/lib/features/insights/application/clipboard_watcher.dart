import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

final _urlPattern = RegExp(r'(https?://[^\s<>"\]]+|magnet:\?[^\s<>"\]]+|ed2k://[^\s<>"\]]+)', caseSensitive: false);

/// First downloadable URL in [text], or null. Trailing punctuation that is
/// usually sentence punctuation, not part of the URL, is trimmed.
String? extractDownloadUrl(String? text) {
  if (text == null) return null;
  final match = _urlPattern.firstMatch(text.trim());
  if (match == null) return null;
  var url = match.group(0)!;
  while (url.isNotEmpty && '.,;:!?。、）」』'.contains(url[url.length - 1])) {
    url = url.substring(0, url.length - 1);
  }
  if (url.endsWith(')') && !url.contains('(')) url = url.substring(0, url.length - 1);
  return url.isEmpty ? null : url;
}

bool get clipboardWatchSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux);

/// Local-only preference (not part of the downloader config): whether the
/// clipboard watcher is on. Default off.
class ClipboardWatchController extends AsyncNotifier<bool> {
  Timer? _timer;
  final _seen = <String>{};
  int? _lastTextHash;
  void Function(String url)? onUrlDetected;

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/tidespeed_prefs.json');
  }

  @override
  Future<bool> build() async {
    ref.onDispose(() => _timer?.cancel());
    var enabled = false;
    try {
      final file = await _file();
      if (await file.exists()) {
        final json = jsonDecode(await file.readAsString());
        enabled = json is Map && json['clipboardWatch'] == true;
      }
    } catch (_) {
      enabled = false;
    }
    if (enabled) _start();
    return enabled;
  }

  Future<void> setEnabled(bool value) async {
    state = AsyncData(value);
    try {
      final file = await _file();
      // Merge into the existing prefs file instead of replacing it, so
      // keys owned by other features survive this toggle.
      var prefs = <String, dynamic>{};
      try {
        if (await file.exists()) {
          final decoded = jsonDecode(await file.readAsString());
          if (decoded is Map<String, dynamic>) prefs = decoded;
        }
      } catch (_) {
        prefs = <String, dynamic>{};
      }
      prefs['clipboardWatch'] = value;
      await file.writeAsString(jsonEncode(prefs));
    } catch (_) {
      // Preference persistence is best-effort; the toggle still applies now.
    }
    if (value) {
      _start();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _start() {
    if (!clipboardWatchSupported || _timer != null) return;
    // Seed with the current clipboard so enabling does not pop up for
    // whatever was copied before.
    unawaited(_poll(seed: true));
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => unawaited(_poll()));
  }

  Future<void> _poll({bool seed = false}) async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text;
      if (text == null) return;
      // Keep only a hash of the last clipboard text: the clipboard may
      // hold passwords or other secrets that must not linger in memory.
      final hash = Object.hash(text.length, text.hashCode);
      if (hash == _lastTextHash) return;
      _lastTextHash = hash;
      final url = extractDownloadUrl(text);
      if (url == null || _seen.contains(url)) return;
      if (_seen.length >= 200) _seen.clear();
      _seen.add(url);
      if (!seed) onUrlDetected?.call(url);
    } catch (_) {
      // Clipboard access can fail transiently; keep polling.
    }
  }
}

final clipboardWatchProvider = AsyncNotifierProvider<ClipboardWatchController, bool>(ClipboardWatchController.new);
