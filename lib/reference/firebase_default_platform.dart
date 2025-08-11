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
    // apiKey: "AIzaSyDgga5OAWfvf7Ana_ITpnr94OSgXKlu3t4",
    // authDomain: "school-f7011.firebaseapp.com"
    // databaseURL: "https://school-f7011-default-rtdb.firebaseio.com",
    // projectId: "school-f7011",
    // storageBucket: "school-f7011.firebasestorage.app",
    // messagingSenderId: "888027317000",
    // appId: "1:888027317000:web:7b76b1cdf45bb4396a62bd",
    // measurementId: "G-F2HV09H2RX",
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: "AIzaSyDlv55BbSQ2ll1LZ8Jp-Em2fMLvDBb7Kqg",
    authDomain: "teraschool-id.firebaseapp.com",
    databaseURL: "https://teraschool-id-default-rtdb.asia-southeast1.firebasedatabase.app",
    projectId: "teraschool-id",
    storageBucket: "teraschool-id.appspot.com",
    messagingSenderId: "310149667262",
    appId: "1:310149667262:android:b9a593f0ddd3a3e233c1ef",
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
