import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase yapılandırma dosyası (lingomeet-d111d).
/// Android/iOS native derleme için isterseniz `flutterfire configure` ile
/// Android/iOS appId değerlerini de ayrıca ekleyebilirsiniz.
class DefaultFirebaseOptions {
  static bool get isConfigured =>
      !web.apiKey.startsWith('YOUR_') && web.projectId != 'YOUR_PROJECT_ID';

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDaeufFxURC53GEVmAzomnFHV984IPO8h8',
    appId: '1:762927157150:web:7bd1168dee9dfeb42a908f',
    messagingSenderId: '762927157150',
    projectId: 'lingomeet-d111d',
    authDomain: 'lingomeet-d111d.firebaseapp.com',
    storageBucket: 'lingomeet-d111d.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDaeufFxURC53GEVmAzomnFHV984IPO8h8',
    appId: '1:762927157150:web:7bd1168dee9dfeb42a908f',
    messagingSenderId: '762927157150',
    projectId: 'lingomeet-d111d',
    storageBucket: 'lingomeet-d111d.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDaeufFxURC53GEVmAzomnFHV984IPO8h8',
    appId: '1:762927157150:web:7bd1168dee9dfeb42a908f',
    messagingSenderId: '762927157150',
    projectId: 'lingomeet-d111d',
    storageBucket: 'lingomeet-d111d.firebasestorage.app',
    iosBundleId: 'com.lingomeet.lingomeet',
  );
}
