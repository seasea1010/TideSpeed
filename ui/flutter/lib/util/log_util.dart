import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';
import 'package:path/path.dart' as path;
import 'util.dart';

late final Logger logger;

void initLogger() {
  // if is debug mode, don't log to file
  logger = Logger(
    filter: ProductionFilter(),
    printer: _RedactingPrinter(SimplePrinter(printTime: true, colors: false)),
    output: _buildOutput(),
  );
}

/// Masks secrets that can ride along in error messages before they reach a
/// log file or the console: URL query strings and fragments (signed URLs,
/// `api_secret=...`), URL userinfo (`user:pass@host`), Authorization and
/// Cookie headers, and `key=value` / `"key": "value"` pairs whose key names
/// a credential. The scheme, host, and path of a URL stay readable so logs
/// remain useful for debugging.
String redactLogText(String text) {
  var result = text.replaceAllMapped(_urlPattern, (match) => _redactUrl(match.group(0)!));
  result = result.replaceAllMapped(
    _bearerPattern,
    (match) => '${match.group(1)} <redacted>',
  );
  result = result.replaceAllMapped(
    _headerPattern,
    (match) => '${match.group(1)}: <redacted>',
  );
  result = result.replaceAllMapped(
    _secretPairPattern,
    (match) => '${match.group(1)}<redacted>',
  );
  return result;
}

final _urlPattern = RegExp(r'''(?:https?|ftp|magnet):[^\s'"<>]+''', caseSensitive: false);

String _redactUrl(String url) {
  var result = url;
  final schemeEnd = result.indexOf('://');
  if (schemeEnd >= 0) {
    final authorityStart = schemeEnd + 3;
    final pathStart = result.indexOf('/', authorityStart);
    final authorityEnd = pathStart < 0 ? result.length : pathStart;
    final at = result.lastIndexOf('@', authorityEnd);
    if (at >= authorityStart) {
      result = '${result.substring(0, authorityStart)}<redacted>@${result.substring(at + 1)}';
    }
  }
  final queryStart = result.indexOf('?');
  final fragmentStart = result.indexOf('#');
  var cut = result.length;
  if (queryStart >= 0 && queryStart < cut) cut = queryStart;
  if (fragmentStart >= 0 && fragmentStart < cut) cut = fragmentStart;
  if (cut < result.length) {
    result = '${result.substring(0, cut)}?<redacted>';
  }
  return result;
}

final _bearerPattern = RegExp(r'\b(Bearer|Basic)\s+[A-Za-z0-9._~+/=-]+', caseSensitive: false);

/// Whole-line headers; the value runs to the end of the line (a Cookie
/// header carries several `name=value` pairs).
final _headerPattern = RegExp(
  r'\b(authorization|cookie|set-cookie)\s*:[^\n\r]*',
  caseSensitive: false,
);

final _secretPairPattern = RegExp(
  r'''((?:["']?\b(?:api[_-]?secret|api[_-]?key|api[_-]?token|access[_-]?token|'''
  r'''refresh[_-]?token|client[_-]?secret|private[_-]?key|password|passwd|pwd|'''
  r'''secret|token|session|cookie|authorization)\b["']?\s*[:=]\s*))'''
  r'''(?:"[^"]*"|'[^']*'|[^\s,;&}\]]+)''',
  caseSensitive: false,
);

/// Runs every formatted log line through [redactLogText] so no call site
/// has to remember to mask an error object before logging it.
class _RedactingPrinter extends LogPrinter {
  _RedactingPrinter(this._inner);

  final LogPrinter _inner;

  @override
  List<String> log(LogEvent event) => _inner.log(event).map(redactLogText).toList();
}

String logsDir() {
  return path.join(Util.getStorageDir(), 'logs');
}

Directory ensureLogDirectory(String logDirPath) {
  return Directory(logDirPath)..createSync(recursive: true);
}

LogOutput? _buildOutput() {
  // if is debug mode, don't log to file
  if (!kDebugMode && Util.isDesktop()) {
    final logDirPath = logsDir();
    ensureLogDirectory(logDirPath);
    return FileOutput(file: File('$logDirPath/client.log'));
  }
  return null;
}
