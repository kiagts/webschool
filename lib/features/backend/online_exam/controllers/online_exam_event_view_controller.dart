import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class OnlineExamEventViewController extends GetxController {
  final BuildContext? context;
  OnlineExamEventViewController({this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  final settingController = Get.find<InstitutionSettingController>();

  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  // Data Containers
  final allEvents = <ExamEventModel>[].obs;
  final displayItems = RxList<ExamEventModel>([]);

  // Search & Status Filters
  final searchQuery = ''.obs;
  final selectedStatusFilter = 'all'.obs; // 'all', 'ongoing', 'upcoming', 'finished'
  final selectedTypeFilter = 'all'.obs; // 'all', 'UAS', 'UTS', etc.

  // Metadata Cache
  final examCounts = <String, int>{}.obs;
  final availableTypes = <String>[].obs;

  // KPI Getters
  int get totalCount => allEvents.length;
  int get ongoingCount => allEvents.where((e) => getEventTimeStatus(e) == 'ONGOING').length;
  int get upcomingCount => allEvents.where((e) => getEventTimeStatus(e) == 'UPCOMING').length;
  int get finishedCount => allEvents.where((e) => getEventTimeStatus(e) == 'FINISHED').length;

  @override
  void onInit() {
    super.onInit();
    fetchStudentEvents();
  }

  Future<void> fetchStudentEvents() async {
    try {
      if (isLoading.value && !firstLoading.value) return;
      isLoading.value = true;

      final user = userController.userData.value;
      final currentRunningYear = settingController.schoolSetting.value?.runningYear ?? "xxx";

      if (user == null) {
        _clearData();
        return;
      }

      Query query = dbRefs.onlineExamEventRef;

      // 1. FILTERING LOGIC
      if (user.role == 'student') {
        // Find Student's Class ID
        final admissionSnapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: user.id).where('running_year', isEqualTo: currentRunningYear).where('admission_status', isEqualTo: 'active').limit(1).get();

        if (admissionSnapshot.docs.isEmpty) {
          _clearData();
          return;
        }

        final admission = StudentAdmissionModel.fromFirestore(admissionSnapshot.docs.first);
        final String studentClassId = admission.classroomId ?? '';

        if (studentClassId.isEmpty) {
          _clearData();
          return;
        }

        // Query: Only get events targeting this class & PUBLISHED
        query = query.where('targetClassIds', arrayContains: studentClassId).where('status', isEqualTo: 'PUBLISHED');
      } else {
        // Teachers/Admins: Show all Published events
        query = query.where('status', isEqualTo: 'PUBLISHED');
      }

      query = query.where(
        'academicYear',
        isEqualTo: settingController.schoolSetting.value?.runningYear ?? "xxx",
      );

      // 2. FETCH DATA
      final snapshot = await query.get();

      final events = snapshot.docs.map((doc) => ExamEventModel.fromSnapshot(doc)).toList();

      // 3. CLIENT-SIDE SORTING (Descending by StartDate)
      events.sort((a, b) => b.startDate.compareTo(a.startDate));

      allEvents.assignAll(events);

      // Extract unique types
      final types = events.map((e) => e.type).where((t) => t.trim().isNotEmpty).toSet().toList()..sort();
      availableTypes.assignAll(types);

      updateDisplayItems();

      // Fetch exams count in background
      _fetchExamCounts(events);
    } catch (e) {
      debugPrint("Error fetching student exam events: $e");
      final ctx = context ?? Get.context;
      if (ctx != null && ctx.mounted) {
        AppSnackbar.error(
          ctx,
          AppHelper.translate("failed_load_exam_schedule"),
        );
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
      update();
    }
  }

  // Fetch count of exams inside each event for student badges
  Future<void> _fetchExamCounts(List<ExamEventModel> events) async {
    try {
      final eventIds = events.map((e) => e.id).toSet();
      if (eventIds.isEmpty) return;

      final examSnap = await dbRefs.onlineExamRef.get();
      final Map<String, int> counts = {};

      for (final doc in examSnap.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        final evId = data?['examEventId'] as String?;
        if (evId != null && eventIds.contains(evId)) {
          counts[evId] = (counts[evId] ?? 0) + 1;
        }
      }

      examCounts.assignAll(counts);
    } catch (e) {
      debugPrint('Error fetching exam counts: $e');
    }
  }

  void updateDisplayItems() {
    List<ExamEventModel> filtered = List<ExamEventModel>.from(allEvents);

    // 1. Status Filter
    if (selectedStatusFilter.value != 'all') {
      filtered = filtered.where((e) => getEventTimeStatus(e).toUpperCase() == selectedStatusFilter.value.toUpperCase()).toList();
    }

    // 2. Type Filter
    if (selectedTypeFilter.value != 'all') {
      filtered = filtered.where((e) => e.type.toUpperCase() == selectedTypeFilter.value.toUpperCase()).toList();
    }

    // 3. Search Query
    final query = searchQuery.value.trim().toLowerCase();
    if (query.isNotEmpty) {
      filtered = filtered.where((item) {
        final title = item.title.toLowerCase();
        final type = item.type.toLowerCase();
        final academicYear = item.academicYear.toLowerCase();
        final desc = (item.description ?? '').toLowerCase();
        final sem = item.semester.toLowerCase();
        return title.contains(query) || type.contains(query) || academicYear.contains(query) || desc.contains(query) || sem.contains(query);
      }).toList();
    }

    displayItems.assignAll(filtered);
    update();
  }

  void setStatusFilter(String status) {
    if (selectedStatusFilter.value != status) {
      selectedStatusFilter.value = status;
      updateDisplayItems();
    }
  }

  void setTypeFilter(String type) {
    if (selectedTypeFilter.value != type) {
      selectedTypeFilter.value = type;
      updateDisplayItems();
    }
  }

  void _clearData() {
    allEvents.clear();
    displayItems.clear();
    isLoading.value = false;
    firstLoading.value = false;
    update();
  }

  // Helper: Status logic for UI Color/Text
  String getEventTimeStatus(ExamEventModel event) {
    final now = DateTime.now();
    if (now.isBefore(event.startDate)) {
      return 'UPCOMING';
    } else if (now.isAfter(event.endDate)) {
      return 'FINISHED';
    } else {
      return 'ONGOING';
    }
  }
}
