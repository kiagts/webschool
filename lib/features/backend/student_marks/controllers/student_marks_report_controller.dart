import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';

class StudentMarksReportController extends GetxController {
  final firestoreRefs = FirestoreReferences.instance;
  final instCtrl = Get.find<InstitutionSettingController>();
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  // Filters
  final selectedDateRange = Rxn<drp.DateRange>();
  final selectedClassroom = Rxn<ClassroomModel>();
  final selectedSubject = Rxn<SubjectModel>();

  // Data
  final listData = RxList<StudentMarksModel>([]);
  final listClassroom = RxList<ClassroomModel>([]);
  final listSubject = RxList<SubjectModel>([]);

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  Future<void> initData() async {
    firstLoading.value = true;
    try {
      DateTime now = await AppService.getInternetTime() ?? DateTime.now();
      // selectedDateRange.value = drp.DateRange(
      //   DateTime(now.year, now.month, 1),
      //   DateTime(now.year, now.month + 1, 0, 23, 59, 59),
      // );

      final studentId = user.value?.id ?? 'xxx';
      listClassroom.value = await AcademyService.getStudentClassroom(studentId);
      listClassroom.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      if (listClassroom.isNotEmpty) {
        selectedClassroom.value = listClassroom.first;
        await fetchSubjectsAndAssignments();
        await fetchData();
      }
    } catch (e) {
      debugPrint("Error init student marks report data: $e");
    } finally {
      firstLoading.value = false;
    }
  }

  Future<void> fetchSubjectsAndAssignments() async {
    if (selectedClassroom.value == null) return;
    try {
      final runningYear = instCtrl.schoolSetting.value?.runningYear ?? '';

      Query query = firestoreRefs.teachingAssignmentRef;
      query = query.where('classroom_id', isEqualTo: selectedClassroom.value!.id);
      query = query.where('running_year', isEqualTo: runningYear);

      QuerySnapshot snapshot = await query.get();

      List<TeachingAssignmentModel> assignments = snapshot.docs.map<TeachingAssignmentModel>((document) => TeachingAssignmentModel.fromFirestore(document)).toList();

      if (assignments.isNotEmpty) {
        listSubject.assignAll(await AcademyService.getSubjectByListId(assignments.map((e) => e.subjectId).toSet().toList()));
        listSubject.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      } else {
        listSubject.clear();
      }
    } catch (e) {
      debugPrint("Error fetching subjects and assignments: $e");
    }
  }

  Future<void> fetchData() async {
    if (selectedClassroom.value == null) return;
    isLoading.value = true;
    try {
      final runningYear = instCtrl.schoolSetting.value?.runningYear ?? '';
      Query query = firestoreRefs.studentMarksRef;

      query = query.where('classroom_id', isEqualTo: selectedClassroom.value!.id);

      if (selectedSubject.value != null) {
        query = query.where('subject_id', isEqualTo: selectedSubject.value!.id);
      }
      query = query.where('running_year', isEqualTo: runningYear);

      if (selectedDateRange.value != null) {
        query = query.where('date_time', isGreaterThanOrEqualTo: selectedDateRange.value!.start);
        query = query.where('date_time', isLessThanOrEqualTo: selectedDateRange.value!.end);
      }

      QuerySnapshot snapshot = await query.get();
      List<StudentMarksModel> marks = snapshot.docs.map((e) => StudentMarksModel.fromFirestore(e)).toList();

      final studentId = user.value?.id;
      if (studentId != null) {
        // Filter marks to ensure it contains scores for this specific student
        marks = marks.where((m) => m.marksData?.containsKey(studentId) ?? false).toList();
      }

      marks.sort((a, b) => (b.dateTime?.toDate() ?? DateTime.now()).compareTo(a.dateTime?.toDate() ?? DateTime.now()));
      listData.assignAll(marks);
    } catch (e) {
      debugPrint("Error fetching marks data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // --- FILTERS ---
  void onClassroomChanged(ClassroomModel? val) async {
    selectedClassroom.value = val;
    selectedSubject.value = null;
    listData.clear();
    await fetchSubjectsAndAssignments();
    await fetchData();
  }

  void onSubjectChanged(SubjectModel? val) async {
    selectedSubject.value = val;
    await fetchData();
  }
}
