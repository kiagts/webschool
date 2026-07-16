// student_marks_management_controller.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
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
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class StudentMarksManagementController extends GetxController {
  final firestoreRefs = FirestoreReferences.instance;
  final instCtrl = Get.find<InstitutionSettingController>();
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final isExporting = RxBool(false); // Variabel state untuk tombol Export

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
      selectedDateRange.value = null;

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

      final softBorder = excel_package.Border(borderStyle: excel_package.BorderStyle.Thin, borderColorHex: excel_package.ExcelColor.fromHexString("#D3D3D3"));
      final headerBorder = excel_package.Border(borderStyle: excel_package.BorderStyle.Thin, borderColorHex: excel_package.ExcelColor.fromHexString("#A9A9A9"));

      final metaStyle = excel_package.CellStyle(fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri), fontSize: 12, verticalAlign: excel_package.VerticalAlign.Center);
      final titleStyle = excel_package.CellStyle(fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri), fontSize: 18, bold: true, verticalAlign: excel_package.VerticalAlign.Center);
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
      final dataStyle = excel_package.CellStyle(horizontalAlign: excel_package.HorizontalAlign.Center, verticalAlign: excel_package.VerticalAlign.Center, topBorder: softBorder, bottomBorder: softBorder, leftBorder: softBorder, rightBorder: softBorder);

      String subjectName = selectedSubject.value?.name ?? 'Unknown';
      String className = selectedClassroom.value?.name ?? '-';
      String generatedTime = DateFormat('dd MMM yyyy HH:mm').format(DateTime.now());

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

      int headerRowIndex = 5;
      List<String> headers = ['No', 'Nama Siswa'];
      for (var mark in listData) {
        String dateStr = mark.dateTime != null ? DateFormat('dd/MM').format(mark.dateTime!.toDate()) : '-';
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
        UserModel student = listStudent[i];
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
            double s = (score as num).toDouble();
            double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
            double w = mark.weight;
            totalWeightedScore += (s / max) * w;
            totalWeightAttempted += w;
          }

          sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex))
            ..value = excel_package.TextCellValue(cellVal)
            ..cellStyle = dataStyle;
          colIndex++;
        }

        double averagePercent = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100 : 0.0;

        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue(totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-')
          ..cellStyle = dataStyle;
        colIndex++;

        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue(totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-')
          ..cellStyle = dataStyle;

        rowIndex++;
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        String fileName = 'StudentMarks_${subjectName.replaceAll(" ", "_")}_${DateTime.now().millisecondsSinceEpoch}';
        Uint8List uint8list = Uint8List.fromList(fileBytes);
        if (kIsWeb) {
          await FileSaver.instance.saveFile(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        } else {
          await FileSaver.instance.saveAs(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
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
