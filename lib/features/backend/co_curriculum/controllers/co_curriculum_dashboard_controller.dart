import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

class CoCurriculumDashboardController extends GetxController {
  final UserController _userController = Get.find<UserController>();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  final isLoading = true.obs;
  final userRole = 'student'.obs;

  // --- Real Stats ---
  final totalActivities = 0.obs;
  final totalParticipants = 0.obs;
  final activeActivitiesCount = 0.obs;

  final myActivitiesCount = 0.obs;
  final myParticipantsCount = 0.obs;
  final studentActivitiesCount = 0.obs;

  // --- Nullified Stats (Menunggu modul pendukung) ---
  final totalAchievements = 0.obs;
  final teacherAttendanceRate = 0.0.obs;
  final studentAttendanceRate = 0.0.obs;
  final pajskScore = 0.0.obs;

  // --- Real Data Lists ---
  final activeActivitiesList = <CoCurriculumModel>[].obs;
  final participationByCategory = <Map<String, dynamic>>[].obs;

  // --- Empty Data Lists (Menunggu modul pendukung) ---
  final upcomingEvents = <Map<String, dynamic>>[].obs;
  final recentAchievements = <Map<String, dynamic>>[].obs;
  final scheduleData = <Map<String, dynamic>>[].obs;
  final quickTasks = <Map<String, dynamic>>[].obs;

  Worker? _userWorker;
  String? _lastUserId;

  @override
  void onInit() {
    super.onInit();
    _userWorker = ever(_userController.userData, _handleUserChange);
  }

  @override
  void onReady() {
    super.onReady();
    _handleUserChange(_userController.userData.value);
  }

  @override
  void onClose() {
    _userWorker?.dispose();
    super.onClose();
  }

  void _handleUserChange(UserModel? user) {
    final newId = user?.id;

    if (newId == null) {
      isLoading.value = true;
      _lastUserId = null;
      return;
    }

    if (newId == _lastUserId) return;

    _lastUserId = newId;
    userRole.value = user!.role ?? 'student';
    fetchRealData(user);
  }

  Future<void> fetchRealData(UserModel user) async {
    isLoading.value = true;
    try {
      if (userRole.value == 'admin') {
        await _fetchAdminData();
      } else if (userRole.value == 'teacher' || userRole.value == 'staff') {
        await _fetchTeacherData(user.id!);
      } else if (userRole.value == 'student') {
        await _fetchStudentData(user.id!);
      }
    } catch (e) {
      debugPrint('Error fetching co-curriculum dashboard data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchAdminData() async {
    final activitiesSnap = await dbRefs.coCurriculumRef.get();
    final activities = activitiesSnap.docs.map((doc) => CoCurriculumModel.fromFirestore(doc)).toList();

    totalActivities.value = activities.length;
    activeActivitiesCount.value = activities.where((e) => e.isActive).length;

    final membersSnap = await dbRefs.coCurriculumMembersRef.where('status', isEqualTo: 'active').get();
    totalParticipants.value = membersSnap.size;

    activeActivitiesList.assignAll(activities.where((e) => e.isActive).take(5).toList());
    _calculateCategoryParticipation(activities);
  }

  Future<void> _fetchTeacherData(String userId) async {
    final activitiesSnap = await dbRefs.coCurriculumRef.where('admin_ids', arrayContains: userId).get();
    final activities = activitiesSnap.docs.map((doc) => CoCurriculumModel.fromFirestore(doc)).toList();

    myActivitiesCount.value = activities.length;
    activeActivitiesList.assignAll(activities.where((e) => e.isActive).take(5).toList());

    int totalParts = 0;
    for (var activity in activities) {
      totalParts += activity.participantsCount;
    }
    myParticipantsCount.value = totalParts;
  }

  Future<void> _fetchStudentData(String userId) async {
    final membersSnap = await dbRefs.coCurriculumMembersRef.where('user_id', isEqualTo: userId).where('status', isEqualTo: 'active').get();

    studentActivitiesCount.value = membersSnap.size;

    // 1. Ekstrak list ID Co-Curriculum dan pastikan unique
    List<String> activityIds = membersSnap.docs
        .map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return data['co_curriculum_id'] as String?;
        })
        .where((id) => id != null && id.isNotEmpty)
        .cast<String>()
        .toSet()
        .toList();

    List<CoCurriculumModel> activities = [];

    // 2. Fetch menggunakan FirebaseService getItemsByListId
    if (activityIds.isNotEmpty) {
      activities = await FirebaseService.getItemsByListId<CoCurriculumModel>(
        collectionRef: dbRefs.coCurriculumRef,
        listIds: activityIds,
        fromFirestore: (doc) => CoCurriculumModel.fromFirestore(doc),
      );
    }

    activeActivitiesList.assignAll(activities.take(5).toList());
  }

  void _calculateCategoryParticipation(List<CoCurriculumModel> activities) {
    final categoryMap = <String, int>{};
    int totalParts = 0;

    for (var activity in activities) {
      if (activity.isActive) {
        categoryMap[activity.category] = (categoryMap[activity.category] ?? 0) + activity.participantsCount;
        totalParts += activity.participantsCount;
      }
    }

    final colors = [0xFF6C91F2, 0xFF51C790, 0xFFFF7E84, 0xFFA17AF2, 0xFFF9AC53];
    int colorIdx = 0;

    final chartData = <Map<String, dynamic>>[];
    categoryMap.forEach((category, count) {
      if (count > 0 && totalParts > 0) {
        double percentage = (count / totalParts) * 100;
        chartData.add({
          'category': category,
          'value': percentage,
          'color': colors[colorIdx % colors.length],
          'count': count,
        });
        colorIdx++;
      }
    });

    participationByCategory.assignAll(chartData);
  }
}
