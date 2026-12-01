import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../models/online_exam/exam_result_model.dart';

enum ExamStatus { active, upcoming, completed }

class _ClassReportStat {
  final ClassroomModel classroom;
  final List<UserModel> students;
  final List<OnlineExamModel> exams;
  final Map<String, Map<String, ExamResultModel>> studentExamResults;
  final Map<String, double> studentAverages;
  final Map<String, int> studentTakenCounts;
  final Map<String, int> studentRanks;
  final double classAverage;
  final double highestAverage;
  final double lowestAverage;
  final double participationRate;
  final double passRate;
  final int totalAttempts;
  final int totalExpectedAttempts;
  final int totalViolations;

  const _ClassReportStat({
    required this.classroom,
    required this.students,
    required this.exams,
    required this.studentExamResults,
    required this.studentAverages,
    required this.studentTakenCounts,
    required this.studentRanks,
    required this.classAverage,
    required this.highestAverage,
    required this.lowestAverage,
    required this.participationRate,
    required this.passRate,
    required this.totalAttempts,
    required this.totalExpectedAttempts,
    required this.totalViolations,
  });
}

class _ExamGlobalStat {
  final OnlineExamModel exam;
  final String subjectName;
  final String teachersText;
  final int participantCount;
  final int expectedCount;
  final double averageScore;
  final double highestScore;
  final double lowestScore;
  final double passRate;
  final int passCount;
  final int violationCount;

  const _ExamGlobalStat({
    required this.exam,
    required this.subjectName,
    required this.teachersText,
    required this.participantCount,
    required this.expectedCount,
    required this.averageScore,
    required this.highestScore,
    required this.lowestScore,
    required this.passRate,
    required this.passCount,
    required this.violationCount,
  });
}

class OnlineExamEventDetailController extends GetxController {
  final BuildContext context;
  final String eventId;

  OnlineExamEventDetailController({
    required this.context,
    required this.eventId,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = RxBool(true);
  final isPrinting = RxBool(false);
  final isExporting = RxBool(false);
  final exportStatusMessage = RxString('');

  // Data State
  final Rxn<ExamEventModel> event = Rxn<ExamEventModel>();
  final _allExams = <OnlineExamModel>[];

  List<OnlineExamModel> get allExams => List.unmodifiable(_allExams);

  // Tab Lists
  final activeExams = RxList<OnlineExamModel>([]);
  final upcomingExams = RxList<OnlineExamModel>([]);
  final completedExams = RxList<OnlineExamModel>([]);

  // Maps for efficient UI lookups
  final RxMap<String, SubjectModel> subjectsMap = <String, SubjectModel>{}.obs;
  final RxMap<String, ClassroomModel> classroomsMap = <String, ClassroomModel>{}.obs;
  final RxMap<String, UserModel> staffMap = <String, UserModel>{}.obs;

  // Filters
  static const String allSubjectsKey = 'Semua Mata Pelajaran';
  final availableSubjects = RxList<String>([allSubjectsKey]);
  final selectedSubjectFilter = RxString(allSubjectsKey);
  final searchQuery = RxString('');

  final filteredAllExams = RxList<OnlineExamModel>([]);

  // Student specific
  final RxList<String> studentClassIds = <String>[].obs;
  final RxMap<String, ExamResultModel> studentExamResultsMap = <String, ExamResultModel>{}.obs;

  // Clean Minimalist View State (Backward-compatible fields)
  final RxBool show3DHeroCanvas = false.obs;
  final RxString examViewMode = 'list'.obs;
  // 0: Ongoing (activeExams), 1: Upcoming (upcomingExams), 2: Finished (completedExams)
  final RxInt currentStatusDeckIndex = 0.obs;
  // Active exam card index inside each status category deck (0, 1, 2)
  final RxMap<int, int> activeExamIndexByStatus = <int, int>{
    0: 0,
    1: 0,
    2: 0,
  }.obs;
  bool _initialDeckAutoSelected = false;

  @override
  void onInit() {
    super.onInit();
    loadData();
  }

  bool get isAdminOrPrincipal {
    final role = (userController.userData.value?.role ?? '').toLowerCase();
    return role == 'admin' || role == 'principal' || role == 'headmaster' || role == 'kepala_sekolah';
  }

  bool get canAccessReports {
    final role = (userController.userData.value?.role ?? '').toLowerCase();
    return isAdminOrPrincipal || role == 'teacher';
  }

  Future<void> loadData() async {
    try {
      isLoading.value = true;

      // 1. Fetch Event
      final eventDoc = await dbRefs.onlineExamEventRef.doc(eventId).get();
      if (!eventDoc.exists) throw Exception("Event not found");
      event.value = ExamEventModel.fromSnapshot(eventDoc);

      // 2. Get User
      final currentUser = userController.userData.value;
      if (currentUser == null) throw Exception("User not logged in");

      final userId = currentUser.id ?? '';
      final role = currentUser.role ?? '';

      // 3. Base Query (Ambil semua ujian dalam event ini)
      final examsSnapshot = await dbRefs.onlineExamRef.where('examEventId', isEqualTo: eventId).get();
      List<OnlineExamModel> fetchedExams = examsSnapshot.docs.map((doc) => OnlineExamModel.fromFirestore(doc)).toList();

      // 4. Client-Side Filters
      if (role == 'student') {
        final classrooms = await AcademyService.getStudentClassroom(userId);
        studentClassIds.assignAll(classrooms.map((c) => c.id ?? '').toList());

        if (studentClassIds.isEmpty) {
          _allExams.assignAll([]);
          applyFilters();
          isLoading.value = false;
          return;
        }

        fetchedExams = fetchedExams.where((exam) {
          return exam.assignedClassIds.any((id) => studentClassIds.contains(id));
        }).toList();
      } else if (role == 'teacher') {
        fetchedExams = fetchedExams.where((exam) {
          bool isGlobalRole = exam.teacherIds.contains(userId) || exam.proctorIds.contains(userId) || exam.pengawasIds.contains(userId);

          if (isGlobalRole) return true;

          bool isClassRole = false;
          for (var classId in exam.assignedClassIds) {
            bool inTeacher = exam.classTeachers[classId]?.contains(userId) ?? false;
            bool inProctor = exam.classProctors[classId]?.contains(userId) ?? false;
            bool inPengawas = exam.classPengawas[classId]?.contains(userId) ?? false;

            if (inTeacher || inProctor || inPengawas) {
              isClassRole = true;
              break;
            }
          }
          return isClassRole;
        }).toList();
      }

      _allExams.assignAll(fetchedExams);

      // Fetch UI Models
      await _fetchModels(fetchedExams);
      if (role == 'student' && userId.isNotEmpty && fetchedExams.isNotEmpty) {
        await _fetchStudentExamResults(userId, fetchedExams);
      }

      // Setup Subject Filter
      final uniqueSubjects = fetchedExams.map((e) => getSubjectName(e.subjectId)).where((s) => s.trim().isNotEmpty).toSet().toList()..sort((a, b) => a.compareTo(b));
      availableSubjects.assignAll([allSubjectsKey, ...uniqueSubjects]);

      applyFilters();
    } catch (e) {
      debugPrint("Error loading exams: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // ==========================================
  // UI HELPERS (Jadwal, Staf & Teks)
  // ==========================================

  String getExamTimeRangeText(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    if (relevantClasses.isEmpty || exam.classSchedules.isEmpty) {
      return AppHelper.translate("not_set");
    }

    DateTime? earliestStart;
    DateTime? latestEnd;

    for (var classId in relevantClasses) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (earliestStart == null || schedule.start.isBefore(earliestStart)) {
          earliestStart = schedule.start;
        }
        if (latestEnd == null || schedule.end.isAfter(latestEnd)) {
          latestEnd = schedule.end;
        }
      }
    }

    if (earliestStart != null && latestEnd != null) {
      return "${DateFormat('HH:mm').format(earliestStart)} - ${DateFormat('HH:mm').format(latestEnd)}";
    }

    return AppHelper.translate("invalid_time");
  }

  String getExamDateText(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    if (relevantClasses.isEmpty || exam.classSchedules.isEmpty) return "-";

    DateTime? earliestStart;
    DateTime? latestEnd;

    for (var classId in relevantClasses) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (earliestStart == null || schedule.start.isBefore(earliestStart)) {
          earliestStart = schedule.start;
        }
        if (latestEnd == null || schedule.end.isAfter(latestEnd)) {
          latestEnd = schedule.end;
        }
      }
    }

    if (earliestStart != null) {
      if (latestEnd != null && (earliestStart.day != latestEnd.day || earliestStart.month != latestEnd.month || earliestStart.year != latestEnd.year)) {
        return "${DateFormat('dd MMM').format(earliestStart)} - ${DateFormat('dd MMM yyyy').format(latestEnd)}";
      }
      return DateFormat('dd MMM yyyy').format(earliestStart);
    }
    return "-";
  }

  Future<void> _ensureStaffLoaded(List<OnlineExamModel> exams) async {
    final Set<String> allIds = {};
    for (final exam in exams) {
      allIds.addAll(exam.teacherIds);
      allIds.addAll(exam.proctorIds);
      allIds.addAll(exam.pengawasIds);
      for (final l in exam.classTeachers.values) {
        allIds.addAll(l);
      }
      for (final l in exam.classProctors.values) {
        allIds.addAll(l);
      }
      for (final l in exam.classPengawas.values) {
        allIds.addAll(l);
      }
    }
    final missingIds = allIds.where((id) => id.isNotEmpty && !staffMap.containsKey(id)).toList();
    if (missingIds.isEmpty) return;

    try {
      final users = await UserService.getUserByListId(missingIds);
      for (final u in users) {
        if (u.id != null && u.id!.isNotEmpty) {
          staffMap[u.id!] = u;
        }
      }
    } catch (e) {
      debugPrint("Failed to load staff users: $e");
    }
  }

  String _resolveStaffNames(List<String> ids) {
    if (ids.isEmpty) return '-';
    final names = ids.map((id) => staffMap[id]?.name ?? '').where((n) => n.trim().isNotEmpty).toSet().toList();
    return names.isEmpty ? '-' : names.join(', ');
  }

  String getTeachersForExamClass(OnlineExamModel exam, String? classId) {
    if (classId != null && (exam.classTeachers[classId]?.isNotEmpty ?? false)) {
      return _resolveStaffNames(exam.classTeachers[classId]!);
    }
    return _resolveStaffNames(exam.teacherIds);
  }

  String getProctorsForExamClass(OnlineExamModel exam, String? classId) {
    if (classId != null && (exam.classProctors[classId]?.isNotEmpty ?? false)) {
      return _resolveStaffNames(exam.classProctors[classId]!);
    }
    return _resolveStaffNames(exam.proctorIds);
  }

  String getPengawasForExamClass(OnlineExamModel exam, String? classId) {
    if (classId != null && (exam.classPengawas[classId]?.isNotEmpty ?? false)) {
      return _resolveStaffNames(exam.classPengawas[classId]!);
    }
    return _resolveStaffNames(exam.pengawasIds);
  }

  Future<List<UserModel>> getStudentsForClass(String classId) async {
    try {
      List<UserModel> students = await UserService.getStudentByClass(classId);
      students.sort(
        (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
      );
      return students;
    } catch (e) {
      debugPrint("Error fetching students for class $classId: $e");
      return [];
    }
  }

  // ==========================================
  // DATA AGGREGATION FOR EXCEL & VECTOR PDF REPORTS
  // ==========================================

  String _scorePredikat(double score) {
    if (score >= 85) return 'A';
    if (score >= 75) return 'B';
    if (score >= 60) return 'C';
    return 'D';
  }

  String _buildUnicodeBar(double pct) {
    final clamped = pct.clamp(0.0, 100.0);
    final filled = (clamped / 10.0).round().clamp(0, 10);
    final empty = 10 - filled;
    return '${'=' * filled}${'-' * empty} ${clamped.toStringAsFixed(1)}%';
  }

  Future<
    ({
      List<_ClassReportStat> classStats,
      List<_ExamGlobalStat> examStats,
      int totalStudents,
      int totalAttempts,
      int totalExpectedAttempts,
      double overallAverage,
      double overallPassRate,
      double overallParticipationRate,
      int gradeACount,
      int gradeBCount,
      int gradeCCount,
      int gradeDCount,
      int notTakenCount,
    })
  >
  _collectReportAnalytics({
    required String classFilterId,
    required String subjectFilterName,
  }) async {
    List<OnlineExamModel> targetExams = List<OnlineExamModel>.from(_allExams);
    if (subjectFilterName != allSubjectsKey && subjectFilterName.trim().isNotEmpty) {
      targetExams = targetExams.where((e) => getSubjectName(e.subjectId) == subjectFilterName).toList();
    }
    targetExams.sort((a, b) => a.title.compareTo(b.title));

    await _ensureStaffLoaded(targetExams);

    final Set<String> involvedClassIds = {};
    for (final exam in targetExams) {
      involvedClassIds.addAll(getRelevantClassIds(exam));
    }

    if (classFilterId != 'all' && classFilterId.trim().isNotEmpty) {
      involvedClassIds.retainWhere((id) => id == classFilterId);
    }

    final List<ClassroomModel> sortedClasses = [];
    for (final cid in involvedClassIds) {
      final c = classroomsMap[cid];
      if (c != null) sortedClasses.add(c);
    }
    sortedClasses.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    final List<_ClassReportStat> classStats = [];
    final Map<String, List<double>> examScoresAgg = {};
    final Map<String, int> examPassCounts = {};
    final Map<String, int> examExpectedCounts = {};
    final Map<String, int> examViolationCounts = {};

    int totalStudents = 0;
    int totalAttempts = 0;
    int totalExpectedAttempts = 0;
    double sumAllStudentAvg = 0.0;
    int studentsWithScoreCount = 0;
    int totalPassedStudents = 0;

    int gradeACount = 0;
    int gradeBCount = 0;
    int gradeCCount = 0;
    int gradeDCount = 0;
    int notTakenCount = 0;

    for (final classroom in sortedClasses) {
      final cid = classroom.id ?? '';
      if (cid.isEmpty) continue;

      exportStatusMessage.value = '${AppHelper.translate("analyzing_class_scores")}: ${classroom.name ?? "-"}';

      final students = await getStudentsForClass(cid);
      if (students.isEmpty) continue;

      final classExams = targetExams.where((e) => e.assignedClassIds.contains(cid)).toList()..sort((a, b) => a.title.compareTo(b.title));

      if (classExams.isEmpty) continue;

      final resultsSnap = await dbRefs.examResultsRef.where('classroomId', isEqualTo: cid).get();

      final Map<String, Map<String, ExamResultModel>> studentExamResults = {};
      for (final doc in resultsSnap.docs) {
        final model = ExamResultModel.fromFirestore(doc);
        studentExamResults.putIfAbsent(model.studentId, () => {});
        studentExamResults[model.studentId]![model.examId] = model;
      }

      for (final exam in classExams) {
        examExpectedCounts[exam.id] = (examExpectedCounts[exam.id] ?? 0) + students.length;
      }

      final Map<String, double> studentAverages = {};
      final Map<String, int> studentTakenCounts = {};
      int classAttempts = 0;
      int classViolations = 0;
      int classPassedStudents = 0;
      double sumClassAverages = 0.0;
      double highestAvg = 0.0;
      double lowestAvg = 100.0;

      for (final student in students) {
        final sid = student.id ?? '';
        double studentSum = 0.0;
        int taken = 0;

        for (final exam in classExams) {
          final res = studentExamResults[sid]?[exam.id];
          if (res != null) {
            final score = res.markPercentage;
            studentSum += score;
            taken++;
            classAttempts++;

            final v = res.suspiciousAttempts + res.aiSuspiciousAttempts;
            classViolations += v;
            examViolationCounts[exam.id] = (examViolationCounts[exam.id] ?? 0) + v;

            examScoresAgg.putIfAbsent(exam.id, () => []).add(score);
            final kkm = (exam.passingGrade ?? 75).toDouble();
            if (score >= kkm) {
              examPassCounts[exam.id] = (examPassCounts[exam.id] ?? 0) + 1;
            }
          }
        }

        final avg = classExams.isNotEmpty ? (studentSum / classExams.length) : 0.0;
        studentAverages[sid] = avg;
        studentTakenCounts[sid] = taken;

        sumClassAverages += avg;
        if (avg > highestAvg) highestAvg = avg;
        if (avg < lowestAvg) lowestAvg = avg;

        if (taken == 0) {
          notTakenCount++;
        } else {
          studentsWithScoreCount++;
          sumAllStudentAvg += avg;
          if (avg >= 75.0) {
            classPassedStudents++;
            totalPassedStudents++;
          }
          if (avg >= 85.0) {
            gradeACount++;
          } else if (avg >= 75.0) {
            gradeBCount++;
          } else if (avg >= 60.0) {
            gradeCCount++;
          } else {
            gradeDCount++;
          }
        }
      }

      if (students.isEmpty) lowestAvg = 0.0;

      final sortedStudentIds = students.map((s) => s.id ?? '').toList()
        ..sort(
          (a, b) => (studentAverages[b] ?? 0.0).compareTo(
            studentAverages[a] ?? 0.0,
          ),
        );
      final Map<String, int> studentRanks = {};
      for (int i = 0; i < sortedStudentIds.length; i++) {
        studentRanks[sortedStudentIds[i]] = i + 1;
      }

      final int expectedInClass = students.length * classExams.length;
      final double classAvg = students.isNotEmpty ? (sumClassAverages / students.length) : 0.0;
      final double partRate = expectedInClass > 0 ? (classAttempts / expectedInClass) * 100.0 : 0.0;
      final double passRate = students.isNotEmpty ? (classPassedStudents / students.length) * 100.0 : 0.0;

      totalStudents += students.length;
      totalAttempts += classAttempts;
      totalExpectedAttempts += expectedInClass;

      classStats.add(
        _ClassReportStat(
          classroom: classroom,
          students: students,
          exams: classExams,
          studentExamResults: studentExamResults,
          studentAverages: studentAverages,
          studentTakenCounts: studentTakenCounts,
          studentRanks: studentRanks,
          classAverage: classAvg,
          highestAverage: highestAvg,
          lowestAverage: lowestAvg,
          participationRate: partRate,
          passRate: passRate,
          totalAttempts: classAttempts,
          totalExpectedAttempts: expectedInClass,
          totalViolations: classViolations,
        ),
      );
    }

    final List<_ExamGlobalStat> examStats = [];
    for (final exam in targetExams) {
      final scores = examScoresAgg[exam.id] ?? const <double>[];
      final expected = examExpectedCounts[exam.id] ?? 0;
      if (expected == 0 && scores.isEmpty) continue;

      double avg = 0.0;
      double high = 0.0;
      double low = 0.0;
      if (scores.isNotEmpty) {
        avg = scores.reduce((a, b) => a + b) / scores.length;
        high = scores.reduce(math.max);
        low = scores.reduce(math.min);
      }
      final passed = examPassCounts[exam.id] ?? 0;
      final passRate = scores.isNotEmpty ? (passed / scores.length) * 100.0 : 0.0;

      examStats.add(
        _ExamGlobalStat(
          exam: exam,
          subjectName: getSubjectName(exam.subjectId),
          teachersText: getTeachersForExamClass(exam, null),
          participantCount: scores.length,
          expectedCount: expected,
          averageScore: avg,
          highestScore: high,
          lowestScore: low,
          passRate: passRate,
          passCount: passed,
          violationCount: examViolationCounts[exam.id] ?? 0,
        ),
      );
    }

    final double overallAverage = studentsWithScoreCount > 0 ? (sumAllStudentAvg / studentsWithScoreCount) : 0.0;
    final double overallPassRate = totalStudents > 0 ? (totalPassedStudents / totalStudents) * 100.0 : 0.0;
    final double overallParticipationRate = totalExpectedAttempts > 0 ? (totalAttempts / totalExpectedAttempts) * 100.0 : 0.0;

    return (
      classStats: classStats,
      examStats: examStats,
      totalStudents: totalStudents,
      totalAttempts: totalAttempts,
      totalExpectedAttempts: totalExpectedAttempts,
      overallAverage: overallAverage,
      overallPassRate: overallPassRate,
      overallParticipationRate: overallParticipationRate,
      gradeACount: gradeACount,
      gradeBCount: gradeBCount,
      gradeCCount: gradeCCount,
      gradeDCount: gradeDCount,
      notTakenCount: notTakenCount,
    );
  }

  // ==========================================
  // EXPORT SEMUA NILAI EVENT KE EXCEL
  // ==========================================

  void _setCell(
    excel_package.Sheet sheet,
    int colIndex,
    int rowIndex,
    dynamic value,
    excel_package.CellStyle style,
  ) {
    final cell = sheet.cell(
      excel_package.CellIndex.indexByColumnRow(
        columnIndex: colIndex,
        rowIndex: rowIndex,
      ),
    );
    if (value is String) {
      cell.value = excel_package.TextCellValue(value);
    } else if (value is int) {
      cell.value = excel_package.IntCellValue(value);
    } else if (value is double) {
      cell.value = excel_package.DoubleCellValue(value);
    }
    cell.cellStyle = style;
  }

  Future<void> exportAllResultsToExcel(
    BuildContext context, {
    String classFilterId = 'all',
    String subjectFilterName = allSubjectsKey,
    bool includeStaffInfo = true,
    bool includeRanking = true,
  }) async {
    if (isExporting.value) return;
    isExporting.value = true;
    exportStatusMessage.value = AppHelper.translate('preparing_modern_excel');

    try {
      final currentEvent = event.value;
      if (currentEvent == null) {
        throw Exception(AppHelper.translate("event_not_found"));
      }
      if (_allExams.isEmpty) {
        throw Exception(AppHelper.translate("no_exam_data_to_recap"));
      }

      final analytics = await _collectReportAnalytics(
        classFilterId: classFilterId,
        subjectFilterName: subjectFilterName,
      );

      if (analytics.classStats.isEmpty) {
        throw Exception(AppHelper.translate("no_class_connected_to_event"));
      }

      exportStatusMessage.value = AppHelper.translate('building_excel_sheets_and_charts');

      final excel = excel_package.Excel.createExcel();
      final String? defaultSheet = excel.getDefaultSheet();

      final thinBorder = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString('FFE2E8F0'),
      );

      final baseStyle = excel_package.CellStyle(
        fontSize: 10,
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        verticalAlign: excel_package.VerticalAlign.Center,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        leftBorder: thinBorder,
        rightBorder: thinBorder,
        topBorder: thinBorder,
        bottomBorder: thinBorder,
      );

      final leftStyle = baseStyle.copyWith(
        horizontalAlignVal: excel_package.HorizontalAlign.Left,
      );

      final bannerTitleStyle = excel_package.CellStyle(
        fontSize: 13,
        bold: true,
        fontColorHex: excel_package.ExcelColor.white,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('FF0F172A'),
        verticalAlign: excel_package.VerticalAlign.Center,
        horizontalAlign: excel_package.HorizontalAlign.Left,
      );

      final bannerSubStyle = excel_package.CellStyle(
        fontSize: 10,
        fontColorHex: excel_package.ExcelColor.fromHexString('FFCBD5E1'),
        backgroundColorHex: excel_package.ExcelColor.fromHexString('FF1E293B'),
        verticalAlign: excel_package.VerticalAlign.Center,
        horizontalAlign: excel_package.HorizontalAlign.Left,
      );

      final sectionHeaderStyle = excel_package.CellStyle(
        fontSize: 11,
        bold: true,
        fontColorHex: excel_package.ExcelColor.white,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('FF312E81'),
        verticalAlign: excel_package.VerticalAlign.Center,
        horizontalAlign: excel_package.HorizontalAlign.Left,
      );

      final tableHeaderStyle = baseStyle.copyWith(
        fontSizeVal: 10,
        boldVal: true,
        fontColorHexVal: excel_package.ExcelColor.white,
        backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FF1E1B4B'),
      );

      final kpiLabelStyle = leftStyle.copyWith(
        fontSizeVal: 9,
        boldVal: true,
        fontColorHexVal: excel_package.ExcelColor.fromHexString('FF475569'),
        backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFF8FAFC'),
      );

      final kpiValStyle = baseStyle.copyWith(
        fontSizeVal: 11,
        boldVal: true,
        fontColorHexVal: excel_package.ExcelColor.fromHexString('FF0F172A'),
        backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFEEF2FF'),
      );

      final passStyle = baseStyle.copyWith(
        boldVal: true,
        fontColorHexVal: excel_package.ExcelColor.fromHexString('FF065F46'),
        backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFD1FAE5'),
      );

      final warnStyle = baseStyle.copyWith(
        boldVal: true,
        fontColorHexVal: excel_package.ExcelColor.fromHexString('FF92400E'),
        backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFFEF3C7'),
      );

      final failStyle = baseStyle.copyWith(
        boldVal: true,
        fontColorHexVal: excel_package.ExcelColor.fromHexString('FF991B1B'),
        backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFFEE2E2'),
      );

      // SHEET 1: RINGKASAN
      final summarySheet = excel[AppHelper.translate('summary_sheet_name')];
      final timestamp = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

      summarySheet.merge(
        excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
        excel_package.CellIndex.indexByColumnRow(columnIndex: 17, rowIndex: 0),
      );
      _setCell(
        summarySheet,
        0,
        0,
        '${AppHelper.translate("analytic_score_recap_report_title")}: ${currentEvent.title.toUpperCase()}',
        bannerTitleStyle,
      );
      summarySheet.setRowHeight(0, 28);

      summarySheet.merge(
        excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
        excel_package.CellIndex.indexByColumnRow(columnIndex: 17, rowIndex: 1),
      );
      _setCell(
        summarySheet,
        0,
        1,
        '${AppHelper.translate("academic_year_sem", args: [currentEvent.academicYear, currentEvent.semester])} | ${AppHelper.translate("type")}: ${currentEvent.type.toUpperCase()} | ${AppHelper.translate("printed_at_label")}: $timestamp',
        bannerSubStyle,
      );
      summarySheet.setRowHeight(1, 20);

      // KPI Strip
      final kpiItems = [
        (AppHelper.translate('total_classes'), '${analytics.classStats.length} ${AppHelper.translate("classes_label")}'),
        (AppHelper.translate('total_students'), '${analytics.totalStudents} ${AppHelper.translate("students")}'),
        (AppHelper.translate('total_exams_short'), '${analytics.examStats.length} ${AppHelper.translate("exams_count_label")}'),
        (
          AppHelper.translate('exam_participation'),
          '${analytics.overallParticipationRate.toStringAsFixed(1)}%',
        ),
        (
          AppHelper.translate('event_average'),
          analytics.overallAverage.toStringAsFixed(1),
        ),
        (
          AppHelper.translate('pass_rate'),
          '${analytics.overallPassRate.toStringAsFixed(1)}%',
        ),
      ];

      summarySheet.setRowHeight(3, 18);
      summarySheet.setRowHeight(4, 22);
      for (int i = 0; i < kpiItems.length; i++) {
        final colStart = i * 3;
        summarySheet.merge(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: colStart,
            rowIndex: 3,
          ),
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: colStart + 2,
            rowIndex: 3,
          ),
        );
        summarySheet.merge(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: colStart,
            rowIndex: 4,
          ),
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: colStart + 2,
            rowIndex: 4,
          ),
        );
        _setCell(summarySheet, colStart, 3, kpiItems[i].$1, kpiLabelStyle);
        _setCell(summarySheet, colStart, 4, kpiItems[i].$2, kpiValStyle);
      }

      int sRow = 6;
      summarySheet.merge(
        excel_package.CellIndex.indexByColumnRow(
          columnIndex: 0,
          rowIndex: sRow,
        ),
        excel_package.CellIndex.indexByColumnRow(
          columnIndex: 7,
          rowIndex: sRow,
        ),
      );
      _setCell(
        summarySheet,
        0,
        sRow,
        AppHelper.translate('section_a_class_score_comparison'),
        sectionHeaderStyle,
      );
      summarySheet.setRowHeight(sRow, 22);
      sRow++;

      final classChartHeaders = [
        AppHelper.translate('col_no'),
        AppHelper.translate('class_name'),
        AppHelper.translate('students'),
        AppHelper.translate('exam_participation'),
        AppHelper.translate('average'),
        AppHelper.translate('highest'),
        AppHelper.translate('lowest'),
        AppHelper.translate('pass_rate'),
      ];
      summarySheet.setRowHeight(sRow, 20);
      for (int c = 0; c < classChartHeaders.length; c++) {
        _setCell(summarySheet, c, sRow, classChartHeaders[c], tableHeaderStyle);
      }
      sRow++;

      for (int idx = 0; idx < analytics.classStats.length; idx++) {
        final cs = analytics.classStats[idx];
        summarySheet.setRowHeight(sRow, 19);
        _setCell(summarySheet, 0, sRow, idx + 1, baseStyle);
        _setCell(summarySheet, 1, sRow, cs.classroom.name ?? '-', leftStyle);
        _setCell(summarySheet, 2, sRow, cs.students.length, baseStyle);
        _setCell(
          summarySheet,
          3,
          sRow,
          '${cs.participationRate.toStringAsFixed(1)}%',
          baseStyle,
        );
        _setCell(
          summarySheet,
          4,
          sRow,
          double.parse(cs.classAverage.toStringAsFixed(1)),
          cs.classAverage >= 75 ? passStyle : (cs.classAverage >= 60 ? warnStyle : failStyle),
        );
        _setCell(
          summarySheet,
          5,
          sRow,
          double.parse(cs.highestAverage.toStringAsFixed(1)),
          baseStyle,
        );
        _setCell(
          summarySheet,
          6,
          sRow,
          double.parse(cs.lowestAverage.toStringAsFixed(1)),
          baseStyle,
        );
        _setCell(
          summarySheet,
          7,
          sRow,
          '${cs.passRate.toStringAsFixed(1)}%',
          baseStyle,
        );
        sRow++;
      }

      sRow += 2;

      summarySheet.merge(
        excel_package.CellIndex.indexByColumnRow(
          columnIndex: 0,
          rowIndex: sRow,
        ),
        excel_package.CellIndex.indexByColumnRow(
          columnIndex: 7,
          rowIndex: sRow,
        ),
      );
      _setCell(
        summarySheet,
        0,
        sRow,
        AppHelper.translate('section_b_per_exam_subject_analytics'),
        sectionHeaderStyle,
      );
      summarySheet.setRowHeight(sRow, 22);
      sRow++;

      final examChartHeaders = [
        AppHelper.translate('col_no'),
        AppHelper.translate('exam_name_code_subject_col'),
        AppHelper.translate('subject_teacher'),
        AppHelper.translate('participants'),
        AppHelper.translate('average'),
        AppHelper.translate('highest'),
        AppHelper.translate('passed_kkm'),
        AppHelper.translate('violations'),
      ];
      summarySheet.setRowHeight(sRow, 20);
      for (int c = 0; c < examChartHeaders.length; c++) {
        _setCell(summarySheet, c, sRow, examChartHeaders[c], tableHeaderStyle);
      }
      sRow++;

      for (int idx = 0; idx < analytics.examStats.length; idx++) {
        final es = analytics.examStats[idx];
        summarySheet.setRowHeight(sRow, 19);
        _setCell(summarySheet, 0, sRow, idx + 1, baseStyle);
        _setCell(
          summarySheet,
          1,
          sRow,
          (es.exam.code != null && es.exam.code!.trim().isNotEmpty) ? '${es.exam.title} (${es.exam.code}) - ${es.subjectName}' : '${es.exam.title} - ${es.subjectName}',
          leftStyle,
        );
        _setCell(summarySheet, 2, sRow, es.teachersText, leftStyle);
        _setCell(
          summarySheet,
          3,
          sRow,
          '${es.participantCount}/${es.expectedCount}',
          baseStyle,
        );
        _setCell(
          summarySheet,
          4,
          sRow,
          double.parse(es.averageScore.toStringAsFixed(1)),
          es.averageScore >= (es.exam.passingGrade ?? 75) ? passStyle : warnStyle,
        );
        _setCell(
          summarySheet,
          5,
          sRow,
          double.parse(es.highestScore.toStringAsFixed(1)),
          baseStyle,
        );
        _setCell(
          summarySheet,
          6,
          sRow,
          '${es.passRate.toStringAsFixed(1)}%',
          baseStyle,
        );
        _setCell(summarySheet, 7, sRow, es.violationCount, baseStyle);
        sRow++;
      }

      summarySheet.setColumnWidth(0, 5.0);
      summarySheet.setColumnWidth(1, 30.0);
      summarySheet.setColumnWidth(2, 20.0);
      for (int c = 3; c <= 7; c++) {
        summarySheet.setColumnWidth(c, 13.0);
      }

      // PER-CLASS SHEETS
      for (final cs in analytics.classStats) {
        String sheetName = cs.classroom.name?.replaceAll(RegExp(r'[\\/?*\[\]:]'), '') ?? AppHelper.translate('class_label');
        if (sheetName.length > 30) sheetName = sheetName.substring(0, 30);

        final sheet = excel[sheetName];
        final classExams = cs.exams;
        final totalCols = 3 + classExams.length + (includeRanking ? 4 : 2);

        sheet.merge(
          excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: totalCols - 1,
            rowIndex: 0,
          ),
        );
        _setCell(
          sheet,
          0,
          0,
          '${AppHelper.translate("class_matrix_leger").toUpperCase()}: ${currentEvent.title.toUpperCase()}',
          bannerTitleStyle,
        );
        sheet.setRowHeight(0, 26);

        sheet.merge(
          excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: totalCols - 1,
            rowIndex: 1,
          ),
        );
        _setCell(
          sheet,
          0,
          1,
          '${AppHelper.translate("class_label")}: ${cs.classroom.name ?? "-"} | ${AppHelper.translate("total_students")}: ${cs.students.length} | ${AppHelper.translate("average")}: ${cs.classAverage.toStringAsFixed(1)} | ${AppHelper.translate("pass_rate")}: ${cs.passRate.toStringAsFixed(1)}%',
          bannerSubStyle,
        );
        sheet.setRowHeight(1, 18);

        int currentRow = 3;

        if (includeStaffInfo && classExams.isNotEmpty) {
          sheet.setRowHeight(currentRow, 24);
          _setCell(sheet, 0, currentRow, '', kpiLabelStyle);
          _setCell(sheet, 1, currentRow, '', kpiLabelStyle);
          _setCell(
            sheet,
            2,
            currentRow,
            AppHelper.translate('assigned_staff'),
            kpiLabelStyle,
          );
          for (int eIdx = 0; eIdx < classExams.length; eIdx++) {
            final ex = classExams[eIdx];
            final cid = cs.classroom.id;
            final t = getTeachersForExamClass(ex, cid);
            final p = getProctorsForExamClass(ex, cid);
            final g = getPengawasForExamClass(ex, cid);
            _setCell(
              sheet,
              3 + eIdx,
              currentRow,
              'G: $t | P: $p | Pg: $g',
              kpiLabelStyle.copyWith(
                fontSizeVal: 8,
                horizontalAlignVal: excel_package.HorizontalAlign.Center,
              ),
            );
          }
          currentRow++;
        }

        final List<String> columns = [
          AppHelper.translate('col_no'),
          AppHelper.translate('participant_no_short'),
          AppHelper.translate('col_student_name'),
          ...classExams.map((e) {
            final code = (e.code ?? '').trim();
            final subText = code.isNotEmpty ? code : getSubjectName(e.subjectId);
            return '${e.title}\n($subText)';
          }),
          AppHelper.translate('exam_participation'),
          AppHelper.translate('average_caps'),
          if (includeRanking) AppHelper.translate('rank_caps'),
          if (includeRanking) AppHelper.translate('predikat_label').toUpperCase(),
        ];

        sheet.setRowHeight(currentRow, 26);
        for (int i = 0; i < columns.length; i++) {
          _setCell(sheet, i, currentRow, columns[i], tableHeaderStyle);
        }
        currentRow++;

        for (int idx = 0; idx < cs.students.length; idx++) {
          final student = cs.students[idx];
          final sid = student.id ?? '';
          sheet.setRowHeight(currentRow, 19);

          _setCell(sheet, 0, currentRow, idx + 1, baseStyle);
          _setCell(
            sheet,
            1,
            currentRow,
            student.regId ?? 'PST-${(idx + 1).toString().padLeft(3, '0')}',
            baseStyle,
          );
          _setCell(sheet, 2, currentRow, student.name ?? '-', leftStyle);

          for (int eIdx = 0; eIdx < classExams.length; eIdx++) {
            final exam = classExams[eIdx];
            final res = cs.studentExamResults[sid]?[exam.id];
            final colPos = 3 + eIdx;
            if (res != null) {
              final score = double.parse(res.markPercentage.toStringAsFixed(1));
              final kkm = (exam.passingGrade ?? 75).toDouble();
              _setCell(
                sheet,
                colPos,
                currentRow,
                score,
                score >= kkm ? baseStyle : warnStyle,
              );
            } else {
              _setCell(sheet, colPos, currentRow, '-', failStyle);
            }
          }

          final taken = cs.studentTakenCounts[sid] ?? 0;
          final avg = cs.studentAverages[sid] ?? 0.0;
          final rank = cs.studentRanks[sid] ?? (idx + 1);
          final pred = taken > 0 ? _scorePredikat(avg) : '-';

          int tailCol = 3 + classExams.length;
          _setCell(
            sheet,
            tailCol++,
            currentRow,
            '$taken/${classExams.length}',
            baseStyle,
          );
          _setCell(
            sheet,
            tailCol++,
            currentRow,
            double.parse(avg.toStringAsFixed(1)),
            avg >= 75 ? passStyle : (avg >= 60 ? warnStyle : failStyle),
          );
          if (includeRanking) {
            _setCell(
              sheet,
              tailCol++,
              currentRow,
              '#$rank',
              rank <= 3 ? passStyle : baseStyle,
            );
            _setCell(
              sheet,
              tailCol++,
              currentRow,
              pred,
              pred == 'A' || pred == 'B' ? passStyle : (pred == 'C' ? warnStyle : failStyle),
            );
          }

          currentRow++;
        }

        sheet.setColumnWidth(0, 5.0);
        sheet.setColumnWidth(1, 14.0);
        sheet.setColumnWidth(2, 28.0);
        for (int i = 0; i < classExams.length; i++) {
          sheet.setColumnWidth(3 + i, 18.0);
        }
        sheet.setColumnWidth(3 + classExams.length, 10.0);
        sheet.setColumnWidth(4 + classExams.length, 12.0);
        if (includeRanking) {
          sheet.setColumnWidth(5 + classExams.length, 11.0);
          sheet.setColumnWidth(6 + classExams.length, 10.0);
        }
      }

      if (defaultSheet != null && excel.sheets.length > 1) {
        excel.delete(defaultSheet);
      }

      final String fileName = 'Rekap_Nilai_${currentEvent.title.replaceAll(' ', '_')}';
      final fileBytes = excel.save();
      if (fileBytes != null) {
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: fileName,
            bytes: Uint8List.fromList(fileBytes),
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        } else {
          await FileSaver.instance.saveAs(
            name: fileName,
            bytes: Uint8List.fromList(fileBytes),
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        }
      }

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate("event_score_recap_exported_success"),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate("export_failed")}: $e',
        );
      }
    } finally {
      isExporting.value = false;
      exportStatusMessage.value = '';
    }
  }

  // ==========================================
  // PRINT LAPORAN DETAIL KE PDF (OPTIMIZED & CLEAN)
  // ==========================================

  Future<void> printDetailedReportPdf(
    BuildContext context, {
    String classFilterId = 'all',
    String subjectFilterName = allSubjectsKey,
    String reportMode = 'full', // 'full', 'matrix_only', 'detail_only'
    bool includeVectorCharts = true,
    bool includeStaffInfo = true,
    bool includeRanking = true,
  }) async {
    if (isPrinting.value) return;
    isPrinting.value = true;
    exportStatusMessage.value = AppHelper.translate('preparing_vector_pdf');

    try {
      if (_allExams.isEmpty) {
        throw Exception(AppHelper.translate("no_exam_data_to_print"));
      }

      final currentEvent = event.value;
      if (currentEvent == null) {
        throw Exception(AppHelper.translate("event_not_found"));
      }

      // Ambil nama institusi sekolah sebenarnya
      String schoolName = '';
      try {
        if (Get.isRegistered<InstitutionSettingController>()) {
          final sc = Get.find<InstitutionSettingController>();
          schoolName = sc.schoolSetting.value?.name ?? '';
        }
      } catch (_) {}

      if (schoolName.trim().isEmpty) {
        try {
          final settingDoc = await dbRefs.settingRef.get();
          if (settingDoc.exists) {
            final settings = InstitutionSettingModel.fromFirestore(settingDoc);
            if (settings.name != null && settings.name!.trim().isNotEmpty) {
              schoolName = settings.name!;
            }
          }
        } catch (_) {}
      }

      if (schoolName.trim().isEmpty) {
        schoolName = AppHelper.translate("default_institution_name");
      }

      final analytics = await _collectReportAnalytics(
        classFilterId: classFilterId,
        subjectFilterName: subjectFilterName,
      );

      if (analytics.classStats.isEmpty) {
        throw Exception(AppHelper.translate("no_score_data_to_print"));
      }

      exportStatusMessage.value = AppHelper.translate('rendering_vector_charts_and_tables');

      final doc = pw.Document();
      final timestamp = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

      // Halaman Ringkasan & Matriks
      if (reportMode != 'detail_only') {
        doc.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.fromLTRB(24, 20, 24, 26),
            header: (pw.Context ctx) => _buildPdfOfficialHeader(
              schoolName: schoolName,
              currentEvent: currentEvent,
              timestamp: timestamp,
              subtitle: AppHelper.translate("executive_summary_and_analytics"),
            ),
            footer: (pw.Context ctx) => _buildPdfFooter(ctx, schoolName),
            build: (pw.Context ctx) {
              return [
                pw.Row(
                  children: [
                    pw.Expanded(
                      child: _buildPdfKpiCard(
                        title: AppHelper.translate("total_participants"),
                        value: '${analytics.totalStudents}',
                        subtitle: '${analytics.classStats.length} ${AppHelper.translate("classes_label")}',
                        accent: PdfColor.fromInt(0xFF4F46E5),
                        softBg: PdfColor.fromInt(0xFFEEF2FF),
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: _buildPdfKpiCard(
                        title: AppHelper.translate("event_average"),
                        value: analytics.overallAverage.toStringAsFixed(1),
                        subtitle: '${AppHelper.translate("predikat_label")}: ${_scorePredikat(analytics.overallAverage)}',
                        accent: PdfColor.fromInt(0xFF059669),
                        softBg: PdfColor.fromInt(0xFFECFDF5),
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: _buildPdfKpiCard(
                        title: AppHelper.translate("pass_rate_label"),
                        value: '${analytics.overallPassRate.toStringAsFixed(1)}%',
                        subtitle: '${analytics.gradeACount + analytics.gradeBCount} ${AppHelper.translate("passed_students_short")}',
                        accent: PdfColor.fromInt(0xFF0284C7),
                        softBg: PdfColor.fromInt(0xFFE0F2FE),
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: _buildPdfKpiCard(
                        title: AppHelper.translate("exam_participation"),
                        value: '${analytics.overallParticipationRate.toStringAsFixed(1)}%',
                        subtitle: '${analytics.totalAttempts}/${analytics.totalExpectedAttempts} ${AppHelper.translate("sessions_short")}',
                        accent: PdfColor.fromInt(0xFFD97706),
                        softBg: PdfColor.fromInt(0xFFFEF3C7),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 10),

                if (includeVectorCharts) ...[
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(
                        flex: 5,
                        child: _buildPdfVectorDonutPanel(
                          gradeA: analytics.gradeACount,
                          gradeB: analytics.gradeBCount,
                          gradeC: analytics.gradeCCount,
                          gradeD: analytics.gradeDCount,
                          notTaken: analytics.notTakenCount,
                          totalStudents: analytics.totalStudents,
                          overallAverage: analytics.overallAverage,
                        ),
                      ),
                      pw.SizedBox(width: 10),
                      pw.Expanded(
                        flex: 6,
                        child: _buildPdfVectorClassBarPanel(
                          analytics.classStats,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 10),
                ],

                // Ringkasan perbandingan kelas
                _buildPdfClassComparisonTable(analytics.classStats),
              ];
            },
          ),
        );

        // Halaman Leger Matriks Nilai Per Kelas (Landscape agar muat banyak mapel dan tidak overflow)
        for (final cs in analytics.classStats) {
          doc.addPage(
            pw.MultiPage(
              pageFormat: PdfPageFormat.a4.landscape,
              margin: const pw.EdgeInsets.fromLTRB(24, 20, 24, 24),
              header: (pw.Context ctx) => _buildPdfOfficialHeader(
                schoolName: schoolName,
                currentEvent: currentEvent,
                timestamp: timestamp,
                subtitle: '${AppHelper.translate("class_matrix_leger")}: ${(cs.classroom.name ?? "-").toUpperCase()}',
                staffStrip: includeStaffInfo ? '${AppHelper.translate("total_students")}: ${cs.students.length} | ${AppHelper.translate("completed")}: ${cs.studentExamResults.values.fold<int>(0, (prev, m) => prev + m.length)}' : null,
              ),
              footer: (pw.Context ctx) => _buildPdfFooter(ctx, schoolName),
              build: (pw.Context ctx) {
                return [
                  _buildPdfClassMatrixKpiRow(cs),
                  pw.SizedBox(height: 6),
                  _buildPdfClassMatrixTable(
                    cs: cs,
                    includeRanking: includeRanking,
                  ),
                ];
              },
            ),
          );
        }
      }

      // Halaman Detail Per Ujian (Hanya jika mode full / detail_only)
      if (reportMode != 'matrix_only') {
        for (final cs in analytics.classStats) {
          final classId = cs.classroom.id ?? '';
          final students = cs.students;
          if (students.isEmpty) continue;

          for (final examModel in cs.exams) {
            final Map<String, ExamResultModel> examMap = {};
            int passCount = 0;
            int totalViolations = 0;
            double sumScore = 0.0;
            double highScore = 0.0;
            double lowScore = 100.0;

            final double kkm = (examModel.passingGrade ?? 75).toDouble();

            for (final student in students) {
              final r = cs.studentExamResults[student.id ?? '']?[examModel.id];
              if (r != null) {
                examMap[student.id ?? ''] = r;
                final sc = r.markPercentage;
                sumScore += sc;
                if (sc > highScore) highScore = sc;
                if (sc < lowScore) lowScore = sc;
                if (sc >= kkm) passCount++;
                totalViolations += r.suspiciousAttempts + r.aiSuspiciousAttempts;
              }
            }
            if (examMap.isEmpty) lowScore = 0.0;
            final double avgExam = examMap.isNotEmpty ? (sumScore / examMap.length) : 0.0;
            final double passRateExam = examMap.isNotEmpty ? (passCount / examMap.length) * 100.0 : 0.0;

            final teachersText = getTeachersForExamClass(examModel, classId);
            final proctorsText = getProctorsForExamClass(examModel, classId);
            final pengawasText = getPengawasForExamClass(examModel, classId);

            doc.addPage(
              pw.MultiPage(
                pageFormat: PdfPageFormat.a4,
                margin: const pw.EdgeInsets.fromLTRB(24, 20, 24, 26),
                header: (pw.Context ctx) => _buildPdfOfficialHeader(
                  schoolName: schoolName,
                  currentEvent: currentEvent,
                  timestamp: timestamp,
                  subtitle: '${AppHelper.translate("class_name_format", args: [cs.classroom.name ?? "-"])} | ${(examModel.code != null && examModel.code!.trim().isNotEmpty) ? "${examModel.title} (${examModel.code})" : examModel.title} - ${getSubjectName(examModel.subjectId)}',
                  staffStrip: includeStaffInfo ? '${AppHelper.translate("teacher")}: $teachersText | ${AppHelper.translate("technical_proctor")}: $proctorsText | ${AppHelper.translate("room_supervisor")}: $pengawasText' : null,
                ),
                footer: (pw.Context ctx) => _buildPdfFooter(ctx, schoolName),
                build: (pw.Context ctx) {
                  return [
                    _buildPdfPerExamSummaryRow(
                      participantCount: examMap.length,
                      totalStudents: students.length,
                      avgScore: avgExam,
                      highScore: highScore,
                      lowScore: lowScore,
                      passRate: passRateExam,
                      kkm: kkm,
                      totalViolations: totalViolations,
                    ),
                    pw.SizedBox(height: 8),
                    _buildPdfPerExamStudentTable(
                      students: students,
                      examMap: examMap,
                      kkm: kkm,
                    ),
                  ];
                },
              ),
            );
          }
        }
      }

      final Uint8List pdfBytes = await doc.save();
      final String safeTitle = currentEvent.title.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
      final String safeDate = DateFormat('dd-MM-yyyy').format(DateTime.now());
      final String fileName = 'Laporan_Nilai_${safeTitle}_$safeDate';

      // Utamakan download/save langsung agar bebas batas memory Printing
      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: fileName,
          bytes: pdfBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
      } else {
        await FileSaver.instance.saveAs(
          name: fileName,
          bytes: pdfBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
      }

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('pdf_report_printed_successfully'),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate("failed_print_pdf_report")}: $e',
        );
      }
    } finally {
      isPrinting.value = false;
      exportStatusMessage.value = '';
    }
  }

  // ==========================================
  // PDF WIDGET HELPERS (CLEAN ASCII ONLY)
  // ==========================================

  pw.Widget _buildPdfOfficialHeader({
    required String schoolName,
    required ExamEventModel currentEvent,
    required String timestamp,
    required String subtitle,
    String? staffStrip,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: const pw.BoxDecoration(
            color: PdfColor.fromInt(0xFF0F172A),
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      schoolName.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xFF94A3B8),
                        letterSpacing: 0.4,
                      ),
                    ),
                    pw.SizedBox(height: 1),
                    pw.Text(
                      '${AppHelper.translate("online_exam_report")}: ${currentEvent.title}',
                      style: pw.TextStyle(
                        fontSize: 10.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                    pw.SizedBox(height: 1),
                    pw.Text(
                      subtitle,
                      style: pw.TextStyle(
                        fontSize: 8,
                        color: PdfColor.fromInt(0xFFCBD5E1),
                      ),
                    ),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    AppHelper.translate('academic_year_sem', args: [currentEvent.academicYear, currentEvent.semester]),
                    style: pw.TextStyle(
                      fontSize: 7.5,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    AppHelper.translate("printed_on", args: [timestamp]),
                    style: pw.TextStyle(
                      fontSize: 6.8,
                      color: PdfColor.fromInt(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (staffStrip != null && staffStrip.trim().isNotEmpty) ...[
          pw.SizedBox(height: 3),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFF8FAFC),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              border: pw.Border.all(
                color: PdfColor.fromInt(0xFFE2E8F0),
                width: 0.5,
              ),
            ),
            child: pw.Text(
              staffStrip,
              style: pw.TextStyle(
                fontSize: 6.8,
                color: PdfColor.fromInt(0xFF475569),
              ),
            ),
          ),
        ],
        pw.SizedBox(height: 8),
      ],
    );
  }

  pw.Widget _buildPdfFooter(pw.Context context, String schoolName) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(
            color: PdfColor.fromInt(0xFFE2E8F0),
            width: 0.5,
          ),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            schoolName,
            style: pw.TextStyle(
              fontSize: 7,
              color: PdfColor.fromInt(0xFF64748B),
            ),
          ),
          pw.Text(
            AppHelper.translate(
              "page_of_page",
              args: [
                context.pageNumber.toString(),
                context.pagesCount.toString(),
              ],
            ),
            style: pw.TextStyle(
              fontSize: 7,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required PdfColor accent,
    required PdfColor softBg,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: pw.BoxDecoration(
        color: softBg,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        border: pw.Border.all(color: accent, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title.toUpperCase(),
            style: pw.TextStyle(
              fontSize: 6.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF475569),
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: accent,
            ),
          ),
          pw.SizedBox(height: 1),
          pw.Text(
            subtitle,
            style: pw.TextStyle(
              fontSize: 6.5,
              color: PdfColor.fromInt(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfVectorDonutPanel({
    required int gradeA,
    required int gradeB,
    required int gradeC,
    required int gradeD,
    required int notTaken,
    required int totalStudents,
    required double overallAverage,
  }) {
    final segments = [
      (
        label: 'A (85-100)',
        count: gradeA,
        color: PdfColor.fromInt(0xFF10B981),
      ),
      (
        label: 'B (75-84)',
        count: gradeB,
        color: PdfColor.fromInt(0xFF3B82F6),
      ),
      (
        label: 'C (60-74)',
        count: gradeC,
        color: PdfColor.fromInt(0xFFF59E0B),
      ),
      (
        label: 'D (<60)',
        count: gradeD,
        color: PdfColor.fromInt(0xFFEF4444),
      ),
      (
        label: AppHelper.translate("not_started_yet"),
        count: notTaken,
        color: PdfColor.fromInt(0xFF94A3B8),
      ),
    ];

    final int safeTotal = totalStudents > 0 ? totalStudents : 1;

    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
        border: pw.Border.all(
          color: PdfColor.fromInt(0xFFE2E8F0),
          width: 0.6,
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            AppHelper.translate("score_distribution_vector_chart").toUpperCase(),
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF1E293B),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.SizedBox(
                width: 68,
                height: 68,
                child: pw.Stack(
                  alignment: pw.Alignment.center,
                  children: [
                    pw.CustomPaint(
                      size: const PdfPoint(68, 68),
                      painter: (PdfGraphics canvas, PdfPoint size) {
                        final double cx = size.x / 2;
                        final double cy = size.y / 2;
                        const double rOuter = 32.0;
                        const double rInner = 18.0;

                        double startAngle = math.pi / 2;
                        bool anyDrawn = false;

                        for (final seg in segments) {
                          if (seg.count <= 0) continue;
                          anyDrawn = true;
                          final double sweep = (seg.count / safeTotal) * 2 * math.pi;
                          final int steps = math.max(8, (sweep * 24 / math.pi).round());

                          canvas.setFillColor(seg.color);
                          for (int s = 0; s < steps; s++) {
                            final double a1 = startAngle - (sweep * s / steps);
                            final double a2 = startAngle - (sweep * (s + 1) / steps);

                            final double x1o = cx + rOuter * math.cos(a1);
                            final double y1o = cy + rOuter * math.sin(a1);
                            final double x2o = cx + rOuter * math.cos(a2);
                            final double y2o = cy + rOuter * math.sin(a2);
                            final double x2i = cx + rInner * math.cos(a2);
                            final double y2i = cy + rInner * math.sin(a2);
                            final double x1i = cx + rInner * math.cos(a1);
                            final double y1i = cy + rInner * math.sin(a1);

                            canvas
                              ..moveTo(x1o, y1o)
                              ..lineTo(x2o, y2o)
                              ..lineTo(x2i, y2i)
                              ..lineTo(x1i, y1i)
                              ..closePath()
                              ..fillPath();
                          }
                          startAngle -= sweep;
                        }

                        if (!anyDrawn) {
                          canvas.setStrokeColor(PdfColor.fromInt(0xFFE2E8F0));
                          canvas.setLineWidth(6);
                          canvas.drawEllipse(cx, cy, 24, 24);
                          canvas.strokePath();
                        }
                      },
                    ),
                    pw.Column(
                      mainAxisSize: pw.MainAxisSize.min,
                      children: [
                        pw.Text(
                          overallAverage.toStringAsFixed(1),
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromInt(0xFF0F172A),
                          ),
                        ),
                        pw.Text(
                          'AVG',
                          style: pw.TextStyle(
                            fontSize: 5,
                            color: PdfColor.fromInt(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: segments.map((seg) {
                    final pct = (seg.count / safeTotal) * 100.0;
                    return pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 2.5),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Row(
                            children: [
                              pw.Container(
                                width: 5,
                                height: 5,
                                decoration: pw.BoxDecoration(
                                  color: seg.color,
                                  shape: pw.BoxShape.circle,
                                ),
                              ),
                              pw.SizedBox(width: 4),
                              pw.Text(
                                seg.label,
                                style: pw.TextStyle(
                                  fontSize: 6.2,
                                  color: PdfColor.fromInt(0xFF334155),
                                ),
                              ),
                            ],
                          ),
                          pw.Text(
                            '${seg.count} (${pct.toStringAsFixed(0)}%)',
                            style: pw.TextStyle(
                              fontSize: 6.2,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromInt(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfVectorClassBarPanel(List<_ClassReportStat> classStats) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
        border: pw.Border.all(
          color: PdfColor.fromInt(0xFFE2E8F0),
          width: 0.6,
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            AppHelper.translate("class_average_comparison_vector_chart").toUpperCase(),
            style: pw.TextStyle(
              fontSize: 7.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF1E293B),
            ),
          ),
          pw.SizedBox(height: 6),
          ...classStats.take(6).map((cs) {
            final score = cs.classAverage;
            final color = score >= 75 ? PdfColor.fromInt(0xFF10B981) : PdfColor.fromInt(0xFFF59E0B);
            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3.5),
              child: pw.Row(
                children: [
                  pw.SizedBox(
                    width: 60,
                    child: pw.Text(
                      cs.classroom.name ?? '-',
                      style: pw.TextStyle(
                        fontSize: 6.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xFF334155),
                      ),
                      maxLines: 1,
                    ),
                  ),
                  pw.Expanded(
                    child: _buildPdfInlineVectorBar(
                      percentage: score,
                      width: 130,
                      height: 5,
                      fillColor: color,
                    ),
                  ),
                  pw.SizedBox(width: 5),
                  pw.SizedBox(
                    width: 38,
                    child: pw.Text(
                      '${score.toStringAsFixed(1)} (${cs.passRate.toStringAsFixed(0)}%)',
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontSize: 6.2,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  pw.Widget _buildPdfInlineVectorBar({
    required double percentage,
    required double width,
    required double height,
    required PdfColor fillColor,
  }) {
    final clamped = percentage.clamp(0.0, 100.0);
    final fillW = (width * (clamped / 100.0)).clamp(0.0, width);

    return pw.Container(
      width: width,
      height: height,
      decoration: pw.BoxDecoration(
        color: PdfColor.fromInt(0xFFF1F5F9),
        borderRadius: pw.BorderRadius.all(pw.Radius.circular(height / 2)),
      ),
      alignment: pw.Alignment.centerLeft,
      child: fillW > 0
          ? pw.Container(
              width: fillW,
              height: height,
              decoration: pw.BoxDecoration(
                color: fillColor,
                borderRadius: pw.BorderRadius.all(pw.Radius.circular(height / 2)),
              ),
            )
          : pw.SizedBox.shrink(),
    );
  }

  pw.Widget _buildPdfClassComparisonTable(List<_ClassReportStat> classStats) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(
        fontWeight: pw.FontWeight.bold,
        fontSize: 7.2,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(
        color: PdfColor.fromInt(0xFF1E1B4B),
      ),
      cellStyle: const pw.TextStyle(fontSize: 7),
      cellPadding: const pw.EdgeInsets.symmetric(vertical: 3.5, horizontal: 4),
      headerPadding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      cellAlignment: pw.Alignment.center,
      headerAlignment: pw.Alignment.center,
      border: pw.TableBorder.all(
        color: PdfColor.fromInt(0xFFCBD5E1),
        width: 0.5,
      ),
      columnWidths: {
        0: const pw.FixedColumnWidth(24),
        1: const pw.FlexColumnWidth(2.6),
        2: const pw.FlexColumnWidth(1.4),
        3: const pw.FlexColumnWidth(1.3),
        4: const pw.FlexColumnWidth(1.3),
        5: const pw.FlexColumnWidth(1.3),
        6: const pw.FlexColumnWidth(1.4),
        7: const pw.FlexColumnWidth(1.1),
      },
      headers: [
        AppHelper.translate('col_no'),
        AppHelper.translate("classes_label"),
        AppHelper.translate("total_participants"),
        AppHelper.translate("average_score"),
        AppHelper.translate("highest_score"),
        AppHelper.translate("lowest_score"),
        AppHelper.translate("pass_rate_label"),
        AppHelper.translate("predikat_label"),
      ],
      data: List<List<dynamic>>.generate(classStats.length, (idx) {
        final cs = classStats[idx];
        return [
          '${idx + 1}',
          pw.Align(
            alignment: pw.Alignment.centerLeft,
            child: pw.Text(
              cs.classroom.name ?? '-',
              style: const pw.TextStyle(fontSize: 7),
            ),
          ),
          '${cs.students.length} ${AppHelper.translate("students")}',
          cs.classAverage.toStringAsFixed(1),
          cs.highestAverage.toStringAsFixed(1),
          cs.lowestAverage.toStringAsFixed(1),
          '${cs.passRate.toStringAsFixed(1)}%',
          _scorePredikat(cs.classAverage),
        ];
      }),
    );
  }

  pw.Widget _buildPdfClassMatrixKpiRow(_ClassReportStat cs) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: const pw.BoxDecoration(
        color: PdfColor.fromInt(0xFF1E1B4B),
        borderRadius: pw.BorderRadius.vertical(
          top: pw.Radius.circular(4),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            '${AppHelper.translate("class_matrix_leger").toUpperCase()}: ${(cs.classroom.name ?? "-").toUpperCase()}',
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.Text(
            '${AppHelper.translate("total_students")}: ${cs.students.length} | ${AppHelper.translate("average")}: ${cs.classAverage.toStringAsFixed(1)} | ${AppHelper.translate("pass_rate")}: ${cs.passRate.toStringAsFixed(1)}%',
            style: pw.TextStyle(
              fontSize: 7.2,
              color: PdfColor.fromInt(0xFFCBD5E1),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfClassMatrixTable({
    required _ClassReportStat cs,
    required bool includeRanking,
  }) {
    final exams = cs.exams;
    final headers = <String>[
      AppHelper.translate('col_no'),
      AppHelper.translate("student_name_label"),
      ...exams.map((e) {
        final code = (e.code ?? '').trim();
        final subText = code.isNotEmpty ? code : getSubjectName(e.subjectId);
        return '${e.title}\n($subText)';
      }),
      'Avg',
      if (includeRanking) 'Rank',
      if (includeRanking) 'Pred',
    ];

    final Map<int, pw.TableColumnWidth> colWidths = {
      0: const pw.FixedColumnWidth(22),
      1: const pw.FlexColumnWidth(2.8),
    };
    for (int i = 0; i < exams.length; i++) {
      colWidths[2 + i] = const pw.FlexColumnWidth(1.2);
    }
    int tailIdx = 2 + exams.length;
    colWidths[tailIdx++] = const pw.FixedColumnWidth(34);
    if (includeRanking) {
      colWidths[tailIdx++] = const pw.FixedColumnWidth(28);
      colWidths[tailIdx++] = const pw.FixedColumnWidth(28);
    }

    return pw.TableHelper.fromTextArray(
      columnWidths: colWidths,
      headerStyle: pw.TextStyle(
        fontWeight: pw.FontWeight.bold,
        fontSize: 6.8,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(
        color: PdfColor.fromInt(0xFF312E81),
      ),
      cellStyle: const pw.TextStyle(fontSize: 6.8),
      cellPadding: const pw.EdgeInsets.symmetric(
        vertical: 3.0,
        horizontal: 3.5,
      ),
      headerPadding: const pw.EdgeInsets.symmetric(
        vertical: 4.0,
        horizontal: 3.5,
      ),
      cellAlignment: pw.Alignment.center,
      headerAlignment: pw.Alignment.center,
      border: pw.TableBorder.all(
        color: PdfColor.fromInt(0xFFE2E8F0),
        width: 0.5,
      ),
      headers: headers,
      data: List<List<dynamic>>.generate(cs.students.length, (idx) {
        final student = cs.students[idx];
        final sid = student.id ?? '';
        final avg = cs.studentAverages[sid] ?? 0.0;
        final rank = cs.studentRanks[sid] ?? (idx + 1);
        final taken = cs.studentTakenCounts[sid] ?? 0;
        final pred = taken > 0 ? _scorePredikat(avg) : '-';

        return [
          '${idx + 1}',
          pw.Align(
            alignment: pw.Alignment.centerLeft,
            child: pw.Text(
              student.name ?? '-',
              style: const pw.TextStyle(fontSize: 6.8),
              maxLines: 1,
            ),
          ),
          ...exams.map((ex) {
            final r = cs.studentExamResults[sid]?[ex.id];
            if (r == null) {
              return pw.Text(
                '-',
                style: pw.TextStyle(
                  fontSize: 6.8,
                  color: PdfColor.fromInt(0xFFEF4444),
                  fontWeight: pw.FontWeight.bold,
                ),
              );
            }
            return r.markPercentage.toStringAsFixed(1);
          }),
          pw.Text(
            avg.toStringAsFixed(1),
            style: pw.TextStyle(
              fontSize: 6.8,
              fontWeight: pw.FontWeight.bold,
              color: avg >= 75 ? PdfColor.fromInt(0xFF10B981) : PdfColor.fromInt(0xFFEF4444),
            ),
          ),
          if (includeRanking) '#$rank',
          if (includeRanking) pred,
        ];
      }),
    );
  }

  pw.Widget _buildPdfPerExamSummaryRow({
    required int participantCount,
    required int totalStudents,
    required double avgScore,
    required double highScore,
    required double lowScore,
    required double passRate,
    required double kkm,
    required int totalViolations,
  }) {
    final double partPct = totalStudents > 0 ? (participantCount / totalStudents) * 100.0 : 0.0;

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromInt(0xFFF8FAFC),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        border: pw.Border.all(
          color: PdfColor.fromInt(0xFFCBD5E1),
          width: 0.5,
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _buildMiniExamStatItem(
            AppHelper.translate("exam_participation"),
            '$participantCount/$totalStudents (${partPct.toStringAsFixed(0)}%)',
            PdfColor.fromInt(0xFF4F46E5),
          ),
          _buildMiniExamStatItem(
            AppHelper.translate("average_score"),
            avgScore.toStringAsFixed(1),
            PdfColor.fromInt(0xFF059669),
          ),
          _buildMiniExamStatItem(
            AppHelper.translate("highest_lowest_short"),
            '${highScore.toStringAsFixed(1)} / ${lowScore.toStringAsFixed(1)}',
            PdfColor.fromInt(0xFF0284C7),
          ),
          _buildMiniExamStatItem(
            '${AppHelper.translate("passed_kkm")} (${kkm.toStringAsFixed(0)})',
            '${passRate.toStringAsFixed(1)}%',
            PdfColor.fromInt(0xFF10B981),
          ),
          _buildMiniExamStatItem(
            AppHelper.translate("violations"),
            '$totalViolations',
            totalViolations > 0 ? PdfColor.fromInt(0xFFEF4444) : PdfColor.fromInt(0xFF64748B),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildMiniExamStatItem(
    String label,
    String value,
    PdfColor color,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 6.2,
            color: PdfColor.fromInt(0xFF64748B),
          ),
        ),
        pw.SizedBox(height: 1),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildPdfPerExamStudentTable({
    required List<UserModel> students,
    required Map<String, ExamResultModel> examMap,
    required double kkm,
  }) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(
        fontWeight: pw.FontWeight.bold,
        fontSize: 7,
        color: PdfColors.white,
      ),
      cellPadding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 3.5),
      headerPadding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 3.5),
      headerDecoration: const pw.BoxDecoration(
        color: PdfColor.fromInt(0xFF1E1B4B),
      ),
      cellStyle: const pw.TextStyle(fontSize: 6.8),
      cellAlignment: pw.Alignment.center,
      headerAlignment: pw.Alignment.center,
      border: pw.TableBorder.all(
        color: PdfColor.fromInt(0xFFE2E8F0),
        width: 0.5,
      ),
      columnWidths: {
        0: const pw.FixedColumnWidth(20),
        1: const pw.FlexColumnWidth(3.0),
        2: const pw.FlexColumnWidth(1.2),
        3: const pw.FlexColumnWidth(1.0),
        4: const pw.FlexColumnWidth(1.0),
        5: const pw.FlexColumnWidth(0.9),
        6: const pw.FlexColumnWidth(0.9),
        7: const pw.FlexColumnWidth(0.9),
        8: const pw.FlexColumnWidth(0.9),
      },
      headers: [
        AppHelper.translate('col_no'),
        AppHelper.translate('col_student_name'),
        AppHelper.translate('col_status'),
        AppHelper.translate('violations'),
        AppHelper.translate('col_answered'),
        AppHelper.translate('col_start_time'),
        AppHelper.translate('col_finish_time'),
        AppHelper.translate('duration'),
        AppHelper.translate('score'),
      ],
      data: List<List<dynamic>>.generate(students.length, (index) {
        final student = students[index];
        final resultData = examMap[student.id ?? ''];

        if (resultData == null) {
          return [
            '${index + 1}',
            pw.Align(
              alignment: pw.Alignment.centerLeft,
              child: pw.Text(
                student.name ?? '-',
                style: const pw.TextStyle(fontSize: 6.8),
              ),
            ),
            pw.Text(
              AppHelper.translate("not_started_yet"),
              style: pw.TextStyle(
                fontSize: 5.5,
                color: PdfColor.fromInt(0xFFEF4444),
                fontWeight: pw.FontWeight.bold,
              ),
              textAlign: pw.TextAlign.center,
            ),
            '-',
            '-',
            '-',
            '-',
            '-',
            '-',
          ];
        }

        final String statusText = resultData.status.name.replaceAll('_', ' ').toUpperCase();
        final int suspicious = resultData.suspiciousAttempts + resultData.aiSuspiciousAttempts;
        final String answered = '${resultData.answeredCount}/${resultData.totalQuestionsCount}';
        final double score = resultData.markPercentage;
        final String mark = score.toStringAsFixed(1);

        String startTime = '-';
        if (resultData.startAt != null) {
          startTime = DateFormat('HH:mm').format(resultData.startAt!.toDate());
        }

        String finishTime = '-';
        if (resultData.finishAt != null) {
          finishTime = DateFormat('HH:mm').format(resultData.finishAt!.toDate());
        }

        final String duration = "${(resultData.timeSpentSeconds / 60).toStringAsFixed(0)} m";

        return [
          '${index + 1}',
          pw.Align(
            alignment: pw.Alignment.centerLeft,
            child: pw.Text(
              student.name ?? '-',
              style: const pw.TextStyle(fontSize: 6.8),
            ),
          ),
          pw.Text(
            statusText,
            style: pw.TextStyle(
              fontSize: 5.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF334155),
            ),
            textAlign: pw.TextAlign.center,
          ),
          '$suspicious',
          answered,
          startTime,
          finishTime,
          duration,
          pw.Text(
            mark,
            style: pw.TextStyle(
              fontSize: 7,
              fontWeight: pw.FontWeight.bold,
              color: score >= kkm ? PdfColor.fromInt(0xFF10B981) : PdfColor.fromInt(0xFFEF4444),
            ),
          ),
        ];
      }),
    );
  }

  // ==========================================
  // FILTERING & STATUS LOGIC
  // ==========================================

  void selectSubjectFilter(String subjectNameFilter) {
    selectedSubjectFilter.value = subjectNameFilter;
    applyFilters();
  }

  void setSearchQuery(String query) {
    searchQuery.value = query;
    applyFilters();
  }

  DateTime? getExamEarliestStart(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    DateTime? earliest;
    for (final cId in relevantClasses) {
      final sched = exam.classSchedules[cId];
      if (sched != null) {
        if (earliest == null || sched.start.isBefore(earliest)) {
          earliest = sched.start;
        }
      }
    }
    return earliest ?? event.value?.startDate;
  }

  DateTime? getExamLatestEnd(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    DateTime? latest;
    for (final cId in relevantClasses) {
      final sched = exam.classSchedules[cId];
      if (sched != null) {
        if (latest == null || sched.end.isAfter(latest)) {
          latest = sched.end;
        }
      }
    }
    return latest ?? event.value?.endDate;
  }

  String getExamRelativeTimeText(OnlineExamModel exam) {
    final now = DateTime.now();
    final st = determineExamStatus(exam);
    if (st == ExamStatus.active) {
      final end = getExamLatestEnd(exam);
      if (end == null) return AppHelper.translate("status_ongoing");
      final diff = end.difference(now);
      if (diff.inDays > 0) {
        return '${diff.inDays}d ${diff.inHours % 24}h ${AppHelper.translate("remaining")}';
      } else if (diff.inHours > 0) {
        return '${diff.inHours}h ${diff.inMinutes % 60}m ${AppHelper.translate("remaining")}';
      } else {
        return '${diff.inMinutes.clamp(1, 59)}m ${AppHelper.translate("remaining")}';
      }
    } else if (st == ExamStatus.upcoming) {
      final start = getExamEarliestStart(exam);
      if (start == null) return AppHelper.translate("status_upcoming");
      final diff = start.difference(now);
      if (diff.inDays > 0) {
        return '${AppHelper.translate("starts_in")} ${diff.inDays}d ${diff.inHours % 24}h';
      } else if (diff.inHours > 0) {
        return '${AppHelper.translate("starts_in")} ${diff.inHours}h ${diff.inMinutes % 60}m';
      } else {
        return '${AppHelper.translate("starts_in")} ${diff.inMinutes.clamp(1, 59)}m';
      }
    } else {
      return AppHelper.translate("status_finished");
    }
  }

  ExamResultModel? getStudentResultForExam(String examId) {
    return studentExamResultsMap[examId];
  }

  Future<void> _fetchStudentExamResults(
    String studentId,
    List<OnlineExamModel> exams,
  ) async {
    try {
      final snap = await dbRefs.examResultsRef.where('studentId', isEqualTo: studentId).get();
      final validExamIds = exams.map((e) => e.id).toSet();
      final Map<String, ExamResultModel> resultMap = {};

      for (final doc in snap.docs) {
        final res = ExamResultModel.fromFirestore(doc);
        if (!validExamIds.contains(res.examId)) continue;
        final existing = resultMap[res.examId];
        if (existing == null) {
          resultMap[res.examId] = res;
        } else {
          // Prefer active working/paused attempt or higher score attempt
          final isResActive = res.status == ExamResultStatus.working || res.status == ExamResultStatus.paused;
          final isExistingActive = existing.status == ExamResultStatus.working || existing.status == ExamResultStatus.paused;
          if (isResActive && !isExistingActive) {
            resultMap[res.examId] = res;
          } else if (!isExistingActive && res.markPercentage >= existing.markPercentage) {
            resultMap[res.examId] = res;
          }
        }
      }
      studentExamResultsMap.assignAll(resultMap);
    } catch (e) {
      debugPrint("Error fetching student exam results for event: $e");
    }
  }

  void applyFilters() {
    List<OnlineExamModel> filtered = List<OnlineExamModel>.from(_allExams);

    if (selectedSubjectFilter.value != allSubjectsKey) {
      filtered = filtered
          .where(
            (e) => getSubjectName(e.subjectId) == selectedSubjectFilter.value,
          )
          .toList();
    }

    final q = searchQuery.value.trim().toLowerCase();
    if (q.isNotEmpty) {
      filtered = filtered.where((e) {
        final titleMatch = e.title.toLowerCase().contains(q);
        final subjMatch = getSubjectName(e.subjectId).toLowerCase().contains(q);
        final codeMatch = (e.code ?? '').toLowerCase().contains(q);
        final classMatch = getClassNames(getRelevantClassIds(e)).toLowerCase().contains(q);
        return titleMatch || subjMatch || codeMatch || classMatch;
      }).toList();
    }

    final List<OnlineExamModel> nextActive = [];
    final List<OnlineExamModel> nextUpcoming = [];
    final List<OnlineExamModel> nextCompleted = [];

    for (var exam in filtered) {
      final status = determineExamStatus(exam);
      if (status == ExamStatus.active) {
        nextActive.add(exam);
      } else if (status == ExamStatus.upcoming) {
        nextUpcoming.add(exam);
      } else {
        nextCompleted.add(exam);
      }
    }

    // Sort active by earliest end time (most urgent first), upcoming by earliest start time, completed by latest end time
    nextActive.sort((a, b) {
      final ea = getExamLatestEnd(a) ?? DateTime.now();
      final eb = getExamLatestEnd(b) ?? DateTime.now();
      final cmp = ea.compareTo(eb);
      return cmp != 0 ? cmp : a.title.compareTo(b.title);
    });

    nextUpcoming.sort((a, b) {
      final sa = getExamEarliestStart(a) ?? DateTime.now();
      final sb = getExamEarliestStart(b) ?? DateTime.now();
      final cmp = sa.compareTo(sb);
      return cmp != 0 ? cmp : a.title.compareTo(b.title);
    });

    nextCompleted.sort((a, b) {
      final ea = getExamLatestEnd(a) ?? DateTime.now();
      final eb = getExamLatestEnd(b) ?? DateTime.now();
      final cmp = eb.compareTo(ea);
      return cmp != 0 ? cmp : a.title.compareTo(b.title);
    });

    activeExams.assignAll(nextActive);
    upcomingExams.assignAll(nextUpcoming);
    completedExams.assignAll(nextCompleted);
    filteredAllExams.assignAll(<OnlineExamModel>[
      ...nextActive,
      ...nextUpcoming,
      ...nextCompleted,
    ]);

    if (!_initialDeckAutoSelected && _allExams.isNotEmpty) {
      _initialDeckAutoSelected = true;
      if (nextActive.isNotEmpty) {
        currentStatusDeckIndex.value = 0;
      } else if (nextUpcoming.isNotEmpty) {
        currentStatusDeckIndex.value = 1;
      } else if (nextCompleted.isNotEmpty) {
        currentStatusDeckIndex.value = 2;
      }
    }

    for (int sIdx = 0; sIdx < 3; sIdx++) {
      final list = getExamsForStatusDeck(sIdx);
      final cur = activeExamIndexByStatus[sIdx] ?? 0;
      if (list.isEmpty || cur >= list.length) {
        activeExamIndexByStatus[sIdx] = 0;
      }
    }
    activeExamIndexByStatus.refresh();
  }

  // ==========================================
  // 3D CARD-STACK SWIPE & EXAM STATUS HELPERS
  // ==========================================

  List<OnlineExamModel> getExamsForStatusDeck(int deckIndex) {
    switch (deckIndex) {
      case 0:
        return activeExams;
      case 1:
        return upcomingExams;
      case 2:
        return completedExams;
      default:
        return activeExams;
    }
  }

  ExamStatus getExamStatusForDeck(int deckIndex) {
    switch (deckIndex) {
      case 0:
        return ExamStatus.active;
      case 1:
        return ExamStatus.upcoming;
      case 2:
        return ExamStatus.completed;
      default:
        return ExamStatus.active;
    }
  }

  void setStatusDeckIndex(int index) {
    final wrapped = (index % 3 + 3) % 3;
    currentStatusDeckIndex.value = wrapped;
  }

  void nextStatusDeck() {
    setStatusDeckIndex(currentStatusDeckIndex.value + 1);
  }

  void prevStatusDeck() {
    setStatusDeckIndex(currentStatusDeckIndex.value - 1);
  }

  int getActiveExamIndex(int deckIdx, int maxLen) {
    if (maxLen <= 0) return 0;
    final cur = activeExamIndexByStatus[deckIdx] ?? 0;
    return cur.clamp(0, maxLen - 1);
  }

  void setActiveExamIndex(int deckIdx, int examIdx, int maxLen) {
    if (maxLen <= 0) return;
    final wrapped = (examIdx % maxLen + maxLen) % maxLen;
    activeExamIndexByStatus[deckIdx] = wrapped;
    activeExamIndexByStatus.refresh();
  }

  double get eventCompletionProgress {
    final total = _allExams.length;
    if (total == 0) return 0.0;
    final doneOrActive = completedExams.length + (activeExams.length * 0.5);
    return (doneOrActive / total).clamp(0.0, 1.0);
  }

  OnlineExamModel? get priorityRecommendedExam {
    if (activeExams.isNotEmpty) return activeExams.first;
    if (upcomingExams.isNotEmpty) return upcomingExams.first;
    if (completedExams.isNotEmpty) return completedExams.first;
    return null;
  }

  String getExamStatusBadgeText(OnlineExamModel exam) {
    final st = determineExamStatus(exam);
    switch (st) {
      case ExamStatus.active:
        return AppHelper.translate("status_ongoing");
      case ExamStatus.upcoming:
        return AppHelper.translate("status_upcoming");
      case ExamStatus.completed:
        return AppHelper.translate("status_finished");
    }
  }

  ExamStatus determineExamStatus(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    final now = DateTime.now();
    bool hasActive = false;
    bool hasUpcoming = false;

    for (var classId in relevantClasses) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (now.isAfter(schedule.start) && now.isBefore(schedule.end)) {
          hasActive = true;
        } else if (now.isBefore(schedule.start)) {
          hasUpcoming = true;
        }
      }
    }

    if (hasActive) return ExamStatus.active;
    if (hasUpcoming) return ExamStatus.upcoming;

    if (relevantClasses.isEmpty || exam.classSchedules.isEmpty) {
      final eventStart = event.value?.startDate ?? now;
      final eventEnd = event.value?.endDate ?? now;
      if (now.isAfter(eventStart) && now.isBefore(eventEnd)) {
        return ExamStatus.active;
      }
      if (now.isBefore(eventStart)) return ExamStatus.upcoming;
    }

    return ExamStatus.completed;
  }

  // ==========================================
  // EXISTING HELPERS
  // ==========================================

  List<String> getRelevantClassIds(OnlineExamModel exam) {
    final userId = userController.userData.value?.id ?? '';
    final role = (userController.userData.value?.role ?? '').toLowerCase();

    if (role == 'admin' || role == 'principal' || role == 'headmaster' || role == 'kepala_sekolah') {
      return exam.assignedClassIds;
    }

    if (role == 'student') {
      return exam.assignedClassIds.where((id) => studentClassIds.contains(id)).toList();
    }

    if (role == 'teacher') {
      List<String> monitoredClasses = [];
      bool isSpecificClassRole = false;

      for (var classId in exam.assignedClassIds) {
        bool inTeacher = exam.classTeachers[classId]?.contains(userId) ?? false;
        bool inProctor = exam.classProctors[classId]?.contains(userId) ?? false;
        bool inPengawas = exam.classPengawas[classId]?.contains(userId) ?? false;

        if (inTeacher || inProctor || inPengawas) {
          monitoredClasses.add(classId);
          isSpecificClassRole = true;
        }
      }

      if (!isSpecificClassRole && (exam.teacherIds.contains(userId) || exam.proctorIds.contains(userId) || exam.pengawasIds.contains(userId))) {
        return exam.assignedClassIds;
      }

      return monitoredClasses;
    }
    return [];
  }

  Future<void> _fetchModels(List<OnlineExamModel> exams) async {
    final subjectIds = exams.map((e) => e.subjectId).toSet().toList();
    final allClassIds = exams.expand((e) => e.assignedClassIds).toSet().toList();

    for (var i = 0; i < subjectIds.length; i += 10) {
      final chunk = subjectIds.skip(i).take(10).toList();
      if (chunk.isEmpty) continue;
      final snap = await dbRefs.subjectRef.where(FieldPath.documentId, whereIn: chunk).get();
      for (var doc in snap.docs) {
        subjectsMap[doc.id] = SubjectModel.fromFirestore(doc);
      }
    }
    for (var i = 0; i < allClassIds.length; i += 10) {
      final chunk = allClassIds.skip(i).take(10).toList();
      if (chunk.isEmpty) continue;
      final snap = await dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
      for (var doc in snap.docs) {
        classroomsMap[doc.id] = ClassroomModel.fromFirestore(doc);
      }
    }
  }

  String getSubjectName(String subjectId) => subjectsMap[subjectId]?.name ?? subjectId;

  String getClassNames(List<String> classIds) {
    if (classIds.isEmpty) return AppHelper.translate("not_allocated");
    List<String> classNames = classIds.map((id) => classroomsMap[id]?.name ?? AppHelper.translate("class_label")).toList();
    classNames.sort((a, b) => a.compareTo(b));
    return classNames.join(', ');
  }
}
