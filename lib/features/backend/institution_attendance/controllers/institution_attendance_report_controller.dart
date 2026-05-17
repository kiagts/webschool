import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';

import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';

class StudentInstStats {
  int present = 0;
  int late = 0;
  int sick = 0;
  int permit = 0;
  int absent = 0;
  int totalSessions = 0;

  void increment(String finalStatus) {
    if (finalStatus == 'present')
      present++;
    else if (finalStatus == 'late')
      late++;
    else if (finalStatus == 'sick')
      sick++;
    else if (finalStatus == 'permit')
      permit++;
    else if (finalStatus == 'absent')
      absent++;

    if (finalStatus != 'none' && finalStatus.isNotEmpty) totalSessions++;
  }

  double get percent => totalSessions == 0 ? 0.0 : ((present + late) / totalSessions) * 100;
}

class InstitutionAttendanceReportController extends GetxController {
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  final firestoreRefs = FirestoreReferences.instance;
  final UserController userController = Get.find<UserController>();

  String? runningYear;

  // --- Reactive State ---
  final isLoading = false.obs;
  final isFetchingData = false.obs;
  final isExporting = false.obs;

  // Filters
  final selectedClassroom = Rxn<ClassroomModel>();
  final selectedDateRange = Rxn<drp.DateRange>();

  // Master Data
  final classrooms = <ClassroomModel>[].obs;
  // MENGGUNAKAN StudentAdmissionModel (Hemat Read & Tidak Perlu Join)
  final students = <StudentAdmissionModel>[].obs;

  // --- Processed Data ---
  final sessionHeaders = <InstitutionAttendanceRecapModel>[].obs;
  final studentAttendanceMap = <String, Map<String, AttendanceStudentDetail>>{}.obs;
  final studentStatsCache = <String, StudentInstStats>{}.obs;

  bool get isAdmin => userController.userData.value?.role == 'admin';

  @override
  void onInit() {
    super.onInit();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '';

    final now = DateTime.now();
    selectedDateRange.value = drp.DateRange(now.subtract(const Duration(days: 7)), now);

    _initializeData();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    await _fetchClassrooms();
    // Tarik semua siswa (Semua Kelas) di awal karena filter kelas opsional
    await _fetchStudents();
    await generateReport();
    isLoading.value = false;
  }

  Future<void> _fetchClassrooms() async {
    List<ClassroomModel> list = [];
    try {
      if (isAdmin) {
        list = await AcademyService.getClassroom();
      } else {
        final uid = userController.userData.value?.id;
        if (uid != null) {
          list = await AcademyService.getTeacherClassroom(uid);
        }
      }
      list.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classrooms.assignAll(list);
    } catch (e) {
      debugPrint("Error fetching classrooms: $e");
    }
  }

  Future<void> onClassroomChanged(ClassroomModel? val) async {
    selectedClassroom.value = val;
    isLoading.value = true;
    try {
      await _fetchStudents(classroomId: val?.id);
      await generateReport();
    } catch (e) {
      debugPrint("Error loading class data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // --- FETCH DARI ADMISSION (Super Cepat & Hemat Read) ---
  Future<void> _fetchStudents({String? classroomId}) async {
    try {
      Query query = firestoreRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active');

      // Filter by kelas jika dipilih, jika null maka ambil semua
      if (classroomId != null && classroomId.isNotEmpty) {
        query = query.where('classroom_id', isEqualTo: classroomId);
      }

      final snap = await query.get();
      final list = snap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((s) => s.userId != null && s.userId!.isNotEmpty).toList();

      list.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      students.assignAll(list);
    } catch (e) {
      debugPrint("Error fetching student admissions: $e");
    }
  }

  void setDateRange(drp.DateRange val) {
    selectedDateRange.value = val;
    generateReport();
  }

  Future<void> generateReport() async {
    final range = selectedDateRange.value;
    if (range == null) return; // classId dihapus dari kondisi karena opsional

    isFetchingData.value = true;

    sessionHeaders.clear();
    studentAttendanceMap.clear();
    studentStatsCache.clear();

    for (var s in students) {
      if (s.userId != null) studentStatsCache[s.userId!] = StudentInstStats();
    }

    try {
      QuerySnapshot snapshot = await firestoreRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(range.start)).where('date', isLessThanOrEqualTo: Timestamp.fromDate(range.end.add(const Duration(days: 1)))).get();

      List<InstitutionAttendanceRecapModel> tempHeaders = [];
      final tempAttendanceMap = <String, Map<String, AttendanceStudentDetail>>{};

      for (var doc in snapshot.docs) {
        final recap = InstitutionAttendanceRecapModel.fromFirestore(doc);
        tempHeaders.add(recap);

        recap.attendanceData.forEach((studentId, detail) {
          if (studentStatsCache.containsKey(studentId)) {
            tempAttendanceMap.putIfAbsent(studentId, () => {});
            tempAttendanceMap[studentId]![recap.id] = detail;
            studentStatsCache[studentId]!.increment(detail.finalStatus);
          }
        });
      }

      tempHeaders.sort((a, b) => a.date.compareTo(b.date));
      sessionHeaders.assignAll(tempHeaders);
      studentAttendanceMap.assignAll(tempAttendanceMap);
    } catch (e) {
      debugPrint("Error generating institution report: $e");
    } finally {
      isFetchingData.value = false;
    }
  }

  StudentInstStats getStudentStats(String studentId) {
    return studentStatsCache[studentId] ?? StudentInstStats();
  }

  Future<void> exportToExcel(BuildContext context) async {
    if (isExporting.value) return;

    if (students.isEmpty || sessionHeaders.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Tidak ada data untuk di-export.")));
      return;
    }

    isExporting.value = true;

    try {
      final excel = excel_package.Excel.createExcel();
      final String defaultSheet = excel.getDefaultSheet()!;
      excel.rename(defaultSheet, 'Laporan Institusi');
      final excel_package.Sheet sheet = excel['Laporan Institusi'];

      final softBorder = excel_package.Border(borderStyle: excel_package.BorderStyle.Thin, borderColorHex: excel_package.ExcelColor.fromHexString("#D3D3D3"));
      final headerBorder = excel_package.Border(borderStyle: excel_package.BorderStyle.Thin, borderColorHex: excel_package.ExcelColor.fromHexString("#A9A9A9"));

      final titleStyle = excel_package.CellStyle(fontSize: 18, bold: true, verticalAlign: excel_package.VerticalAlign.Center);
      final tableHeaderStyle = excel_package.CellStyle(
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

      String className = selectedClassroom.value?.name ?? 'Semua Kelas';
      String generatedTime = DateFormat('dd MMM yyyy HH:mm').format(DateTime.now());
      String rangeStr = selectedDateRange.value != null ? "${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.end)}" : '-';

      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_package.TextCellValue("LAPORAN KEHADIRAN INSTITUSI (GLOBAL)");
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).cellStyle = titleStyle;
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).value = excel_package.TextCellValue("Kelas: $className");
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2)).value = excel_package.TextCellValue("Periode: $rangeStr");
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3)).value = excel_package.TextCellValue("Dicetak: $generatedTime");

      int headerRowIndex = 5;
      List<String> headers = ['No', 'Nama Siswa', 'Kelas', '%', 'Hadir', 'Telat', 'Sakit', 'Izin', 'Alpa'];

      for (var session in sessionHeaders) {
        String typeStr = session.attendanceType == 'event' ? '(Evt)' : '';
        headers.add("${DateFormat('dd/MM').format(session.date.toDate())}\n$typeStr");
      }

      sheet.setRowHeight(headerRowIndex, 35.0);
      for (var i = 0; i < headers.length; i++) {
        var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: headerRowIndex));
        cell.value = excel_package.TextCellValue(headers[i]);
        cell.cellStyle = tableHeaderStyle;
      }

      int rowIndex = headerRowIndex + 1;

      for (int i = 0; i < students.length; i++) {
        StudentAdmissionModel student = students[i];
        if (student.userId == null) continue;

        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex)).value = excel_package.IntCellValue(i + 1);
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex)).cellStyle = dataStyle;

        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex)).value = excel_package.TextCellValue(student.name ?? '');
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex)).cellStyle = dataStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left);

        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex)).value = excel_package.TextCellValue(student.className ?? '-');
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex)).cellStyle = dataStyle;

        StudentInstStats stats = getStudentStats(student.userId!);
        int colIndex = 3;

        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex++, rowIndex: rowIndex)).value = excel_package.TextCellValue("${stats.percent.round()}%");
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex++, rowIndex: rowIndex)).value = excel_package.IntCellValue(stats.present);
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex++, rowIndex: rowIndex)).value = excel_package.IntCellValue(stats.late);
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex++, rowIndex: rowIndex)).value = excel_package.IntCellValue(stats.sick);
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex++, rowIndex: rowIndex)).value = excel_package.IntCellValue(stats.permit);
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex++, rowIndex: rowIndex)).value = excel_package.IntCellValue(stats.absent);

        for (int c = 3; c < colIndex; c++) {
          sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIndex)).cellStyle = dataStyle;
        }

        for (var session in sessionHeaders) {
          AttendanceStudentDetail? detail = studentAttendanceMap[student.userId]?[session.id];
          String cellText = detail?.finalStatus.toUpperCase() ?? '-';

          var cellStatus = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
          cellStatus.value = excel_package.TextCellValue(cellText);
          cellStatus.cellStyle = dataStyle;
          colIndex++;
        }
        rowIndex++;
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        String safeClassName = className.replaceAll(' ', '_');
        String fileName = 'Laporan_Institusi_${safeClassName}_${DateTime.now().millisecondsSinceEpoch}';
        Uint8List uint8list = Uint8List.fromList(fileBytes);

        if (kIsWeb) {
          await FileSaver.instance.saveFile(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        } else {
          await FileSaver.instance.saveAs(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        }
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('File Excel berhasil diekspor!'), backgroundColor: Colors.green));
      }
    } catch (e) {
      debugPrint("Export Error: $e");
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal mengekspor file Excel.'), backgroundColor: Colors.red));
    } finally {
      isExporting.value = false;
    }
  }
}
