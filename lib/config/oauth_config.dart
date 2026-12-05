import 'dart:convert';

import 'package:flutter/services.dart';

class OAuthConfig {
  const OAuthConfig({
    required this.desktopClientId,
    required this.desktopClientSecret,
    required this.androidClientId,
    required this.webClientId,
  });

  final String desktopClientId;
  final String desktopClientSecret;
  final String androidClientId;
  final String webClientId;

  bool get hasDesktopCredentials =>
      desktopClientId.isNotEmpty &&
      !desktopClientId.startsWith('YOUR_') &&
      desktopClientSecret.isNotEmpty &&
      !desktopClientSecret.startsWith('YOUR_');

  bool get hasAndroidCredentials =>
      webClientId.isNotEmpty && !webClientId.startsWith('YOUR_');

  static Future<OAuthConfig> load() async {
    try {
      final raw = await rootBundle.loadString('assets/config/oauth.local.json');
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return OAuthConfig(
        desktopClientId: (map['desktopClientId'] as String? ?? '').trim(),
        desktopClientSecret:
            (map['desktopClientSecret'] as String? ?? '').trim(),
        androidClientId: (map['androidClientId'] as String? ?? '').trim(),
        webClientId: (map['webClientId'] as String? ?? '').trim(),
      );
    } catch (_) {
      return const OAuthConfig(
        desktopClientId: String.fromEnvironment('CJ_DESKTOP_CLIENT_ID'),
        desktopClientSecret: String.fromEnvironment('CJ_DESKTOP_CLIENT_SECRET'),
        androidClientId: String.fromEnvironment('CJ_ANDROID_CLIENT_ID'),
        webClientId: String.fromEnvironment('CJ_WEB_CLIENT_ID'),
      );
    }
  }
}
