// Filled when you connect Firebase in App setup.
// Keep [configured] false until real Web/Android/iOS values are pasted.
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Placeholder options — real map is written by FlutterFire / App setup.
class DefaultFirebaseOptions {
  /// Flip to true after App setup → Firebase saves real config.
  static const bool configured = false;

  static String get projectIdHint {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      default:
        return 'web';
    }
  }
}
