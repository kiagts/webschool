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
import 'package:skulhub/utils/helpers/app_helper.dart';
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
  final Map<String, SlotAttendanceDetail>? slots;
  final Map<String, ClassSlotMetadata>? slotMetadata;

  SessionAttendanceDetail({
    required this.date,
    required this.title,
    required this.type,
    required this.finalStatus,
    this.notes,
    this.inTime,
    this.outTime,
    this.slots,
    this.slotMetadata,
  });
}

// --- STRUKTUR STATISTIK PER SISWA (Dengan History & Slot Stats) ---
class StudentInstStats {
  // Global Stats
  int present = 0;
  int early = 0;
  int late = 0;
  int lateAndEarly = 0;
  int sick = 0;
  int permit = 0;
  int absent = 0;
  int totalSessions = 0;

  // Slot Stats
  int slotPresent = 0;
  int slotSick = 0;
  int slotPermit = 0;
  int slotAbsent = 0;

  List<SessionAttendanceDetail> history = [];

  void incrementGlobal(String finalStatus) {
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

  void incrementSlot(String status) {
    // Memetakan status turunan (jika late/early dihitung sebagai hadir dalam slot)
    if (status == 'present' || status == 'late' || status == 'early' || status == 'late_and_early') {
      slotPresent++;
    } else if (status == 'sick') {
      slotSick++;
    } else if (status == 'permission') {
      slotPermit++;
    } else if (status == 'absent') {
      slotAbsent++;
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

  // Multiple Select Filters
  final activeFilters = <String>{}.obs;

  // Data
  List<InstitutionAttendanceRecapModel> fetchedRecaps = [];
  List<StudentAdmissionModel> activeStudents = [];
  Map<StudentAdmissionModel, StudentInstStats> rawStudentStats = {};

  final filteredStudentDetails = RxList<MapEntry<StudentAdmissionModel, StudentInstStats>>([]);
  final summarizedSessions = RxList<Map<String, dynamic>>([]);

  // --- STATISTIK GLOBAL ---
  final totalPresent = 0.obs;
  final totalEarly = 0.obs;
  final totalLate = 0.obs;
  final totalLateAndEarly = 0.obs;
  final totalPermission = 0.obs;
  final totalSick = 0.obs;
  final totalAbsent = 0.obs;

  // --- STATISTIK SLOT ---
  final totalSlotPresent = 0.obs;
  final totalSlotPermission = 0.obs;
  final totalSlotSick = 0.obs;
  final totalSlotAbsent = 0.obs;

  @override
  void onInit() {
    super.onInit();
    final today = DateTime.now();
    selectedDateRange.value = drp.DateRange(today.subtract(const Duration(days: 7)), today);
    debounce(searchQuery, (_) => applyFilters(), time: const Duration(milliseconds: 300));
    _fetchInitialData();
  }

  // Helper fungsi untuk ToTitleCase
  String _toTitleCase(String text) {
    if (text.isEmpty) return text;
    return text
        .toLowerCase()
        .split(' ')
        .map((word) {
          if (word.isEmpty) return word;
          return word[0].toUpperCase() + word.substring(1);
        })
        .join(' ');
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
    activeFilters.clear();
    applyFilters();
  }

  void toggleFilter(String mode) {
    if (activeFilters.contains(mode)) {
      activeFilters.remove(mode);
    } else {
      activeFilters.add(mode);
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
      int sp = 0, ss = 0, sperm = 0, sa = 0;

      // Konversi title menjadi Title Case
      String formattedTitle = _toTitleCase(recap.title);

      recap.attendanceData.forEach((studentId, detail) {
        final studentModel = activeStudents.firstWhereOrNull((st) => st.userId == studentId);

        if (studentModel != null) {
          // 1. Increment Global
          rawStudentStats[studentModel]?.incrementGlobal(detail.finalStatus);

          // 2. Increment Slot
          if (detail.slots.isNotEmpty) {
            for (var slot in detail.slots.values) {
              String effectiveSlotStatus = slot.status;

              // JIKA SLOT KOSONG (none/not_set), MAKA IKUTI STATUS GLOBAL UNTUK STATISTIK
              if (effectiveSlotStatus == 'none' || effectiveSlotStatus == 'not_set' || effectiveSlotStatus.trim().isEmpty) {
                effectiveSlotStatus = detail.finalStatus;
              }

              rawStudentStats[studentModel]?.incrementSlot(effectiveSlotStatus);

              if (effectiveSlotStatus == 'present' || effectiveSlotStatus == 'late' || effectiveSlotStatus == 'early' || effectiveSlotStatus == 'late_and_early') {
                sp++;
              } else if (effectiveSlotStatus == 'sick') {
                ss++;
              } else if (effectiveSlotStatus == 'permission') {
                sperm++;
              } else if (effectiveSlotStatus == 'absent') {
                sa++;
              }
            }
          }

          rawStudentStats[studentModel]?.history.add(
            SessionAttendanceDetail(
              date: recap.date.toDate(),
              title: formattedTitle, // Menggunakan title case
              type: recap.attendanceType,
              finalStatus: detail.finalStatus,
              notes: detail.notes,
              inTime: detail.checkIn.time?.toDate(),
              outTime: detail.checkOut.time?.toDate(),
              slots: detail.slots, // Data aslinya tetap 'none', sehingga di UI tetap abu-abu
              slotMetadata: recap.slotMetadata,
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
        'title': formattedTitle, // Menggunakan title case
        'type': recap.attendanceType,
        'stats': {'present': p, 'early': e, 'late': l, 'late_and_early': le, 'sick': s, 'permission': perm, 'absent': a},
        'slot_stats': {'present': sp, 'sick': ss, 'permission': sperm, 'absent': sa},
      });
    }

    summarizedSessions.assignAll(sessions);
    activeFilters.clear();
    applyFilters();
  }

  void applyFilters() {
    final query = searchQuery.value.toLowerCase().trim();
    final classFilter = selectedClassroom.value;

    final baseResults = rawStudentStats.entries.where((entry) {
      final student = entry.key;
      if (query.isNotEmpty && !(student.name?.toLowerCase().contains(query) ?? false)) return false;
      if (classFilter != 'Semua Kelas' && student.className != classFilter) return false;
      return true;
    }).toList();

    int p = 0, e = 0, l = 0, le = 0, s = 0, perm = 0, a = 0;
    int sp = 0, ss = 0, sperm = 0, sa = 0;

    for (var entry in baseResults) {
      p += entry.value.present;
      e += entry.value.early;
      l += entry.value.late;
      le += entry.value.lateAndEarly;
      s += entry.value.sick;
      perm += entry.value.permit;
      a += entry.value.absent;

      sp += entry.value.slotPresent;
      ss += entry.value.slotSick;
      sperm += entry.value.slotPermit;
      sa += entry.value.slotAbsent;
    }

    totalPresent.value = p;
    totalEarly.value = e;
    totalLate.value = l;
    totalLateAndEarly.value = le;
    totalSick.value = s;
    totalPermission.value = perm;
    totalAbsent.value = a;

    totalSlotPresent.value = sp;
    totalSlotSick.value = ss;
    totalSlotPermission.value = sperm;
    totalSlotAbsent.value = sa;

    var finalResults = baseResults;
    if (activeFilters.isNotEmpty) {
      finalResults = baseResults.where((entry) {
        bool match = false;
        // Global Filters
        if (activeFilters.contains('present') && entry.value.present > 0) match = true;
        if (activeFilters.contains('early') && entry.value.early > 0) match = true;
        if (activeFilters.contains('late') && entry.value.late > 0) match = true;
        if (activeFilters.contains('late_and_early') && entry.value.lateAndEarly > 0) match = true;
        if (activeFilters.contains('permission') && entry.value.permit > 0) match = true;
        if (activeFilters.contains('sick') && entry.value.sick > 0) match = true;
        if (activeFilters.contains('absent') && entry.value.absent > 0) match = true;

        // Slot Filters
        if (activeFilters.contains('slot_present') && entry.value.slotPresent > 0) match = true;
        if (activeFilters.contains('slot_permission') && entry.value.slotPermit > 0) match = true;
        if (activeFilters.contains('slot_sick') && entry.value.slotSick > 0) match = true;
        if (activeFilters.contains('slot_absent') && entry.value.slotAbsent > 0) match = true;
        return match;
      }).toList();
    }

    finalResults.sort((a, b) => (a.key.name ?? '').compareTo(b.key.name ?? ''));
    filteredStudentDetails.assignAll(finalResults);
  }

  Future<void> exportToExcel() async {
    if (filteredStudentDetails.isEmpty) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate("no_data_to_export"))));
      return;
    }

    isExporting.value = true;
    try {
      var excel = excel_package.Excel.createExcel();
      String sheetName = 'Laporan_Absensi';
      excel_package.Sheet sheet = excel[sheetName];
      excel.setDefaultSheet(sheetName);
      if (excel.tables.keys.contains('Sheet1')) excel.delete('Sheet1');

      // ==========================================
      // 1. SETUP STYLING MODERN
      // ==========================================
      excel_package.CellStyle titleStyle = excel_package.CellStyle(
        bold: true,
        fontSize: 16,
        fontColorHex: excel_package.ExcelColor.blue,
      );

      excel_package.CellStyle metaLabelStyle = excel_package.CellStyle(
        bold: true,
        fontColorHex: excel_package.ExcelColor.grey800,
      );

      excel_package.CellStyle headerStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.blue,
        fontColorHex: excel_package.ExcelColor.white,
      );

      excel_package.CellStyle centerDataStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );

      excel_package.CellStyle leftDataStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
      );

      // ==========================================
      // 2. SETUP LEBAR KOLOM (COLUMN WIDTH)
      // ==========================================
      sheet.setColumnWidth(0, 5.0); // No
      sheet.setColumnWidth(1, 35.0); // Nama Siswa (Diperlebar)
      sheet.setColumnWidth(2, 15.0); // Kelas
      for (int i = 3; i <= 14; i++) {
        sheet.setColumnWidth(i, 13.0); // Kolom Angka/Statistik
      }

      // ==========================================
      // 3. TULIS METADATA (HEADER INFO)
      // ==========================================
      // Judul Laporan
      sheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue("LAPORAN KEHADIRAN INSTITUSI");
      sheet.cell(excel_package.CellIndex.indexByString("A1")).cellStyle = titleStyle;

      // Info Tanggal (Time Range)
      String dateRangeStr = selectedDateRange.value != null ? "${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.end)}" : "Semua Waktu";

      sheet.cell(excel_package.CellIndex.indexByString("A3")).value = excel_package.TextCellValue("Periode");
      sheet.cell(excel_package.CellIndex.indexByString("B3")).value = excel_package.TextCellValue(": $dateRangeStr");
      sheet.cell(excel_package.CellIndex.indexByString("A3")).cellStyle = metaLabelStyle;

      // Info Filter Kelas
      sheet.cell(excel_package.CellIndex.indexByString("A4")).value = excel_package.TextCellValue(AppHelper.translate("filter_class"));
      sheet.cell(excel_package.CellIndex.indexByString("B4")).value = excel_package.TextCellValue(": ${selectedClassroom.value}");
      sheet.cell(excel_package.CellIndex.indexByString("A4")).cellStyle = metaLabelStyle;

      // Info Waktu Cetak
      sheet.cell(excel_package.CellIndex.indexByString("A5")).value = excel_package.TextCellValue(AppHelper.translate("printed_on_label"));
      sheet.cell(excel_package.CellIndex.indexByString("B5")).value = excel_package.TextCellValue(": ${DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())}");
      sheet.cell(excel_package.CellIndex.indexByString("A5")).cellStyle = metaLabelStyle;

      // ==========================================
      // 4. TULIS HEADER TABEL
      // ==========================================
      int startRow = 7; // Tabel data dimulai dari baris ke-7 (index 6) agar ada spasi
      List<String> headers = ['No', 'Nama Siswa', 'Kelas', 'Hadir', 'Cepat', 'Telat', 'Telat & Cepat', 'Izin', 'Sakit', 'Alpa', '% Kehadiran', 'Slot Hadir', 'Slot Izin', 'Slot Sakit', 'Slot Alpa'];

      for (int i = 0; i < headers.length; i++) {
        var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: startRow));
        cell.value = excel_package.TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }

      // ==========================================
      // 5. MASUKKAN DATA SISWA
      // ==========================================
      int rowIndex = startRow + 1;
      int no = 1;

      for (var entry in filteredStudentDetails) {
        final student = entry.key;
        final stats = entry.value;

        List<dynamic> rowData = [
          no.toString(),
          student.name ?? '-',
          student.className ?? '-',
          stats.present,
          stats.early,
          stats.late,
          stats.lateAndEarly,
          stats.permit,
          stats.sick,
          stats.absent,
          "${stats.percent.toStringAsFixed(1)}%",
          stats.slotPresent,
          stats.slotPermit,
          stats.slotSick,
          stats.slotAbsent,
        ];

        for (int colIndex = 0; colIndex < rowData.length; colIndex++) {
          var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
          cell.value = excel_package.TextCellValue(rowData[colIndex].toString());

          // Format rata kiri untuk Nama Siswa, sisanya rata tengah
          cell.cellStyle = (colIndex == 1) ? leftDataStyle : centerDataStyle;
        }
        rowIndex++;
        no++;
      }

      // ==========================================
      // 6. SIMPAN & DOWNLOAD FILE
      // ==========================================
      final fileBytes = excel.save();
      if (fileBytes != null) {
        String safeClassName = selectedClassroom.value.replaceAll(' ', '_');
        String safeDate = DateFormat('dd-MM-yyyy').format(DateTime.now());
        String fileName = 'Laporan_Absensi_${safeClassName}_$safeDate';
        Uint8List uint8list = Uint8List.fromList(fileBytes);

        if (kIsWeb) {
          await FileSaver.instance.saveFile(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        } else {
          await FileSaver.instance.saveAs(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        }
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate("excel_exported_successfully")), backgroundColor: Colors.green));
      }
    } catch (e) {
      debugPrint("Export Error: $e");
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate("failed_export_excel")), backgroundColor: Colors.red));
    } finally {
      isExporting.value = false;
    }
  }
}