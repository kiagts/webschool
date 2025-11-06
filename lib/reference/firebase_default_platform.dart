import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError('DefaultFirebaseOptions are not supported for this platform.');
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: "AIzaSyBXscNjHkqsRQ5eJZdW9Zomz0mwFW-VcUc",
    authDomain: "teraschool-id.firebaseapp.com",
    databaseURL: "https://teraschool-id-default-rtdb.asia-southeast1.firebasedatabase.app",
    projectId: "teraschool-id",
    storageBucket: "teraschool-id.appspot.com",
    messagingSenderId: "310149667262",
    appId: "1:310149667262:web:960c399d7ec4174f33c1ef",
    // apiKey: "AIzaSyCwrZ3YBsL1BaCJNVL_YP1SdyOyVxFOO5E",
    // authDomain: "mediasekolah-1dfe4.firebaseapp.com",
    // databaseURL: "https://mediasekolah-1dfe4-default-rtdb.asia-southeast1.firebasedatabase.app",
    // projectId: "mediasekolah-1dfe4",
    // storageBucket: "mediasekolah-1dfe4.appspot.com",
    // messagingSenderId: "912384941457",
    // appId: "1:912384941457:web:004663431bc415730dce30",
    // measurementId: "G-D3HJYEFX03",
    // apiKey: "AIzaSyARTnyu9MiqyyODNZXynSpbEWJbUXZnNb8",
    // authDomain: "sekolahub-c2999.firebaseapp.com",
    // databaseURL: "https://sekolahub-c2999-default-rtdb.asia-southeast1.firebasedatabase.app",
    // projectId: "sekolahub-c2999",
    // storageBucket: "sekolahub-c2999.firebasestorage.app",
    // messagingSenderId: "1033349595483",
    // appId: "1:1033349595483:web:ce94a36287294c127c5a7e",
    // measurementId: "G-8XHKTTF9H3",
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: "AIzaSyBMAPz7cvoZAVSKS_AOGNw_4LEVTgkeN5w",
    authDomain: "mediasekolah-1dfe4.firebaseapp.com",
    databaseURL: "https://mediasekolah-1dfe4-default-rtdb.asia-southeast1.firebasedatabase.app",
    projectId: "mediasekolah-1dfe4",
    storageBucket: "mediasekolah-1dfe4.appspot.com",
    messagingSenderId: "912384941457",
    appId: "1:912384941457:android:de419371961f152e0dce30",
    measurementId: "G-D3HJYEFX03",
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'xxxxxxxxxxxxxxxxxxx',
    appId: 'xxxxxxxxxxxxxxxxxxx',
    messagingSenderId: 'xxxxxxxxxxxxxxxxxxx',
    projectId: 'xxxxxxxxxxxxxxxxxxx',
    databaseURL: 'xxxxxxxxxxxxxxxxxxx',
    storageBucket: 'xxxxxxxxxxxxxxxxxxx',
    androidClientId: 'xxxxxxxxxxxxxxxxxxx',
    iosClientId: 'xxxxxxxxxxxxxxxxxxx',
    iosBundleId: 'xxxxxxxxxxxxxxxxxxx',
  );
}
