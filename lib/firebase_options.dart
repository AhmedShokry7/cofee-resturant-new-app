// Firebase client configuration for the Customer application.
// Values are public platform configuration generated for Zurich.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  const DefaultFirebaseOptions._();

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError('Firebase configuration is not available for $defaultTargetPlatform.');
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAiQaE41yScbJai5lr011lAWRl72DOmAlk',
    appId: '1:307455761880:android:b9b65a6bb43b64cc19e6ad',
    messagingSenderId: '307455761880',
    projectId: 'new-coffee-zurich',
    storageBucket: 'new-coffee-zurich.firebasestorage.app',
  );

  // Firebase initialization is skipped on web until a dedicated Web app is registered.
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAiQaE41yScbJai5lr011lAWRl72DOmAlk',
    appId: '1:307455761880:web:unregistered',
    messagingSenderId: '307455761880',
    projectId: 'new-coffee-zurich',
    authDomain: 'new-coffee-zurich.firebaseapp.com',
    storageBucket: 'new-coffee-zurich.firebasestorage.app',
  );
}