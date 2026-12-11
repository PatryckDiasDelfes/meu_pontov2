import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

class FirebaseBootstrap {
  FirebaseBootstrap._();

  static Future<bool>? _initialization;
  static bool ready = false;
  static String? lastError;

  static bool get isConfigured => DefaultFirebaseOptions.configured;

  static Future<bool> ensureInitialized() {
    return _initialization ??= _initialize();
  }

  static Future<bool> _initialize() async {
    if (!isConfigured) {
      lastError = 'Firebase não configurado para esta plataforma.';
      ready = false;
      return false;
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      ready = true;
      lastError = null;
      return true;
    } catch (error, stack) {
      ready = false;
      lastError = 'Falha ao inicializar Firebase: $error';
      debugPrintStack(stackTrace: stack);
      return false;
    }
  }
}
