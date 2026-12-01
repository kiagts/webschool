import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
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
  final RxList<LearningCenter> filteredLearningCenters = <LearningCenter>[].obs;
  final RxMap<String, int> unreadMessages = <String, int>{}.obs;
  final TextEditingController searchController = TextEditingController();
  final RxBool isLoading = true.obs;
  final RxString selectedTab = 'all'.obs;
  final selectedId = RxnString();
  StreamSubscription? _streamSubscription;

  String? get userRole => _userController.userData.value?.role;
  String get userId => _userController.userData.value?.id ?? 'xxx';

  @override
  void onReady() {
    super.onReady();
    streamLearningCenters(context: AppRoutes.rootNavigatorKey.currentContext!);
    // Listen to search query and tab changes
    searchController.addListener(() {
      filterList();
    });
    ever(selectedTab, (_) => filterList());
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

      Query baseQuery = Get.find<FirestoreReferences>().learningCentersRef;

      if (user?.role == 'admin') {
        snapshotStream = baseQuery.snapshots();
      } else if (user?.role == 'teacher') {
        snapshotStream = baseQuery.where('admin_ids', arrayContains: user?.id ?? 'xxx').snapshots();
      } else if (user?.role == 'student') {
        // Fetch admission records for the student
        final admissionSnapshot = await Get.find<FirestoreReferences>().learningCenterAdmissionRef.where('user_id', isEqualTo: user?.id ?? 'xxx').get();
        final learningCenterIds = admissionSnapshot.docs.map((doc) => LearningCenterAdmissionModel.fromFirestore(doc).learningCenterId).toList();
        if (learningCenterIds.isEmpty) {
          learningCenters.clear();
          filteredLearningCenters.clear();
          unreadMessages.clear();
          isLoading.value = false;
          return;
        }
        snapshotStream = baseQuery.where(FieldPath.documentId, whereIn: learningCenterIds).snapshots();
      } else {
        learningCenters.clear();
        filteredLearningCenters.clear();
        unreadMessages.clear();
        isLoading.value = false;
        return;
      }

      _streamSubscription?.cancel(); // Cancel previous subscription
      _streamSubscription = snapshotStream.listen(
        (snapshot) {
          final fetchedLearningCenters = snapshot.docs.map((doc) => LearningCenter.fromFirestore(doc)).toList();
          fetchedLearningCenters.sort((a, b) => (b.lastActivity ?? Timestamp.now()).compareTo(a.lastActivity ?? Timestamp.now()));
          learningCenters.assignAll(fetchedLearningCenters);

          // Apply client-side filters
          filterList();

          // Update unreadMessages for the current user
          unreadMessages.clear();
          for (var center in filteredLearningCenters) {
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

  void filterList() {
    final query = searchController.text.trim().toLowerCase();
    final visibility = selectedTab.value;

    var filtered = learningCenters.toList();

    // Apply visibility filter
    if (visibility != 'all') {
      filtered = filtered.where((center) => center.visibility == visibility).toList();
    }

    // Apply search filter
    if (query.isNotEmpty) {
      filtered = filtered.where((center) => center.name.toLowerCase().contains(query)).toList();
    }

    filtered.sort((a, b) => (b.lastActivity ?? Timestamp.now()).compareTo(a.lastActivity ?? Timestamp.now()));
    filteredLearningCenters.assignAll(filtered);
  }

  void refreshData(BuildContext context) {
    // Reset filters and search
    selectedTab.value = 'all';
    searchController.clear();
    // Re-fetch data
    streamLearningCenters(context: context);
  }
}
