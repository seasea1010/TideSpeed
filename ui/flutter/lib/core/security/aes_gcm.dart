import 'dart:typed_data';

/// Minimal AES-GCM (encrypt/decrypt) for sealing the browser profile.
///
/// Implemented locally because no AEAD package is available in the
/// dependency set and adding one was not possible offline. Only the
/// forward AES cipher is needed (GCM is counter mode in both
/// directions). Correctness is pinned by NIST-style test vectors in
/// `test/core/security/aes_gcm_test.dart`.
///
/// This is not constant-time; it protects a local file whose key is
/// wrapped by the TPM/DPAPI, where timing side channels against the
/// tag comparison are not the threat model. The tag comparison itself
/// is done without early exit.
class AesGcm {
  AesGcm(Uint8List key) : _roundKeyWords = _expandKeyWords(key);

  final List<int> _roundKeyWords;

  static const int nonceLength = 12;
  static const int tagLength = 16;

  /// Returns ciphertext with the 16-byte tag appended.
  Uint8List encrypt(Uint8List nonce, Uint8List plaintext, {Uint8List? aad}) {
    _checkNonce(nonce);
    final h = _encryptBlock(Uint8List(16));
    final j0 = _j0(nonce);
    final ciphertext = _ctrCrypt(j0, plaintext);
    final tag = _tag(h, j0, aad, ciphertext);
    final out = Uint8List(ciphertext.length + tagLength);
    out.setRange(0, ciphertext.length, ciphertext);
    out.setRange(ciphertext.length, out.length, tag);
    return out;
  }

  /// Decrypts ciphertext with appended tag. Throws [FormatException]
  /// when the tag does not verify (wrong key, tampering, truncation).
  Uint8List decrypt(Uint8List nonce, Uint8List ciphertextWithTag, {Uint8List? aad}) {
    _checkNonce(nonce);
    if (ciphertextWithTag.length < tagLength) {
      throw const FormatException('ciphertext shorter than tag');
    }
    final split = ciphertextWithTag.length - tagLength;
    final ciphertext = Uint8List.sublistView(ciphertextWithTag, 0, split);
    final givenTag = Uint8List.sublistView(ciphertextWithTag, split);
    final h = _encryptBlock(Uint8List(16));
    final j0 = _j0(nonce);
    final expectedTag = _tag(h, j0, aad, ciphertext);
    var diff = 0;
    for (var i = 0; i < tagLength; i++) {
      diff |= givenTag[i] ^ expectedTag[i];
    }
    if (diff != 0) {
      throw const FormatException('GCM tag verification failed');
    }
    return _ctrCrypt(j0, ciphertext);
  }

  void _checkNonce(Uint8List nonce) {
    if (nonce.length != nonceLength) {
      throw ArgumentError.value(nonce.length, 'nonce', 'must be $nonceLength bytes');
    }
  }

  Uint8List _j0(Uint8List nonce) {
    final j0 = Uint8List(16);
    j0.setRange(0, nonceLength, nonce);
    j0[15] = 1;
    return j0;
  }

  Uint8List _ctrCrypt(Uint8List j0, Uint8List input) {
    final out = Uint8List(input.length);
    final counter = Uint8List.fromList(j0);
    for (var offset = 0; offset < input.length; offset += 16) {
      _inc32(counter);
      final keystream = _encryptBlock(counter);
      final end = offset + 16 <= input.length ? offset + 16 : input.length;
      for (var i = offset; i < end; i++) {
        out[i] = input[i] ^ keystream[i - offset];
      }
    }
    return out;
  }

  static void _inc32(Uint8List counter) {
    for (var i = 15; i >= 12; i--) {
      counter[i] = (counter[i] + 1) & 0xff;
      if (counter[i] != 0) break;
    }
  }

  Uint8List _tag(Uint8List h, Uint8List j0, Uint8List? aad, Uint8List ciphertext) {
    final s = _Ghash(h).hash(aad ?? Uint8List(0), ciphertext);
    final mask = _encryptBlock(j0);
    final tag = Uint8List(tagLength);
    for (var i = 0; i < tagLength; i++) {
      tag[i] = s[i] ^ mask[i];
    }
    return tag;
  }

  static void _writeUint64(Uint8List out, int offset, int value) {
    var v = value;
    for (var i = 7; i >= 0; i--) {
      out[offset + i] = v & 0xff;
      v >>= 8;
    }
  }

  // --- AES forward cipher ---

  static final Uint8List _sbox = _buildSbox();

  static Uint8List _buildSbox() {
    // Multiplicative inverse in GF(2^8) via exponentiation, then the
    // AES affine transform. Generated instead of embedding a 256-entry
    // table so there is no transcription to get wrong; the test
    // vectors pin the result.
    int gfMul(int a, int b) {
      var result = 0;
      var aa = a;
      var bb = b;
      while (bb != 0) {
        if (bb & 1 != 0) result ^= aa;
        aa = ((aa << 1) ^ (aa & 0x80 != 0 ? 0x11b : 0)) & 0xff;
        bb >>= 1;
      }
      return result;
    }

    final sbox = Uint8List(256);
    for (var i = 0; i < 256; i++) {
      var inverse = 0;
      if (i != 0) {
        inverse = 1;
        for (var e = 0; e < 254; e++) {
          inverse = gfMul(inverse, i);
        }
      }
      var s = inverse;
      var rotated = inverse;
      for (var r = 0; r < 4; r++) {
        rotated = ((rotated << 1) | (rotated >> 7)) & 0xff;
        s ^= rotated;
      }
      sbox[i] = (s ^ 0x63) & 0xff;
    }
    return sbox;
  }

  static List<int> _expandKeyWords(Uint8List key) {
    if (key.length != 16 && key.length != 24 && key.length != 32) {
      throw ArgumentError.value(key.length, 'key', 'must be 16, 24 or 32 bytes');
    }
    final nk = key.length ~/ 4;
    final rounds = nk + 6;
    final words = List<int>.filled((rounds + 1) * 4, 0);
    for (var i = 0; i < nk; i++) {
      words[i] = (key[i * 4] << 24) | (key[i * 4 + 1] << 16) | (key[i * 4 + 2] << 8) | key[i * 4 + 3];
    }
    var rcon = 1;
    for (var i = nk; i < words.length; i++) {
      var temp = words[i - 1];
      if (i % nk == 0) {
        temp =
            ((_sbox[(temp >> 16) & 0xff] ^ rcon) << 24) |
            (_sbox[(temp >> 8) & 0xff] << 16) |
            (_sbox[temp & 0xff] << 8) |
            _sbox[(temp >> 24) & 0xff];
        rcon = _xtime(rcon);
      } else if (nk > 6 && i % nk == 4) {
        temp =
            (_sbox[(temp >> 24) & 0xff] << 24) |
            (_sbox[(temp >> 16) & 0xff] << 16) |
            (_sbox[(temp >> 8) & 0xff] << 8) |
            _sbox[temp & 0xff];
      }
      words[i] = (words[i - nk] ^ temp) & 0xffffffff;
    }
    return words;
  }

  static int _xtime(int value) => ((value << 1) ^ (value & 0x80 != 0 ? 0x1b : 0)) & 0xff;

  // T-tables: Te0[x] packs the MixColumns column for S-box output s as
  // (2s, s, s, 3s); Te1..Te3 are its rotations. Generated from the
  // S-box so there is no table transcription to get wrong.
  static final List<int> _te0 = _buildTe(0);
  static final List<int> _te1 = _buildTe(1);
  static final List<int> _te2 = _buildTe(2);
  static final List<int> _te3 = _buildTe(3);

  static List<int> _buildTe(int rotation) {
    return List<int>.generate(256, (x) {
      final s = _sbox[x];
      final s2 = _xtime(s);
      final s3 = s2 ^ s;
      final column = [s2, s, s, s3];
      var word = 0;
      for (var row = 0; row < 4; row++) {
        word = (word << 8) | column[(row - rotation) % 4];
      }
      return word;
    });
  }

  Uint8List _encryptBlock(Uint8List input) {
    final rk = _roundKeyWords;
    var a = _readWord(input, 0) ^ rk[0];
    var b = _readWord(input, 4) ^ rk[1];
    var c = _readWord(input, 8) ^ rk[2];
    var d = _readWord(input, 12) ^ rk[3];
    final rounds = rk.length ~/ 4 - 1;
    for (var round = 1; round < rounds; round++) {
      final base = round * 4;
      final t0 = _te0[(a >> 24) & 0xff] ^ _te1[(b >> 16) & 0xff] ^ _te2[(c >> 8) & 0xff] ^ _te3[d & 0xff] ^ rk[base];
      final t1 =
          _te0[(b >> 24) & 0xff] ^ _te1[(c >> 16) & 0xff] ^ _te2[(d >> 8) & 0xff] ^ _te3[a & 0xff] ^ rk[base + 1];
      final t2 =
          _te0[(c >> 24) & 0xff] ^ _te1[(d >> 16) & 0xff] ^ _te2[(a >> 8) & 0xff] ^ _te3[b & 0xff] ^ rk[base + 2];
      final t3 =
          _te0[(d >> 24) & 0xff] ^ _te1[(a >> 16) & 0xff] ^ _te2[(b >> 8) & 0xff] ^ _te3[c & 0xff] ^ rk[base + 3];
      a = t0 & 0xffffffff;
      b = t1 & 0xffffffff;
      c = t2 & 0xffffffff;
      d = t3 & 0xffffffff;
    }
    final base = rounds * 4;
    final out = Uint8List(16);
    _writeWord(
      out,
      0,
      ((_sbox[(a >> 24) & 0xff] << 24) |
              (_sbox[(b >> 16) & 0xff] << 16) |
              (_sbox[(c >> 8) & 0xff] << 8) |
              _sbox[d & 0xff]) ^
          rk[base],
    );
    _writeWord(
      out,
      4,
      ((_sbox[(b >> 24) & 0xff] << 24) |
              (_sbox[(c >> 16) & 0xff] << 16) |
              (_sbox[(d >> 8) & 0xff] << 8) |
              _sbox[a & 0xff]) ^
          rk[base + 1],
    );
    _writeWord(
      out,
      8,
      ((_sbox[(c >> 24) & 0xff] << 24) |
              (_sbox[(d >> 16) & 0xff] << 16) |
              (_sbox[(a >> 8) & 0xff] << 8) |
              _sbox[b & 0xff]) ^
          rk[base + 2],
    );
    _writeWord(
      out,
      12,
      ((_sbox[(d >> 24) & 0xff] << 24) |
              (_sbox[(a >> 16) & 0xff] << 16) |
              (_sbox[(b >> 8) & 0xff] << 8) |
              _sbox[c & 0xff]) ^
          rk[base + 3],
    );
    return out;
  }

  static int _readWord(Uint8List bytes, int offset) =>
      (bytes[offset] << 24) | (bytes[offset + 1] << 16) | (bytes[offset + 2] << 8) | bytes[offset + 3];

  static void _writeWord(Uint8List bytes, int offset, int word) {
    bytes[offset] = (word >> 24) & 0xff;
    bytes[offset + 1] = (word >> 16) & 0xff;
    bytes[offset + 2] = (word >> 8) & 0xff;
    bytes[offset + 3] = word & 0xff;
  }
}

/// GHASH with a 4-bit Shoup table over 64-bit word pairs.
///
/// An element is stored as (hi, lo) where bit i of lo is the
/// coefficient of x^i (i < 64) and bit i of hi is x^(64+i), matching
/// GCM's bit-reflected block convention. The table holds
/// M[i][v] = (v as a 4-bit polynomial) * x^(4i) * H mod f, so
/// multiplying by H is 32 table lookups and XORs. Tables are built
/// once per key with BigInt arithmetic; the per-block path is plain
/// integer ops (a BigInt-per-block version measured ~45 KB/s, far too
/// slow for a browser profile).
class _Ghash {
  _Ghash(Uint8List h) : _table = _buildByteTable(_buildTable(h));

  /// Byte table: _table[i * 256 + v] = (hi, lo) for byte i of the
  /// accumulator (i < 8 in lo, else hi), packed as word pairs.
  final List<int> _table;

  static final Uint8List _rev8 = Uint8List.fromList(
    List<int>.generate(256, (b) {
      var r = 0;
      for (var bit = 0; bit < 8; bit++) {
        if (b & (1 << (7 - bit)) != 0) r |= 1 << bit;
      }
      return r;
    }),
  );

  static List<int> _buildTable(Uint8List h) {
    final hInt = _blockToInt(h);
    final table = List<int>.filled(32 * 16 * 2, 0);
    for (var i = 0; i < 32; i++) {
      for (var v = 0; v < 16; v++) {
        // Nibble v of the multiplier occupies coefficients 4i..4i+3,
        // with bit j of v at x^(4i+j).
        var nibble = BigInt.zero;
        for (var bit = 0; bit < 4; bit++) {
          if (v & (1 << bit) != 0) nibble |= BigInt.one << (4 * i + bit);
        }
        final product = _multiplyMod(nibble, hInt);
        final index = (i * 16 + v) * 2;
        table[index] = (product >> 64).toSigned(64).toInt();
        table[index + 1] = (product & ((BigInt.one << 64) - BigInt.one)).toSigned(64).toInt();
      }
    }
    return table;
  }

  /// Expands the nibble table to a byte table: byte i covers nibbles
  /// 2i (low) and 2i+1 (high) of the accumulator.
  static List<int> _buildByteTable(List<int> nibbleTable) {
    final table = List<int>.filled(16 * 256 * 2, 0);
    for (var i = 0; i < 16; i++) {
      for (var v = 0; v < 256; v++) {
        final low = ((2 * i) * 16 + (v & 0xf)) * 2;
        final high = ((2 * i + 1) * 16 + (v >> 4)) * 2;
        final index = (i * 256 + v) * 2;
        table[index] = nibbleTable[low] ^ nibbleTable[high];
        table[index + 1] = nibbleTable[low + 1] ^ nibbleTable[high + 1];
      }
    }
    return table;
  }

  static BigInt _blockToInt(Uint8List block) {
    var value = BigInt.zero;
    for (var i = 0; i < 16; i++) {
      var byte = block[i];
      for (var bit = 0; bit < 8; bit++) {
        if (byte & 0x80 != 0) value |= BigInt.one << (i * 8 + bit);
        byte <<= 1;
      }
    }
    return value;
  }

  static final BigInt _reduction =
      (BigInt.one << 128) | (BigInt.one << 7) | (BigInt.one << 2) | (BigInt.one << 1) | BigInt.one;

  static BigInt _multiplyMod(BigInt x, BigInt y) {
    var product = BigInt.zero;
    var shifted = x;
    var bits = y;
    while (bits != BigInt.zero) {
      if (bits & BigInt.one != BigInt.zero) product ^= shifted;
      shifted <<= 1;
      bits >>= 1;
    }
    for (var degree = product.bitLength - 1; degree >= 128; degree--) {
      if ((product >> degree) & BigInt.one != BigInt.zero) {
        product ^= _reduction << (degree - 128);
      }
    }
    return product;
  }

  /// GHASH over AAD and ciphertext, each zero-padded to 16 bytes,
  /// followed by the 64-bit bit-length block.
  Uint8List hash(Uint8List aad, Uint8List ciphertext) {
    var hi = 0;
    var lo = 0;

    void absorb(Uint8List data) {
      for (var offset = 0; offset < data.length; offset += 16) {
        final end = offset + 16 <= data.length ? offset + 16 : data.length;
        // XOR the (zero-padded) block into the accumulator. Byte k of
        // the block holds coefficients 8k..8k+7, MSB first.
        for (var k = 0; k < end - offset; k++) {
          final rev = _rev8[data[offset + k]];
          if (k < 8) {
            lo ^= rev << (8 * k);
          } else {
            hi ^= rev << (8 * (k - 8));
          }
        }
        // Multiply accumulator by H via the byte table.
        var nextHi = 0;
        var nextLo = 0;
        for (var i = 0; i < 8; i++) {
          final index = (i * 256 + ((lo >> (8 * i)) & 0xff)) * 2;
          nextHi ^= _table[index];
          nextLo ^= _table[index + 1];
        }
        for (var i = 0; i < 8; i++) {
          final index = ((8 + i) * 256 + ((hi >> (8 * i)) & 0xff)) * 2;
          nextHi ^= _table[index];
          nextLo ^= _table[index + 1];
        }
        hi = nextHi;
        lo = nextLo;
      }
    }

    absorb(aad);
    absorb(ciphertext);
    final lengths = Uint8List(16);
    AesGcm._writeUint64(lengths, 0, aad.length * 8);
    AesGcm._writeUint64(lengths, 8, ciphertext.length * 8);
    absorb(lengths);

    final out = Uint8List(16);
    for (var k = 0; k < 16; k++) {
      final word = k < 8 ? lo : hi;
      final rev = (word >> (8 * (k % 8))) & 0xff;
      out[k] = _rev8[rev];
    }
    return out;
  }
}
