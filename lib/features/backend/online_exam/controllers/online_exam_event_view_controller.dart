import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../controller/institution_setting_controller.dart';

class OnlineExamEventViewController extends GetxController {
  final BuildContext context;
  OnlineExamEventViewController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  final settingController = Get.find<InstitutionSettingController>();

  final isLoading = RxBool(false);

  // Data Containers
  final allEvents = <ExamEventModel>[]; // Master list fetched from DB
  final displayItems = RxList<ExamEventModel>([]); // Filtered list for UI

  final searchQuery = ''.obs;

  @override
  void onInit() {
    super.onInit();
    fetchStudentEvents();
  }

  Future<void> fetchStudentEvents() async {
    try {
      isLoading.value = true;
      final user = userController.userData.value;
      final currentRunningYear = settingController.schoolSetting.value?.runningYear ?? "xxx";

      if (user == null) {
        isLoading.value = false;
        return;
      }

      Query query = dbRefs.onlineExamEventRef;

      // ---------------------------------------------------------
      // 1. FILTERING LOGIC
      // ---------------------------------------------------------
      if (user.role == 'student') {
        // A. Find Student's Class ID
        final admissionSnapshot = await dbRefs.studentAdmissionRef
            .where('user_id', isEqualTo: user.id)
            .where('running_year', isEqualTo: currentRunningYear)
            .where(
              'admission_status',
              isEqualTo: 'active',
            )
            .limit(1)
            .get();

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

        // B. Query: Only get events targeting this class & PUBLISHED
        // Note: We do NOT add orderBy here to avoid composite index errors with array-contains
        query = query.where('targetClassIds', arrayContains: studentClassId).where('status', isEqualTo: 'PUBLISHED');
      } else {
        // Teachers/Admins (View Mode): Show all Published events
        query = query.where('status', isEqualTo: 'PUBLISHED');
      }

      query = query.where('academicYear', isEqualTo: settingController.schoolSetting.value?.runningYear ?? "xxx");

      // ---------------------------------------------------------
      // 2. FETCH DATA
      // ---------------------------------------------------------
      final snapshot = await query.get();

      final events = snapshot.docs.map((doc) => ExamEventModel.fromSnapshot(doc)).toList();

      // ---------------------------------------------------------
      // 3. CLIENT-SIDE SORTING (Descending by StartDate)
      // ---------------------------------------------------------
      events.sort((a, b) => b.startDate.compareTo(a.startDate));

      // ---------------------------------------------------------
      // 4. UPDATE STATE
      // ---------------------------------------------------------
      allEvents.assignAll(events);
      updateDisplayItems(); // Initial display (no search filter)
    } catch (e) {
      debugPrint("Error fetching student exam events: $e");
      AppSnackbar.error(context, AppHelper.translate("failed_load_exam_schedule"));
    } finally {
      isLoading.value = false;
    }
  }

  void updateDisplayItems() {
    if (searchQuery.value.trim().isEmpty) {
      displayItems.assignAll(allEvents);
    } else {
      final query = searchQuery.value.trim().toLowerCase();
      displayItems.assignAll(
        allEvents.where((item) {
          return item.title.toLowerCase().contains(query) || item.type.toLowerCase().contains(query) || item.academicYear.contains(query);
        }).toList(),
      );
    }
  }

  void _clearData() {
    allEvents.clear();
    displayItems.clear();
    isLoading.value = false;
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
