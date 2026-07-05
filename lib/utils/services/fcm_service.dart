import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:get/Get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:skulhub/models/user/user_fcm_token.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:universal_platform/universal_platform.dart';

import 'firebase_service.dart';

class FcmService {
  static final dbRefs = Get.find<FirestoreReferences>();
  static final _fcm = FirebaseMessaging.instance;
  static final _deviceInfo = DeviceInfoPlugin();

  /// Berlangganan ke topik spesifik
  static Future<void> subscribeToTopic(String topicName) async {
    try {
      // Hilangkan spasi atau karakter ilegal pada nama topik
      final safeTopic = topicName.replaceAll(RegExp(r'[^a-zA-Z0-9-_.~%]'), '_');
      await _fcm.subscribeToTopic(safeTopic);
      debugPrint("✅ Berhasil berlangganan topik: $safeTopic");
    } catch (e) {
      debugPrint("❌ Gagal berlangganan topik $topicName: $e");
    }
  }

  /// Berhenti berlangganan dari topik spesifik (Penting saat Logout)
  static Future<void> unsubscribeFromTopic(String topicName) async {
    try {
      final safeTopic = topicName.replaceAll(RegExp(r'[^a-zA-Z0-9-_.~%]'), '_');
      await _fcm.unsubscribeFromTopic(safeTopic);
      debugPrint("✅ Berhenti berlangganan topik: $safeTopic");
    } catch (e) {
      debugPrint("❌ Gagal berhenti berlangganan topik $topicName: $e");
    }
  }

  /// Save or update FCM token in Firestore
  static Future<void> saveUserFcmToken({required UserModel user, bool updateData = false}) async {
    // --- FIX START: Wait for APNS on iOS ---
    if (UniversalPlatform.isIOS) {
      // Check if APNS token is available
      String? apnsToken = await _fcm.getAPNSToken();

      // If null, wait briefly and retry (fixes the race condition)
      if (apnsToken == null) {
        await Future.delayed(const Duration(seconds: 3));
        apnsToken = await _fcm.getAPNSToken();
      }

      // If still null, we cannot get an FCM token on iOS
      if (apnsToken == null) {
        print("Error: APNS token not available. Cannot retrieve FCM token.");
        return;
      }
    }
    // --- FIX END ---

    // Now it is safe to call getToken()
    final token = await _fcm.getToken();

    if (token == null) return;

    // Get device information
    String? brand, model, os, osVersion;
    final info = await _deviceInfo.deviceInfo;
    // final data = info.data; // Unused variable removed for cleanliness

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
      token: token,
      id: token,
      userId: user.id,
      deviceBrand: brand,
      deviceModel: model,
      deviceOs: os,
      deviceVersion: osVersion,
      appVersion: packageInfo.version,
      schoolId: dbRefs.schoolId.value,
      userRole: user.role,
    );

    await dbRefs.userFcmTokenRef.doc(fcmTokenModel.id).set(fcmTokenModel.toFirestore(update: updateData), SetOptions(merge: true));
  }

  /// Delete token when user logs out
  static Future<void> deleteUserFcmToken() async {
    // --- FIX START: Check for APNS on iOS to prevent crash ---
    if (UniversalPlatform.isIOS) {
      String? apnsToken = await _fcm.getAPNSToken();

      if (apnsToken == null) {
        await Future.delayed(const Duration(seconds: 3));
        apnsToken = await _fcm.getAPNSToken();
      }

      if (apnsToken == null) {
        return;
      }
    }

    try {
      final token = await _fcm.getToken();
      if (token == null) return;

      await dbRefs.userFcmTokenRef.doc(token).delete();
    } catch (e) {
      // It's good practice to catch errors during deletion so it doesn't block logout flows
      print("Error deleting FCM token: $e");
    }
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

  static Future<List<UserFcmTokenModel>> getTokensByUsers(List userIds) async {
    return FirebaseService.getItemsByListId<UserFcmTokenModel>(
      collectionRef: dbRefs.userFcmTokenRef,
      listIds: userIds,
      field: 'userId',
      fromFirestore: UserFcmTokenModel.fromFirestore,
    );
  }

  static void sendMultipleNotifications({
    required String title,
    required String message,
    required List<String> tokens,
    required String routes,
    required String? bigPictureUrl,
    required String? largeIconUrl,
  }) async {
    List chunkTokes = AppHelper.chunkList(tokens, 1000);
    for (List chunkedTokens in chunkTokes) {
      var data = {
        'title': title,
        'message': message == '' ? title : message,
        'routes': routes,
        'tokens': chunkedTokens,
        'bigPictureUrl': bigPictureUrl,
        'largeIconUrl': largeIconUrl,
      };

      var sentNotification = await sendMultipleNotification(data);
    }
  }

  static Future<void> sendBroadcastNotification({
    required String topic, // Contoh: 'forum_global' atau 'school_123_all'
    required String title,
    required String message,
    required String routes,
    String? bigPictureUrl,
    String? largeIconUrl,
  }) async {
    try {
      var data = {
        'topic': topic,
        'title': title,
        'message': message.isEmpty ? title : message,
        'routes': routes,
        'bigPictureUrl': bigPictureUrl,
        'largeIconUrl': largeIconUrl,
      };

      // Memanggil Cloud Function baru
      final result = await sendTopicNotification.call(data);
      debugPrint("✅ Broadcast sukses terkirim ke topic $topic: ${result.data}");
    } catch (e) {
      debugPrint("❌ Gagal mengirim broadcast ke topic $topic: $e");
    }
  }
}
