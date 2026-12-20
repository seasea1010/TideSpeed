import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/util/log_util.dart';
import 'package:path/path.dart' as path;

void main() {
  late Directory temporaryDirectory;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp('gopeed-log-util-');
  });

  tearDown(() async {
    await temporaryDirectory.delete(recursive: true);
  });

  test('creates the log directory when its parents do not exist', () {
    final logDirPath = path.join(temporaryDirectory.path, 'storage', 'logs');

    final logDirectory = ensureLogDirectory(logDirPath);

    expect(logDirectory.path, logDirPath);
    expect(logDirectory.existsSync(), isTrue);
  });

  test('allows the log directory to be initialized repeatedly', () {
    final logDirPath = path.join(temporaryDirectory.path, 'storage', 'logs');

    ensureLogDirectory(logDirPath);
    final logDirectory = ensureLogDirectory(logDirPath);

    expect(logDirectory.existsSync(), isTrue);
  });

  group('redactLogText', () {
    test('masks URL query strings and fragments but keeps host and path', () {
      expect(
        redactLogText('GET https://example.com/file.zip?token=abc123&x=1 failed'),
        'GET https://example.com/file.zip?<redacted> failed',
      );
      expect(
        redactLogText('https://www.google-analytics.com/mp/collect?measurement_id=G-1&api_secret=shh'),
        'https://www.google-analytics.com/mp/collect?<redacted>',
      );
      expect(redactLogText('open https://example.com/page#section'), 'open https://example.com/page?<redacted>');
      expect(redactLogText('magnet:?xt=urn:btih:abc&tr=udp://tracker.example:80'), 'magnet:?<redacted>');
    });

    test('masks URL userinfo', () {
      expect(
        redactLogText('ftp://user:hunter2@ftp.example.com/pub/file.iso'),
        'ftp://<redacted>@ftp.example.com/pub/file.iso',
      );
    });

    test('masks authorization and cookie headers', () {
      expect(redactLogText('Authorization: Bearer abc.def.ghi'), 'Authorization: <redacted>');
      expect(redactLogText('cookie: session=abc; theme=dark'), 'cookie: <redacted>');
      expect(redactLogText('sent Bearer abc123 to the server'), 'sent Bearer <redacted> to the server');
    });

    test('masks credential key/value pairs', () {
      expect(redactLogText('{"apiToken": "abc123", "port": 9999}'), '{"apiToken": <redacted>, "port": 9999}');
      expect(redactLogText('proxy pwd=hunter2 host=127.0.0.1'), 'proxy pwd=<redacted> host=127.0.0.1');
      expect(redactLogText("password: 'correct horse'"), 'password: <redacted>');
    });

    test('leaves ordinary log text untouched', () {
      const line = 'download finished: 3 tasks, 12.5 MB/s, port 6881';
      expect(redactLogText(line), line);
    });
  });
}
