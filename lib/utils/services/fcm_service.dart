import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:get/Get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:skulhub/models/user/user_fcm_token.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class FcmService {
  static final dbRefs = Get.find<FirestoreReferences>();
  static final _fcm = FirebaseMessaging.instance;
  static final _deviceInfo = DeviceInfoPlugin();

  /// Save or update FCM token in Firestore
  static Future<void> saveUserFcmToken(String userId) async {
    final token = await _fcm.getToken();
    if (token == null) return;

    // Get device information
    String? brand, model, os, osVersion;
    final info = await _deviceInfo.deviceInfo;
    final data = info.data;

    if (info is AndroidDeviceInfo) {
      brand = info.brand;
      model = info.model;
      os = 'Android';
      osVersion = info.version.release;
    } else if (info is IosDeviceInfo) {
      brand = 'Apple';
      model = info.utsname.machine;
      os = 'iOS';
      osVersion = info.systemVersion;
    }

    // Get app version
    final packageInfo = await PackageInfo.fromPlatform();

    final fcmTokenModel = UserFcmTokenModel(
      id: token,
      userId: userId,
      deviceBrand: brand,
      deviceModel: model,
      deviceOs: os,
      deviceVersion: osVersion,
      appVersion: packageInfo.version,
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    );

    await dbRefs.userFcmTokenRef.doc(fcmTokenModel.id).set(fcmTokenModel.toFirestore());
  }

  /// Delete token when user logs out
  static Future<void> deleteUserFcmToken() async {
    final token = await _fcm.getToken();
    if (token == null) return;
    await dbRefs.userFcmTokenRef.doc(token).delete();
  }

  /// Listen for token refresh
  static void listenForTokenRefresh(String userId) {
    _fcm.onTokenRefresh.listen((newToken) async {
      await dbRefs.userFcmTokenRef.doc(newToken).set({
        'userId': userId,
        'updatedAt': Timestamp.now(),
      }, SetOptions(merge: true));
    });
  }
}
