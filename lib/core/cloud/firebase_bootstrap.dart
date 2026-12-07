import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// Soft gate for Firebase. Real SDK packages are added after App setup
/// writes a configured [DefaultFirebaseOptions].
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _tried = false;
  static bool ready = false;
  static String? lastError;

  static bool get isConfigured => DefaultFirebaseOptions.configured;

  static Future<bool> ensureInitialized() async {
    if (_tried) return ready;
    _tried = true;
    if (!DefaultFirebaseOptions.configured) {
      lastError =
          'Ligue o Firebase em App setup para ativar a sincronização na nuvem.';
      ready = false;
      return false;
    }
    // Real init lands when firebase_core + options are configured.
    lastError =
        'Firebase configurado — falta ativar o SDK neste projeto. Peça para ligar Auth e Firestore.';
    ready = false;
    debugPrint(lastError);
    return false;
  }
}
