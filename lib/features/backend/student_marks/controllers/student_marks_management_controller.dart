// student_marks_management_controller.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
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
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AssessmentChartPoint {
  final StudentMarksModel mark;
  final String shortLabel;
  final double avgPercent;
  final double highPercent;
  final double lowPercent;
  final double avgRaw;
  final double highRaw;
  final double lowRaw;
  final int gradedCount;

  AssessmentChartPoint({
    required this.mark,
    required this.shortLabel,
    required this.avgPercent,
    required this.highPercent,
    required this.lowPercent,
    required this.avgRaw,
    required this.highRaw,
    required this.lowRaw,
    required this.gradedCount,
  });
}

class StudentComputedSummary {
  final UserModel student;
  final double totalWeightedScore;
  final double totalWeightAttempted;
  final double averagePercent;
  final int gradedCount;
  final int totalAssessments;
  final List<double> trendPoints;

  StudentComputedSummary({
    required this.student,
    required this.totalWeightedScore,
    required this.totalWeightAttempted,
    required this.averagePercent,
    required this.gradedCount,
    required this.totalAssessments,
    required this.trendPoints,
  });
}

class StudentMarksManagementController extends GetxController {
  final firestoreRefs = FirestoreReferences.instance;
  final instCtrl = Get.find<InstitutionSettingController>();
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  bool get isAdminOrPrincipal {
    final role = user.value?.role ?? '';
    return role == 'admin' || role == 'principal';
  }

  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final isExporting = RxBool(false);

  // Filters
  final selectedDateRange = Rxn<drp.DateRange>();
  final selectedClassroom = Rxn<ClassroomModel>();
  final selectedSubject = Rxn<SubjectModel>();

  // Interactive UI State
  final selectedChartTab = 0.obs; // 0 = Distribusi Predikat (Donut), 1 = Perbandingan Penilaian (Bar)
  final touchedPieIndex = (-1).obs;
  final studentSearchQuery = ''.obs;
  final studentFilterMode = 'all'.obs; // 'all' | 'safe' (>=80) | 'warning' (60-79) | 'critical' (<60) | 'incomplete'
  final studentSortMode = 'name'.obs; // 'name' | 'highest' | 'lowest'

  // Data
  final listData = RxList<StudentMarksModel>([]);
  final listClassroom = RxList<ClassroomModel>([]);
  final listSubject = RxList<SubjectModel>([]);
  final listStudent = RxList<UserModel>([]);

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
      selectedDateRange.value = null;

      if (isAdminOrPrincipal) {
        listClassroom.value = await AcademyService.getClassroom();
      } else if (user.value?.role == 'teacher') {
        final classes = await AcademyService.getTeacherClassroom(user.value!.id!);
        final seen = <String>{};
        listClassroom.value = classes.where((c) => seen.add(c.id ?? '')).toList();
      }
      listClassroom.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      // Auto-select first classroom so user doesn't land on an empty screen
      if (selectedClassroom.value == null && listClassroom.isNotEmpty) {
        selectedClassroom.value = listClassroom.first;
      }

      if (selectedClassroom.value != null) {
        // Fetch subjects/assignments and students in parallel
        await Future.wait([
          fetchSubjectsAndAssignments(),
          getStudents(),
        ]);

        if (selectedSubject.value == null && listSubject.isNotEmpty) {
          selectedSubject.value = listSubject.first;
        }

        if (selectedSubject.value != null) {
          await fetchData();
        }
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
      final String? teacherId = isAdminOrPrincipal ? null : user.value?.id;
      final runningYear = instCtrl.schoolSetting.value?.runningYear ?? '';

      Query query = firestoreRefs.teachingAssignmentRef;
      if (teacherId != null && teacherId.isNotEmpty) {
        query = query.where('teacher_id', isEqualTo: teacherId);
      }
      query = query.where('classroom_id', isEqualTo: selectedClassroom.value!.id);
      query = query.where('running_year', isEqualTo: runningYear);

      final QuerySnapshot snapshot = await query.get();

      teachingAssignments.assignAll(
        snapshot.docs.map<TeachingAssignmentModel>((document) => TeachingAssignmentModel.fromFirestore(document)),
      );

      if (teachingAssignments.isNotEmpty) {
        final subjectIds = teachingAssignments.map((e) => e.subjectId).toSet().toList();
        final fetchedSubjects = await AcademyService.getSubjectByListId(subjectIds);
        fetchedSubjects.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
        listSubject.assignAll(fetchedSubjects);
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
      final fetched = await UserService.getStudentByClass(selectedClassroom.value!.id!);
      fetched.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      listStudent.assignAll(fetched);
    } catch (e) {
      debugPrint("Error fetching students: $e");
    }
  }

  Future<void> fetchData() async {
    if (selectedClassroom.value == null || selectedSubject.value == null) {
      listData.clear();
      return;
    }

    isLoading.value = true;
    try {
      final runningYear = instCtrl.schoolSetting.value?.runningYear ?? '';

      Query query = marksRef.where('classroom_id', isEqualTo: selectedClassroom.value!.id).where('subject_id', isEqualTo: selectedSubject.value!.id).where('running_year', isEqualTo: runningYear);

      if (selectedDateRange.value != null) {
        final start = DateUtils.dateOnly(selectedDateRange.value!.start);
        final end = DateUtils.dateOnly(selectedDateRange.value!.end).add(const Duration(days: 1));
        query = query.where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(start)).where('date_time', isLessThan: Timestamp.fromDate(end));
      }

      if (user.value?.role == 'teacher') {
        query = query.where('teacher_id', isEqualTo: user.value?.id);
      }

      final QuerySnapshot snapshot = await query.get();
      final List<StudentMarksModel> marks = snapshot.docs.map((doc) => StudentMarksModel.fromFirestore(doc)).toList();

      marks.sort((a, b) => (a.dateTime ?? Timestamp.now()).compareTo(b.dateTime ?? Timestamp.now()));

      listData.assignAll(marks);
    } catch (e) {
      debugPrint('Error fetching marks: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Instant optimistic single-score update without full screen reload
  Future<bool> updateSingleStudentScore({
    required StudentMarksModel mark,
    required String studentId,
    required double? score,
    required String note,
  }) async {
    try {
      final Map<String, dynamic> updatedMarksData = Map<String, dynamic>.from(mark.marksData ?? {});
      updatedMarksData[studentId] = {
        'score': score,
        'note': note.trim(),
      };

      await marksRef.doc(mark.id).update({'marks_data': updatedMarksData});

      // Update local state immediately using a new immutable StudentMarksModel instance
      final idx = listData.indexWhere((m) => m.id == mark.id);
      if (idx != -1) {
        final existing = listData[idx];
        listData[idx] = StudentMarksModel(
          id: existing.id,
          title: existing.title,
          description: existing.description,
          teacherId: existing.teacherId,
          subjectId: existing.subjectId,
          classroomId: existing.classroomId,
          markType: existing.markType,
          weight: existing.weight,
          maxScore: existing.maxScore,
          marksData: updatedMarksData,
          dateTime: existing.dateTime,
          runningYear: existing.runningYear,
          createdAt: existing.createdAt,
        );
        listData.refresh();
      }
      return true;
    } catch (e) {
      debugPrint('Error updating single score: $e');
      return false;
    }
  }

  Future<void> deleteMark(BuildContext context, String markId) async {
    final mark = listData.firstWhereOrNull((m) => m.id == markId);
    if (mark == null) return;

    if (!isAdminOrPrincipal && user.value?.id != mark.teacherId) {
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

  // ===========================================================================
  // COMPUTED ANALYTICS, DISTRIBUTIONS & FILTERS
  // ===========================================================================

  StudentComputedSummary computeStudentSummary(UserModel student) {
    double totalWeightedScore = 0.0;
    double totalWeightAttempted = 0.0;
    int gradedCount = 0;
    final List<double> trendPoints = [];

    for (final mark in listData) {
      final raw = mark.marksData?[student.id]?['score'];
      if (raw != null) {
        final double s = (raw as num).toDouble();
        final double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
        totalWeightedScore += (s / max) * mark.weight;
        totalWeightAttempted += mark.weight;
        gradedCount++;
      }
      if (totalWeightAttempted > 0) {
        trendPoints.add((totalWeightedScore / totalWeightAttempted) * 100.0);
      }
    }

    final double avgPercent = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100.0 : 0.0;

    return StudentComputedSummary(
      student: student,
      totalWeightedScore: totalWeightedScore,
      totalWeightAttempted: totalWeightAttempted,
      averagePercent: avgPercent,
      gradedCount: gradedCount,
      totalAssessments: listData.length,
      trendPoints: trendPoints,
    );
  }

  List<StudentComputedSummary> get filteredStudentSummaries {
    final q = studentSearchQuery.value.trim().toLowerCase();
    final filter = studentFilterMode.value;
    final sort = studentSortMode.value;

    final allSummaries = listStudent.map(computeStudentSummary).toList();

    final filtered = allSummaries.where((item) {
      if (q.isNotEmpty && !(item.student.name ?? '').toLowerCase().contains(q)) {
        return false;
      }
      if (filter == 'safe') {
        return item.totalWeightAttempted > 0 && item.averagePercent >= 80.0;
      }
      if (filter == 'warning') {
        return item.totalWeightAttempted > 0 && item.averagePercent >= 60.0 && item.averagePercent < 80.0;
      }
      if (filter == 'critical') {
        return item.totalWeightAttempted > 0 && item.averagePercent < 60.0;
      }
      if (filter == 'incomplete') {
        return item.gradedCount < item.totalAssessments;
      }
      return true;
    }).toList();

    if (sort == 'highest') {
      filtered.sort((a, b) => b.averagePercent.compareTo(a.averagePercent));
    } else if (sort == 'lowest') {
      filtered.sort((a, b) => a.averagePercent.compareTo(b.averagePercent));
    } else {
      filtered.sort(
        (a, b) => (a.student.name ?? '').toLowerCase().compareTo((b.student.name ?? '').toLowerCase()),
      );
    }

    return filtered;
  }

  List<AssessmentChartPoint> get assessmentChartPoints {
    return listData.map((mark) {
      final double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
      final double avgRaw = getAverageScore(mark);
      final double hiRaw = getHighestScore(mark);
      final double loRaw = getLowestScore(mark);
      int count = 0;
      for (final s in listStudent) {
        if (mark.marksData?[s.id]?['score'] != null) count++;
      }

      final String rawTitle = (mark.title ?? 'Penilaian').trim();
      final String shortLabel = rawTitle.length > 10 ? '${rawTitle.substring(0, 9)}…' : rawTitle;

      return AssessmentChartPoint(
        mark: mark,
        shortLabel: shortLabel,
        avgPercent: ((avgRaw / max) * 100.0).clamp(0.0, 100.0),
        highPercent: ((hiRaw / max) * 100.0).clamp(0.0, 100.0),
        lowPercent: ((loRaw / max) * 100.0).clamp(0.0, 100.0),
        avgRaw: avgRaw,
        highRaw: hiRaw,
        lowRaw: loRaw,
        gradedCount: count,
      );
    }).toList();
  }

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
        final double score = (studentMark['score'] as num).toDouble();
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
        final double score = (studentMark['score'] as num).toDouble();
        if (score < lowest) lowest = score;
        found = true;
      }
    }
    return found ? lowest : 0.0;
  }

  // --- EXPORT TO EXCEL ---
  Future<void> exportToExcel(BuildContext context) async {
    if (isExporting.value) return;
    if (listData.isEmpty || listStudent.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('no_data_to_export') ?? 'No data to export');
      return;
    }

    isExporting.value = true;

    try {
      final excel = excel_package.Excel.createExcel();
      final String defaultSheet = excel.getDefaultSheet()!;
      excel.rename(defaultSheet, 'Marks Record');
      final excel_package.Sheet sheet = excel['Marks Record'];

      final softBorder = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString("#D3D3D3"),
      );
      final headerBorder = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString("#A9A9A9"),
      );

      final metaStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        fontSize: 12,
        verticalAlign: excel_package.VerticalAlign.Center,
      );
      final titleStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        fontSize: 18,
        bold: true,
        verticalAlign: excel_package.VerticalAlign.Center,
      );
      final tableHeaderStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString("#E0E0E0"),
        topBorder: headerBorder,
        bottomBorder: headerBorder,
        leftBorder: headerBorder,
        rightBorder: headerBorder,
      );
      final dataStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        topBorder: softBorder,
        bottomBorder: softBorder,
        leftBorder: softBorder,
        rightBorder: softBorder,
      );

      final String subjectName = selectedSubject.value?.name ?? 'Unknown';
      final String className = selectedClassroom.value?.name ?? '-';
      final String generatedTime = DateFormat('dd MMM yyyy HH:mm').format(DateTime.now());

      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
        ..value = excel_package.TextCellValue('Rekap Nilai Siswa')
        ..cellStyle = titleStyle;
      sheet.setRowHeight(0, 30.0);
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1))
        ..value = excel_package.TextCellValue("Kelas: $className")
        ..cellStyle = metaStyle;
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2))
        ..value = excel_package.TextCellValue("Mata Pelajaran: $subjectName")
        ..cellStyle = metaStyle;
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3))
        ..value = excel_package.TextCellValue("Dicetak: $generatedTime")
        ..cellStyle = metaStyle;

      const int headerRowIndex = 5;
      final List<String> headers = ['No', 'Nama Siswa'];
      for (var mark in listData) {
        final String dateStr = mark.dateTime != null ? DateFormat('dd/MM').format(mark.dateTime!.toDate()) : '-';
        headers.add('${mark.title}\n$dateStr (Max: ${mark.maxScore.toInt()})');
      }
      headers.addAll(['Total Skor Terbobot', 'Rata-rata %']);

      sheet.setRowHeight(headerRowIndex, 40.0);
      for (var i = 0; i < headers.length; i++) {
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: headerRowIndex))
          ..value = excel_package.TextCellValue(headers[i])
          ..cellStyle = tableHeaderStyle;
      }

      int rowIndex = headerRowIndex + 1;
      for (int i = 0; i < listStudent.length; i++) {
        final UserModel student = listStudent[i];
        sheet.setRowHeight(rowIndex, 25.0);

        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex))
          ..value = excel_package.IntCellValue(i + 1)
          ..cellStyle = dataStyle;
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue(student.name ?? '')
          ..cellStyle = dataStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left);

        double totalWeightedScore = 0.0;
        double totalWeightAttempted = 0.0;
        int colIndex = 2;

        for (var mark in listData) {
          final score = mark.marksData?[student.id]?['score'];
          String cellVal = '-';

          if (score != null) {
            cellVal = score.toString();
            final double s = (score as num).toDouble();
            final double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
            final double w = mark.weight;
            totalWeightedScore += (s / max) * w;
            totalWeightAttempted += w;
          }

          sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex))
            ..value = excel_package.TextCellValue(cellVal)
            ..cellStyle = dataStyle;
          colIndex++;
        }

        final double averagePercent = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100 : 0.0;

        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue(
            totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-',
          )
          ..cellStyle = dataStyle;
        colIndex++;

        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue(
            totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-',
          )
          ..cellStyle = dataStyle;

        rowIndex++;
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        final String fileName = 'StudentMarks_${subjectName.replaceAll(" ", "_")}_${DateTime.now().millisecondsSinceEpoch}';
        final Uint8List uint8list = Uint8List.fromList(fileBytes);
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: fileName,
            bytes: uint8list,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        } else {
          await FileSaver.instance.saveAs(
            name: fileName,
            bytes: uint8list,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        }
        AppSnackbar.success(context, AppHelper.translate('save') ?? 'Exported Successfully');
      }
    } catch (e) {
      debugPrint("Export Error: $e");
      AppSnackbar.error(context, "Gagal export: $e");
    } finally {
      isExporting.value = false;
    }
  }

  // --- FILTERS AND NAVIGATION ---
  void onClassroomChanged(ClassroomModel? val) async {
    selectedClassroom.value = val;
    selectedSubject.value = null;
    listData.clear();

    // Run subject & student fetches in parallel
    await Future.wait([
      fetchSubjectsAndAssignments(),
      getStudents(),
    ]);

    if (listSubject.isNotEmpty) {
      selectedSubject.value = listSubject.first;
    }
    await fetchData();
  }

  void onSubjectChanged(SubjectModel? val) async {
    selectedSubject.value = val;
    await fetchData();
  }

  void navigateToForm(BuildContext context, {StudentMarksModel? mark}) async {
    if (selectedClassroom.value == null || selectedSubject.value == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('please_select_class_and_subject_first').toSentenceCase(),
      );
      return;
    }

    final String? actualTeacherId = teachingAssignments.firstWhereOrNull((e) => e.subjectId == selectedSubject.value?.id)?.teacherId ?? mark?.teacherId ?? user.value?.id;

    if (actualTeacherId == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('teacher_assignment_not_found_for_this_subject').toSentenceCase(),
      );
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
