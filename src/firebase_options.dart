import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    throw UnsupportedError('このプラットフォームはサポートされていません');
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDt9VDuVP9-aYHfTwT_FofJuu_0evvcd5k',
    authDomain: 'prob-b448f.firebaseapp.com',
    projectId: 'prob-b448f',
    storageBucket: 'prob-b448f.firebasestorage.app',
    messagingSenderId: '376636246486',
    appId: '1:376636246486:web:3286608f8f31290e3dfc77',
    measurementId: 'G-156HTB6RQZ',
  );
}
