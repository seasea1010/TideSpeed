import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show FontLoader;

import 'font_storage_stub.dart' if (dart.library.io) 'font_storage_io.dart' as storage;

/// A font choice ready to persist in the config.
class FontChoice {
  const FontChoice({required this.family, required this.source, this.file = '', required this.label});

  /// Family name applied to the theme.
  final String family;

  /// 'system', 'file', or 'google'.
  final String source;

  /// Stored copy basename for the 'file' source.
  final String file;

  /// Display name for settings.
  final String label;
}

class FontServiceException implements Exception {
  const FontServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Loads user-chosen fonts (file / Google Fonts) into the engine and keeps
/// their bytes in the app data folder so they survive restarts and work
/// offline after the first fetch. Nothing here touches the network until
/// the user explicitly picks a Google Fonts family.
class FontService {
  FontService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;
  final Set<String> _loadedFamilies = {};

  static final FontService instance = FontService();

  /// Extensions Flutter's FontLoader can register.
  static const supportedExtensions = ['ttf', 'otf', 'ttc'];

  /// Makes sure the configured font is registered with the engine. System
  /// fonts need nothing. File/Google fonts load from the local copy/cache;
  /// a missing Google cache is fetched once. Returns false when the font
  /// could not be loaded (the UI then renders with the fallback chain).
  Future<bool> ensureLoaded({required String family, required String source, required String file}) async {
    final name = family.trim();
    if (name.isEmpty || source == 'system' || source.isEmpty) return true;
    if (_loadedFamilies.contains(name)) return true;
    try {
      if (source == 'file') {
        final bytes = await storage.readStoredFont(file);
        if (bytes == null) return false;
        await _register(name, [bytes]);
      } else if (source == 'google') {
        final cached = await storage.readStoredFontDir(googleCacheDir(name));
        if (cached.isNotEmpty) {
          await _register(name, cached);
        } else {
          await fetchGoogleFont(name);
          return _loadedFamilies.contains(name);
        }
      } else {
        return true;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Copies a user-picked font file into the app data folder and registers
  /// it under a hash-derived family name, so replacing the file later never
  /// collides with the previous registration.
  Future<FontChoice> importFontFile({required String fileName, required Uint8List bytes}) async {
    final extension = fileName.split('.').last.toLowerCase();
    if (!supportedExtensions.contains(extension) || !looksLikeFont(bytes)) {
      throw const FontServiceException('unsupported font file');
    }
    final hash = sha256.convert(bytes).toString().substring(0, 16);
    final storedName = 'file-$hash.$extension';
    final family = 'TidespeedFileFont-$hash';
    await storage.writeStoredFont(storedName, bytes);
    await _register(family, [bytes]);
    return FontChoice(family: family, source: 'file', file: storedName, label: fileName);
  }

  /// Downloads [family] from the official Google Fonts API, caches the
  /// files locally, and registers them. Throws [FontServiceException] when
  /// the family does not exist or the network is unavailable; the caller
  /// shows an error and keeps the previous/default font.
  Future<FontChoice> fetchGoogleFont(String family) async {
    final name = family.trim();
    if (name.isEmpty) throw const FontServiceException('empty family');
    final cached = await storage.readStoredFontDir(googleCacheDir(name));
    if (cached.isNotEmpty) {
      await _register(name, cached);
      return FontChoice(family: name, source: 'google', label: name);
    }

    final urls = await _googleFontFileUrls(name);
    if (urls.isEmpty) throw FontServiceException('font not found: $name');

    final downloaded = <Uint8List>[];
    for (final url in urls) {
      final response = await _dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes, receiveTimeout: const Duration(seconds: 30)),
      );
      final data = response.data;
      if (data == null || data.isEmpty) {
        throw FontServiceException('download failed: $name');
      }
      downloaded.add(Uint8List.fromList(data));
    }
    for (var i = 0; i < downloaded.length; i++) {
      await storage.writeStoredFont('${googleCacheDir(name)}/$i.ttf', downloaded[i]);
    }
    await _register(name, downloaded);
    return FontChoice(family: name, source: 'google', label: name);
  }

  Future<List<String>> _googleFontFileUrls(String family) async {
    // A legacy user agent makes css2 return plain TTF files, which
    // FontLoader can register on every platform (woff2 cannot).
    // Ask for regular + bold; single-weight families reject that request,
    // so fall back to the plain family request before giving up.
    for (final familyParam in ['$family:wght@400;700', family]) {
      final uri = Uri.https('fonts.googleapis.com', '/css2', {'family': familyParam, 'display': 'swap'});
      try {
        final response = await _dio.getUri<String>(
          uri,
          options: Options(
            responseType: ResponseType.plain,
            receiveTimeout: const Duration(seconds: 15),
            headers: {'User-Agent': 'Mozilla/5.0 (Windows NT 6.1; WOW64; rv:27.0) Gecko/20100101 Firefox/27.0'},
          ),
        );
        final urls = parseGoogleFontsCss(response.data ?? '');
        if (urls.isNotEmpty) return urls;
      } on DioException catch (error) {
        if (familyParam == family) {
          throw FontServiceException('google fonts request failed: ${error.type.name}');
        }
      }
    }
    return const [];
  }

  Future<void> _register(String family, List<Uint8List> faces) async {
    final loader = FontLoader(family);
    for (final face in faces) {
      loader.addFont(Future.value(ByteData.sublistView(face)));
    }
    await loader.load();
    _loadedFamilies.add(family);
  }

  /// Cache folder (relative to the fonts folder) for a Google family.
  static String googleCacheDir(String family) {
    final safe = family.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return 'google/$safe';
  }
}

/// Extracts font file URLs from a Google Fonts css2 response. Only the
/// official fonts.gstatic.com host is accepted, and duplicates (the same
/// file serving several unicode ranges) are removed.
List<String> parseGoogleFontsCss(String css) {
  final urls = <String>[];
  final seen = <String>{};
  for (final match in RegExp(r'url\((https://[^)]+)\)').allMatches(css)) {
    final url = match.group(1)!;
    final host = Uri.tryParse(url)?.host;
    if (host != 'fonts.gstatic.com') continue;
    if (seen.add(url)) urls.add(url);
  }
  return urls;
}

/// Magic-byte check for TTF/OTF/TTC so a renamed non-font file is rejected
/// before it is copied and registered.
bool looksLikeFont(Uint8List bytes) {
  if (bytes.length < 4) return false;
  final tag = String.fromCharCodes(bytes.sublist(0, 4));
  if (tag == 'OTTO' || tag == 'ttcf' || tag == 'true' || tag == 'typ1') return true;
  // TrueType outlines start with the sfnt version 0x00010000.
  return bytes[0] == 0 && bytes[1] == 1 && bytes[2] == 0 && bytes[3] == 0;
}
