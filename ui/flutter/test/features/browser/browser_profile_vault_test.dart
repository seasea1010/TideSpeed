import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:gopeed/core/security/aes_gcm.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/features/browser/application/browser_profile_vault.dart';
import 'package:path/path.dart' as p;

void main() {
  group('BrowserProfileVault.decide', () {
    final older = DateTime(2026, 12, 21, 10);
    final newer = DateTime(2026, 12, 21, 11);

    test('neither exists', () {
      expect(
        BrowserProfileVault.decide(plainExists: false, plainNewestModified: null, encExists: false, encModified: null),
        BrowserProfileSource.none,
      );
    });

    test('plain only and encrypted only', () {
      expect(
        BrowserProfileVault.decide(plainExists: true, plainNewestModified: older, encExists: false, encModified: null),
        BrowserProfileSource.plainOnly,
      );
      expect(
        BrowserProfileVault.decide(plainExists: false, plainNewestModified: null, encExists: true, encModified: older),
        BrowserProfileSource.encryptedOnly,
      );
    });

    test('crash leftover plaintext newer than encrypted wins', () {
      expect(
        BrowserProfileVault.decide(plainExists: true, plainNewestModified: newer, encExists: true, encModified: older),
        BrowserProfileSource.plainNewer,
      );
    });

    test('stale plaintext older than encrypted loses', () {
      expect(
        BrowserProfileVault.decide(plainExists: true, plainNewestModified: older, encExists: true, encModified: newer),
        BrowserProfileSource.encrypted,
      );
      // Equal timestamps: the sealed copy is authoritative.
      expect(
        BrowserProfileVault.decide(plainExists: true, plainNewestModified: older, encExists: true, encModified: older),
        BrowserProfileSource.encrypted,
      );
    });

    test('generation beats mtime: crash leftover adopted after clock rollback', () {
      expect(
        BrowserProfileVault.decide(
          plainExists: true,
          plainNewestModified: older,
          encExists: true,
          encModified: newer,
          plainGeneration: 5,
          sealedGeneration: 4,
          sealCompleteGeneration: 4,
        ),
        BrowserProfileSource.plainNewer,
      );
    });

    test('generation beats mtime: partial-delete remains lose to sealed copy', () {
      expect(
        BrowserProfileVault.decide(
          plainExists: true,
          plainNewestModified: newer,
          encExists: true,
          encModified: older,
          plainGeneration: 4,
          sealedGeneration: 4,
          sealCompleteGeneration: 4,
        ),
        BrowserProfileSource.encrypted,
      );
      expect(
        BrowserProfileVault.decide(
          plainExists: true,
          plainNewestModified: newer,
          encExists: true,
          encModified: older,
          plainGeneration: 3,
          sealedGeneration: 4,
          sealCompleteGeneration: 4,
        ),
        BrowserProfileSource.encrypted,
      );
    });
  });

  group('BrowserProfileVault seal/prepare', () {
    late Directory support;
    late Directory legacySearch;

    BrowserProfileVault makeVault({bool failUnwrap = false}) {
      return BrowserProfileVault(
        supportDirOverride: support,
        legacySearchDirOverride: legacySearch,
        legacyExeNameOverride: 'tidespeed.exe',
        // Fake TPM wrap: reversible transform, not the real thing.
        wrapKey: (plaintext) async => 'wrapped:$plaintext',
        unwrapKey: (wrapped) async {
          if (failUnwrap) return null;
          return wrapped.startsWith('wrapped:') ? wrapped.substring(8) : null;
        },
      );
    }

    Future<void> writeProfileFile(String relative, String content) async {
      final file = File(p.join(support.path, 'browser_profile', relative));
      await file.parent.create(recursive: true);
      await file.writeAsString(content);
    }

    setUp(() async {
      support = await Directory.systemTemp.createTemp('vault-support-');
      legacySearch = await Directory.systemTemp.createTemp('vault-legacy-');
    });

    tearDown(() async {
      await support.delete(recursive: true);
      await legacySearch.delete(recursive: true);
    });

    test('seal encrypts, deletes plaintext, prepare restores it', () async {
      final vault = makeVault();
      final prepared = await vault.prepare(encryptionEnabled: true);
      expect(prepared.source, BrowserProfileSource.none);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'cookie-db');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      // Cache content must not be persisted.
      await writeProfileFile(p.join('EBWebView', 'Default', 'Cache', 'data_0'), 'cache-junk');

      final sealed = await vault.seal(encryptionEnabled: true);
      expect(sealed.sealed, isTrue, reason: sealed.error ?? '');
      expect(sealed.plainDeleted, isTrue);
      expect(await Directory(p.join(support.path, 'browser_profile')).exists(), isFalse);
      final enc = File(p.join(support.path, 'browser_profile.enc'));
      expect(await enc.exists(), isTrue);
      // The cookie contents must not be readable in the sealed file.
      expect(utf8.decode(await enc.readAsBytes(), allowMalformed: true), isNot(contains('cookie-db')));

      final restored = await makeVault().prepare(encryptionEnabled: true);
      expect(restored.source, BrowserProfileSource.encryptedOnly);
      final cookies = File(p.join(restored.profileDir.path, 'EBWebView', 'Default', 'Network', 'Cookies'));
      expect(await cookies.readAsString(), 'cookie-db');
      expect(await Directory(p.join(restored.profileDir.path, 'EBWebView', 'Default', 'Cache')).exists(), isFalse);
    });

    test('crash leftover plaintext is adopted, not overwritten', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'old');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      await vault.seal(encryptionEnabled: true);

      // Simulate a session that decrypted, browsed (newer cookies),
      // then crashed before sealing.
      final restored = await makeVault().prepare(encryptionEnabled: true);
      final cookies = File(p.join(restored.profileDir.path, 'EBWebView', 'Default', 'Network', 'Cookies'));
      await cookies.writeAsString('newer-after-crash');
      await cookies.setLastModified(DateTime.now().add(const Duration(minutes: 5)));

      final adopted = await makeVault().prepare(encryptionEnabled: true);
      expect(adopted.source, BrowserProfileSource.plainNewer);
      expect(adopted.crashLeftover, isTrue);
      expect(await cookies.readAsString(), 'newer-after-crash');
    });

    test('decrypt failure keeps encrypted file and plaintext untouched', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'cookie-db');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      await vault.seal(encryptionEnabled: true);
      final enc = File(p.join(support.path, 'browser_profile.enc'));
      final encBytes = await enc.readAsBytes();

      await expectLater(
        makeVault(failUnwrap: true).prepare(encryptionEnabled: true),
        throwsA(isA<BrowserProfileDecryptException>()),
      );
      expect(await enc.readAsBytes(), encBytes);
      expect(await Directory(p.join(support.path, 'browser_profile')).exists(), isFalse);

      // Start-fresh renames the broken file aside instead of deleting.
      final fresh = await makeVault(failUnwrap: true).startFreshAfterDecryptFailure();
      expect(await fresh.exists(), isTrue);
      expect(await enc.exists(), isFalse);
      final broken = await support
          .list()
          .where((e) => p.basename(e.path).startsWith('browser_profile.enc.broken-'))
          .toList();
      expect(broken, hasLength(1));
    });

    test('tampered encrypted file fails decrypt instead of opening', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'cookie-db');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      await vault.seal(encryptionEnabled: true);
      final enc = File(p.join(support.path, 'browser_profile.enc'));
      final bytes = await enc.readAsBytes();
      bytes[bytes.length - 1] ^= 1;
      await enc.writeAsBytes(bytes);

      await expectLater(makeVault().prepare(encryptionEnabled: true), throwsA(isA<BrowserProfileDecryptException>()));
    });

    test('legacy default WebView2 folder is imported on first run', () async {
      final legacy = Directory(p.join(legacySearch.path, 'tidespeed.exe.WebView2'));
      final cookies = File(p.join(legacy.path, 'EBWebView', 'Default', 'Network', 'Cookies'));
      await cookies.parent.create(recursive: true);
      await cookies.writeAsString('legacy-cookies');
      await File(p.join(legacy.path, 'EBWebView', 'Local State')).writeAsString('legacy-local-state');

      final vault = makeVault();
      final prepared = await vault.prepare(encryptionEnabled: true);
      expect(prepared.importedLegacyPath, legacy.path);
      final imported = File(p.join(prepared.profileDir.path, 'EBWebView', 'Default', 'Network', 'Cookies'));
      expect(await imported.readAsString(), 'legacy-cookies');

      // After sealing, the legacy plaintext copy is removed too.
      final sealed = await vault.seal(encryptionEnabled: true);
      expect(sealed.sealed, isTrue, reason: sealed.error ?? '');
      expect(await legacy.exists(), isFalse);
    });

    test('another app WebView2 folder is not imported or deleted', () async {
      final other = Directory(p.join(legacySearch.path, 'other.exe.WebView2'));
      final cookies = File(p.join(other.path, 'EBWebView', 'Default', 'Network', 'Cookies'));
      await cookies.parent.create(recursive: true);
      await cookies.writeAsString('other-cookies');

      final vault = makeVault();
      final prepared = await vault.prepare(encryptionEnabled: true);
      expect(prepared.importedLegacyPath, isNull);
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      final sealed = await vault.seal(encryptionEnabled: true);
      expect(sealed.sealed, isTrue, reason: sealed.error ?? '');
      expect(await cookies.readAsString(), 'other-cookies');
    });

    test('seal refuses Cookies without Local State', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'cookie-db');
      final result = await vault.seal(encryptionEnabled: true);
      expect(result.sealed, isFalse);
      expect(await Directory(p.join(support.path, 'browser_profile')).exists(), isTrue);
      expect(await File(p.join(support.path, 'browser_profile.enc')).exists(), isFalse);
    });

    test('seal is a no-op when encryption is disabled', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: false);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'cookie-db');
      final result = await vault.seal(encryptionEnabled: false);
      expect(result.sealed, isFalse);
      expect(await Directory(p.join(support.path, 'browser_profile')).exists(), isTrue);
      expect(await File(p.join(support.path, 'browser_profile.enc')).exists(), isFalse);
    });

    test('seal writes generation marker; partial-delete remains are not resealed', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'cookie-db');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      final sealed = await vault.seal(encryptionEnabled: true);
      expect(sealed.sealed, isTrue, reason: sealed.error ?? '');

      final state = jsonDecode(await File(p.join(support.path, 'browser_profile_state.json')).readAsString()) as Map;
      expect(state['sealedGeneration'], isNotNull);
      expect(state['sealCompleteGeneration'], state['sealedGeneration']);
      expect(state['plainGeneration'], state['sealedGeneration']);

      // Simulate a partially deleted plaintext folder with fresh
      // mtimes: it must lose to the sealed copy and a seal attempt
      // must not overwrite the good encrypted file with the remains.
      final enc = File(p.join(support.path, 'browser_profile.enc'));
      final encBytes = await enc.readAsBytes();
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'partial-remains');
      final remains = File(p.join(support.path, 'browser_profile', 'EBWebView', 'Default', 'Network', 'Cookies'));
      await remains.setLastModified(DateTime.now().add(const Duration(days: 1)));

      final reseal = await makeVault().seal(encryptionEnabled: true);
      expect(reseal.sealed, isTrue);
      expect(reseal.plainDeleted, isTrue);
      expect(await enc.readAsBytes(), encBytes);

      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'partial-remains');
      await remains.setLastModified(DateTime.now().add(const Duration(days: 1)));
      final restored = await makeVault().prepare(encryptionEnabled: true);
      expect(restored.source, BrowserProfileSource.encrypted);
      expect(restored.crashLeftover, isFalse);
      expect(await remains.readAsString(), 'cookie-db');
    });

    test('crash leftover adopted even when file mtimes moved backwards', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'old');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      await vault.seal(encryptionEnabled: true);

      final restored = await makeVault().prepare(encryptionEnabled: true);
      final cookies = File(p.join(restored.profileDir.path, 'EBWebView', 'Default', 'Network', 'Cookies'));
      await cookies.writeAsString('newer-after-crash');
      // Clock rollback / restored backup: mtime far in the past.
      await cookies.setLastModified(DateTime(2020));

      final adopted = await makeVault().prepare(encryptionEnabled: true);
      expect(adopted.source, BrowserProfileSource.plainNewer);
      expect(adopted.crashLeftover, isTrue);
      expect(await cookies.readAsString(), 'newer-after-crash');
    });

    test('v1 encrypted profile (no generation) still decrypts and migrates', () async {
      // Hand-build a v1 file as older builds wrote it.
      final archive = Archive()
        ..addFile(ArchiveFile.bytes('EBWebView/Default/Network/Cookies', utf8.encode('v1-cookies')))
        ..addFile(ArchiveFile.bytes('EBWebView/Local State', utf8.encode('v1-local-state')));
      final zipBytes = ZipEncoder().encodeBytes(archive);
      final key = Uint8List.fromList(List<int>.generate(32, (i) => i));
      final nonce = Uint8List.fromList(List<int>.generate(AesGcm.nonceLength, (i) => i + 1));
      final wrapped = utf8.encode('wrapped:${base64Encode(key)}');
      final header = BytesBuilder()
        ..add(utf8.encode('TSBP'))
        ..addByte(1)
        ..add((ByteData(4)..setUint32(0, wrapped.length)).buffer.asUint8List())
        ..add(wrapped)
        ..add(nonce);
      final headerBytes = header.toBytes();
      final ciphertext = AesGcm(key).encrypt(nonce, zipBytes, aad: headerBytes);
      await File(p.join(support.path, 'browser_profile.enc')).writeAsBytes([...headerBytes, ...ciphertext]);

      final vault = makeVault();
      final restored = await vault.prepare(encryptionEnabled: true);
      expect(restored.source, BrowserProfileSource.encryptedOnly);
      final cookies = File(p.join(restored.profileDir.path, 'EBWebView', 'Default', 'Network', 'Cookies'));
      expect(await cookies.readAsString(), 'v1-cookies');

      // Sealing migrates to v2 with a generation in state + header.
      final sealed = await vault.seal(encryptionEnabled: true);
      expect(sealed.sealed, isTrue, reason: sealed.error ?? '');
      final encBytes = await File(p.join(support.path, 'browser_profile.enc')).readAsBytes();
      expect(encBytes[4], 2);
      final state = jsonDecode(await File(p.join(support.path, 'browser_profile_state.json')).readAsString()) as Map;
      expect(state['sealCompleteGeneration'], isNotNull);
    });

    test('legacy copy next to an existing profile is cleaned up after seal', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'current');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');

      final legacy = Directory(p.join(legacySearch.path, 'tidespeed.exe.WebView2'));
      final legacyCookies = File(p.join(legacy.path, 'EBWebView', 'Default', 'Network', 'Cookies'));
      await legacyCookies.parent.create(recursive: true);
      await legacyCookies.writeAsString('stale-legacy');
      await legacyCookies.setLastModified(DateTime(2020));

      // Reopening the browser schedules the stale legacy copy.
      await makeVault().prepare(encryptionEnabled: true);
      expect(await legacy.exists(), isTrue);
      final sealed = await makeVault().seal(encryptionEnabled: true);
      expect(sealed.sealed, isTrue, reason: sealed.error ?? '');
      expect(await legacy.exists(), isFalse);
    });

    test('legacy copy newer than the current profile is kept', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'current');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      await vault.seal(encryptionEnabled: true);

      final legacy = Directory(p.join(legacySearch.path, 'tidespeed.exe.WebView2'));
      final legacyCookies = File(p.join(legacy.path, 'EBWebView', 'Default', 'Network', 'Cookies'));
      await legacyCookies.parent.create(recursive: true);
      await legacyCookies.writeAsString('maybe-newer-login');
      await legacyCookies.setLastModified(DateTime.now().add(const Duration(days: 1)));

      await makeVault().prepare(encryptionEnabled: true);
      final sealed = await makeVault().seal(encryptionEnabled: true);
      expect(sealed.sealed, isTrue, reason: sealed.error ?? '');
      expect(await legacyCookies.readAsString(), 'maybe-newer-login');
    });

    test('restorePlaintext decrypts immediately and removes the sealed file', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'cookie-db');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      await vault.seal(encryptionEnabled: true);
      expect(await Directory(p.join(support.path, 'browser_profile')).exists(), isFalse);

      final restored = await makeVault().restorePlaintext();
      expect(restored.plainAvailable, isTrue);
      expect(restored.encryptedRemoved, isTrue);
      expect(await File(p.join(support.path, 'browser_profile.enc')).exists(), isFalse);
      final cookies = File(p.join(support.path, 'browser_profile', 'EBWebView', 'Default', 'Network', 'Cookies'));
      expect(await cookies.readAsString(), 'cookie-db');
    });

    test('restorePlaintext keeps a crash-leftover plaintext and drops the stale seal', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'old');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      await vault.seal(encryptionEnabled: true);
      final restored = await makeVault().prepare(encryptionEnabled: true);
      final cookies = File(p.join(restored.profileDir.path, 'EBWebView', 'Default', 'Network', 'Cookies'));
      await cookies.writeAsString('crash-leftover');

      final result = await makeVault().restorePlaintext();
      expect(result.encryptedRemoved, isTrue);
      expect(await cookies.readAsString(), 'crash-leftover');
      expect(await File(p.join(support.path, 'browser_profile.enc')).exists(), isFalse);
    });

    test('restorePlaintext decrypts over partial-delete remains', () async {
      final vault = makeVault();
      await vault.prepare(encryptionEnabled: true);
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'cookie-db');
      await writeProfileFile(p.join('EBWebView', 'Local State'), 'local-state');
      await vault.seal(encryptionEnabled: true);
      // Partial-deletion remains next to the sealed copy.
      await writeProfileFile(p.join('EBWebView', 'Default', 'Network', 'Cookies'), 'partial-remains');

      final result = await makeVault().restorePlaintext();
      expect(result.encryptedRemoved, isTrue);
      final cookies = File(p.join(support.path, 'browser_profile', 'EBWebView', 'Default', 'Network', 'Cookies'));
      expect(await cookies.readAsString(), 'cookie-db');
    });
  });
}
