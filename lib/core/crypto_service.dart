import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as std_crypto;
import 'package:cryptography/cryptography.dart';

/// Zero-Knowledge End-to-End Encryption (AES-256-GCM + PBKDF2-HMAC-SHA256),
/// RFC 6238 TOTP 2FA generator, and Cryptographic Password Generator.
class CryptoService {
  static final AesGcm _aesGcm = AesGcm.with256bits();
  static final Random _rng = Random.secure();
  static const int pbkdf2Iterations = 120000;
  static const String _cipherPrefix = 'cj1:';
  static const String _verifierPlaintext = 'chenjian-vault-ok-v1';

  static Uint8List randomBytes(int length) {
    return Uint8List.fromList(
      List<int>.generate(length, (_) => _rng.nextInt(256)),
    );
  }

  /// Derives a 256-bit key Encryption Key (KEK) from user's Master PIN/Password.
  static Future<SecretKey> deriveMasterKey({
    required String masterSecret,
    required Uint8List salt,
    int iterations = pbkdf2Iterations,
  }) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return pbkdf2.deriveKeyFromPassword(
      password: masterSecret,
      nonce: salt,
    );
  }

  /// Creates a brand new Data Encryption Key (DEK) and wraps it with Master PIN.
  static Future<VaultKeyMaterial> createNewVaultKeys(String masterSecret) async {
    final salt = randomBytes(16);
    final dekBytes = randomBytes(32);
    final dek = SecretKey(dekBytes);
    final masterKey = await deriveMasterKey(
      masterSecret: masterSecret,
      salt: salt,
    );
    final wrappedDek = await encryptBytes(
      plaintext: dekBytes,
      key: masterKey,
    );
    final verifier = await encryptString(
      plaintext: _verifierPlaintext,
      key: dek,
    );
    return VaultKeyMaterial(
      saltBase64: base64Encode(salt),
      wrappedDek: wrappedDek,
      verifier: verifier,
      dekBytes: dekBytes,
    );
  }

  /// Unlocks existing vault metadata using the user's Master PIN/Password.
  static Future<Uint8List?> unlockVaultWithSecret({
    required String masterSecret,
    required String saltBase64,
    required String wrappedDek,
    required String verifier,
  }) async {
    try {
      final salt = base64Decode(saltBase64);
      final masterKey = await deriveMasterKey(
        masterSecret: masterSecret,
        salt: Uint8List.fromList(salt),
      );
      final dekBytes = await decryptBytes(
        packedCiphertext: wrappedDek,
        key: masterKey,
      );
      final check = await decryptString(
        packedCiphertext: verifier,
        key: SecretKey(dekBytes),
      );
      if (check != _verifierPlaintext) return null;
      return dekBytes;
    } catch (_) {
      return null;
    }
  }

  /// Re-wraps an existing DEK under a new Master PIN/Password without having
  /// to re-encrypt every item in the vault.
  static Future<VaultKeyMaterial> rewrapDek({
    required Uint8List dekBytes,
    required String newMasterSecret,
  }) async {
    final salt = randomBytes(16);
    final masterKey = await deriveMasterKey(
      masterSecret: newMasterSecret,
      salt: salt,
    );
    final wrappedDek = await encryptBytes(
      plaintext: dekBytes,
      key: masterKey,
    );
    final verifier = await encryptString(
      plaintext: _verifierPlaintext,
      key: SecretKey(dekBytes),
    );
    return VaultKeyMaterial(
      saltBase64: base64Encode(salt),
      wrappedDek: wrappedDek,
      verifier: verifier,
      dekBytes: dekBytes,
    );
  }

  static Future<String> encryptString({
    required String plaintext,
    required SecretKey key,
  }) async {
    final bytes = Uint8List.fromList(utf8.encode(plaintext));
    return encryptBytes(plaintext: bytes, key: key);
  }

  static Future<String> decryptString({
    required String packedCiphertext,
    required SecretKey key,
  }) async {
    final bytes = await decryptBytes(
      packedCiphertext: packedCiphertext,
      key: key,
    );
    return utf8.decode(bytes);
  }

  static Future<String> encryptBytes({
    required Uint8List plaintext,
    required SecretKey key,
  }) async {
    final nonce = randomBytes(12);
    final box = await _aesGcm.encrypt(
      plaintext,
      secretKey: key,
      nonce: nonce,
    );
    final combined = BytesBuilder(copy: false)
      ..add(box.nonce)
      ..add(box.cipherText)
      ..add(box.mac.bytes);
    return '$_cipherPrefix${base64Encode(combined.toBytes())}';
  }

  static Future<Uint8List> decryptBytes({
    required String packedCiphertext,
    required SecretKey key,
  }) async {
    final clean = packedCiphertext.startsWith(_cipherPrefix)
        ? packedCiphertext.substring(_cipherPrefix.length)
        : packedCiphertext;
    final raw = base64Decode(clean);
    if (raw.length < 28) {
      throw const FormatException('Ciphertext terlalu pendek atau rusak.');
    }
    final nonce = raw.sublist(0, 12);
    final macBytes = raw.sublist(raw.length - 16);
    final cipherText = raw.sublist(12, raw.length - 16);
    final box = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(macBytes),
    );
    final clear = await _aesGcm.decrypt(box, secretKey: key);
    return Uint8List.fromList(clear);
  }

  /// Generates a strong random password or secret token.
  static String generatePassword({
    int length = 20,
    bool uppercase = true,
    bool lowercase = true,
    bool digits = true,
    bool symbols = true,
  }) {
    const upperChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const lowerChars = 'abcdefghijkmnopqrstuvwxyz';
    const digitChars = '23456789';
    const symbolChars = '!@#\$%^&*()-_=+[]{}?';

    final pools = <String>[
      if (uppercase) upperChars,
      if (lowercase) lowerChars,
      if (digits) digitChars,
      if (symbols) symbolChars,
    ];
    if (pools.isEmpty) pools.add(lowerChars + digitChars);

    final all = pools.join();
    final chars = <String>[
      for (final pool in pools) pool[_rng.nextInt(pool.length)],
    ];
    while (chars.length < length) {
      chars.add(all[_rng.nextInt(all.length)]);
    }
    chars.shuffle(_rng);
    return chars.take(length).join();
  }

  /// Scores password strength from 0 (weak) to 4 (strong).
  static int scorePassword(String value) {
    if (value.isEmpty) return 0;
    int score = 0;
    if (value.length >= 8) score++;
    if (value.length >= 14) score++;
    final hasMixCase =
        RegExp(r'[a-z]').hasMatch(value) && RegExp(r'[A-Z]').hasMatch(value);
    final hasDigit = RegExp(r'\d').hasMatch(value);
    final hasSymbol = RegExp(r'[^a-zA-Z0-9]').hasMatch(value);
    if (hasMixCase && hasDigit) score++;
    if (hasSymbol && value.length >= 10) score++;
    return score.clamp(0, 4);
  }
}

class VaultKeyMaterial {
  const VaultKeyMaterial({
    required this.saltBase64,
    required this.wrappedDek,
    required this.verifier,
    required this.dekBytes,
  });

  final String saltBase64;
  final String wrappedDek;
  final String verifier;
  final Uint8List dekBytes;
}

/// RFC 6238 TOTP 2FA Code Generator (supports raw Base32 secret or otpauth:// URI).
class TotpService {
  static const String _base32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  static TotpCodeResult? generate(
    String rawInput, {
    DateTime? at,
    int periodSeconds = 30,
    int digits = 6,
  }) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    String secretStr = trimmed;
    int resolvedDigits = digits;
    int resolvedPeriod = periodSeconds;

    if (trimmed.toLowerCase().startsWith('otpauth://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null) return null;
      secretStr = uri.queryParameters['secret'] ?? '';
      resolvedDigits =
          int.tryParse(uri.queryParameters['digits'] ?? '') ?? digits;
      resolvedPeriod =
          int.tryParse(uri.queryParameters['period'] ?? '') ?? periodSeconds;
    }

    final keyBytes = _decodeBase32(secretStr);
    if (keyBytes == null || keyBytes.isEmpty) return null;

    final nowSec = (at ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
    final counter = nowSec ~/ resolvedPeriod;
    final remaining = resolvedPeriod - (nowSec % resolvedPeriod);

    final counterBytes = ByteData(8)..setInt64(0, counter, Endian.big);
    final hmac = std_crypto.Hmac(std_crypto.sha1, keyBytes);
    final digest = hmac.convert(counterBytes.buffer.asUint8List()).bytes;

    final offset = digest.last & 0x0f;
    final binary = ((digest[offset] & 0x7f) << 24) |
        ((digest[offset + 1] & 0xff) << 16) |
        ((digest[offset + 2] & 0xff) << 8) |
        (digest[offset + 3] & 0xff);

    final mod = pow(10, resolvedDigits).toInt();
    final otp = (binary % mod).toString().padLeft(resolvedDigits, '0');
    final formatted = otp.length == 6
        ? '${otp.substring(0, 3)} ${otp.substring(3)}'
        : otp;

    return TotpCodeResult(
      rawCode: otp,
      formattedCode: formatted,
      remainingSeconds: remaining,
      periodSeconds: resolvedPeriod,
    );
  }

  static Uint8List? _decodeBase32(String input) {
    final cleaned = input
        .toUpperCase()
        .replaceAll(RegExp(r'[\s\-=]'), '');
    if (cleaned.isEmpty) return null;

    int buffer = 0;
    int bitsLeft = 0;
    final out = <int>[];

    for (int i = 0; i < cleaned.length; i++) {
      final idx = _base32Alphabet.indexOf(cleaned[i]);
      if (idx < 0) return null;
      buffer = (buffer << 5) | idx;
      bitsLeft += 5;
      if (bitsLeft >= 8) {
        bitsLeft -= 8;
        out.add((buffer >> bitsLeft) & 0xff);
      }
    }
    return Uint8List.fromList(out);
  }
}

class TotpCodeResult {
  const TotpCodeResult({
    required this.rawCode,
    required this.formattedCode,
    required this.remainingSeconds,
    required this.periodSeconds,
  });

  final String rawCode;
  final String formattedCode;
  final int remainingSeconds;
  final int periodSeconds;
}
