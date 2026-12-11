import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

/// Firebase public client configuration supplied at build time.
/// These values identify the Firebase app; never put service-account secrets here.
class DefaultFirebaseOptions {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const _androidAppId = String.fromEnvironment('FIREBASE_APP_ID_ANDROID');
  static const _iosAppId = String.fromEnvironment('FIREBASE_APP_ID_IOS');
  static const _webAppId = String.fromEnvironment('FIREBASE_APP_ID_WEB');
  static const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const _storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  static bool get configured =>
      _apiKey.isNotEmpty &&
      _projectId.isNotEmpty &&
      _senderId.isNotEmpty &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android => _androidAppId.isNotEmpty,
        TargetPlatform.iOS => _iosAppId.isNotEmpty,
        TargetPlatform.macOS || TargetPlatform.windows || TargetPlatform.linux =>
          _webAppId.isNotEmpty,
        TargetPlatform.fuchsia => false,
      };

  static FirebaseOptions get currentPlatform {
    if (!configured) {
      throw StateError(
        'Firebase não configurado. Informe FIREBASE_API_KEY, '
        'FIREBASE_PROJECT_ID, FIREBASE_MESSAGING_SENDER_ID e o APP_ID da plataforma.',
      );
    }
    final appId = switch (defaultTargetPlatform) {
      TargetPlatform.android => _androidAppId,
      TargetPlatform.iOS => _iosAppId,
      _ => _webAppId,
    };
    return FirebaseOptions(
      apiKey: _apiKey,
      appId: appId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      authDomain: _authDomain.isEmpty ? null : _authDomain,
      storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
    );
  }
}
