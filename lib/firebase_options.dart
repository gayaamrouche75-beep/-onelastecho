import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) throw UnsupportedError('Web not configured.');
    switch (defaultTargetPlatform) {
      case TargetPlatform.android: return android;
      case TargetPlatform.iOS: throw UnsupportedError('iOS not configured.');
      default: throw UnsupportedError('Platform not supported.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCEwcCt_8fdARNFH9WL8EozSuDyjbovJ8Y',
    appId: '1:716473799535:android:c2a53522576d71d0324e9a',
    messagingSenderId: '716473799535',
    projectId: 'studio-5553771360-90dbe',
    storageBucket: 'studio-5553771360-90dbe.firebasestorage.app',
  );
}
