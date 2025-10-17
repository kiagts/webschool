import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/notification_item.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import 'institution_setting_controller.dart';

class NotificationController extends GetxController {
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();

  final notifications = RxList<NotificationItem>();
  final unreadCount = RxInt(0);
  StreamSubscription<QuerySnapshot>? _notificationSubscription;

  @override
  void onInit() {
    super.onInit();
    initData();
    // Update unread count whenever notifications change
    ever(notifications, (_) => _updateUnreadCount());
  }

  @override
  void onClose() {
    _notificationSubscription?.cancel();
    super.onClose();
  }

  /// Initialize data and set up streaming
  Future<void> initData() async {
    // Wait for school ID to be available
    if (institutionSettingController.schoolSetting.value?.id == null) {
      institutionSettingController.schoolSetting.listen((setting) {
        if (setting?.id != null) {
          _streamNotifications();
        } else {
          _notificationSubscription?.cancel();
          notifications.clear();
          unreadCount.value = 0;
        }
      });
    } else {
      _streamNotifications();
    }
  }

  /// Stream notifications from Firestore
  void _streamNotifications() {
    final schoolId = institutionSettingController.schoolSetting.value?.id;
    final userId = dbRefs.auth.currentUser?.uid;

    if (schoolId == null || userId == null) {
      debugPrint('No schoolId or userId available');
      notifications.clear();
      unreadCount.value = 0;
      return;
    }

    _notificationSubscription?.cancel();
    _notificationSubscription = dbRefs.notificationRef
        .where('userIds', arrayContains: userId)
        .orderBy('createdAt', descending: true)
        .limit(500)
        .snapshots()
        .listen(
          (snapshot) {
            notifications.assignAll(
              snapshot.docs.map((doc) => NotificationItem.fromFirebase(doc.id, doc.data() as Map<String, dynamic>)).toList(),
            );
            debugPrint('✅ Loaded ${notifications.length} notifications from Firestore');
          },
          onError: (e) {
            debugPrint('Error streaming notifications: $e');
            notifications.clear();
            unreadCount.value = 0;
          },
        );
  }

  /// Update unread notification count
  void _updateUnreadCount() {
    final userId = dbRefs.auth.currentUser?.uid;
    if (userId == null) {
      unreadCount.value = 0;
      return;
    }
    unreadCount.value = notifications.where((n) => !n.readByIds.contains(userId)).length;
  }

  /// Mark a notification as read
  Future<void> markAsRead(String notificationId) async {
    try {
      final userId = dbRefs.auth.currentUser?.uid;
      if (userId == null) return;

      final notificationRef = dbRefs.notificationRef.doc(notificationId);
      await notificationRef.update({
        'readByIds': FieldValue.arrayUnion([userId]),
      });

      // Update local list
      final index = notifications.indexWhere((n) => n.id == notificationId);
      if (index != -1) {
        notifications[index] = notifications[index].copyWith(
          readByIds: [...notifications[index].readByIds, userId],
        );
      }
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
    }
  }
}

extension on NotificationItem {
  NotificationItem copyWith({
    List<String>? readByIds,
  }) {
    return NotificationItem(
      id: id,
      category: category,
      title: title,
      message: message,
      referenceType: referenceType,
      referenceId: referenceId,
      extraData: extraData,
      createdAt: createdAt,
      userIds: userIds,
      readByIds: readByIds ?? this.readByIds,
    );
  }
}
