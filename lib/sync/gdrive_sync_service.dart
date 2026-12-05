import 'dart:convert';
import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../config/oauth_config.dart';
import '../core/platform_security.dart';
import '../models/account_model.dart';
import '../models/note_model.dart';

class SyncEnvelope {
  const SyncEnvelope({
    required this.schemaVersion,
    required this.exportedAtMs,
    this.vaultSaltBase64,
    this.vaultWrappedDek,
    this.vaultVerifier,
    this.vaultHeaderHlc,
    this.folders = const <String>[],
    this.notes = const <NoteItem>[],
    this.vaultRecords = const <EncryptedVaultRecord>[],
  });

  final int schemaVersion;
  final int exportedAtMs;
  final String? vaultSaltBase64;
  final String? vaultWrappedDek;
  final String? vaultVerifier;
  final String? vaultHeaderHlc;
  final List<String> folders;
  final List<NoteItem> notes;
  final List<EncryptedVaultRecord> vaultRecords;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'schemaVersion': schemaVersion,
    'exportedAtMs': exportedAtMs,
    'vaultSaltBase64': vaultSaltBase64,
    'vaultWrappedDek': vaultWrappedDek,
    'vaultVerifier': vaultVerifier,
    'vaultHeaderHlc': vaultHeaderHlc,
    'folders': folders,
    'notes': notes.map((n) => n.toJson()).toList(),
    'vaultRecords': vaultRecords.map((r) => r.toJson()).toList(),
  };

  factory SyncEnvelope.fromJson(Map<String, dynamic> json) {
    final rawFolders = json['folders'] as List<dynamic>? ?? const <dynamic>[];
    final rawNotes = json['notes'] as List<dynamic>? ?? const <dynamic>[];
    final rawVault = json['vaultRecords'] as List<dynamic>? ?? const <dynamic>[];
    return SyncEnvelope(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      exportedAtMs: (json['exportedAtMs'] as num?)?.toInt() ?? 0,
      vaultSaltBase64: json['vaultSaltBase64'] as String?,
      vaultWrappedDek: json['vaultWrappedDek'] as String?,
      vaultVerifier: json['vaultVerifier'] as String?,
      vaultHeaderHlc: json['vaultHeaderHlc'] as String?,
      folders: rawFolders.map((e) => e.toString()).toList(),
      notes: rawNotes
          .map((e) => NoteItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      vaultRecords: rawVault
          .map((e) => EncryptedVaultRecord.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList(),
    );
  }
}

/// Google Drive `appDataFolder` Zero-Knowledge Sync Engine (Jalur B)
/// Supports Android (`google_sign_in` v7+) and Windows Desktop (`clientViaUserConsent`).
class GoogleDriveSyncService {
  GoogleDriveSyncService({required this.oauthConfig});

  final OAuthConfig oauthConfig;

  static const String syncFileName = 'chenjian_e2ee_sync_v1.json';
  static const List<String> _scopes = <String>[
    drive.DriveApi.driveAppdataScope,
    'email',
  ];

  bool _googleSignInInitialized = false;
  GoogleSignInAccount? _androidAccount;
  String? _connectedEmail;

  String? get connectedEmail => _connectedEmail;

  static const String _postAuthHtml = '''
<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8"/>
  <title>ChenJian — Terhubung</title>
  <style>
    body { background:#F7F5F0; color:#191917; font-family:system-ui,-apple-system,sans-serif;
           display:flex; align-items:center; justify-content:center; height:100vh; margin:0; }
    .card { background:#FFFFFF; border:1px solid #E4DFD3; border-radius:12px; padding:32px 40px;
            max-width:420px; text-align:center; }
    .seal { color:#B53D2A; font-weight:700; letter-spacing:2px; font-size:13px; margin-bottom:8px; }
    h1 { font-size:20px; margin:0 0 10px; }
    p { color:#6B675E; font-size:14px; line-height:1.5; margin:0; }
  </style>
</head>
<body>
  <div class="card">
    <div class="seal">陈笺 CHENJIAN</div>
    <h1>Google Drive Berhasil Terhubung</h1>
    <p>Sinkronisasi terenkripsi telah aktif. Kamu bisa menutup tab browser ini dan kembali ke aplikasi ChenJian.</p>
  </div>
</body>
</html>
''';

  Future<void> restoreSessionSilently() async {
    if (Platform.isAndroid) {
      if (!oauthConfig.hasAndroidCredentials) return;
      try {
        await _ensureAndroidInit();
        final future = GoogleSignIn.instance.attemptLightweightAuthentication();
        if (future != null) {
          final acct = await future;
          if (acct != null) {
            final authz =
                await acct.authorizationClient.authorizationForScopes(_scopes);
            if (authz != null) {
              _androidAccount = acct;
              _connectedEmail = acct.email;
            }
          }
        }
      } catch (_) {}
      return;
    }

    // Desktop session restoration from DPAPI / Secure Storage
    final savedRaw = await PlatformSecurity.readGoogleAuthJson();
    if (savedRaw == null || savedRaw.isEmpty) return;
    try {
      final map = jsonDecode(savedRaw) as Map<String, dynamic>;
      _connectedEmail = map['email'] as String?;
    } catch (_) {}
  }

  /// Interactive sign-in for either Android or Windows Desktop.
  Future<String> signInInteractive() async {
    if (Platform.isAndroid) {
      if (!oauthConfig.hasAndroidCredentials) {
        throw StateError(
          'Web Client ID belum dikonfigurasi di assets/config/oauth.local.json.',
        );
      }
      await _ensureAndroidInit();
      final acct = await GoogleSignIn.instance.authenticate(scopeHint: _scopes);
      await acct.authorizationClient.authorizeScopes(_scopes);
      _androidAccount = acct;
      _connectedEmail = acct.email;
      return acct.email;
    }

    if (!oauthConfig.hasDesktopCredentials) {
      throw StateError(
        'Desktop Client ID & Secret belum dikonfigurasi di assets/config/oauth.local.json.',
      );
    }

    final clientId = ClientId(
      oauthConfig.desktopClientId,
      oauthConfig.desktopClientSecret,
    );

    final authClient = await clientViaUserConsent(
      clientId,
      _scopes,
      (String consentUrl) async {
        final uri = Uri.parse(consentUrl);
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      },
      customPostAuthPage: _postAuthHtml,
    );

    try {
      final email = await _fetchUserEmail(authClient) ?? 'Akun Google Terhubung';
      final creds = authClient.credentials;
      final serialized = jsonEncode(<String, dynamic>{
        'email': email,
        'accessToken': creds.accessToken.data,
        'accessTokenType': creds.accessToken.type,
        'accessTokenExpiry': creds.accessToken.expiry.toUtc().toIso8601String(),
        'refreshToken': creds.refreshToken,
        'idToken': creds.idToken,
        'scopes': creds.scopes,
      });
      await PlatformSecurity.saveGoogleAuthJson(serialized);
      _connectedEmail = email;
      return email;
    } finally {
      authClient.close();
    }
  }

  Future<void> signOut() async {
    _connectedEmail = null;
    if (Platform.isAndroid) {
      _androidAccount = null;
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
      return;
    }
    await PlatformSecurity.clearGoogleAuthJson();
  }

  Future<SyncEnvelope?> pullRemoteEnvelope() async {
    return _withDriveApi<SyncEnvelope?>((drive.DriveApi api) async {
      final list = await api.files.list(
        spaces: 'appDataFolder',
        q: "name = '$syncFileName' and trashed = false",
        $fields: 'files(id, name, modifiedTime)',
        pageSize: 5,
      );
      final files = list.files;
      if (files == null || files.isEmpty || files.first.id == null) {
        return null;
      }

      final fileId = files.first.id!;
      final media = await api.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      );
      if (media is! drive.Media) return null;

      final bytes = <int>[];
      await for (final chunk in media.stream) {
        bytes.addAll(chunk);
      }
      if (bytes.isEmpty) return null;
      final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      return SyncEnvelope.fromJson(decoded);
    });
  }

  Future<void> pushEnvelope(SyncEnvelope envelope) async {
    await _withDriveApi<void>((drive.DriveApi api) async {
      final payloadBytes = utf8.encode(jsonEncode(envelope.toJson()));
      final media = drive.Media(
        Stream<List<int>>.value(payloadBytes),
        payloadBytes.length,
        contentType: 'application/json',
      );

      final list = await api.files.list(
        spaces: 'appDataFolder',
        q: "name = '$syncFileName' and trashed = false",
        $fields: 'files(id)',
        pageSize: 5,
      );

      final existingId =
          (list.files != null && list.files!.isNotEmpty) ? list.files!.first.id : null;

      if (existingId != null) {
        await api.files.update(
          drive.File(),
          existingId,
          uploadMedia: media,
        );
      } else {
        final fileMeta = drive.File()
          ..name = syncFileName
          ..parents = <String>['appDataFolder'];
        await api.files.create(
          fileMeta,
          uploadMedia: media,
        );
      }
    });
  }

  Future<void> _ensureAndroidInit() async {
    if (_googleSignInInitialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: oauthConfig.webClientId,
    );
    _googleSignInInitialized = true;
  }

  Future<T> _withDriveApi<T>(
    Future<T> Function(drive.DriveApi api) action,
  ) async {
    if (Platform.isAndroid) {
      await _ensureAndroidInit();
      GoogleSignInAccount? acct = _androidAccount;
      if (acct == null) {
        final future = GoogleSignIn.instance.attemptLightweightAuthentication();
        if (future != null) {
          acct = await future;
        }
      }
      if (acct == null) {
        throw StateError('Sesi Google Android belum aktif.');
      }
      _androidAccount = acct;
      _connectedEmail = acct.email;
      final authz =
          await acct.authorizationClient.authorizationForScopes(_scopes) ??
          await acct.authorizationClient.authorizeScopes(_scopes);
      final client = _BearerHttpClient(authz.accessToken);
      try {
        return await action(drive.DriveApi(client));
      } finally {
        client.close();
      }
    }

    final savedRaw = await PlatformSecurity.readGoogleAuthJson();
    if (savedRaw == null || savedRaw.isEmpty) {
      throw StateError('Sesi Google Drive belum terhubung.');
    }
    final map = jsonDecode(savedRaw) as Map<String, dynamic>;
    final credentials = AccessCredentials(
      AccessToken(
        map['accessTokenType'] as String? ?? 'Bearer',
        map['accessToken'] as String,
        DateTime.parse(map['accessTokenExpiry'] as String).toUtc(),
      ),
      map['refreshToken'] as String?,
      (map['scopes'] as List<dynamic>).map((e) => e.toString()).toList(),
      idToken: map['idToken'] as String?,
    );
    final baseHttp = http.Client();
    final authClient = autoRefreshingClient(
      ClientId(oauthConfig.desktopClientId, oauthConfig.desktopClientSecret),
      credentials,
      baseHttp,
    );

    authClient.credentialUpdates.listen((AccessCredentials updated) {
      final updatedJson = jsonEncode(<String, dynamic>{
        'email': _connectedEmail ?? map['email'],
        'accessToken': updated.accessToken.data,
        'accessTokenType': updated.accessToken.type,
        'accessTokenExpiry': updated.accessToken.expiry.toUtc().toIso8601String(),
        'refreshToken': updated.refreshToken ?? credentials.refreshToken,
        'idToken': updated.idToken ?? credentials.idToken,
        'scopes': updated.scopes,
      });
      PlatformSecurity.saveGoogleAuthJson(updatedJson);
    });

    try {
      return await action(drive.DriveApi(authClient));
    } finally {
      authClient.close();
      baseHttp.close();
    }
  }

  Future<String?> _fetchUserEmail(http.Client client) async {
    try {
      final resp = await client.get(
        Uri.parse('https://www.googleapis.com/oauth2/v2/userinfo'),
      );
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        return data['email'] as String?;
      }
    } catch (_) {}
    return null;
  }
}

class _BearerHttpClient extends http.BaseClient {
  _BearerHttpClient(this._token);

  final String _token;
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_token';
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
  }
}
