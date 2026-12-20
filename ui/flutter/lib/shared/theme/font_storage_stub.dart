import 'dart:typed_data';

/// Web cannot keep font files in an app data folder; imported and Google
/// fonts apply for the session only there.
Future<Uint8List?> readStoredFont(String relativePath) async => null;

Future<bool> writeStoredFont(String relativePath, Uint8List bytes) async => false;

Future<List<Uint8List>> readStoredFontDir(String relativeDir) async => const [];
