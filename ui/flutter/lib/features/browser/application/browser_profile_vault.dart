import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/security/aes_gcm.dart';
import '../../../core/security/secure_storage.dart';

/// Where the browser profile for this session comes from.
enum BrowserProfileSource {
  /// Plaintext folder is newer than the encrypted file: a previous
  /// session crashed (or sealing failed) before encrypting. The
  /// plaintext is the freshest copy and wins.
  plainNewer,

  /// Encrypted file is the freshest copy; decrypt it.
  encrypted,

  /// Only the plaintext folder exists.
  plainOnly,

  /// Only the encrypted file exists.
  encryptedOnly,

  /// Neither exists; import a legacy WebView2 profile if one is found,
  /// otherwise start empty.
  none,
}

class BrowserProfileDecryptException implements Exception {
  BrowserProfileDecryptException(this.message, {required this.plainAvailable});

  final String message;

  /// A plaintext folder also exists and could be used instead.
  final bool plainAvailable;

  @override
  String toString() => 'BrowserProfileDecryptException: $message';
}

class BrowserProfilePrepareResult {
  const BrowserProfilePrepareResult({
    required this.profileDir,
    required this.source,
    this.importedLegacyPath,
    this.crashLeftover = false,
  });

  final Directory profileDir;
  final BrowserProfileSource source;

  /// Legacy default WebView2 folder that was copied in, if any.
  final String? importedLegacyPath;

  /// Plaintext from a previous session was found next to an older
  /// encrypted file (crash or failed seal).
  final bool crashLeftover;
}

class BrowserProfileRestoreResult {
  const BrowserProfileRestoreResult({required this.plainAvailable, required this.encryptedRemoved});

  /// A plaintext profile folder is in place after the restore.
  final bool plainAvailable;

  /// The encrypted file was removed (the plaintext is authoritative).
  final bool encryptedRemoved;
}

class BrowserProfileSealResult {
  const BrowserProfileSealResult({
    required this.sealed,
    required this.plainDeleted,
    this.skippedFiles = const [],
    this.error,
  });

  final bool sealed;
  final bool plainDeleted;
  final List<String> skippedFiles;
  final String? error;
}

/// Persisted vault bookkeeping (browser_profile_state.json).
///
/// Generations are monotonic counters, not timestamps, so deciding
/// which copy is freshest does not depend on file mtimes or the wall
/// clock: opening the browser bumps [plainGeneration] past
/// [sealedGeneration] for the session, sealing sets both (and the
/// seal-complete marker) to that generation before the plaintext is
/// deleted. A crash leftover therefore has plain > sealed, while a
/// partially deleted folder after a successful seal has
/// plain == sealed == marker and loses to the encrypted file.
class _VaultState {
  int generation = 0;
  int? sealedGeneration;
  int? plainGeneration;
  int? sealCompleteGeneration;
  String? legacyPath;

  static _VaultState fromJson(Object? decoded) {
    final state = _VaultState();
    if (decoded is Map) {
      state.generation = (decoded['generation'] as num?)?.toInt() ?? 0;
      state.sealedGeneration = (decoded['sealedGeneration'] as num?)?.toInt();
      state.plainGeneration = (decoded['plainGeneration'] as num?)?.toInt();
      state.sealCompleteGeneration = (decoded['sealCompleteGeneration'] as num?)?.toInt();
      final legacy = decoded['legacyPath'];
      if (legacy is String) state.legacyPath = legacy;
    }
    return state;
  }

  Map<String, Object?> toJson() => {
    'generation': generation,
    'sealedGeneration': sealedGeneration,
    'plainGeneration': plainGeneration,
    'sealCompleteGeneration': sealCompleteGeneration,
    'legacyPath': legacyPath,
  };

  /// Next session generation, strictly above [above] and every
  /// generation issued so far.
  int bump({int? above}) {
    generation = [generation, above ?? 0].reduce((a, b) => a > b ? a : b) + 1;
    return generation;
  }
}

/// Encrypts the built-in browser's WebView2 profile folder at rest.
///
/// WebView2 stores cookies in its user-data folder encrypted with
/// DPAPI, and the app cannot change that. What the app can do is keep
/// the whole folder encrypted with a random AES-256-GCM key wrapped by
/// the TPM-held key (DPAPI fallback, see [SecureStorage]) while the
/// app is not running: decrypt before the browser first opens, seal
/// and delete the plaintext on exit. While the app runs, the profile
/// is plaintext on disk (pagefile/hibernation exposure then depends
/// on BitLocker); a crash leaves plaintext behind, which the next
/// start detects and adopts instead of overwriting.
///
/// Regenerable cache directories are excluded from the archive, which
/// keeps sealing fast and avoids persisting cache contents.
class BrowserProfileVault {
  BrowserProfileVault({
    Directory? supportDirOverride,
    Directory? legacySearchDirOverride,
    String? legacyExeNameOverride,
    Future<String?> Function(String plaintext)? wrapKey,
    Future<String?> Function(String wrapped)? unwrapKey,
  }) : _supportDirOverride = supportDirOverride,
       _legacySearchDirOverride = legacySearchDirOverride,
       _legacyExeNameOverride = legacyExeNameOverride,
       _wrapKey = wrapKey ?? SecureStorage.encrypt,
       _unwrapKey = unwrapKey ?? SecureStorage.decrypt;

  static final BrowserProfileVault instance = BrowserProfileVault();

  final Directory? _supportDirOverride;
  final Directory? _legacySearchDirOverride;
  final String? _legacyExeNameOverride;
  final Future<String?> Function(String plaintext) _wrapKey;
  final Future<String?> Function(String wrapped) _unwrapKey;

  static const _plainDirName = 'browser_profile';
  static const _stagingDirName = 'browser_profile.staging';
  static const _encFileName = 'browser_profile.enc';
  static const _stateFileName = 'browser_profile_state.json';
  static const _magic = 'TSBP';
  static const _version = 2;

  /// Cache-only directory names inside a WebView2 profile. Excluded
  /// from the archive; WebView2 regenerates them.
  static const excludedDirNames = {
    'Cache',
    'Code Cache',
    'GPUCache',
    'DawnCache',
    'DawnGraphiteCache',
    'DawnWebGPUCache',
    'GraphiteDawnCache',
    'ShaderCache',
    'GrShaderCache',
    'CacheStorage',
    'blob_storage',
    'Crashpad',
    'BrowserMetrics',
  };

  /// Files that must make it into the archive; if one cannot be read
  /// (still locked by a lingering WebView2 process) sealing fails
  /// instead of silently dropping the login state.
  static const criticalFileNames = {
    'Cookies',
    'Local State',
    'Preferences',
    'Secure Preferences',
    'Web Data',
    'Login Data',
    'Bookmarks',
    'History',
    'Top Sites',
    'Shortcuts',
    'Favicons',
    'Current Session',
    'Current Tabs',
    'Last Session',
    'Last Tabs',
  };

  /// Directory names holding site data (localStorage / IndexedDB /
  /// sessionStorage). A locked file under one of these must fail the
  /// seal instead of being silently dropped before the plaintext is
  /// deleted.
  static const criticalDirNames = {'Local Storage', 'IndexedDB', 'Session Storage', 'Network'};

  static bool _isCritical(String relativePath) {
    if (criticalFileNames.contains(p.basename(relativePath))) return true;
    return p.split(relativePath).any(criticalDirNames.contains);
  }

  Directory? _supportDir;
  Future<void> _queue = Future<void>.value();
  bool _prepared = false;
  bool _encryptionEnabled = true;
  Future<void> Function()? _environmentDisposer;

  bool get isPrepared => _prepared;

  Future<void> Function()? get environmentDisposer => _environmentDisposer;

  /// Serializes prepare/seal so an exit-time seal cannot run while a
  /// decrypt is half done (or vice versa) and encrypt a partial
  /// profile over the good encrypted file.
  Future<T> _serialized<T>(Future<T> Function() body) {
    final result = _queue.then((_) => body());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// The page registers how to dispose its WebView2 environment so
  /// sealing on exit can make sure the browser process is gone (and
  /// its file locks released) first.
  void registerEnvironmentDisposer(Future<void> Function()? disposer) {
    _environmentDisposer = disposer;
  }

  Future<Directory> _support() async {
    return _supportDir ??= _supportDirOverride ?? await getApplicationSupportDirectory();
  }

  Future<Directory> _plainDir() async => Directory(p.join((await _support()).path, _plainDirName));

  Future<File> _encFile() async => File(p.join((await _support()).path, _encFileName));

  /// Pure decision logic, split out for tests.
  ///
  /// Generations win over mtimes whenever both are known: a session
  /// that opened the browser has plainGeneration > sealedGeneration
  /// (crash leftover, adopted even if the clock moved backwards),
  /// while plainGeneration <= sealedGeneration is the stale remains
  /// of a partially deleted folder after a successful seal (the
  /// seal-complete marker records that seal) and loses. Mtimes are
  /// only the fallback for profiles sealed before generations
  /// existed.
  static BrowserProfileSource decide({
    required bool plainExists,
    required DateTime? plainNewestModified,
    required bool encExists,
    required DateTime? encModified,
    int? plainGeneration,
    int? sealedGeneration,
    int? sealCompleteGeneration,
  }) {
    if (!plainExists && !encExists) return BrowserProfileSource.none;
    if (plainExists && !encExists) return BrowserProfileSource.plainOnly;
    if (!plainExists && encExists) return BrowserProfileSource.encryptedOnly;
    if (plainGeneration != null && sealedGeneration != null) {
      return plainGeneration > sealedGeneration ? BrowserProfileSource.plainNewer : BrowserProfileSource.encrypted;
    }
    if (sealCompleteGeneration != null &&
        sealedGeneration != null &&
        sealCompleteGeneration >= sealedGeneration &&
        plainGeneration == null) {
      // A seal completed for this encrypted file and the plaintext
      // has no session generation: it is deletion remains, not a
      // crash leftover.
      return BrowserProfileSource.encrypted;
    }
    final plainTime = plainNewestModified;
    final encTime = encModified;
    if (plainTime != null && encTime != null && plainTime.isAfter(encTime)) {
      return BrowserProfileSource.plainNewer;
    }
    return BrowserProfileSource.encrypted;
  }

  /// Prepares the plaintext profile folder for WebView2 to open.
  ///
  /// Throws [BrowserProfileDecryptException] when the encrypted file
  /// is the chosen source but cannot be decrypted; nothing is
  /// overwritten in that case.
  Future<BrowserProfilePrepareResult> prepare({required bool encryptionEnabled}) =>
      _serialized(() => _prepare(encryptionEnabled: encryptionEnabled));

  Future<BrowserProfilePrepareResult> _prepare({required bool encryptionEnabled}) async {
    _encryptionEnabled = encryptionEnabled;
    final plain = await _plainDir();
    final enc = await _encFile();
    final state = await _readState();
    final plainExists = await plain.exists() && !await _isEmptyDir(plain);
    final encExists = await enc.exists();
    final plainNewest = plainExists ? await _newestModified(plain) : null;
    final encModified = encExists ? (await enc.stat()).modified : null;
    // The generation embedded in the encrypted file (format v2) is
    // authoritative for its contents even if the state file was lost.
    final sealedGeneration = encExists ? (await _encHeaderGeneration(enc) ?? state.sealedGeneration) : null;
    final source = decide(
      plainExists: plainExists,
      plainNewestModified: plainNewest,
      encExists: encExists,
      encModified: encModified,
      plainGeneration: state.plainGeneration,
      sealedGeneration: sealedGeneration,
      sealCompleteGeneration: state.sealCompleteGeneration,
    );
    // A leftover from a previous session in this same process is not
    // a crash: the page was simply reopened.
    final crashLeftover = source == BrowserProfileSource.plainNewer && !_prepared;

    switch (source) {
      case BrowserProfileSource.plainNewer:
      case BrowserProfileSource.plainOnly:
        // A staging folder is decrypted plaintext from an interrupted
        // decrypt; it must not linger at rest.
        await _deleteDirQuietly(Directory(p.join((await _support()).path, _stagingDirName)));
        await _beginSession(state, sealedGeneration: sealedGeneration);
        await _cleanupLegacyCopy(
          state,
          encryptionEnabled: encryptionEnabled,
          plainNewest: plainNewest,
          encModified: encModified,
        );
        _prepared = true;
        return BrowserProfilePrepareResult(profileDir: plain, source: source, crashLeftover: crashLeftover);
      case BrowserProfileSource.encrypted:
      case BrowserProfileSource.encryptedOnly:
        await _decryptIntoPlace(enc, plain, plainAvailable: plainExists);
        await _beginSession(state, sealedGeneration: sealedGeneration);
        await _cleanupLegacyCopy(
          state,
          encryptionEnabled: encryptionEnabled,
          plainNewest: plainNewest,
          encModified: encModified,
        );
        _prepared = true;
        return BrowserProfilePrepareResult(profileDir: plain, source: source);
      case BrowserProfileSource.none:
        final legacy = await _findLegacyProfile();
        if (legacy != null) {
          final skipped = await _copyDirectory(legacy, plain);
          final copyComplete = !skipped.any(_isCritical) && !await _cookiesWithoutLocalState(plain);
          await _beginSession(state, sealedGeneration: null);
          if (copyComplete && !encryptionEnabled) {
            // No seal will run to clean the legacy copy up later.
            await _deleteDirQuietly(legacy);
          } else if (copyComplete) {
            state.legacyPath = legacy.path;
            await _writeStateQuietly(state);
          }
          // Incomplete copy: keep the legacy original untouched; it
          // is the only complete copy of the login state.
          _prepared = true;
          return BrowserProfilePrepareResult(profileDir: plain, source: source, importedLegacyPath: legacy.path);
        }
        await plain.create(recursive: true);
        await _beginSession(state, sealedGeneration: null);
        _prepared = true;
        return BrowserProfilePrepareResult(profileDir: plain, source: source);
    }
  }

  /// Marks the plaintext folder as this session's copy: its
  /// generation moves strictly past the sealed generation, so a
  /// crash before sealing is recognised (and adopted) next start
  /// regardless of file mtimes or clock changes.
  Future<void> _beginSession(_VaultState state, {required int? sealedGeneration}) async {
    state.sealedGeneration = sealedGeneration;
    state.plainGeneration = state.bump(above: sealedGeneration);
    await _writeStateQuietly(state);
  }

  /// Encryption was just turned off in settings: put the profile
  /// back to plaintext right away instead of leaving it sealed until
  /// the browser is next opened. The encrypted file is removed once
  /// the plaintext is authoritative. Throws
  /// [BrowserProfileDecryptException] when decryption fails (nothing
  /// is removed then), and [StateError] when the browser is open on
  /// a stale plaintext folder that the encrypted file would have to
  /// replace; the next prepare still decrypts in that case.
  Future<BrowserProfileRestoreResult> restorePlaintext() => _serialized(() async {
    _encryptionEnabled = false;
    final plain = await _plainDir();
    final enc = await _encFile();
    final state = await _readState();
    final plainExists = await plain.exists() && !await _isEmptyDir(plain);
    if (!await enc.exists()) {
      state.sealedGeneration = null;
      state.sealCompleteGeneration = null;
      await _writeStateQuietly(state);
      return BrowserProfileRestoreResult(plainAvailable: plainExists, encryptedRemoved: false);
    }
    final sealedGeneration = await _encHeaderGeneration(enc) ?? state.sealedGeneration;
    final source = decide(
      plainExists: plainExists,
      plainNewestModified: plainExists ? await _newestModified(plain) : null,
      encExists: true,
      encModified: (await enc.stat()).modified,
      plainGeneration: state.plainGeneration,
      sealedGeneration: sealedGeneration,
      sealCompleteGeneration: state.sealCompleteGeneration,
    );
    final plainAuthoritative =
        source == BrowserProfileSource.plainNewer ||
        source == BrowserProfileSource.plainOnly ||
        // Equal generations without a seal-complete marker: the
        // plaintext is the same copy that was sealed, so keeping it
        // loses nothing. With the marker it is partial-deletion
        // remains and the encrypted file must win.
        (plainExists &&
            state.plainGeneration != null &&
            sealedGeneration != null &&
            state.plainGeneration! >= sealedGeneration &&
            (state.sealCompleteGeneration ?? 0) < sealedGeneration);
    if (!plainAuthoritative) {
      if (_environmentDisposer != null) {
        throw StateError('browser is open; profile restore deferred to next open');
      }
      await _decryptIntoPlace(enc, plain, plainAvailable: plainExists);
      state.plainGeneration = sealedGeneration ?? state.bump();
      if (sealedGeneration != null && state.generation < sealedGeneration) {
        state.generation = sealedGeneration;
      }
    }
    await enc.delete();
    state.sealedGeneration = null;
    state.sealCompleteGeneration = null;
    await _writeStateQuietly(state);
    return const BrowserProfileRestoreResult(plainAvailable: true, encryptedRemoved: true);
  });

  /// After a decrypt failure the user chose to keep the plaintext
  /// folder that was already there.
  Future<Directory> usePlainAfterDecryptFailure() => _serialized(() async {
    final plain = await _plainDir();
    // Refuse to "use" a missing/empty folder: sealing that on exit
    // would overwrite the (undecryptable but maybe recoverable)
    // encrypted profile with an empty one.
    if (!await plain.exists() || await _isEmptyDir(plain)) {
      throw StateError('no plaintext profile to fall back to');
    }
    // Rename the undecryptable file aside too: sealing the plaintext
    // on exit would otherwise overwrite it, contradicting the
    // dialog's promise and destroying a maybe-recoverable copy.
    final enc = await _encFile();
    if (await enc.exists()) {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await enc.rename('${enc.path}.broken-$stamp');
    }
    final state = await _readState();
    await _beginSession(state, sealedGeneration: null);
    _prepared = true;
    return plain;
  });

  /// After a decrypt failure the user chose to start fresh. The
  /// undecryptable file is renamed aside, never deleted, and any
  /// plaintext folder is removed so the new profile is really new.
  Future<Directory> startFreshAfterDecryptFailure() => _serialized(() async {
    // Delete the plaintext first: if that fails, the encrypted file
    // is still in place and the choice can be retried, instead of
    // the encrypted file being renamed aside while a partial
    // plaintext profile remains the only copy.
    final plain = await _plainDir();
    if (await plain.exists()) {
      await plain.delete(recursive: true);
    }
    final enc = await _encFile();
    if (await enc.exists()) {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await enc.rename('${enc.path}.broken-$stamp');
    }
    await plain.create(recursive: true);
    final state = await _readState();
    await _beginSession(state, sealedGeneration: null);
    _prepared = true;
    return plain;
  });

  /// Encrypts the plaintext folder and deletes it. Safe to call when
  /// the browser was never opened: a crash leftover still gets sealed.
  Future<BrowserProfileSealResult> seal({required bool encryptionEnabled}) =>
      _serialized(() => _seal(encryptionEnabled: encryptionEnabled));

  Future<BrowserProfileSealResult> _seal({required bool encryptionEnabled}) async {
    if (!encryptionEnabled) {
      return const BrowserProfileSealResult(sealed: false, plainDeleted: false);
    }
    // Clean interrupted-decrypt staging plaintext and stale tmp
    // even when there is nothing to seal.
    await _deleteDirQuietly(Directory(p.join((await _support()).path, _stagingDirName)));
    await _deleteQuietly(File('${(await _encFile()).path}.tmp'));
    final plain = await _plainDir();
    final enc = await _encFile();
    final state = await _readState();
    if (!await plain.exists() || await _isEmptyDir(plain)) {
      return const BrowserProfileSealResult(sealed: false, plainDeleted: false);
    }
    final sealedGeneration = await enc.exists() ? (await _encHeaderGeneration(enc) ?? state.sealedGeneration) : null;
    if (!_prepared &&
        sealedGeneration != null &&
        state.plainGeneration != null &&
        state.plainGeneration! <= sealedGeneration &&
        (state.sealCompleteGeneration ?? 0) >= sealedGeneration) {
      // Remains of a partially deleted folder after a successful
      // seal (seal-complete marker present). The encrypted file is
      // authoritative; never reseal the partial remains over it,
      // just retry the deletion.
      final deleted = await _deleteDirWithRetry(plain);
      await _deleteRecordedLegacy(state);
      return BrowserProfileSealResult(sealed: true, plainDeleted: deleted);
    }
    if (await _cookiesWithoutLocalState(plain)) {
      // Cookies are encrypted with the key in Local State; sealing
      // one without the other would make the login state
      // unrecoverable once the plaintext is deleted.
      return const BrowserProfileSealResult(
        sealed: false,
        plainDeleted: false,
        error: 'Cookies present but Local State missing',
      );
    }
    final generation =
        state.plainGeneration != null && (sealedGeneration == null || state.plainGeneration! > sealedGeneration)
        ? state.plainGeneration!
        : state.bump(above: sealedGeneration);
    final tmp = File('${enc.path}.tmp');
    final key = _randomBytes(32);
    try {
      final wrapped = await _wrapKey(base64Encode(key));
      if (wrapped == null || wrapped.isEmpty) {
        return const BrowserProfileSealResult(sealed: false, plainDeleted: false, error: 'key wrap failed');
      }
      final nonce = _randomBytes(AesGcm.nonceLength);
      final skipped = await compute(_zipAndEncrypt, <String, Object?>{
        'plainDir': plain.path,
        'outFile': tmp.path,
        'key': key,
        'nonce': nonce,
        'wrappedKey': wrapped,
        'generation': generation,
      });
      final criticalSkipped = skipped.where(_isCritical).toList();
      if (criticalSkipped.isNotEmpty) {
        await _deleteQuietly(tmp);
        return BrowserProfileSealResult(
          sealed: false,
          plainDeleted: false,
          skippedFiles: skipped,
          error: 'profile files still locked: ${criticalSkipped.join(', ')}',
        );
      }
      await tmp.rename(enc.path);
      // Seal-complete marker (with the generation) is persisted
      // BEFORE the plaintext is deleted: if deletion only partially
      // succeeds, or the process dies mid-deletion, the remains are
      // recognised as stale instead of a crash leftover.
      state.sealedGeneration = generation;
      state.plainGeneration = generation;
      state.sealCompleteGeneration = generation;
      if (state.generation < generation) state.generation = generation;
      try {
        await _writeState(state);
      } catch (error) {
        // Sealed, but without the marker the plaintext must stay:
        // deleting it partially could be misread next start. The
        // generation in the encrypted header still lets the next
        // prepare pick the sealed copy.
        return BrowserProfileSealResult(
          sealed: true,
          plainDeleted: false,
          skippedFiles: skipped,
          error: 'seal marker write failed: $error',
        );
      }
      final deleted = await _deleteDirWithRetry(plain);
      await _deleteRecordedLegacy(state);
      _prepared = false;
      return BrowserProfileSealResult(sealed: true, plainDeleted: deleted, skippedFiles: skipped);
    } catch (error) {
      await _deleteQuietly(tmp);
      return BrowserProfileSealResult(sealed: false, plainDeleted: false, error: error.toString());
    } finally {
      key.fillRange(0, key.length, 0);
    }
  }

  /// Exit path: dispose the WebView2 environment first so its process
  /// exits and releases file locks, then seal. Retries briefly while
  /// locks clear; on failure the plaintext stays and the next start
  /// adopts it (see [BrowserProfileSource.plainNewer]).
  Future<BrowserProfileSealResult> sealOnExit({required bool encryptionEnabled}) async {
    final disposer = _environmentDisposer;
    _environmentDisposer = null;
    if (disposer != null) {
      try {
        await disposer().timeout(const Duration(seconds: 5));
      } catch (_) {
        // Sealing retries below cover a lingering process.
      }
    }
    var result = await seal(encryptionEnabled: encryptionEnabled);
    for (var attempt = 0; attempt < 4 && encryptionEnabled && !result.sealed && result.error != null; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      result = await seal(encryptionEnabled: encryptionEnabled);
    }
    return result;
  }

  bool get encryptionEnabled => _encryptionEnabled;

  Future<void> _decryptIntoPlace(File enc, Directory plain, {required bool plainAvailable}) async {
    final support = await _support();
    final staging = Directory(p.join(support.path, _stagingDirName));
    try {
      final bytes = await enc.readAsBytes();
      final parsed = _parseEncFile(bytes);
      final keyBase64 = await _unwrapKey(parsed.wrappedKey);
      if (keyBase64 == null || keyBase64.isEmpty) {
        throw BrowserProfileDecryptException('key unwrap failed', plainAvailable: plainAvailable);
      }
      final key = base64Decode(keyBase64);
      try {
        if (await staging.exists()) await staging.delete(recursive: true);
        await staging.create(recursive: true);
        await compute(_decryptAndUnzip, <String, Object?>{'encBytes': bytes, 'key': key, 'outDir': staging.path});
      } finally {
        key.fillRange(0, key.length, 0);
      }
      // Replace the plaintext folder only after a fully successful
      // decrypt, so a failure never destroys the existing copy.
      if (await plain.exists()) await plain.delete(recursive: true);
      await staging.rename(plain.path);
    } on BrowserProfileDecryptException {
      await _deleteDirQuietly(staging);
      rethrow;
    } catch (error) {
      await _deleteDirQuietly(staging);
      throw BrowserProfileDecryptException(error.toString(), plainAvailable: plainAvailable);
    }
  }

  static ({String wrappedKey, Uint8List nonce, int headerLength, int? generation}) _parseEncFile(Uint8List bytes) {
    // v2 layout: magic(4) version(1) generation(u64be) wrappedLen(u32be)
    // wrapped nonce(12) ct+tag. v1 has no generation field; profiles
    // sealed by older builds still decrypt (generation unknown, the
    // state file / mtime fallback decides freshness).
    if (bytes.length < 4 + 1 + 4 + AesGcm.nonceLength + AesGcm.tagLength) {
      throw const FormatException('encrypted profile too short');
    }
    if (String.fromCharCodes(bytes.sublist(0, 4)) != _magic || (bytes[4] != 1 && bytes[4] != _version)) {
      throw const FormatException('encrypted profile header mismatch');
    }
    var offset = 5;
    int? generation;
    if (bytes[4] == _version) {
      if (bytes.length < offset + 8 + 4 + AesGcm.nonceLength + AesGcm.tagLength) {
        throw const FormatException('encrypted profile truncated');
      }
      generation = ByteData.sublistView(bytes, offset, offset + 8).getUint64(0);
      offset += 8;
    }
    final wrappedLength = ByteData.sublistView(bytes, offset, offset + 4).getUint32(0);
    offset += 4;
    final headerLength = offset + wrappedLength + AesGcm.nonceLength;
    if (bytes.length < headerLength + AesGcm.tagLength) {
      throw const FormatException('encrypted profile truncated');
    }
    return (
      wrappedKey: utf8.decode(bytes.sublist(offset, offset + wrappedLength)),
      nonce: Uint8List.sublistView(bytes, offset + wrappedLength, headerLength),
      headerLength: headerLength,
      generation: generation,
    );
  }

  /// Generation embedded in the encrypted file header, or null for
  /// v1 files / unreadable headers.
  Future<int?> _encHeaderGeneration(File enc) async {
    try {
      final raf = await enc.open();
      try {
        final head = await raf.read(5 + 8);
        if (head.length < 5 || String.fromCharCodes(head.sublist(0, 4)) != _magic || head[4] != _version) {
          return null;
        }
        if (head.length < 13) return null;
        return ByteData.sublistView(head, 5, 13).getUint64(0);
      } finally {
        await raf.close();
      }
    } catch (_) {
      return null;
    }
  }

  Future<bool> _isEmptyDir(Directory dir) async {
    try {
      return await dir.list().isEmpty;
    } catch (_) {
      return true;
    }
  }

  /// Newest modification time among non-cache files, used to tell a
  /// crash leftover from a stale folder whose seal already succeeded
  /// but whose deletion failed.
  Future<DateTime?> _newestModified(Directory dir) async {
    DateTime? newest;
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final relative = p.relative(entity.path, from: dir.path);
        if (_isExcluded(relative)) continue;
        final modified = (await entity.stat()).modified;
        if (newest == null || modified.isAfter(newest)) newest = modified;
      }
    } catch (_) {
      // Fall through with whatever was seen.
    }
    return newest;
  }

  static bool _isExcluded(String relativePath) {
    final segments = p.split(relativePath);
    return segments.any(excludedDirNames.contains);
  }

  /// The default WebView2 user-data folder used before this feature:
  /// next to the executable as `<exe name>.WebView2`.
  Future<Directory?> _findLegacyProfile() async {
    final searchDir = _legacySearchDirOverride ?? File(Platform.resolvedExecutable).parent;
    try {
      if (!await searchDir.exists()) return null;
      // Only this executable's own default folder. Any other
      // *.WebView2 folder next to the exe belongs to another app;
      // importing it and deleting it after sealing would destroy
      // that app's profile.
      final exeName = _legacyExeNameOverride ?? p.basename(Platform.resolvedExecutable);
      final candidate = Directory(p.join(searchDir.path, '$exeName.WebView2'));
      if (await candidate.exists() && !await _isEmptyDir(candidate)) return candidate;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<String>> _copyDirectory(Directory from, Directory to) async {
    final skipped = <String>[];
    await to.create(recursive: true);
    await for (final entity in from.list(recursive: true, followLinks: false)) {
      final relative = p.relative(entity.path, from: from.path);
      if (_isExcluded(relative)) continue;
      final target = p.join(to.path, relative);
      if (entity is Directory) {
        await Directory(target).create(recursive: true);
      } else if (entity is File) {
        await File(target).parent.create(recursive: true);
        try {
          await entity.copy(target);
        } catch (_) {
          // Locked legacy files are skipped; the caller checks the
          // skipped list and keeps the original when anything
          // critical did not make it.
          skipped.add(relative);
        }
      }
    }
    return skipped;
  }

  /// True when a Cookies database exists without the Local State
  /// file holding its encryption key.
  Future<bool> _cookiesWithoutLocalState(Directory plain) async {
    try {
      await for (final entity in plain.list(recursive: true, followLinks: false)) {
        if (entity is! File || p.basename(entity.path) != 'Cookies') continue;
        final segments = p.split(p.relative(entity.path, from: plain.path));
        final rootIndex = segments.indexOf('EBWebView');
        final root = rootIndex >= 0 ? p.joinAll([plain.path, ...segments.sublist(0, rootIndex + 1)]) : plain.path;
        if (!await File(p.join(root, 'Local State')).exists()) return true;
      }
    } catch (_) {}
    return false;
  }

  Future<File> _stateFile() async => File(p.join((await _support()).path, _stateFileName));

  Future<_VaultState> _readState() async {
    try {
      final file = await _stateFile();
      if (!await file.exists()) return _VaultState();
      return _VaultState.fromJson(jsonDecode(await file.readAsString()));
    } catch (_) {
      // Corrupt state: generations unknown, mtime fallback applies
      // and the next write re-establishes the file.
      return _VaultState();
    }
  }

  Future<void> _writeState(_VaultState state) async {
    final file = await _stateFile();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(state.toJson()), flush: true);
    // rename over an existing file fails on Windows.
    if (await file.exists()) await file.delete();
    await tmp.rename(file.path);
  }

  Future<void> _writeStateQuietly(_VaultState state) async {
    try {
      await _writeState(state);
    } catch (_) {}
  }

  /// A legacy default WebView2 folder next to the exe is a second
  /// plaintext copy of the login state. When a current profile
  /// already exists it is normally just the pre-migration remains:
  /// schedule it for deletion after the next successful seal (or
  /// delete it now when encryption is off and no seal will run).
  /// If it looks newer than both current copies it may hold a login
  /// from running an old build again; deleting it could lose that,
  /// so keep it and only log a warning.
  Future<void> _cleanupLegacyCopy(
    _VaultState state, {
    required bool encryptionEnabled,
    required DateTime? plainNewest,
    required DateTime? encModified,
  }) async {
    try {
      final legacy = await _findLegacyProfile();
      if (legacy == null || state.legacyPath == legacy.path) return;
      final legacyNewest = await _newestModified(legacy);
      final reference = [
        plainNewest,
        encModified,
      ].whereType<DateTime>().fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
      if (legacyNewest != null && reference != null && legacyNewest.isAfter(reference)) {
        debugPrint(
          '[BrowserProfileVault] keeping legacy profile ${legacy.path}: '
          'newer than the current profile, deleting it could lose a login',
        );
        return;
      }
      if (encryptionEnabled) {
        state.legacyPath = legacy.path;
        await _writeStateQuietly(state);
      } else {
        await _deleteDirQuietly(legacy);
        if (await legacy.exists()) {
          debugPrint('[BrowserProfileVault] could not delete legacy profile ${legacy.path}');
        }
      }
    } catch (_) {}
  }

  /// Once sealed, the imported legacy folder is a second plaintext
  /// copy; remove it. Only the exact recorded path, and only if it
  /// still looks like a WebView2 user-data folder. The state file
  /// itself stays: it carries the generations.
  Future<void> _deleteRecordedLegacy(_VaultState state) async {
    try {
      final legacyPath = state.legacyPath;
      if (legacyPath == null) return;
      if (legacyPath.endsWith('.WebView2')) {
        final legacy = Directory(legacyPath);
        if (await legacy.exists()) await legacy.delete(recursive: true);
        if (await legacy.exists()) return; // retry on a later seal
      }
      state.legacyPath = null;
      await _writeStateQuietly(state);
    } catch (_) {}
  }

  Future<bool> _deleteDirWithRetry(Directory dir) async {
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        if (!await dir.exists()) return true;
        await dir.delete(recursive: true);
        return true;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    return false;
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> _deleteDirQuietly(Directory dir) async {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }

  static Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(List<int>.generate(length, (_) => random.nextInt(256)));
  }
}

/// Isolate entry: zip the profile (minus caches) and write the
/// encrypted file. Returns relative paths that could not be read.
List<String> _zipAndEncrypt(Map<String, Object?> args) {
  final plainDir = Directory(args['plainDir']! as String);
  final outFile = File(args['outFile']! as String);
  final key = args['key']! as Uint8List;
  final nonce = args['nonce']! as Uint8List;
  final wrappedKey = args['wrappedKey']! as String;
  final generation = args['generation']! as int;

  final archive = Archive();
  final skipped = <String>[];
  for (final entity in plainDir.listSync(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final relative = p.relative(entity.path, from: plainDir.path);
    if (BrowserProfileVault._isExcluded(relative)) continue;
    try {
      final bytes = entity.readAsBytesSync();
      final file = ArchiveFile.bytes(relative.replaceAll(r'\', '/'), bytes);
      file.lastModTime = entity.statSync().modified.millisecondsSinceEpoch ~/ 1000;
      archive.addFile(file);
    } catch (_) {
      skipped.add(relative);
    }
  }
  final zipBytes = ZipEncoder().encodeBytes(archive);

  final wrappedBytes = utf8.encode(wrappedKey);
  final header = BytesBuilder()
    ..add(utf8.encode(BrowserProfileVault._magic))
    ..addByte(BrowserProfileVault._version)
    ..add((ByteData(8)..setUint64(0, generation)).buffer.asUint8List())
    ..add((ByteData(4)..setUint32(0, wrappedBytes.length)).buffer.asUint8List())
    ..add(wrappedBytes)
    ..add(nonce);
  final headerBytes = header.toBytes();
  final ciphertext = AesGcm(key).encrypt(nonce, zipBytes, aad: headerBytes);
  outFile.writeAsBytesSync([...headerBytes, ...ciphertext], flush: true);
  return skipped;
}

/// Isolate entry: decrypt and unzip into [outDir], rejecting entries
/// that would escape it.
void _decryptAndUnzip(Map<String, Object?> args) {
  final bytes = args['encBytes']! as Uint8List;
  final key = args['key']! as Uint8List;
  final outDir = Directory(args['outDir']! as String);

  final parsed = BrowserProfileVault._parseEncFile(bytes);
  final header = Uint8List.sublistView(bytes, 0, parsed.headerLength);
  final ciphertext = Uint8List.sublistView(bytes, parsed.headerLength);
  final zipBytes = AesGcm(key).decrypt(parsed.nonce, ciphertext, aad: header);

  final archive = ZipDecoder().decodeBytes(zipBytes);
  final outRoot = p.normalize(outDir.absolute.path);
  for (final file in archive.files) {
    if (!file.isFile) continue;
    final target = p.normalize(p.join(outRoot, file.name));
    if (target != outRoot && !p.isWithin(outRoot, target)) {
      throw FormatException('profile entry escapes destination: ${file.name}');
    }
    final out = File(target);
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(file.content as List<int>, flush: true);
    if (file.lastModTime > 0) {
      try {
        out.setLastModifiedSync(DateTime.fromMillisecondsSinceEpoch(file.lastModTime * 1000));
      } catch (_) {}
    }
  }
}
