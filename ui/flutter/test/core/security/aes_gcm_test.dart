import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gopeed/core/security/aes_gcm.dart';

Uint8List _hex(String hex) {
  final out = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

String _toHex(Uint8List bytes) => bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  group('AesGcm', () {
    test('matches known AES-256-GCM vectors', () {
      // Zero key/nonce/plaintext (NIST GCM test case shape, verified
      // against OpenSSL/Node).
      final zero = AesGcm(Uint8List(32));
      expect(
        _toHex(zero.encrypt(Uint8List(12), Uint8List(16))),
        'cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919',
      );
      expect(
        _toHex(zero.encrypt(Uint8List(12), Uint8List(0), aad: Uint8List.fromList(utf8.encode('aad')))),
        '1434c31bb6913e5f754c2f7337dcb444',
      );

      final keyed = AesGcm(Uint8List.fromList(List<int>.generate(32, (i) => i)));
      final nonce = Uint8List.fromList(List<int>.generate(12, (i) => i));
      final ciphertext = keyed.encrypt(
        nonce,
        Uint8List.fromList(utf8.encode('hello tidespeed profile')),
        aad: Uint8List.fromList(utf8.encode('TSBP1')),
      );
      expect(_toHex(ciphertext), '2f67ba77aac5b672e924e4fbd48c1c4df3a4e85299173a3ef12b9b885b66a1ae8aaee740ca2daf');
      expect(
        utf8.decode(keyed.decrypt(nonce, ciphertext, aad: Uint8List.fromList(utf8.encode('TSBP1')))),
        'hello tidespeed profile',
      );
    });

    test('round-trips non-block-multiple and larger inputs', () {
      final gcm = AesGcm(_hex('000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f'));
      final nonce = _hex('a0a1a2a3a4a5a6a7a8a9aaab');
      for (final length in [0, 1, 15, 16, 17, 100, 4097]) {
        final plain = Uint8List.fromList(List<int>.generate(length, (i) => (i * 31) & 0xff));
        final encrypted = gcm.encrypt(nonce, plain, aad: Uint8List.fromList([1, 2, 3]));
        expect(gcm.decrypt(nonce, encrypted, aad: Uint8List.fromList([1, 2, 3])), plain);
      }
    });

    test('rejects tampering, wrong key and wrong AAD', () {
      final gcm = AesGcm(Uint8List(32));
      final nonce = Uint8List(12);
      final encrypted = gcm.encrypt(nonce, Uint8List.fromList(utf8.encode('secret cookies')));
      final tampered = Uint8List.fromList(encrypted);
      tampered[0] ^= 1;
      expect(() => gcm.decrypt(nonce, tampered), throwsFormatException);
      expect(() => AesGcm(Uint8List(32)..[0] = 1).decrypt(nonce, encrypted), throwsFormatException);
      expect(() => gcm.decrypt(nonce, encrypted, aad: Uint8List.fromList([9])), throwsFormatException);
      expect(() => gcm.decrypt(nonce, Uint8List(8)), throwsFormatException);
    });
  });
}
