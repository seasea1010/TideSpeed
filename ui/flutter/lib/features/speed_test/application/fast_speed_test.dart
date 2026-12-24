import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Fast.com (Netflix Open Connect) connection test.
///
/// Nothing here runs on its own: every request is made from [run], which the
/// page only calls after the user presses the start button. The discovery
/// flow mirrors the seasea Fast.com browser extension: try the known token
/// first (one request), and only if that fails scrape the current token out
/// of fast.com's JS bundle and retry.
enum SpeedTestPhase { discovering, ping, download, upload, done }

enum SpeedTestErrorCode { serverDiscovery, ping, download, upload, cancelled }

class SpeedTestException implements Exception {
  const SpeedTestException(this.code, [this.detail]);

  final SpeedTestErrorCode code;
  final String? detail;

  @override
  String toString() => 'SpeedTestException($code, $detail)';
}

class SpeedTestProgress {
  const SpeedTestProgress({
    required this.phase,
    this.serverLabel,
    this.pingMs,
    this.jitterMs,
    this.downloadMbps,
    this.uploadMbps,
  });

  final SpeedTestPhase phase;
  final String? serverLabel;
  final double? pingMs;
  final double? jitterMs;

  /// Live (or final, once the phase has passed) throughput in Mbps.
  final double? downloadMbps;
  final double? uploadMbps;
}

class SpeedTestResult {
  const SpeedTestResult({
    required this.serverLabel,
    required this.pingMs,
    required this.jitterMs,
    required this.downloadMbps,
    required this.uploadMbps,
  });

  final String serverLabel;
  final double pingMs;
  final double jitterMs;
  final double downloadMbps;
  final double uploadMbps;
}

class FastTarget {
  const FastTarget({required this.url, required this.label});

  final String url;
  final String label;
}

const _fallbackToken = 'YXNkZmFzZGxmbnNkYWZoYXNkZmhrYWxm';
const _rangeBytes = 26214400; // 25 MiB, same as the extension / fast.com.
const _downloadThreads = 4;
const _uploadThreads = 3;
const _phaseDuration = Duration(seconds: 8);
const _warmup = Duration(milliseconds: 1500);

String? extractBundleName(String html) => RegExp(r'app-[A-Za-z0-9_-]+\.js').firstMatch(html)?.group(0);

String? extractToken(String bundleJs) => RegExp(r'token\s*:\s*"([^"]+)"').firstMatch(bundleJs)?.group(1);

bool isFastTarget(String url) {
  final uri = Uri.tryParse(url);
  return uri != null && uri.scheme == 'https' && uri.host.endsWith('.nflxvideo.net');
}

String rangeUrl(String targetUrl, int bytes) {
  final uri = Uri.parse(targetUrl);
  final path = uri.path.replaceAll(RegExp(r'/$'), '');
  return uri.replace(path: '$path/range/0-$bytes').toString();
}

String _withNonce(String url) => '$url${url.contains('?') ? '&' : '?'}n=${math.Random().nextDouble()}';

double medianOf(List<double> values) {
  if (values.isEmpty) return 0;
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
}

double jitterOf(List<double> values) {
  if (values.length < 2) return 0;
  var sum = 0.0;
  for (var i = 1; i < values.length; i++) {
    sum += (values[i] - values[i - 1]).abs();
  }
  return sum / (values.length - 1);
}

class FastSpeedTest {
  FastSpeedTest({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              // A speed test must never be served from a cache or follow a
              // redirect to some other host than the validated target.
              followRedirects: false,
              headers: const {'Cache-Control': 'no-store'},
            ),
          );

  final Dio _dio;

  Future<SpeedTestResult> run({
    required void Function(SpeedTestProgress progress) onProgress,
    required CancelToken cancelToken,
  }) async {
    void emit(SpeedTestPhase phase, {String? server, double? ping, double? jitter, double? down, double? up}) {
      onProgress(
        SpeedTestProgress(
          phase: phase,
          serverLabel: server,
          pingMs: ping,
          jitterMs: jitter,
          downloadMbps: down,
          uploadMbps: up,
        ),
      );
    }

    emit(SpeedTestPhase.discovering);
    final targets = await _discoverTargets(cancelToken);
    final server = targets.first.label;

    emit(SpeedTestPhase.ping, server: server);
    final pings = await _measurePing(targets, cancelToken);
    if (pings.isEmpty) {
      throw const SpeedTestException(SpeedTestErrorCode.ping);
    }
    final ping = medianOf(pings);
    final jitter = jitterOf(pings);

    emit(SpeedTestPhase.download, server: server, ping: ping, jitter: jitter);
    final download = await _measureDownload(
      targets,
      cancelToken,
      onLive: (mbps) => emit(SpeedTestPhase.download, server: server, ping: ping, jitter: jitter, down: mbps),
    );

    emit(SpeedTestPhase.upload, server: server, ping: ping, jitter: jitter, down: download);
    final upload = await _measureUpload(
      targets,
      cancelToken,
      onLive: (mbps) =>
          emit(SpeedTestPhase.upload, server: server, ping: ping, jitter: jitter, down: download, up: mbps),
    );

    emit(SpeedTestPhase.done, server: server, ping: ping, jitter: jitter, down: download, up: upload);
    return SpeedTestResult(
      serverLabel: server,
      pingMs: ping,
      jitterMs: jitter,
      downloadMbps: download,
      uploadMbps: upload,
    );
  }

  Future<List<FastTarget>> _discoverTargets(CancelToken cancelToken) async {
    try {
      return await _fetchTargets(_fallbackToken, cancelToken);
    } on SpeedTestException catch (first) {
      if (first.code == SpeedTestErrorCode.cancelled) rethrow;
      // The known token may have rotated; scrape the current one and retry
      // exactly once, like the extension does.
      try {
        final page = await _getText('https://fast.com/', cancelToken);
        final bundle = extractBundleName(page);
        if (bundle == null) rethrow;
        final script = await _getText('https://fast.com/$bundle', cancelToken);
        final token = extractToken(script);
        if (token == null || token == _fallbackToken) rethrow;
        return await _fetchTargets(token, cancelToken);
      } on SpeedTestException catch (error) {
        if (error.code == SpeedTestErrorCode.cancelled) rethrow;
        throw first;
      }
    }
  }

  Future<String> _getText(String url, CancelToken cancelToken) async {
    try {
      final response = await _dio.get<String>(
        url,
        cancelToken: cancelToken,
        options: Options(responseType: ResponseType.plain, receiveTimeout: const Duration(seconds: 10)),
      );
      return response.data ?? '';
    } on DioException catch (error) {
      throw _mapError(error, SpeedTestErrorCode.serverDiscovery);
    }
  }

  Future<List<FastTarget>> _fetchTargets(String token, CancelToken cancelToken) async {
    final Response<dynamic> response;
    try {
      response = await _dio.get<dynamic>(
        'https://api.fast.com/netflix/speedtest/v2',
        queryParameters: {'https': 'true', 'token': token, 'urlCount': '5'},
        cancelToken: cancelToken,
        options: Options(receiveTimeout: const Duration(seconds: 10)),
      );
    } on DioException catch (error) {
      throw _mapError(error, SpeedTestErrorCode.serverDiscovery);
    }
    final data = response.data;
    final rawTargets = data is Map ? data['targets'] : null;
    final targets = <FastTarget>[];
    if (rawTargets is List) {
      for (final raw in rawTargets) {
        if (raw is! Map) continue;
        final url = raw['url'];
        if (url is! String || !isFastTarget(url)) continue;
        final location = raw['location'];
        var label = 'fast.com';
        if (location is Map) {
          final parts = [location['city'], location['country']].whereType<String>().where((s) => s.isNotEmpty);
          if (parts.isNotEmpty) label = parts.join(', ');
        }
        targets.add(FastTarget(url: url, label: label));
      }
    }
    if (targets.isEmpty) {
      throw SpeedTestException(SpeedTestErrorCode.serverDiscovery, 'HTTP ${response.statusCode}');
    }
    return targets;
  }

  Future<List<double>> _measurePing(List<FastTarget> targets, CancelToken cancelToken) async {
    final url = rangeUrl(targets.first.url, 0);
    final samples = <double>[];
    for (var i = 0; i < 5; i++) {
      if (cancelToken.isCancelled) {
        throw const SpeedTestException(SpeedTestErrorCode.cancelled);
      }
      final watch = Stopwatch()..start();
      try {
        await _dio.head<dynamic>(
          _withNonce(url),
          cancelToken: cancelToken,
          options: Options(receiveTimeout: const Duration(seconds: 5), validateStatus: (s) => s != null && s < 400),
        );
        watch.stop();
        samples.add(watch.elapsedMicroseconds / 1000);
      } on DioException catch (error) {
        if (error.type == DioExceptionType.cancel) {
          throw const SpeedTestException(SpeedTestErrorCode.cancelled);
        }
        // A single failed probe should not kill the test; the caller
        // decides based on how many samples survived.
      }
    }
    return samples;
  }

  Future<double> _measureDownload(
    List<FastTarget> targets,
    CancelToken cancelToken, {
    required void Function(double mbps) onLive,
  }) {
    return _measureThroughput(
      cancelToken: cancelToken,
      onLive: onLive,
      errorCode: SpeedTestErrorCode.download,
      threads: _downloadThreads,
      worker: (index, token, counter) async {
        final url = _withNonce(rangeUrl(targets[index % targets.length].url, _rangeBytes));
        var counted = 0;
        try {
          final response = await _dio.get<ResponseBody>(
            url,
            cancelToken: token,
            options: Options(
              responseType: ResponseType.stream,
              receiveTimeout: _phaseDuration + const Duration(seconds: 5),
              validateStatus: (s) => s != null && s >= 200 && s < 300,
            ),
          );
          await for (final chunk in response.data!.stream) {
            counted += chunk.length;
            counter.add(chunk.length);
          }
          return true;
        } on DioException catch (error) {
          if (error.type == DioExceptionType.cancel) rethrow;
          // Bytes from a failed response must not inflate the result
          // (the extension had exactly this bug).
          counter.add(-counted);
          return false;
        }
      },
    );
  }

  Future<double> _measureUpload(
    List<FastTarget> targets,
    CancelToken cancelToken, {
    required void Function(double mbps) onLive,
  }) {
    // One shared 1 MiB block, re-sent; contents do not matter.
    final block = Uint8List(1024 * 1024);
    return _measureThroughput(
      cancelToken: cancelToken,
      onLive: onLive,
      errorCode: SpeedTestErrorCode.upload,
      threads: _uploadThreads,
      worker: (index, token, counter) async {
        final url = _withNonce(rangeUrl(targets[index % targets.length].url, _rangeBytes));
        var counted = 0;
        var lastSent = 0;
        try {
          await _dio.post<dynamic>(
            url,
            data: Stream<List<int>>.fromIterable(List.filled(_rangeBytes ~/ block.length, block)),
            cancelToken: token,
            options: Options(
              headers: {
                Headers.contentLengthHeader: _rangeBytes,
                Headers.contentTypeHeader: 'application/octet-stream',
              },
              sendTimeout: _phaseDuration + const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 10),
              validateStatus: (s) => s != null && s >= 200 && s < 300,
            ),
            onSendProgress: (sent, _) {
              final delta = sent - lastSent;
              if (delta > 0) {
                counted += delta;
                counter.add(delta);
              }
              lastSent = sent;
            },
          );
          // A completed upload that reported no progress does not count.
          if (counted == 0) return false;
          return true;
        } on DioException catch (error) {
          if (error.type == DioExceptionType.cancel) rethrow;
          counter.add(-counted);
          return false;
        }
      },
    );
  }

  /// Runs [threads] workers until the phase deadline, restarting each one
  /// as it finishes, and returns Mbps measured after the warm-up window so
  /// connection ramp-up does not drag the result down.
  Future<double> _measureThroughput({
    required CancelToken cancelToken,
    required void Function(double mbps) onLive,
    required SpeedTestErrorCode errorCode,
    required int threads,
    required Future<bool> Function(int index, CancelToken token, _ByteCounter counter) worker,
  }) async {
    final counter = _ByteCounter();
    final phaseToken = CancelToken();
    final watch = Stopwatch()..start();
    var deadlineReached = false;
    var userCancelled = false;

    unawaited(
      cancelToken.whenCancel.then((_) {
        userCancelled = true;
        if (!phaseToken.isCancelled) phaseToken.cancel('user');
      }),
    );
    final deadline = Timer(_phaseDuration, () {
      deadlineReached = true;
      if (!phaseToken.isCancelled) phaseToken.cancel('deadline');
    });

    int? warmupBytes;
    Duration? warmupAt;
    final ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final elapsed = watch.elapsed;
      if (warmupBytes == null && elapsed >= _warmup) {
        warmupBytes = counter.bytes;
        warmupAt = elapsed;
      }
      final baseBytes = warmupBytes ?? 0;
      final baseAt = warmupAt ?? Duration.zero;
      final seconds = (elapsed - baseAt).inMicroseconds / 1e6;
      if (seconds > 0.2) {
        onLive((counter.bytes - baseBytes) * 8 / seconds / 1e6);
      }
    });

    var successes = 0;
    Future<void> runWorker(int index) async {
      var failures = 0;
      while (!deadlineReached && !userCancelled) {
        try {
          final ok = await worker(index, phaseToken, counter);
          if (ok) {
            successes++;
            failures = 0;
          } else if (++failures >= 2) {
            return;
          }
        } on DioException catch (error) {
          if (error.type == DioExceptionType.cancel) return;
          if (++failures >= 2) return;
        }
      }
    }

    try {
      await Future.wait([for (var i = 0; i < threads; i++) runWorker(i)]);
    } finally {
      deadline.cancel();
      ticker.cancel();
      watch.stop();
    }

    if (userCancelled || cancelToken.isCancelled) {
      throw const SpeedTestException(SpeedTestErrorCode.cancelled);
    }
    final elapsed = watch.elapsed;
    final baseBytes = warmupBytes ?? 0;
    final baseAt = warmupAt ?? Duration.zero;
    final seconds = (elapsed - baseAt).inMicroseconds / 1e6;
    final bytes = counter.bytes - baseBytes;
    if (bytes <= 0 || seconds <= 0) {
      throw SpeedTestException(errorCode, successes == 0 ? 'no successful transfer' : null);
    }
    return bytes * 8 / seconds / 1e6;
  }

  SpeedTestException _mapError(DioException error, SpeedTestErrorCode code) {
    if (error.type == DioExceptionType.cancel) {
      return const SpeedTestException(SpeedTestErrorCode.cancelled);
    }
    final status = error.response?.statusCode;
    return SpeedTestException(code, status != null ? 'HTTP $status' : error.type.name);
  }
}

class _ByteCounter {
  int bytes = 0;

  void add(int delta) {
    bytes = math.max(0, bytes + delta);
  }
}
