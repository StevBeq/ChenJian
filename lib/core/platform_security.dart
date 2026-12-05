import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Handles platform-native security features via zero-bloat OS APIs:
/// - FLAG_SECURE (Android) & WDA_EXCLUDEFROMCAPTURE (Windows) screen capture protection
/// - AndroidKeyStore (AES-256-GCM) & Windows DPAPI (CryptProtectData) secret sealing
/// - Sensitive clipboard copy (masked toast on Android 13+) + 30s auto-wipe
/// - Biometrics (Android Fingerprint/Face) & Windows Hello authentication
class PlatformSecurity {
  static const MethodChannel _channel =
      MethodChannel('com.nhqme.chenjian/security');
  static final LocalAuthentication _localAuth = LocalAuthentication();

  static const String _biometricDekKey = 'chenjian_bio_dek_v1';
  static const String _gdriveTokensKey = 'chenjian_gdrive_oauth_v1';

  static Timer? _clipboardClearTimer;
  static String? _lastCopiedSecret;

  /// Enables or disables screenshot & screen-share blocking on Android & Windows.
  static Future<void> setSecureScreen(bool enabled) async {
    if (!Platform.isAndroid && !Platform.isWindows) return;
    try {
      await _channel.invokeMethod<bool>(
        'setSecureScreen',
        <String, dynamic>{'enabled': enabled},
      );
    } catch (_) {}
  }

  /// Copies sensitive credential text and schedules automatic wipe after [clearAfterSeconds].
  static Future<void> copySensitive(
    String value, {
    String label = 'ChenJian Secret',
    int clearAfterSeconds = 30,
  }) async {
    _clipboardClearTimer?.cancel();
    _lastCopiedSecret = value;

    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<bool>(
          'copySensitive',
          <String, dynamic>{'text': value, 'label': label},
        );
      } catch (_) {
        await Clipboard.setData(ClipboardData(text: value));
      }
    } else {
      await Clipboard.setData(ClipboardData(text: value));
    }

    if (clearAfterSeconds > 0) {
      _clipboardClearTimer = Timer(Duration(seconds: clearAfterSeconds), () async {
        try {
          final current = await Clipboard.getData(Clipboard.kTextPlain);
          if (current?.text == _lastCopiedSecret) {
            await Clipboard.setData(const ClipboardData(text: ''));
          }
        } catch (_) {}
        _lastCopiedSecret = null;
      });
    }
  }

  static Future<void> copyPlain(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
  }

  static Future<bool> canUseBiometrics() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported || canCheck;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticateBiometric({
    String reason = 'Buka kunci Ruang Akun ChenJian',
  }) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
      );
    } catch (_) {
      return false;
    }
  }

  static Future<File> _keystoreFile() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return File(p.join(dir.path, 'chenjian_sealed_keystore.json'));
  }

  static Future<Map<String, String>> _readSealedMap() async {
    final file = await _keystoreFile();
    if (!await file.exists()) return <String, String>{};
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return <String, String>{};
    }
  }

  static Future<void> _writeSealedSecret(String key, String value) async {
    final plainBytes = Uint8List.fromList(utf8.encode(value));
    final sealed = await _channel.invokeMethod<Uint8List>(
      'sealBytes',
      <String, dynamic>{'data': plainBytes},
    );
    if (sealed == null) return;
    final map = await _readSealedMap();
    map[key] = base64Encode(sealed);
    final file = await _keystoreFile();
    await file.writeAsString(jsonEncode(map), flush: true);
  }

  static Future<String?> _readSealedSecret(String key) async {
    try {
      final map = await _readSealedMap();
      final b64 = map[key];
      if (b64 == null || b64.isEmpty) return null;
      final encBytes = Uint8List.fromList(base64Decode(b64));
      final plain = await _channel.invokeMethod<Uint8List>(
        'unsealBytes',
        <String, dynamic>{'data': encBytes},
      );
      if (plain == null) return null;
      return utf8.decode(plain);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _deleteSealedSecret(String key) async {
    try {
      final map = await _readSealedMap();
      if (map.remove(key) != null) {
        final file = await _keystoreFile();
        await file.writeAsString(jsonEncode(map), flush: true);
      }
    } catch (_) {}
  }

  static Future<void> saveBiometricDek(String dekBase64) =>
      _writeSealedSecret(_biometricDekKey, dekBase64);

  static Future<String?> readBiometricDek() =>
      _readSealedSecret(_biometricDekKey);

  static Future<void> clearBiometricDek() =>
      _deleteSealedSecret(_biometricDekKey);

  static Future<void> saveGoogleAuthJson(String jsonStr) =>
      _writeSealedSecret(_gdriveTokensKey, jsonStr);

  static Future<String?> readGoogleAuthJson() =>
      _readSealedSecret(_gdriveTokensKey);

  static Future<void> clearGoogleAuthJson() =>
      _deleteSealedSecret(_gdriveTokensKey);
}
