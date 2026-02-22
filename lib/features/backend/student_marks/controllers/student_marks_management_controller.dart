import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/student_marks/views/student_marks_form_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class StudentMarksManagementController extends GetxController {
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
  final listStudent = RxList<UserModel>([]);

  // Track teaching assignments to map correct teacherId
  final teachingAssignments = RxList<TeachingAssignmentModel>([]);

  CollectionReference get marksRef => firestoreRefs.studentMarksRef;

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  Future<void> initData() async {
    firstLoading.value = true;
    try {
      DateTime now = await AppService.getInternetTime() ?? DateTime.now();
      // Default range: 1st of current month to end of current month
      selectedDateRange.value = drp.DateRange(
        DateTime(now.year, now.month, 1),
        DateTime(now.year, now.month + 1, 0, 23, 59, 59),
      );

      if (user.value?.role == 'admin') {
        listClassroom.value = await AcademyService.getClassroom();
      } else if (user.value?.role == 'teacher') {
        var classes = await AcademyService.getTeacherClassroom(user.value!.id!);
        var seen = <String>{};
        listClassroom.value = classes.where((c) => seen.add(c.id ?? '')).toList();
      }
      listClassroom.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      if (selectedClassroom.value != null) {
        await fetchSubjectsAndAssignments();
        await getStudents();
        await fetchData();
      }
    } catch (e) {
      debugPrint("Error init marks data: $e");
    } finally {
      firstLoading.value = false;
    }
  }

  Future<void> fetchSubjectsAndAssignments() async {
    if (selectedClassroom.value == null) return;
    try {
      String? teacherId = user.value?.role == 'admin' ? null : user.value?.id;
      final runningYear = instCtrl.schoolSetting.value?.runningYear ?? '';

      Query query = firestoreRefs.teachingAssignmentRef;
      if (teacherId != null && teacherId.isNotEmpty) {
        query = query.where('teacher_id', isEqualTo: teacherId);
      }
      query = query.where('classroom_id', isEqualTo: selectedClassroom.value!.id);
      query = query.where('running_year', isEqualTo: runningYear);

      QuerySnapshot snapshot = await query.get();

      teachingAssignments.assignAll(snapshot.docs.map<TeachingAssignmentModel>((document) => TeachingAssignmentModel.fromFirestore(document)));

      if (teachingAssignments.isNotEmpty) {
        listSubject.assignAll(await AcademyService.getSubjectByListId(teachingAssignments.map((e) => e.subjectId).toSet().toList()));
        listSubject.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      } else {
        listSubject.clear();
      }
    } catch (e) {
      debugPrint("Error fetching subjects and assignments: $e");
    }
  }

  Future<void> getStudents() async {
    if (selectedClassroom.value == null) return;
    try {
      listStudent.value = await UserService.getStudentByClass(selectedClassroom.value!.id!);
      listStudent.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
    } catch (e) {
      debugPrint("Error fetching students: $e");
    }
  }

  Future<void> fetchData() async {
    if (selectedClassroom.value == null || selectedSubject.value == null) return;

    isLoading.value = true;
    try {
      final runningYear = instCtrl.schoolSetting.value?.runningYear ?? '';

      Query query = marksRef.where('classroom_id', isEqualTo: selectedClassroom.value!.id).where('subject_id', isEqualTo: selectedSubject.value!.id).where('running_year', isEqualTo: runningYear);

      // Apply date filter if a range is selected (handle 'all_time' by skipping this block)
      if (selectedDateRange.value != null) {
        query = query.where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(selectedDateRange.value!.start)).where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(selectedDateRange.value!.end));
      }

      if (user.value?.role == 'teacher') {
        query = query.where('teacher_id', isEqualTo: user.value?.id);
      }

      QuerySnapshot snapshot = await query.get();
      List<StudentMarksModel> marks = snapshot.docs.map((doc) => StudentMarksModel.fromFirestore(doc)).toList();

      marks.sort((a, b) => (a.dateTime ?? Timestamp.now()).compareTo(b.dateTime ?? Timestamp.now()));

      listData.value = marks;
    } catch (e) {
      debugPrint('Error fetching marks: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteMark(BuildContext context, String markId) async {
    final mark = listData.firstWhereOrNull((m) => m.id == markId);
    if (mark == null) return;

    if (user.value?.role != 'admin' && user.value?.id != mark.teacherId) {
      AppSnackbar.error(context, AppHelper.translate('permission_denied').toSentenceCase());
      return;
    }

    isLoading.value = true;
    try {
      await marksRef.doc(markId).delete();
      listData.removeWhere((m) => m.id == markId);
      AppSnackbar.success(context, AppHelper.translate('data_deleted_successfully').toSentenceCase());
    } catch (e) {
      debugPrint('Error deleting mark: $e');
      AppSnackbar.error(context, AppHelper.translate('error_deleting_data').toSentenceCase());
    } finally {
      isLoading.value = false;
    }
  }

  // --- STATS CALCULATIONS ---

  double getAverageScore(StudentMarksModel mark) {
    if (mark.marksData == null || mark.marksData!.isEmpty) return 0.0;
    double total = 0;
    int count = 0;
    for (var student in listStudent) {
      final studentMark = mark.marksData![student.id];
      if (studentMark != null && studentMark['score'] != null) {
        total += (studentMark['score'] as num).toDouble();
        count++;
      }
    }
    return count == 0 ? 0.0 : total / count;
  }

  double getHighestScore(StudentMarksModel mark) {
    if (mark.marksData == null || mark.marksData!.isEmpty) return 0.0;
    double highest = 0.0;
    for (var student in listStudent) {
      final studentMark = mark.marksData![student.id];
      if (studentMark != null && studentMark['score'] != null) {
        double score = (studentMark['score'] as num).toDouble();
        if (score > highest) highest = score;
      }
    }
    return highest;
  }

  double getLowestScore(StudentMarksModel mark) {
    if (mark.marksData == null || mark.marksData!.isEmpty) return 0.0;
    double lowest = mark.maxScore;
    bool found = false;
    for (var student in listStudent) {
      final studentMark = mark.marksData![student.id];
      if (studentMark != null && studentMark['score'] != null) {
        double score = (studentMark['score'] as num).toDouble();
        if (score < lowest) lowest = score;
        found = true;
      }
    }
    return found ? lowest : 0.0;
  }

  // --- FILTERS AND NAVIGATION ---

  void onClassroomChanged(ClassroomModel? val) async {
    selectedClassroom.value = val;
    selectedSubject.value = null;
    listData.clear();
    await fetchSubjectsAndAssignments();
    await getStudents();
    await fetchData();
  }

  void onSubjectChanged(SubjectModel? val) async {
    selectedSubject.value = val;
    await fetchData();
  }

  void navigateToForm(BuildContext context, {StudentMarksModel? mark}) async {
    if (selectedClassroom.value == null || selectedSubject.value == null) {
      AppSnackbar.error(context, AppHelper.translate('please_select_class_and_subject_first').toSentenceCase());
      return;
    }

    String? actualTeacherId = teachingAssignments.firstWhereOrNull((e) => e.subjectId == selectedSubject.value?.id)?.teacherId;

    if (actualTeacherId == null) {
      AppSnackbar.error(context, AppHelper.translate('teacher_assignment_not_found_for_this_subject').toSentenceCase());
      return;
    }

    final result = await AppRoutes.pushGlobalScreen(
      child: StudentMarksFormScreen(
        classroom: selectedClassroom.value!,
        subject: selectedSubject.value!,
        teacherId: actualTeacherId,
        initialMark: mark,
      ),
      type: TransitionType.slideFromBottom,
    );

    if (result != null) {
      fetchData();
    }
  }
}
