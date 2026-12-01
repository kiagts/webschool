import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class SubjectPerformanceSummary {
  final SubjectModel subject;
  final List<StudentMarksModel> marks;
  final double totalWeightedScore;
  final double totalWeightAttempted;
  final double averagePercent;
  final double highestPercent;
  final double lowestPercent;
  final List<double> trendPoints;

  SubjectPerformanceSummary({
    required this.subject,
    required this.marks,
    required this.totalWeightedScore,
    required this.totalWeightAttempted,
    required this.averagePercent,
    required this.highestPercent,
    required this.lowestPercent,
    required this.trendPoints,
  });
}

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

  // Interactive UI State
  final selectedChartMode = 0.obs; // 0 = Perbandingan Antar Mapel (Bar), 1 = Proporsi Predikat (Donut)
  final touchedPieIndex = (-1).obs;
  final subjectSearchQuery = ''.obs;
  final subjectFilterMode = 'all'.obs; // 'all' | 'safe' (>=80) | 'warning' (60-79) | 'critical' (<60)
  final subjectSortMode = 'name'.obs; // 'name' | 'highest' | 'lowest'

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
      final studentId = user.value?.id ?? 'xxx';
      final fetchedClassrooms = await AcademyService.getStudentClassroom(studentId);
      fetchedClassrooms.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      listClassroom.assignAll(fetchedClassrooms);

      if (listClassroom.isNotEmpty) {
        selectedClassroom.value = listClassroom.first;
        // Run subjects and marks fetches concurrently in a single network round-trip
        await Future.wait([
          fetchSubjectsAndAssignments(),
          fetchData(),
        ]);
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

      final QuerySnapshot snapshot = await query.get();

      final List<TeachingAssignmentModel> assignments = snapshot.docs.map<TeachingAssignmentModel>((document) => TeachingAssignmentModel.fromFirestore(document)).toList();

      if (assignments.isNotEmpty) {
        final fetchedSubjects = await AcademyService.getSubjectByListId(
          assignments.map((e) => e.subjectId).toSet().toList(),
        );
        fetchedSubjects.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
        listSubject.assignAll(fetchedSubjects);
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
        final start = DateUtils.dateOnly(selectedDateRange.value!.start);
        final end = DateUtils.dateOnly(selectedDateRange.value!.end).add(const Duration(days: 1));
        query = query.where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(start)).where('date_time', isLessThan: Timestamp.fromDate(end));
      }

      final QuerySnapshot snapshot = await query.get();
      List<StudentMarksModel> marks = snapshot.docs.map((e) => StudentMarksModel.fromFirestore(e)).toList();

      final studentId = user.value?.id;
      if (studentId != null) {
        marks = marks.where((m) => m.marksData?.containsKey(studentId) ?? false).toList();
      }

      // Sort chronologically Oldest -> Newest for accurate trend computation
      marks.sort(
        (a, b) => (a.dateTime?.toDate() ?? DateTime.now()).compareTo(b.dateTime?.toDate() ?? DateTime.now()),
      );
      listData.assignAll(marks);
    } catch (e) {
      debugPrint("Error fetching marks data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  List<SubjectModel> get activeSubjects {
    if (selectedSubject.value != null) return [selectedSubject.value!];
    return listSubject.where((subject) => listData.any((mark) => mark.subjectId == subject.id)).toList();
  }

  List<SubjectPerformanceSummary> get allSubjectSummaries {
    final studentId = user.value?.id;
    if (studentId == null) return [];

    return activeSubjects.map((subject) {
      final subjectMarks = listData.where((m) => m.subjectId == subject.id).toList();
      double totalWeightedScore = 0.0;
      double totalWeightAttempted = 0.0;
      double highestPct = 0.0;
      double lowestPct = 100.0;
      bool hasScore = false;
      final List<double> trendPoints = [];

      for (final mark in subjectMarks) {
        final score = mark.marksData?[studentId]?['score'];
        if (score != null) {
          final double s = (score as num).toDouble();
          final double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
          final double pct = ((s / max) * 100.0).clamp(0.0, 100.0);
          totalWeightedScore += (s / max) * mark.weight;
          totalWeightAttempted += mark.weight;
          if (pct > highestPct) highestPct = pct;
          if (pct < lowestPct) lowestPct = pct;
          hasScore = true;
          trendPoints.add(pct);
        }
      }

      if (!hasScore) lowestPct = 0.0;
      final double avgPercent = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100.0 : 0.0;

      return SubjectPerformanceSummary(
        subject: subject,
        marks: subjectMarks.reversed.toList(), // Newest first for detail list
        totalWeightedScore: totalWeightedScore,
        totalWeightAttempted: totalWeightAttempted,
        averagePercent: avgPercent,
        highestPercent: highestPct,
        lowestPercent: lowestPct,
        trendPoints: trendPoints,
      );
    }).toList();
  }

  List<SubjectPerformanceSummary> get filteredSubjectSummaries {
    final q = subjectSearchQuery.value.trim().toLowerCase();
    final f = subjectFilterMode.value;
    final sort = subjectSortMode.value;

    final list = allSubjectSummaries.where((item) {
      if (q.isNotEmpty && !(item.subject.name ?? '').toLowerCase().contains(q)) {
        return false;
      }
      if (f == 'safe') return item.averagePercent >= 80.0;
      if (f == 'warning') return item.averagePercent >= 60.0 && item.averagePercent < 80.0;
      if (f == 'critical') return item.averagePercent < 60.0;
      return true;
    }).toList();

    if (sort == 'highest') {
      list.sort((a, b) => b.averagePercent.compareTo(a.averagePercent));
    } else if (sort == 'lowest') {
      list.sort((a, b) => a.averagePercent.compareTo(b.averagePercent));
    } else {
      list.sort((a, b) => (a.subject.name ?? '').toLowerCase().compareTo((b.subject.name ?? '').toLowerCase()));
    }

    return list;
  }

  void onClassroomChanged(ClassroomModel? val) async {
    selectedClassroom.value = val;
    selectedSubject.value = null;
    listData.clear();
    await Future.wait([
      fetchSubjectsAndAssignments(),
      fetchData(),
    ]);
  }

  void onSubjectChanged(SubjectModel? val) async {
    selectedSubject.value = val;
    await fetchData();
  }
}
