import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

// Import your actual models
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SubjectAttendanceStudentReportController extends GetxController {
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
  final selectedSubject = Rxn<SubjectModel>();
  final selectedDateRange = Rxn<drp.DateRange>();

  // Master Data
  final classrooms = <ClassroomModel>[].obs;
  final subjects = <SubjectModel>[].obs;
  final students = <UserModel>[].obs;

  // --- Processed Data for UI ---
  // Structure: Map<StudentId, Map<DateString, List<AttendanceInfo>>>
  final studentAttendanceMap = <String, Map<String, List<AttendanceInfo>>>{}.obs;

  // Structure: Map<StudentId, StudentStats>
  final studentStatsCache = <String, StudentStats>{}.obs;

  // ✅ FIX B: Structure: Map<SubjectId, SubjectGlobalStats>
  final subjectGlobalStats = <String, SubjectGlobalStats>{}.obs;

  final dateHeaders = <DateTime>[].obs;

  // Caches
  final Map<String, String> _subjectIdToCode = {};
  final Map<String, String> _subjectIdToName = {};

  Rxn<UserModel> get user => userController.userData;
  bool get isAdmin => user.value?.role == 'admin';

  @override
  void onInit() {
    super.onInit();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '';
    _fetchClassrooms();

    final now = DateTime.now();
    selectedDateRange.value = drp.DateRange(now.subtract(const Duration(days: 30)), now);
  }

  // --- Master Data Fetching ---

  Future<void> _fetchClassrooms() async {
    List<ClassroomModel> list = [];
    try {
      if (isAdmin) {
        list = await AcademyService.getClassroom();
      } else {
        final uid = user.value?.id;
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
    if (val == null) return;
    selectedClassroom.value = val;
    selectedSubject.value = null;

    isLoading.value = true;
    try {
      await Future.wait([
        _fetchSubjectsAndMap(val.id ?? ''),
        _fetchStudents(val.id ?? ''),
      ]);

      await generateReport();
    } catch (e) {
      debugPrint("Error loading class data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchSubjectsAndMap(String classroomId) async {
    final list = await AcademyService.getSubjectTAByClass(classId: classroomId);
    list.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
    subjects.assignAll(list);

    _subjectIdToCode.clear();
    _subjectIdToName.clear();
    for (var s in list) {
      if (s.id == null) continue;
      _subjectIdToName[s.id!] = s.name ?? 'Unknown';

      String code = s.code ?? '';
      if (code.isEmpty || code == '-') {
        code = (s.name != null && s.name!.length > 2) ? s.name!.substring(0, 3).toUpperCase() : 'SUB';
      }
      _subjectIdToCode[s.id!] = code;
    }
  }

  Future<void> _fetchStudents(String classroomId) async {
    final list = await UserService.getStudentByClass(classroomId);
    list.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
    students.assignAll(list);
  }

  void onSubjectChanged(SubjectModel? val) {
    selectedSubject.value = val;
    generateReport();
  }

  void setDateRange(drp.DateRange val) {
    selectedDateRange.value = val;
    generateReport();
  }

  // --- Core Logic: Report Generation ---

  Future<void> generateReport() async {
    final classId = selectedClassroom.value?.id;
    final range = selectedDateRange.value;
    if (classId == null || range == null) return;

    isFetchingData.value = true;

    // 1. Prepare Headers (Dates)
    dateHeaders.clear();
    DateTime current = range.start;
    final end = range.end;
    while (current.isBefore(end) || current.isAtSameMomentAs(end)) {
      dateHeaders.add(current);
      current = current.add(const Duration(days: 1));
    }

    // 2. Clear previous data
    studentAttendanceMap.clear();
    studentStatsCache.clear();
    subjectGlobalStats.clear();

    // Initialize stats for all students
    for (var s in students) {
      if (s.id != null) studentStatsCache[s.id!] = StudentStats();
    }

    try {
      Query query = firestoreRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classId).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(range.start)).where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(range.end.add(const Duration(days: 1))));

      query = query.where('running_year', isEqualTo: runningYear);

      if (selectedSubject.value != null) {
        query = query.where('subject_id', isEqualTo: selectedSubject.value!.id);
      }

      final snapshot = await query.get();

      // Process Batch
      final tempAttendanceMap = <String, Map<String, List<AttendanceInfo>>>{};

      // ✅ FIX B: subjectId keyed map
      final tempSubjectStats = <String, SubjectGlobalStats>{};

      // ✅ Prefill all classroom subjects (or only selected subject if filter applied)
      final List<SubjectModel> subjectSeedList = (selectedSubject.value != null) ? [selectedSubject.value!] : subjects;

      for (final s in subjectSeedList) {
        final sid = s.id;
        if (sid == null || sid.isEmpty) continue;

        final name = _subjectIdToName[sid] ?? s.name ?? 'Unknown';
        final code = _subjectIdToCode[sid] ?? s.code ?? 'SUB';

        tempSubjectStats[sid] = SubjectGlobalStats(
          subjectId: sid,
          subjectName: name,
          subjectCode: code,
        );
      }

      for (var docSnapshot in snapshot.docs) {
        final doc = SubjectAttendanceModel.fromFirestore(docSnapshot);

        final subjId = doc.subjectId ?? '';
        if (subjId.isEmpty) continue;

        final subjName = _subjectIdToName[subjId] ?? 'Unknown';
        final subjCode = _subjectIdToCode[subjId] ?? '??';

        final dateKey = DateFormat('yyyy-MM-dd').format(doc.dateTime?.toDate() ?? DateTime.now());

        // Ensure subject exists even if not in current subject list
        tempSubjectStats.putIfAbsent(
          subjId,
          () => SubjectGlobalStats(
            subjectId: subjId,
            subjectName: subjName,
            subjectCode: subjCode,
          ),
        );

        tempSubjectStats[subjId]!.totalSessions++;

        String slotStr = _parseSlots(doc.slotNumbers);

        if (doc.attendanceData != null) {
          doc.attendanceData!.forEach((studentId, data) {
            // Handle both String "Present" and Map {"status": "Present", "note": "..."}
            String statusRaw = '';
            String? note;

            if (data is Map) {
              statusRaw = data['status']?.toString() ?? '-';
              note = data['note']?.toString();
            } else {
              statusRaw = data.toString();
            }

            final statusShort = _mapStatusToShort(statusRaw);

            tempAttendanceMap.putIfAbsent(studentId, () => {});
            tempAttendanceMap[studentId]!.putIfAbsent(dateKey, () => []);

            tempAttendanceMap[studentId]![dateKey]!.add(
              AttendanceInfo(
                status: statusShort,
                subjectCode: subjCode,
                subjectName: subjName,
                slot: slotStr,
                rawStatus: statusRaw,
                note: note,
                dateTime: doc.dateTime?.toDate(),
              ),
            );

            if (studentStatsCache.containsKey(studentId)) {
              studentStatsCache[studentId]!.increment(statusShort);
            }

            tempSubjectStats[subjId]!.increment(statusShort);
          });
        }
      }

      studentAttendanceMap.assignAll(tempAttendanceMap);
      subjectGlobalStats.assignAll(tempSubjectStats);
    } catch (e) {
      debugPrint("Error generating report: $e");
    } finally {
      isFetchingData.value = false;
    }
  }

  // --- Excel Export Function ---

  Future<void> exportToExcel(BuildContext context) async {
    if (isExporting.value) return;

    if (students.isEmpty || dateHeaders.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('no_data'));
      return;
    }

    isExporting.value = true;

    try {
      final excel = excel_package.Excel.createExcel();
      final String defaultSheet = excel.getDefaultSheet()!;
      excel.rename(defaultSheet, 'Student Report');
      final excel_package.Sheet sheet = excel['Student Report'];

      // --- 1. Define Styles ---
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

      // --- 2. Add Top Metadata Information ---
      String className = selectedClassroom.value?.name ?? '-';
      String subjectName = selectedSubject.value?.name ?? AppHelper.translate('all_subjects');
      String generatedTime = DateTime.now().toString().split('.')[0];

      String rangeStr = '-';
      if (selectedDateRange.value != null) {
        rangeStr = "${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.end)}";
      }

      // Row 0: Title
      var titleCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0));
      titleCell.value = excel_package.TextCellValue(AppHelper.translate('subject_attendance_trans.attendance_summary'));
      titleCell.cellStyle = titleStyle;
      sheet.setRowHeight(0, 30.0);

      // Row 1: Class
      var classCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1));
      classCell.value = excel_package.TextCellValue("${AppHelper.translate('class')}: $className");
      classCell.cellStyle = metaStyle;

      // Row 2: Subject
      var subjectCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2));
      subjectCell.value = excel_package.TextCellValue("${AppHelper.translate('subject_attendance_trans.subject')}: $subjectName");
      subjectCell.cellStyle = metaStyle;

      // Row 3: Date Range
      var dateRangeCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3));
      dateRangeCell.value = excel_package.TextCellValue("${AppHelper.translate('date_range')}: $rangeStr");
      dateRangeCell.cellStyle = metaStyle;

      // Row 4: Generated At
      var timeCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 4));
      timeCell.value = excel_package.TextCellValue("${AppHelper.translate('generated_at')}: $generatedTime");
      timeCell.cellStyle = metaStyle;

      // --- 3. Add Subject Statistics ---
      int currentRowIndex = 6;

      var statTitleCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRowIndex));
      statTitleCell.value = excel_package.TextCellValue("Subject Statistics:");
      statTitleCell.cellStyle = metaStyle.copyWith(boldVal: true);
      currentRowIndex++;

      final statsList = subjectGlobalStats.values.toList();

      // SORT BY SUBJECT CODE HERE
      statsList.sort((a, b) => a.subjectCode.compareTo(b.subjectCode));

      for (var stat in statsList) {
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRowIndex)).value = excel_package.TextCellValue(stat.subjectName);
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: currentRowIndex)).value = excel_package.TextCellValue(stat.subjectCode);
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: currentRowIndex)).value = excel_package.TextCellValue("Session: ${stat.totalSessions}");
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: currentRowIndex)).value = excel_package.TextCellValue("P: ${stat.present}");
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRowIndex)).value = excel_package.TextCellValue("A: ${stat.absent}");
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: currentRowIndex)).value = excel_package.TextCellValue("S: ${stat.sick}");
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: currentRowIndex)).value = excel_package.TextCellValue("Pe: ${stat.permission}");
        // Note: Assuming totalStudentLog or total exists based on previous prompt context. If not, replace with (present+absent+sick+permission)
        int totalStatus = stat.present + stat.absent + stat.sick + stat.permission;
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: currentRowIndex)).value = excel_package.TextCellValue("T: $totalStatus");

        // Apply basic style to these stat cells
        for (int c = 0; c <= 7; c++) {
          sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: currentRowIndex)).cellStyle = metaStyle;
        }
        currentRowIndex++;
      }

      // Add an empty row for visual spacing before the main table
      currentRowIndex++;

      // --- 4. Build Table Headers ---
      int headerRowIndex = currentRowIndex;

      List<String> headers = [
        AppHelper.translate('no').toTitleCase(),
        AppHelper.translate('subject_attendance_trans.student_name').toTitleCase(),
        '%',
        (AppHelper.translate('subject_attendance_trans.p')),
        (AppHelper.translate('subject_attendance_trans.a')),
        (AppHelper.translate('subject_attendance_trans.i')),
        (AppHelper.translate('subject_attendance_trans.s')),
      ];

      for (var date in dateHeaders) {
        headers.add(DateFormat('dd MMM').format(date));
      }

      sheet.setRowHeight(headerRowIndex, 35.0);
      for (var i = 0; i < headers.length; i++) {
        var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: headerRowIndex));
        cell.value = excel_package.TextCellValue(headers[i]);
        cell.cellStyle = tableHeaderStyle;
      }

      // --- 5. Process Student Data ---
      int rowIndex = headerRowIndex + 1;

      for (int i = 0; i < students.length; i++) {
        UserModel student = students[i];
        if (student.id == null) continue;

        sheet.setRowHeight(rowIndex, 25.0);

        // Column 0: No
        var cellNo = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex));
        cellNo.value = excel_package.IntCellValue(i + 1);
        cellNo.cellStyle = dataStyle;

        // Column 1: Name
        var cellName = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex));
        cellName.value = excel_package.TextCellValue(student.name ?? '');
        cellName.cellStyle = dataStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left);

        // Fetch Stats
        StudentStats stats = getStudentStats(student.id!);
        int colIndex = 2;

        // Column 2: Percentage
        var cellPercent = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
        cellPercent.value = excel_package.TextCellValue("${stats.percent.round()}%");
        cellPercent.cellStyle = dataStyle;
        colIndex++;

        // Columns 3-6: Totals Columns (P, A, I, S)
        var totals = [stats.present, stats.absent, stats.permission, stats.sick];
        for (int t = 0; t < totals.length; t++) {
          var cellTot = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
          cellTot.value = excel_package.IntCellValue(totals[t]);
          cellTot.cellStyle = dataStyle;
          colIndex++;
        }

        // Columns 7...N: Session Statuses (Dates)
        for (var date in dateHeaders) {
          String dateKey = getDateKey(date);
          List<AttendanceInfo>? dayData = studentAttendanceMap[student.id]?[dateKey];

          String cellText = '-';
          if (dayData != null && dayData.isNotEmpty) {
            // Join statuses if a student had multiple sessions in one day
            cellText = dayData.map((info) => info.status).join(', ');
          }

          var cellStatus = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
          cellStatus.value = excel_package.TextCellValue(cellText);
          cellStatus.cellStyle = dataStyle;
          colIndex++;
        }

        rowIndex++;
      }

      // --- 6. Save File ---
      final fileBytes = excel.save();
      if (fileBytes != null) {
        String fileName = 'Subject_Attendance_Student_Report_${className}_${DateTime.now().millisecondsSinceEpoch}';
        Uint8List uint8list = Uint8List.fromList(fileBytes);

        if (kIsWeb) {
          await FileSaver.instance.saveFile(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        } else {
          await FileSaver.instance.saveAs(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        }
        AppSnackbar.success(context, AppHelper.translate('file_exported_successfully'));
      }
    } catch (e) {
      debugPrint("Export Error: $e");
      AppSnackbar.error(context, AppHelper.translate('failed_to_export_excel'));
    } finally {
      isExporting.value = false;
    }
  }

  // --- Helpers ---

  String getDateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  String _parseSlots(List<dynamic>? slots) {
    if (slots == null || slots.isEmpty) return '-';
    final sorted = List<int>.from(
      slots.map((e) => int.tryParse(e.toString()) ?? 0),
    )..sort();
    return sorted.join(',');
  }

  String _mapStatusToShort(String raw) {
    final r = raw.toLowerCase();
    if (r == 'present') return 'P';
    if (r == 'absent') return 'A';
    if (r == 'sick') return 'S';
    if (r == 'permission') return 'Pe';
    return '-';
  }

  StudentStats getStudentStats(String studentId) {
    return studentStatsCache[studentId] ?? StudentStats();
  }
}

// --- Logic Models ---

class AttendanceInfo {
  final String status;
  final String subjectCode;
  final String subjectName;
  final String slot;
  final String rawStatus;
  final String? note;
  final DateTime? dateTime;

  AttendanceInfo({
    required this.status,
    required this.subjectCode,
    required this.subjectName,
    required this.slot,
    required this.rawStatus,
    this.note,
    this.dateTime,
  });
}

class StudentStats {
  int present = 0;
  int absent = 0;
  int sick = 0;
  int permission = 0;
  int total = 0;

  void increment(String status) {
    if (status == 'P') {
      present++;
    } else if (status == 'A') {
      absent++;
    } else if (status == 'S') {
      sick++;
    } else if (status == 'Pe') {
      permission++;
    }

    if (status != '-') total++;
  }

  double get percent => total == 0 ? 0.0 : (present / total) * 100;
}

class SubjectGlobalStats {
  final String subjectId; // ✅ ADDED
  final String subjectName;
  final String subjectCode;

  int present = 0;
  int absent = 0;
  int sick = 0;
  int permission = 0;
  int totalSessions = 0;

  SubjectGlobalStats({
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
  });

  void increment(String status) {
    if (status == 'P') {
      present++;
    } else if (status == 'A') {
      absent++;
    } else if (status == 'S') {
      sick++;
    } else if (status == 'Pe') {
      permission++;
    }
  }

  int get totalStudentLog => present + absent + sick + permission;

  double get presencePercentage => totalStudentLog == 0 ? 0.0 : present / totalStudentLog;
}
