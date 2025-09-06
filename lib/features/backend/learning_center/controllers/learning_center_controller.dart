import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/learning_center/learning_center_admission_model.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class LearningCenterController extends GetxController {
  final UserController _userController = Get.find<UserController>();
  final RxList<LearningCenter> learningCenters = <LearningCenter>[].obs;
  final RxMap<String, int> unreadMessages = <String, int>{}.obs;
  final TextEditingController searchController = TextEditingController();
  final RxBool isLoading = true.obs;
  final selectedTab = RxString('all');
  final selectedId = RxnString();
  StreamSubscription? _streamSubscription;

  String? get userRole => _userController.userData.value?.role;
  String get userId => _userController.userData.value?.id ?? 'xxx';

  @override
  void onReady() {
    super.onReady();
    streamLearningCenters(context: AppRoutes.rootNavigatorKey.currentContext!);
  }

  @override
  void onClose() {
    _streamSubscription?.cancel();
    searchController.dispose();
    super.onClose();
  }

  Future<void> streamLearningCenters({BuildContext? context}) async {
    try {
      isLoading.value = true;
      final user = _userController.userData.value;
      Stream<QuerySnapshot> snapshotStream;

      if (user?.role == 'admin') {
        snapshotStream = Get.find<FirestoreReferences>().learningCentersRef.snapshots();
      } else if (user?.role == 'teacher') {
        snapshotStream = Get.find<FirestoreReferences>().learningCentersRef.where('admin_ids', arrayContains: user?.id ?? 'xxx').snapshots();
      } else if (user?.role == 'student') {
        // Fetch admission records for the student
        final admissionSnapshot = await Get.find<FirestoreReferences>().learningCenterAdmissionRef.where('user_id', isEqualTo: user?.id ?? 'xxx').get();
        final learningCenterIds = admissionSnapshot.docs.map((doc) => LearningCenterAdmissionModel.fromFirestore(doc).learningCenterId).toList();
        if (learningCenterIds.isEmpty) {
          learningCenters.clear();
          unreadMessages.clear();
          isLoading.value = false;
          return;
        }
        snapshotStream = Get.find<FirestoreReferences>().learningCentersRef.where(FieldPath.documentId, whereIn: learningCenterIds).snapshots();
      } else {
        learningCenters.clear();
        unreadMessages.clear();
        isLoading.value = false;
        return;
      }

      _streamSubscription = snapshotStream.listen(
        (snapshot) {
          final fetchedLearningCenters = snapshot.docs.map((doc) => LearningCenter.fromFirestore(doc)).toList();
          fetchedLearningCenters.sort((a, b) => (b.lastActivity ?? Timestamp.now()).compareTo(a.lastActivity ?? Timestamp.now()));
          learningCenters.assignAll(fetchedLearningCenters);

          // Update unreadMessages for the current user
          unreadMessages.clear();
          for (var center in fetchedLearningCenters) {
            final count = center.unreadMessages?[userId] ?? 0;
            if (center.id != null) {
              unreadMessages[center.id!] = count;
            }
          }

          isLoading.value = false;
        },
        onError: (e) {
          if (context != null && context.mounted) {
            AppSnackbar.error(context, AppHelper.translate('failed_to_fetch_learning_centers').toSentenceCase());
          }
          debugPrint('Error streaming learning centers: $e');
          isLoading.value = false;
        },
      );
    } catch (e) {
      if (context != null && context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_fetch_learning_centers').toSentenceCase());
      }
      debugPrint('Error setting up learning centers stream: $e');
      isLoading.value = false;
    }
  }

  void filterList() {}
}
