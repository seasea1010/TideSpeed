import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'log_util.dart';
import 'package_info.dart';

/// GA4 Measurement Protocol configuration supplied by the release build.
///
/// Official builds do not embed these values, so analytics stays inert
/// unless a build explicitly provides them *and* the user opts in.
class AnalyticsConfig {
  const AnalyticsConfig._();

  static const measurementId = String.fromEnvironment('GA4_MEASUREMENT_ID');
  static const apiSecret = String.fromEnvironment('GA4_API_SECRET');

  static bool get isConfigured => measurementId.isNotEmpty && apiSecret.isNotEmpty;
}

/// Opt-in usage analytics.
///
/// Only a single `app_open` event is ever sent, carrying the platform name
/// and app version. URLs, file names, task names, and hardware identifiers
/// are never collected: the client ID is a random UUID generated on this
/// device and persisted by the caller, so it cannot be tied back to the
/// hardware or to any other app.
class Analytics {
  Analytics._();

  static final instance = Analytics._();

  late final String _clientId;
  late final int _sessionId;
  late final Dio _dio;
  bool _initialized = false;

  String get clientId => _initialized ? _clientId : '';

  /// Returns a newly generated client ID for the caller to persist, if any.
  Future<String?> init({String fallbackClientId = ''}) async {
    if (_initialized || !AnalyticsConfig.isConfigured) return null;
    String? generatedClientId;
    if (fallbackClientId.isNotEmpty) {
      _clientId = fallbackClientId;
    } else {
      _clientId = const Uuid().v4();
      generatedClientId = _clientId;
    }
    _sessionId = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    _dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 10), receiveTimeout: const Duration(seconds: 10)));
    _initialized = true;
    return generatedClientId;
  }

  Future<void> logAppOpen() async {
    if (!_initialized) return;
    final payload = {
      'client_id': _clientId,
      'timestamp_micros': DateTime.now().microsecondsSinceEpoch,
      'events': [
        {
          'name': 'app_open',
          'params': {
            'session_id': _sessionId.toString(),
            'engagement_time_msec': 100,
            'platform': _platformName(),
            'app_version': appVersion,
          },
        },
      ],
    };
    try {
      await _dio.post(
        'https://www.google-analytics.com/mp/collect',
        queryParameters: {'measurement_id': AnalyticsConfig.measurementId, 'api_secret': AnalyticsConfig.apiSecret},
        data: payload,
      );
    } catch (error) {
      // Never log the error object itself: a DioException stringifies the
      // request URI, which carries the api_secret query parameter.
      logger.w('GA4Analytics: failed to send app_open (${error.runtimeType})');
    }
  }

  String _platformName() {
    if (kIsWeb) return 'web';
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isWindows) return 'windows';
    if (Platform.isLinux) return 'linux';
    return 'unknown';
  }
}
