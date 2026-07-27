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
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';

// --- DATA CLASS UNTUK RIWAYAT PER SESI ---
class SessionAttendanceDetail {
  final DateTime date;
  final String title;
  final String type;
  final String finalStatus;
  final String? notes;
  final DateTime? inTime;
  final DateTime? outTime;

  SessionAttendanceDetail({
    required this.date,
    required this.title,
    required this.type,
    required this.finalStatus,
    this.notes,
    this.inTime,
    this.outTime,
  });
}

// --- STRUKTUR STATISTIK PER SISWA (Dengan History) ---
class StudentInstStats {
  int present = 0;
  int early = 0;
  int late = 0;
  int lateAndEarly = 0;
  int sick = 0;
  int permit = 0;
  int absent = 0;
  int totalSessions = 0;

  List<SessionAttendanceDetail> history = [];

  void increment(String finalStatus) {
    if (finalStatus == 'present')
      present++;
    else if (finalStatus == 'early')
      early++;
    else if (finalStatus == 'late')
      late++;
    else if (finalStatus == 'late_and_early')
      lateAndEarly++;
    else if (finalStatus == 'sick')
      sick++;
    else if (finalStatus == 'permission')
      permit++;
    else if (finalStatus == 'absent')
      absent++;

    if (finalStatus != 'none' && finalStatus != '-') {
      totalSessions++;
    }
  }

  double get percent => totalSessions == 0 ? 0.0 : ((present + early + late + lateAndEarly) / totalSessions) * 100;
}

class InstitutionAttendanceReportController extends GetxController {
  final BuildContext context;
  InstitutionAttendanceReportController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final settingController = Get.find<InstitutionSettingController>();
  final userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isExporting = false.obs;

  // Filter Data
  final selectedDateRange = Rxn<drp.DateRange>();
  final availableClassrooms = RxList<String>(['Semua Kelas']);
  final selectedClassroom = 'Semua Kelas'.obs;
  final searchQuery = ''.obs;

  // --- TAMBAHAN FILTER LOKAL (MULTIPLE SELECT) ---
  final activeFilters = <String>{}.obs;

  // Data Mentah & Data Terfilter
  List<InstitutionAttendanceRecapModel> fetchedRecaps = [];
  List<StudentAdmissionModel> activeStudents = [];
  Map<StudentAdmissionModel, StudentInstStats> rawStudentStats = {};

  final filteredStudentDetails = RxList<MapEntry<StudentAdmissionModel, StudentInstStats>>([]);

  // Daftar Acara & Tanggal untuk BottomSheet beserta Statistik
  final summarizedSessions = RxList<Map<String, dynamic>>([]);

  // --- STATISTIK GLOBAL (Berdasarkan Filter) ---
  final totalPresent = 0.obs;
  final totalEarly = 0.obs;
  final totalLate = 0.obs;
  final totalLateAndEarly = 0.obs;
  final totalPermission = 0.obs;
  final totalSick = 0.obs;
  final totalAbsent = 0.obs;

  @override
  void onInit() {
    super.onInit();
    final today = DateTime.now();
    selectedDateRange.value = drp.DateRange(today.subtract(const Duration(days: 7)), today);

    debounce(searchQuery, (_) => applyFilters(), time: const Duration(milliseconds: 300));
    _fetchInitialData();
  }

  Future<void> _fetchInitialData() async {
    isLoading.value = true;
    try {
      await _fetchClassrooms();
      await _fetchStudents();
      await _fetchReportData();
    } catch (e) {
      debugPrint("Error fetching initial data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchClassrooms() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      final classNames = classrooms.map((c) => c.name ?? 'Unknown').toSet().toList();
      classNames.sort();
      availableClassrooms.assignAll(['Semua Kelas', ...classNames]);
    } catch (e) {
      availableClassrooms.assignAll(['Semua Kelas']);
    }
  }

  Future<void> _fetchStudents() async {
    final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
    final snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
    activeStudents = snap.docs.map((d) => StudentAdmissionModel.fromFirestore(d)).toList();
  }

  void updateDateRange(drp.DateRange range) {
    selectedDateRange.value = range;
    _fetchReportData();
  }

  void updateClassFilter(String className) {
    selectedClassroom.value = className;
    activeFilters.clear(); // Reset toggle filter saat ganti kelas
    applyFilters();
  }

  // --- TOGGLE FILTER CARD ---
  void toggleFilter(String mode) {
    if (activeFilters.contains(mode)) {
      activeFilters.remove(mode); // Matikan filter
    } else {
      activeFilters.add(mode); // Hidupkan filter
    }
    applyFilters();
  }

  Future<void> _fetchReportData() async {
    if (selectedDateRange.value == null) return;
    isLoading.value = true;
    try {
      DateTime start = selectedDateRange.value!.start;
      DateTime end = selectedDateRange.value!.end;
      final startTs = Timestamp.fromDate(DateTime(start.year, start.month, start.day, 0, 0, 0));
      final endTs = Timestamp.fromDate(DateTime(end.year, end.month, end.day, 23, 59, 59));

      final snap = await dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startTs).where('date', isLessThanOrEqualTo: endTs).get();

      fetchedRecaps = snap.docs.map((d) => InstitutionAttendanceRecapModel.fromFirestore(d)).toList();
      fetchedRecaps.sort((a, b) => a.date.compareTo(b.date));

      _calculateStats();
    } catch (e) {
      debugPrint("Fetch Report Error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  void _calculateStats() {
    rawStudentStats.clear();
    for (var student in activeStudents) {
      rawStudentStats[student] = StudentInstStats();
    }

    var sessions = <Map<String, dynamic>>[];

    for (var recap in fetchedRecaps) {
      int p = 0, e = 0, l = 0, le = 0, s = 0, perm = 0, a = 0;

      recap.attendanceData.forEach((studentId, detail) {
        final studentModel = activeStudents.firstWhereOrNull((st) => st.userId == studentId);
        if (studentModel != null) {
          rawStudentStats[studentModel]?.increment(detail.finalStatus);
          rawStudentStats[studentModel]?.history.add(
            SessionAttendanceDetail(
              date: recap.date.toDate(),
              title: recap.title,
              type: recap.attendanceType,
              finalStatus: detail.finalStatus,
              notes: detail.notes,
              inTime: detail.checkIn.time?.toDate(),
              outTime: detail.checkOut.time?.toDate(),
            ),
          );
        }

        if (detail.finalStatus == 'present')
          p++;
        else if (detail.finalStatus == 'early')
          e++;
        else if (detail.finalStatus == 'late')
          l++;
        else if (detail.finalStatus == 'late_and_early')
          le++;
        else if (detail.finalStatus == 'sick')
          s++;
        else if (detail.finalStatus == 'permission')
          perm++;
        else if (detail.finalStatus == 'absent')
          a++;
      });

      sessions.add({
        'date': DateFormat('dd MMM yyyy').format(recap.date.toDate()),
        'title': recap.title,
        'type': recap.attendanceType,
        'stats': {'present': p, 'early': e, 'late': l, 'late_and_early': le, 'sick': s, 'permission': perm, 'absent': a},
      });
    }

    summarizedSessions.assignAll(sessions);
    activeFilters.clear(); // Bersihkan filter saat data baru ditarik
    applyFilters();
  }

  void applyFilters() {
    final query = searchQuery.value.toLowerCase().trim();
    final classFilter = selectedClassroom.value;

    // 1. Dapatkan hasil dasar (base) dari Search Text dan Kelas saja
    final baseResults = rawStudentStats.entries.where((entry) {
      final student = entry.key;
      if (query.isNotEmpty && !(student.name?.toLowerCase().contains(query) ?? false)) return false;
      if (classFilter != 'Semua Kelas' && student.className != classFilter) return false;
      return true;
    }).toList();

    // 2. Kalkulasi TOTAL CARD berdasarkan Base Results (Bukan yang difilter klik)
    // Tujuannya agar angka pada Card tidak ikut mengecil saat diklik
    int p = 0, e = 0, l = 0, le = 0, s = 0, perm = 0, a = 0;
    for (var entry in baseResults) {
      p += entry.value.present;
      e += entry.value.early;
      l += entry.value.late;
      le += entry.value.lateAndEarly;
      s += entry.value.sick;
      perm += entry.value.permit;
      a += entry.value.absent;
    }

    totalPresent.value = p;
    totalEarly.value = e;
    totalLate.value = l;
    totalLateAndEarly.value = le;
    totalSick.value = s;
    totalPermission.value = perm;
    totalAbsent.value = a;

    // 3. Terapkan logika toggle klik Card (hanya jika ada yang aktif)
    var finalResults = baseResults;
    if (activeFilters.isNotEmpty) {
      finalResults = baseResults.where((entry) {
        bool match = false;
        if (activeFilters.contains('present') && entry.value.present > 0) match = true;
        if (activeFilters.contains('early') && entry.value.early > 0) match = true;
        if (activeFilters.contains('late') && entry.value.late > 0) match = true;
        if (activeFilters.contains('late_and_early') && entry.value.lateAndEarly > 0) match = true;
        if (activeFilters.contains('permission') && entry.value.permit > 0) match = true;
        if (activeFilters.contains('sick') && entry.value.sick > 0) match = true;
        if (activeFilters.contains('absent') && entry.value.absent > 0) match = true;
        return match;
      }).toList();
    }

    // 4. Update UI Daftar Siswa
    finalResults.sort((a, b) => (a.key.name ?? '').compareTo(b.key.name ?? ''));
    filteredStudentDetails.assignAll(finalResults);
  }

  Future<void> exportToExcel() async {
    if (filteredStudentDetails.isEmpty) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tidak ada data untuk diekspor')));
      return;
    }

    isExporting.value = true;
    try {
      var excel = excel_package.Excel.createExcel();
      String sheetName = 'Laporan_Absensi';
      excel_package.Sheet sheet = excel[sheetName];
      excel.setDefaultSheet(sheetName);
      if (excel.tables.keys.contains('Sheet1')) excel.delete('Sheet1');

      excel_package.CellStyle headerStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.blue,
        fontColorHex: excel_package.ExcelColor.white,
      );
      excel_package.CellStyle dataStyle = excel_package.CellStyle(horizontalAlign: excel_package.HorizontalAlign.Center);

      List<String> headers = ['No', 'Nama Siswa', 'Kelas', 'Hadir', 'Cepat', 'Telat', 'Telat & Cepat', 'Izin', 'Sakit', 'Alpa', '% Kehadiran'];
      for (int i = 0; i < headers.length; i++) {
        var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = excel_package.TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }

      int rowIndex = 1;
      for (var entry in filteredStudentDetails) {
        final student = entry.key;
        final stats = entry.value;

        List<dynamic> rowData = [
          rowIndex.toString(),
          student.name ?? '-',
          student.className ?? '-',
          stats.present,
          stats.early,
          stats.late,
          stats.lateAndEarly,
          stats.permit,
          stats.sick,
          stats.absent,
          "${stats.percent.toStringAsFixed(1)}%"
        ];

        for (int colIndex = 0; colIndex < rowData.length; colIndex++) {
          var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
          cell.value = excel_package.TextCellValue(rowData[colIndex].toString());
          cell.cellStyle = dataStyle;
        }
        rowIndex++;
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        String safeClassName = selectedClassroom.value.replaceAll(' ', '_');
        String fileName = 'Laporan_Absensi_${safeClassName}_${DateTime.now().millisecondsSinceEpoch}';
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