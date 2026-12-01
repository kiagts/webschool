// attendance_report_controller.dart

import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/attendance/teacher_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Detail satu sesi/hari dalam riwayat individu (Siswa / Guru)
class AttendanceHistoryItem {
  final DateTime date;
  final String title;
  final String subtitle; // Nama Kelas / Mata Pelajaran / Sesi
  final String badgeText; // Jam Check-in / Slot Jam Pelajaran
  final String status; // 'present', 'late', 'early', 'sick', 'permission', 'absent', 'not_set'
  final String? note;
  final List<SlotBriefItem> slotDetails;

  AttendanceHistoryItem({
    required this.date,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.status,
    this.note,
    this.slotDetails = const [],
  });
}

class SlotBriefItem {
  final int slotNumber;
  final String subjectName;
  final String teacherName;
  final String status; // 'present', 'sick', 'permission', 'absent', 'not_set'
  final String? note;

  SlotBriefItem({
    required this.slotNumber,
    required this.subjectName,
    required this.teacherName,
    required this.status,
    this.note,
  });
}

/// Model rekapitulasi terpadu per individu (Siswa maupun Guru)
class PersonAttendanceSummary {
  final String id;
  final String name;
  String subtitle;
  String? secondaryCode;
  final bool isTeacher;

  int presentCount = 0;
  int lateCount = 0;
  int earlyCount = 0;
  int sickCount = 0;
  int permissionCount = 0;
  int absentCount = 0;

  /// Khusus Teacher Institution Attendance: jumlah slot yang belum diset oleh Admin ("Not Set by Admin")
  int notSetCount = 0;

  /// Khusus Siswa Institution Attendance: jumlah bolos slot mapel saat hadir harian
  int skippedSlotCount = 0;
  int totalSlotSessions = 0;

  int totalSessions = 0;

  final List<AttendanceHistoryItem> history = [];

  PersonAttendanceSummary({
    required this.id,
    required this.name,
    required this.subtitle,
    this.secondaryCode,
    required this.isTeacher,
  });

  int get totalAttended => presentCount + lateCount + earlyCount;

  /// Total sesi yang sudah memiliki status pasti (tidak termasuk not_set)
  int get totalMarkedSessions {
    final marked = totalSessions - notSetCount;
    return marked > 0 ? marked : 0;
  }

  double get attendancePercentage {
    if (totalSessions <= 0) return 0.0;
    return ((totalAttended / totalSessions) * 100).clamp(0.0, 100.0);
  }

  /// Skor kedisiplinan untuk mengurutkan siapa yang paling rajin
  double get diligenceScore {
    if (totalSessions <= 0 || totalAttended <= 0) return 0.0;
    final onTimeBonus = (presentCount / totalSessions) * 20.0;
    final penalty = (absentCount * 15.0) + (skippedSlotCount * 8.0) + (lateCount * 3.0);
    return (attendancePercentage + onTimeBonus - penalty).clamp(0.0, 120.0);
  }

  /// Skor pelanggaran/bolos untuk mengurutkan siapa yang perlu perhatian
  int get truancyScore => (absentCount * 3) + (skippedSlotCount * 2) + lateCount;

  bool get isDiligent => totalSessions > 0 && totalAttended > 0 && attendancePercentage >= 85.0 && absentCount == 0 && skippedSlotCount == 0;

  bool get needsAttention => absentCount > 0 || skippedSlotCount > 0 || (totalMarkedSessions > 0 && attendancePercentage < 75.0);
}

/// Titik data grafik tren harian atau per kelas/mapel
class AttendanceChartPoint {
  final String label;
  final String fullLabel;
  final int present;
  final int lateCount;
  final int sickAndPermit;
  final int absent;
  final int notSet;

  AttendanceChartPoint({
    required this.label,
    required this.fullLabel,
    required this.present,
    required this.lateCount,
    required this.sickAndPermit,
    required this.absent,
    this.notSet = 0,
  });

  int get total => present + lateCount + sickAndPermit + absent + notSet;

  double get presentPercentage {
    if (total <= 0) return 0.0;
    return (((present + lateCount) / total) * 100).clamp(0.0, 100.0);
  }
}

class AttendanceReportController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  // --- UI & Mode State ---
  final isLoading = true.obs;
  final isExporting = false.obs;
  final isExportingPdf = false.obs;

  /// 0 = Institution Attendance (Kehadiran Harian/Institusi)
  /// 1 = Subject Attendance (Kehadiran Mata Pelajaran)
  final reportCategory = 0.obs;

  /// 'student' = Siswa, 'teacher' = Guru
  final targetRole = 'student'.obs;

  /// 0 = Tren Harian, 1 = Perbandingan Kelas / Mapel
  final chartViewMode = 0.obs;

  /// Filter tabel: 'all', 'diligent', 'truant', 'late', 'sick_permit', 'not_set'
  final statusFilter = 'all'.obs;
  final searchQuery = ''.obs;
  final showAllRows = false.obs;

  /// Smart View Pagination & Progressive Load
  final currentPage = 0.obs;
  final pageSize = 20.obs; // 15, 25, 50, atau 999999 untuk mode Lazy Sliver Semua

  // --- Filter Waktu, Kelas, Mapel (Reaktif) ---
  final selectedDateRange = Rxn<drp.DateRange>();
  final selectedPresetDays = 14.obs; // 7, 14, 30, atau 0 jika kustom
  final classrooms = <ClassroomModel>[].obs;
  final subjects = <SubjectModel>[].obs;
  final selectedClassroomId = 'all'.obs;
  final selectedSubjectId = 'all'.obs;

  // --- Master Caches ---
  List<DayConfig> _dayConfigs = [];
  List<StudentAdmissionModel> _activeStudents = [];
  List<UserModel> _teachers = [];
  List<ScheduleSlot> _allScheduleSlots = [];
  final Map<String, ClassroomModel> _classroomMap = {};
  final Map<String, SubjectModel> _subjectMap = {};
  final Map<String, UserModel> _teacherMap = {};

  // --- Raw Fetched Data ---
  List<InstitutionAttendanceRecapModel> _fetchedRecaps = [];
  List<SubjectAttendanceModel> _fetchedSubjectAttendances = [];
  List<TeacherAttendanceModel> _fetchedTeacherAttendances = [];

  // --- Computed Output for UI ---
  final allSummaries = <PersonAttendanceSummary>[].obs;
  final filteredSummaries = <PersonAttendanceSummary>[].obs;
  final topDiligentList = <PersonAttendanceSummary>[].obs;
  final topTruantList = <PersonAttendanceSummary>[].obs;

  final dailyTrendChartPoints = <AttendanceChartPoint>[].obs;
  final groupComparisonChartPoints = <AttendanceChartPoint>[].obs;

  // Global KPI Counters
  final kpiOverallRate = 0.0.obs;
  final kpiTotalPresent = 0.obs;
  final kpiTotalLate = 0.obs;
  final kpiTotalSickPermit = 0.obs;
  final kpiTotalAbsent = 0.obs;
  final kpiTotalSkipSlots = 0.obs;
  final kpiTotalNotSet = 0.obs;
  final kpiTotalSessionsCount = 0.obs;

  String get runningYear => settingController.schoolSetting.value?.runningYear ?? '2024-2025';

  String get selectedClassroomLabel {
    if (selectedClassroomId.value == 'all') return 'Semua Kelas';
    return _classroomMap[selectedClassroomId.value]?.name ?? classrooms.firstWhereOrNull((c) => c.id == selectedClassroomId.value)?.name ?? 'Semua Kelas';
  }

  String get selectedSubjectLabel {
    if (selectedSubjectId.value == 'all') return 'Semua Mapel';
    return _subjectMap[selectedSubjectId.value]?.name ?? subjects.firstWhereOrNull((s) => s.id == selectedSubjectId.value)?.name ?? 'Semua Mapel';
  }

  // --- Smart View Getters ---
  int get totalPages {
    if (filteredSummaries.isEmpty) return 1;
    if (showAllRows.value) return 1;
    return (filteredSummaries.length / pageSize.value).ceil().clamp(1, 99999);
  }

  List<PersonAttendanceSummary> get visiblePageSummaries {
    final list = filteredSummaries;
    if (list.isEmpty) return const [];
    if (showAllRows.value) return list;

    final int size = pageSize.value;
    final int safePage = currentPage.value.clamp(0, totalPages - 1);
    final int start = safePage * size;
    if (start >= list.length) return list.take(size).toList();
    final int end = (start + size) > list.length ? list.length : (start + size);
    return list.sublist(start, end);
  }

  @override
  void onInit() {
    super.onInit();
    final now = DateTime.now();
    selectedPresetDays.value = 14;
    selectedDateRange.value = drp.DateRange(now.subtract(const Duration(days: 13)), now);
    debounce(
      searchQuery,
      (_) {
        currentPage.value = 0;
        _applyTableFilters();
      },
      time: const Duration(milliseconds: 250),
    );
    fetchInitialMasterAndReport();
  }

  // --- Filter & Smart View Setters ---

  void setPageSize(int newSize) {
    showAllRows.value = false;
    pageSize.value = newSize;
    currentPage.value = 0;
  }

  void toggleShowAllSmart() {
    showAllRows.value = !showAllRows.value;
    currentPage.value = 0;
  }

  void goToPage(int page) {
    final maxPage = totalPages - 1;
    currentPage.value = page.clamp(0, maxPage < 0 ? 0 : maxPage);
  }

  void nextPage() => goToPage(currentPage.value + 1);

  void prevPage() => goToPage(currentPage.value - 1);

  void setReportCategory(int index) {
    if (reportCategory.value == index) return;
    reportCategory.value = index;
    if (statusFilter.value == 'not_set' && index != 0) {
      statusFilter.value = 'all';
    }
    showAllRows.value = false;
    currentPage.value = 0;
    _recalculateActiveView();
  }

  void setTargetRole(String role) {
    if (targetRole.value == role) return;
    targetRole.value = role;
    statusFilter.value = 'all';
    showAllRows.value = false;
    currentPage.value = 0;
    _recalculateActiveView();
  }

  void setChartViewMode(int index) {
    chartViewMode.value = index;
  }

  void setStatusFilter(String filter) {
    statusFilter.value = filter;
    showAllRows.value = false;
    currentPage.value = 0;
    _applyTableFilters();
  }

  void setClassroomFilter(String classId) {
    selectedClassroomId.value = classId;
    showAllRows.value = false;
    currentPage.value = 0;
    _recalculateActiveView();
  }

  void setSubjectFilter(String subjectId) {
    selectedSubjectId.value = subjectId;
    showAllRows.value = false;
    currentPage.value = 0;
    _recalculateActiveView();
  }

  Future<void> setDateRange(drp.DateRange range, {int presetDays = 0}) async {
    selectedPresetDays.value = presetDays;
    selectedDateRange.value = range;
    currentPage.value = 0;
    await fetchReportDataOnly();
  }

  Future<void> setQuickDatePreset(int days) async {
    final now = DateTime.now();
    final start = now.subtract(Duration(days: days - 1));
    await setDateRange(drp.DateRange(start, now), presetDays: days);
  }

  // --- Master & Report Data Fetching ---

  Future<void> fetchInitialMasterAndReport() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchDayConfigs(),
        _fetchClassrooms(),
        _fetchSubjects(),
        _fetchStudents(),
        _fetchTeachers(),
        _fetchScheduleSlots(),
      ]);
      await _fetchPeriodData();
      // Beri jeda satu event frame agar animasi loading tetap mulus saat memproses dataset besar
      await Future.delayed(Duration.zero);
      _recalculateActiveView();
    } catch (e) {
      debugPrint("Error initializing attendance report: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchReportDataOnly() async {
    isLoading.value = true;
    try {
      await _fetchPeriodData();
      await Future.delayed(Duration.zero);
      _recalculateActiveView();
    } catch (e) {
      debugPrint("Error fetching period report data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchDayConfigs() async {
    try {
      final doc = await dbRefs.scheduleRef.doc(runningYear).get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          final List<dynamic> raw = data['dayConfigs'];
          _dayConfigs = raw.map((json) => DayConfig.fromJson(json)).toList();
          for (var c in _dayConfigs) {
            c.ensureTimeRanges();
          }
          return;
        }
      }
    } catch (e) {
      debugPrint("Error fetching dayConfigs: $e");
    }
    _dayConfigs = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ].map((d) => DayConfig(day: d)).toList();
  }

  bool _isDayActiveInConfig(String englishDayName) {
    if (_dayConfigs.isEmpty) return true;
    return _dayConfigs.any(
      (c) => c.day.toLowerCase() == englishDayName.toLowerCase() && c.isActive,
    );
  }

  List<DateTime> _getActiveSchoolDatesInRange() {
    final range = selectedDateRange.value;
    if (range == null) return [];

    final now = DateTime.now();
    final todayOnly = DateTime(now.year, now.month, now.day);
    DateTime current = DateTime(range.start.year, range.start.month, range.start.day);
    DateTime end = DateTime(range.end.year, range.end.month, range.end.day);
    if (end.isAfter(todayOnly)) end = todayOnly;

    final List<DateTime> activeDates = [];
    while (!current.isAfter(end)) {
      final dayName = DateFormat('EEEE', 'en_US').format(current);
      if (_isDayActiveInConfig(dayName)) {
        activeDates.add(current);
      }
      current = current.add(const Duration(days: 1));
    }
    return activeDates;
  }

  Future<void> _fetchClassrooms() async {
    try {
      final list = await AcademyService.getClassroom();
      list.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classrooms.assignAll(list);
      _classroomMap.clear();
      for (var c in list) {
        if (c.id != null) _classroomMap[c.id!] = c;
      }
    } catch (e) {
      debugPrint("Error fetching classrooms: $e");
    }
  }

  Future<void> _fetchSubjects() async {
    try {
      final list = await AcademyService.getSubject('');
      list.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      subjects.assignAll(list);
      _subjectMap.clear();
      for (var s in list) {
        if (s.id != null) _subjectMap[s.id!] = s;
      }
    } catch (e) {
      debugPrint("Error fetching subjects: $e");
    }
  }

  Future<void> _fetchStudents() async {
    try {
      final snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
      _activeStudents = snap.docs.map((d) => StudentAdmissionModel.fromFirestore(d)).toList();
    } catch (e) {
      debugPrint("Error fetching students: $e");
    }
  }

  Future<void> _fetchTeachers() async {
    try {
      final list = await UserService.getUserByType('teacher');
      list.sort((a, b) {
        final codeA = a.teacherCode;
        final codeB = b.teacherCode;
        if (codeA == null && codeB == null) {
          return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
        }
        if (codeA == null) return 1;
        if (codeB == null) return -1;
        final intA = int.tryParse(codeA);
        final intB = int.tryParse(codeB);
        if (intA != null && intB != null) return intA.compareTo(intB);
        return codeA.toLowerCase().compareTo(codeB.toLowerCase());
      });
      _teachers = list;
      _teacherMap.clear();
      for (var t in list) {
        if (t.id != null) _teacherMap[t.id!] = t;
      }
    } catch (e) {
      debugPrint("Error fetching teachers: $e");
    }
  }

  Future<void> _fetchScheduleSlots() async {
    try {
      if (runningYear.isEmpty) return;
      final snap = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').get();
      _allScheduleSlots = snap.docs.map((d) => ScheduleSlot.fromJson(d.data())).toList();
    } catch (e) {
      debugPrint("Error fetching schedule slots: $e");
    }
  }

  Future<void> _fetchPeriodData() async {
    final range = selectedDateRange.value;
    if (range == null) return;

    final startTs = Timestamp.fromDate(
      DateTime(range.start.year, range.start.month, range.start.day, 0, 0, 0),
    );
    final endTs = Timestamp.fromDate(
      DateTime(range.end.year, range.end.month, range.end.day, 23, 59, 59),
    );

    final startStr = DateFormat('yyyy-MM-dd').format(range.start);
    final endStr = DateFormat('yyyy-MM-dd').format(range.end);

    final recapFuture = dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startTs).where('date', isLessThanOrEqualTo: endTs).get();

    final subjectAttFuture = dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('date_time', isGreaterThanOrEqualTo: startTs).where('date_time', isLessThanOrEqualTo: endTs).get();

    final teacherAttFuture = dbRefs.teacherAttendanceRef.where('date', isGreaterThanOrEqualTo: startStr).where('date', isLessThanOrEqualTo: endStr).get();

    final results = await Future.wait([recapFuture, subjectAttFuture, teacherAttFuture]);

    _fetchedRecaps = results[0].docs.map((d) => InstitutionAttendanceRecapModel.fromFirestore(d)).toList()..sort((a, b) => a.date.compareTo(b.date));

    _fetchedSubjectAttendances = results[1].docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList()..sort((a, b) => (a.dateTime ?? Timestamp.now()).compareTo(b.dateTime ?? Timestamp.now()));

    _fetchedTeacherAttendances = results[2].docs.map((d) => TeacherAttendanceModel.fromFirestore(d)).toList()..sort((a, b) => (a.date ?? '').compareTo(b.date ?? ''));
  }

  // --- Core Calculation Dispatcher ---

  void _recalculateActiveView() {
    if (reportCategory.value == 0) {
      if (targetRole.value == 'student') {
        _calculateStudentInstitutionReport();
      } else {
        _calculateTeacherInstitutionReport();
      }
    } else {
      if (targetRole.value == 'student') {
        _calculateStudentSubjectReport();
      } else {
        _calculateTeacherSubjectReport();
      }
    }
    _applyTableFilters();
  }

  // =========================================================================
  // 1. SISWA - INSTITUTION ATTENDANCE
  // =========================================================================
  void _calculateStudentInstitutionReport() {
    final classFilter = selectedClassroomId.value;
    final Map<String, PersonAttendanceSummary> summaryMap = {};

    for (var s in _activeStudents) {
      final uid = s.userId;
      if (uid == null || uid.isEmpty) continue;
      if (classFilter != 'all' && s.classroomId != classFilter) continue;

      final className = _classroomMap[s.classroomId]?.name ?? s.className ?? '-';
      summaryMap[uid] = PersonAttendanceSummary(
        id: uid,
        name: s.name ?? 'Siswa',
        subtitle: className,
        secondaryCode: s.classroomId,
        isTeacher: false,
      );
    }

    final Map<String, AttendanceChartPoint> dailyMap = {};
    final Map<String, Map<String, int>> classCounts = {};

    int globalPresent = 0;
    int globalLate = 0;
    int globalSickPermit = 0;
    int globalAbsent = 0;
    int globalSkipSlots = 0;
    int totalRecapsCount = 0;

    for (var recap in _fetchedRecaps) {
      if (classFilter != 'all' && recap.classroomId != classFilter) continue;
      totalRecapsCount++;

      final dateObj = recap.date.toDate();
      final dateKey = DateFormat('yyyy-MM-dd').format(dateObj);
      final shortDateLabel = DateFormat('dd/MM').format(dateObj);
      final fullDateLabel = DateFormat('dd MMM yyyy').format(dateObj);
      final className = _classroomMap[recap.classroomId]?.name ?? recap.className;

      int dayP = 0, dayL = 0, daySP = 0, dayA = 0;

      recap.attendanceData.forEach((studentId, detail) {
        final summary = summaryMap.putIfAbsent(
          studentId,
          () => PersonAttendanceSummary(
            id: studentId,
            name: detail.name,
            subtitle: detail.className.isNotEmpty ? detail.className : className,
            secondaryCode: detail.nisn,
            isTeacher: false,
          ),
        );

        final status = detail.finalStatus.toLowerCase();
        if (status == 'none' || status == '-') return;

        summary.totalSessions++;
        if (status == 'present') {
          summary.presentCount++;
          dayP++;
          globalPresent++;
        } else if (status == 'early') {
          summary.earlyCount++;
          dayP++;
          globalPresent++;
        } else if (status == 'late' || status == 'late_and_early') {
          summary.lateCount++;
          dayL++;
          globalLate++;
        } else if (status == 'sick') {
          summary.sickCount++;
          daySP++;
          globalSickPermit++;
        } else if (status == 'permission') {
          summary.permissionCount++;
          daySP++;
          globalSickPermit++;
        } else if (status == 'absent') {
          summary.absentCount++;
          dayA++;
          globalAbsent++;
        }

        final List<SlotBriefItem> slotItems = [];
        int skippedToday = 0;
        if (detail.slots.isNotEmpty) {
          final sortedSlotKeys = detail.slots.keys.toList()..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));

          for (var key in sortedSlotKeys) {
            final slot = detail.slots[key]!;
            final meta = recap.slotMetadata[key];
            final slotStatus = slot.status.toLowerCase();
            if (slotStatus != 'none' && slotStatus != 'not_set' && slotStatus.isNotEmpty) {
              summary.totalSlotSessions++;
              if (slotStatus == 'absent' && (status == 'present' || status == 'late' || status == 'early' || status == 'late_and_early')) {
                summary.skippedSlotCount++;
                skippedToday++;
                globalSkipSlots++;
              }
              slotItems.add(
                SlotBriefItem(
                  slotNumber: slot.slotNumber,
                  subjectName: meta?.subjectName ?? _subjectMap[slot.subjectId]?.name ?? 'Mapel',
                  teacherName: meta?.teacherName ?? _teacherMap[slot.teacherId]?.name ?? '-',
                  status: slotStatus,
                  note: slot.notes,
                ),
              );
            }
          }
        }

        final inStr = detail.checkIn.time != null ? DateFormat('HH:mm').format(detail.checkIn.time!.toDate()) : '--:--';
        final outStr = detail.checkOut.time != null ? DateFormat('HH:mm').format(detail.checkOut.time!.toDate()) : '--:--';

        summary.history.add(
          AttendanceHistoryItem(
            date: dateObj,
            title: recap.title.isNotEmpty ? recap.title : 'Kehadiran Harian',
            subtitle: className,
            badgeText: skippedToday > 0 ? 'In $inStr • Out $outStr ($skippedToday Slot Alpa)' : 'In $inStr • Out $outStr',
            status: status,
            note: detail.notes,
            slotDetails: slotItems,
          ),
        );

        final cKey = recap.classroomId.isNotEmpty ? recap.classroomId : className;
        classCounts.putIfAbsent(
          cKey,
          () => {'present': 0, 'late': 0, 'sp': 0, 'absent': 0},
        );
        if (status == 'present' || status == 'early') {
          classCounts[cKey]!['present'] = classCounts[cKey]!['present']! + 1;
        } else if (status == 'late' || status == 'late_and_early') {
          classCounts[cKey]!['late'] = classCounts[cKey]!['late']! + 1;
        } else if (status == 'sick' || status == 'permission') {
          classCounts[cKey]!['sp'] = classCounts[cKey]!['sp']! + 1;
        } else if (status == 'absent') {
          classCounts[cKey]!['absent'] = classCounts[cKey]!['absent']! + 1;
        }
      });

      final prev = dailyMap[dateKey];
      dailyMap[dateKey] = AttendanceChartPoint(
        label: shortDateLabel,
        fullLabel: fullDateLabel,
        present: (prev?.present ?? 0) + dayP,
        lateCount: (prev?.lateCount ?? 0) + dayL,
        sickAndPermit: (prev?.sickAndPermit ?? 0) + daySP,
        absent: (prev?.absent ?? 0) + dayA,
      );
    }

    for (var s in summaryMap.values) {
      s.history.sort((a, b) => b.date.compareTo(a.date));
    }

    final sortedDailyKeys = dailyMap.keys.toList()..sort();
    dailyTrendChartPoints.assignAll(sortedDailyKeys.map((k) => dailyMap[k]!).toList());

    final List<AttendanceChartPoint> classChartList = [];
    classCounts.forEach((cId, counts) {
      final cModel = _classroomMap[cId];
      final shortCode = (cModel?.code != null && cModel!.code!.isNotEmpty) ? cModel.code! : (cModel?.name ?? cId);
      final fullName = cModel?.name ?? cId;
      classChartList.add(
        AttendanceChartPoint(
          label: shortCode,
          fullLabel: fullName,
          present: counts['present'] ?? 0,
          lateCount: counts['late'] ?? 0,
          sickAndPermit: counts['sp'] ?? 0,
          absent: counts['absent'] ?? 0,
        ),
      );
    });
    classChartList.sort((a, b) => a.label.compareTo(b.label));
    groupComparisonChartPoints.assignAll(classChartList);

    _finalizeSummaryLists(
      summaries: summaryMap.values.toList(),
      present: globalPresent,
      lateCount: globalLate,
      sickPermit: globalSickPermit,
      absent: globalAbsent,
      skipSlots: globalSkipSlots,
      notSet: 0,
      sessionsCount: totalRecapsCount,
    );
  }

  // =========================================================================
  // 2. GURU - INSTITUTION ATTENDANCE (MENGACU KE MANAGE TEACHER ATTENDANCE)
  // Jika jadwal slot belum diset di teacherAttendanceRef -> dianggap "Not Set by Admin"
  // =========================================================================
  void _calculateTeacherInstitutionReport() {
    final classFilter = selectedClassroomId.value;
    final Map<String, PersonAttendanceSummary> summaryMap = {};

    // 1. Kelompokkan jadwal mengajar per guru
    final Map<String, List<ScheduleSlot>> teacherScheduleMap = {};
    for (var slot in _allScheduleSlots) {
      final tid = slot.teacherId;
      if (tid == null || tid.isEmpty) continue;
      if (slot.slotNumber == null || slot.classroomId == null || slot.subjectId == null) continue;
      if (classFilter != 'all' && slot.classroomId != classFilter) continue;
      teacherScheduleMap.putIfAbsent(tid, () => []).add(slot);
    }

    for (var t in _teachers) {
      final tid = t.id;
      if (tid == null || tid.isEmpty) continue;
      final tSlots = teacherScheduleMap[tid] ?? [];
      final taughtSubj = tSlots.map((s) => _subjectMap[s.subjectId]?.name).whereType<String>().toSet().take(2).join(', ');
      final codePrefix = (t.teacherCode != null && t.teacherCode!.isNotEmpty) ? '[${t.teacherCode}] ' : '';

      summaryMap[tid] = PersonAttendanceSummary(
        id: tid,
        name: t.name ?? 'Guru',
        subtitle: taughtSubj.isNotEmpty ? '$codePrefix$taughtSubj' : '${codePrefix}Tenaga Pendidik',
        secondaryCode: t.teacherCode,
        isTeacher: true,
      );
    }

    // 2. Indeks seluruh dokumen teacherAttendanceRef berdasarkan uniqueKey:
    // '$teacherId-$subjectId-$dateStr-$slotNumber'
    final Map<String, Map<String, dynamic>> adminAttendanceRecords = {};
    for (var data in _fetchedTeacherAttendances) {
      if (data.teacherId == null || data.subjectId == null || data.date == null) continue;
      if (classFilter != 'all' && data.classroomId != classFilter) continue;

      final teacherId = data.teacherId!;
      final subjectId = data.subjectId!;
      final dateStr = data.date!;
      final slotNumbers = data.slotNumbers ?? [];

      for (var slotNumber in slotNumbers) {
        final uniqueKey = '$teacherId-$subjectId-$dateStr-$slotNumber';
        adminAttendanceRecords[uniqueKey] = {
          'teacherId': teacherId,
          'subjectId': subjectId,
          'classroomId': data.classroomId,
          'date': dateStr,
          'status': (data.status ?? 'absent').toLowerCase(),
          'note': data.note,
        };
      }
    }

    // 3. Evaluasi setiap tanggal aktif dalam rentang tanggal terhadap jadwal masing-masing guru
    final activeDates = _getActiveSchoolDatesInRange();
    final Map<String, AttendanceChartPoint> dailyMap = {};
    final Map<String, Map<String, int>> classCounts = {};

    int globalPresent = 0;
    int globalSickPermit = 0;
    int globalAbsent = 0;
    int globalNotSet = 0;
    int totalSlotEvaluated = 0;

    for (var dateObj in activeDates) {
      final dateStr = DateFormat('yyyy-MM-dd').format(dateObj);
      final dayName = DateFormat('EEEE', 'en_US').format(dateObj);
      final shortDateLabel = DateFormat('dd/MM').format(dateObj);
      final fullDateLabel = DateFormat('dd MMM yyyy').format(dateObj);

      int dayP = 0, daySP = 0, dayA = 0, dayNotSet = 0;

      summaryMap.forEach((tid, summary) {
        final teacherSlotsToday = (teacherScheduleMap[tid] ?? []).where((s) => (s.day ?? '').toLowerCase() == dayName.toLowerCase()).toList()..sort((a, b) => (a.slotNumber ?? 0).compareTo(b.slotNumber ?? 0));

        if (teacherSlotsToday.isEmpty) return;

        final List<SlotBriefItem> daySlotBriefs = [];
        int tDayPresent = 0;
        int tDaySickPermit = 0;
        int tDayAbsent = 0;
        int tDayNotSet = 0;
        String? firstNote;

        for (var slot in teacherSlotsToday) {
          final slotNumber = slot.slotNumber!;
          final subjectId = slot.subjectId!;
          final classroomId = slot.classroomId!;
          final uniqueKey = '$tid-$subjectId-$dateStr-$slotNumber';

          final record = adminAttendanceRecords[uniqueKey];
          final String effectiveStatus = record != null ? (record['status'] as String? ?? 'absent') : 'not_set';
          final String? note = record?['note'] as String?;
          if (note != null && note.isNotEmpty && firstNote == null) {
            firstNote = note;
          }

          summary.totalSessions++;
          summary.totalSlotSessions++;
          totalSlotEvaluated++;

          final cName = _classroomMap[classroomId]?.name ?? 'Kelas';
          final sName = _subjectMap[subjectId]?.name ?? 'Mapel';

          classCounts.putIfAbsent(
            classroomId,
            () => {'present': 0, 'sp': 0, 'absent': 0, 'not_set': 0},
          );

          if (effectiveStatus == 'present') {
            summary.presentCount++;
            tDayPresent++;
            dayP++;
            globalPresent++;
            classCounts[classroomId]!['present'] = classCounts[classroomId]!['present']! + 1;
          } else if (effectiveStatus == 'sick') {
            summary.sickCount++;
            tDaySickPermit++;
            daySP++;
            globalSickPermit++;
            classCounts[classroomId]!['sp'] = classCounts[classroomId]!['sp']! + 1;
          } else if (effectiveStatus == 'permission') {
            summary.permissionCount++;
            tDaySickPermit++;
            daySP++;
            globalSickPermit++;
            classCounts[classroomId]!['sp'] = classCounts[classroomId]!['sp']! + 1;
          } else if (effectiveStatus == 'absent') {
            summary.absentCount++;
            tDayAbsent++;
            dayA++;
            globalAbsent++;
            classCounts[classroomId]!['absent'] = classCounts[classroomId]!['absent']! + 1;
          } else {
            summary.notSetCount++;
            tDayNotSet++;
            dayNotSet++;
            globalNotSet++;
            classCounts[classroomId]!['not_set'] = classCounts[classroomId]!['not_set']! + 1;
          }

          daySlotBriefs.add(
            SlotBriefItem(
              slotNumber: slotNumber,
              subjectName: '$sName ($cName)',
              teacherName: summary.name,
              status: effectiveStatus,
              note: note,
            ),
          );
        }

        String dayOverallStatus;
        if (tDayAbsent > 0) {
          dayOverallStatus = 'absent';
        } else if (tDayNotSet == teacherSlotsToday.length) {
          dayOverallStatus = 'not_set';
        } else if (tDayPresent > 0 && tDayNotSet > 0) {
          dayOverallStatus = 'not_set';
        } else if (tDaySickPermit > 0 && tDayPresent == 0) {
          dayOverallStatus = 'permission';
        } else {
          dayOverallStatus = 'present';
        }

        final List<String> parts = [];
        if (tDayPresent > 0) parts.add('$tDayPresent Hadir');
        if (tDaySickPermit > 0) parts.add('$tDaySickPermit S/I');
        if (tDayAbsent > 0) parts.add('$tDayAbsent Alpa');
        if (tDayNotSet > 0) parts.add('$tDayNotSet Not Set by Admin');

        summary.history.add(
          AttendanceHistoryItem(
            date: dateObj,
            title: 'Jadwal Mengajar (${teacherSlotsToday.length} Slot)',
            subtitle: parts.join(' • '),
            badgeText: '${teacherSlotsToday.length} Slot',
            status: dayOverallStatus,
            note: firstNote,
            slotDetails: daySlotBriefs,
          ),
        );
      });

      if ((dayP + daySP + dayA + dayNotSet) > 0) {
        dailyMap[dateStr] = AttendanceChartPoint(
          label: shortDateLabel,
          fullLabel: fullDateLabel,
          present: dayP,
          lateCount: 0,
          sickAndPermit: daySP,
          absent: dayA,
          notSet: dayNotSet,
        );
      }
    }

    for (var s in summaryMap.values) {
      s.history.sort((a, b) => b.date.compareTo(a.date));
    }

    final sortedDailyKeys = dailyMap.keys.toList()..sort();
    dailyTrendChartPoints.assignAll(sortedDailyKeys.map((k) => dailyMap[k]!).toList());

    final List<AttendanceChartPoint> classChartList = [];
    classCounts.forEach((cId, counts) {
      final cModel = _classroomMap[cId];
      final shortCode = (cModel?.code != null && cModel!.code!.isNotEmpty) ? cModel.code! : (cModel?.name ?? cId);
      final fullName = cModel?.name ?? cId;
      classChartList.add(
        AttendanceChartPoint(
          label: shortCode,
          fullLabel: fullName,
          present: counts['present'] ?? 0,
          lateCount: 0,
          sickAndPermit: counts['sp'] ?? 0,
          absent: counts['absent'] ?? 0,
          notSet: counts['not_set'] ?? 0,
        ),
      );
    });
    classChartList.sort((a, b) => a.label.compareTo(b.label));
    groupComparisonChartPoints.assignAll(classChartList);

    _finalizeSummaryLists(
      summaries: summaryMap.values.where((s) => s.totalSessions > 0 || _teachers.length <= 20).toList(),
      present: globalPresent,
      lateCount: 0,
      sickPermit: globalSickPermit,
      absent: globalAbsent,
      skipSlots: 0,
      notSet: globalNotSet,
      sessionsCount: totalSlotEvaluated,
    );
  }

  // =========================================================================
  // 3. SISWA - SUBJECT ATTENDANCE (KEHADIRAN PER MATA PELAJARAN)
  // =========================================================================
  void _calculateStudentSubjectReport() {
    final classFilter = selectedClassroomId.value;
    final subjFilter = selectedSubjectId.value;

    final Map<String, PersonAttendanceSummary> summaryMap = {};
    for (var s in _activeStudents) {
      final uid = s.userId;
      if (uid == null || uid.isEmpty) continue;
      if (classFilter != 'all' && s.classroomId != classFilter) continue;

      final className = _classroomMap[s.classroomId]?.name ?? s.className ?? '-';
      summaryMap[uid] = PersonAttendanceSummary(
        id: uid,
        name: s.name ?? 'Siswa',
        subtitle: className,
        secondaryCode: s.classroomId,
        isTeacher: false,
      );
    }

    final Map<String, AttendanceChartPoint> dailyMap = {};
    final Map<String, Map<String, int>> subjectCounts = {};

    int globalPresent = 0;
    int globalSickPermit = 0;
    int globalAbsent = 0;
    int matchingSessions = 0;

    for (var doc in _fetchedSubjectAttendances) {
      if (classFilter != 'all' && doc.classroomId != classFilter) continue;
      if (subjFilter != 'all' && doc.subjectId != subjFilter) continue;

      matchingSessions++;
      final dateObj = doc.dateTime?.toDate() ?? DateTime.now();
      final dKey = DateFormat('yyyy-MM-dd').format(dateObj);
      final shortDate = DateFormat('dd/MM').format(dateObj);
      final fullDate = DateFormat('dd MMM yyyy').format(dateObj);

      final subjId = doc.subjectId ?? '';
      final subjName = _subjectMap[subjId]?.name ?? 'Mata Pelajaran';
      final teacherName = _teacherMap[doc.teacherId]?.name ?? 'Guru';
      final className = _classroomMap[doc.classroomId]?.name ?? '-';
      final slotStr = _formatSlots(doc.slotNumbers);

      int dayP = 0, daySP = 0, dayA = 0;

      subjectCounts.putIfAbsent(
        subjId.isNotEmpty ? subjId : subjName,
        () => {'present': 0, 'late': 0, 'sp': 0, 'absent': 0},
      );
      final sBucket = subjectCounts[subjId.isNotEmpty ? subjId : subjName]!;

      if (doc.attendanceData != null) {
        doc.attendanceData!.forEach((studentId, rawVal) {
          final status = _extractStatus(rawVal);
          final note = _extractNote(rawVal);
          if (status.isEmpty || status == '-' || status == 'none') return;

          final summary = summaryMap.putIfAbsent(
            studentId,
            () => PersonAttendanceSummary(
              id: studentId,
              name: 'Siswa ($studentId)',
              subtitle: className,
              isTeacher: false,
            ),
          );

          summary.totalSessions++;
          if (status == 'present') {
            summary.presentCount++;
            dayP++;
            globalPresent++;
            sBucket['present'] = sBucket['present']! + 1;
          } else if (status == 'sick') {
            summary.sickCount++;
            daySP++;
            globalSickPermit++;
            sBucket['sp'] = sBucket['sp']! + 1;
          } else if (status == 'permission') {
            summary.permissionCount++;
            daySP++;
            globalSickPermit++;
            sBucket['sp'] = sBucket['sp']! + 1;
          } else if (status == 'absent') {
            summary.absentCount++;
            dayA++;
            globalAbsent++;
            sBucket['absent'] = sBucket['absent']! + 1;
          }

          summary.history.add(
            AttendanceHistoryItem(
              date: dateObj,
              title: subjName,
              subtitle: '$className • $teacherName',
              badgeText: slotStr,
              status: status,
              note: note,
            ),
          );
        });
      }

      final prev = dailyMap[dKey];
      dailyMap[dKey] = AttendanceChartPoint(
        label: shortDate,
        fullLabel: fullDate,
        present: (prev?.present ?? 0) + dayP,
        lateCount: 0,
        sickAndPermit: (prev?.sickAndPermit ?? 0) + daySP,
        absent: (prev?.absent ?? 0) + dayA,
      );
    }

    for (var s in summaryMap.values) {
      s.history.sort((a, b) => b.date.compareTo(a.date));
    }

    final sortedKeys = dailyMap.keys.toList()..sort();
    dailyTrendChartPoints.assignAll(sortedKeys.map((k) => dailyMap[k]!).toList());

    final List<AttendanceChartPoint> subjChartList = [];
    subjectCounts.forEach((sId, counts) {
      final sModel = _subjectMap[sId];
      String code = sModel?.code ?? '';
      if (code.isEmpty || code == '-') {
        final name = sModel?.name ?? sId;
        code = name.length > 4 ? name.substring(0, 4).toUpperCase() : name.toUpperCase();
      }
      subjChartList.add(
        AttendanceChartPoint(
          label: code,
          fullLabel: sModel?.name ?? sId,
          present: counts['present'] ?? 0,
          lateCount: 0,
          sickAndPermit: counts['sp'] ?? 0,
          absent: counts['absent'] ?? 0,
        ),
      );
    });
    subjChartList.sort((a, b) => a.label.compareTo(b.label));
    groupComparisonChartPoints.assignAll(subjChartList);

    _finalizeSummaryLists(
      summaries: summaryMap.values.toList(),
      present: globalPresent,
      lateCount: 0,
      sickPermit: globalSickPermit,
      absent: globalAbsent,
      skipSlots: 0,
      notSet: 0,
      sessionsCount: matchingSessions,
    );
  }

  // =========================================================================
  // 4. GURU - SUBJECT ATTENDANCE
  // Mengecek apakah Guru melakukan absen mapel (subjectAttendanceRef) di hari dan slot jadwalnya
  // =========================================================================
  void _calculateTeacherSubjectReport() {
    final classFilter = selectedClassroomId.value;
    final subjFilter = selectedSubjectId.value;

    final Map<String, PersonAttendanceSummary> summaryMap = {};
    final Map<String, List<ScheduleSlot>> teacherScheduleMap = {};

    for (var slot in _allScheduleSlots) {
      final tid = slot.teacherId;
      if (tid == null || tid.isEmpty) continue;
      if (slot.slotNumber == null || slot.classroomId == null || slot.subjectId == null) continue;
      if (classFilter != 'all' && slot.classroomId != classFilter) continue;
      if (subjFilter != 'all' && slot.subjectId != subjFilter) continue;
      teacherScheduleMap.putIfAbsent(tid, () => []).add(slot);
    }

    for (var t in _teachers) {
      final tid = t.id;
      if (tid == null || tid.isEmpty) continue;
      final tSlots = teacherScheduleMap[tid] ?? [];
      final taughtSubj = tSlots.map((s) => _subjectMap[s.subjectId]?.name).whereType<String>().toSet().take(2).join(', ');
      final codePrefix = (t.teacherCode != null && t.teacherCode!.isNotEmpty) ? '[${t.teacherCode}] ' : '';

      summaryMap[tid] = PersonAttendanceSummary(
        id: tid,
        name: t.name ?? 'Guru',
        subtitle: taughtSubj.isNotEmpty ? '$codePrefix$taughtSubj' : '${codePrefix}Tenaga Pendidik',
        secondaryCode: t.teacherCode,
        isTeacher: true,
      );
    }

    final Map<String, Set<int>> subjectAttendanceSlotsMap = {};
    for (var sa in _fetchedSubjectAttendances) {
      if (sa.teacherId == null || sa.subjectId == null || sa.dateTime == null) continue;
      if (classFilter != 'all' && sa.classroomId != classFilter) continue;
      if (subjFilter != 'all' && sa.subjectId != subjFilter) continue;

      final dateStr = DateFormat('yyyy-MM-dd').format(sa.dateTime!.toDate());
      final key = '${sa.teacherId}-${sa.subjectId}-$dateStr';
      final slots = (sa.slotNumbers ?? []).map((e) => int.tryParse(e.toString()) ?? 0).toSet();
      subjectAttendanceSlotsMap.putIfAbsent(key, () => <int>{}).addAll(slots);
    }

    final activeDates = _getActiveSchoolDatesInRange();
    final Map<String, AttendanceChartPoint> dailyMap = {};
    final Map<String, Map<String, int>> subjectFulfillment = {};

    int globalConductedSlots = 0;
    int globalMissedSlots = 0;
    int totalEvaluatedSlots = 0;

    for (var dateObj in activeDates) {
      final dateStr = DateFormat('yyyy-MM-dd').format(dateObj);
      final dayName = DateFormat('EEEE', 'en_US').format(dateObj);
      final shortDateLabel = DateFormat('dd/MM').format(dateObj);
      final fullDateLabel = DateFormat('dd MMM yyyy').format(dateObj);

      int dayP = 0, dayA = 0;

      summaryMap.forEach((tid, summary) {
        final teacherSlotsToday = (teacherScheduleMap[tid] ?? []).where((s) => (s.day ?? '').toLowerCase() == dayName.toLowerCase()).toList()..sort((a, b) => (a.slotNumber ?? 0).compareTo(b.slotNumber ?? 0));

        if (teacherSlotsToday.isEmpty) return;

        final List<SlotBriefItem> daySlotBriefs = [];
        int tDayPresent = 0;
        int tDayAbsent = 0;

        for (var slot in teacherSlotsToday) {
          final slotNumber = slot.slotNumber!;
          final subjectId = slot.subjectId!;
          final classroomId = slot.classroomId!;
          final attendanceKey = '$tid-$subjectId-$dateStr';

          final bool hasSetAttendance = subjectAttendanceSlotsMap[attendanceKey]?.contains(slotNumber) ?? false;

          final String status = hasSetAttendance ? 'present' : 'absent';
          final String cName = _classroomMap[classroomId]?.name ?? 'Kelas';
          final String sName = _subjectMap[subjectId]?.name ?? 'Mapel';

          summary.totalSessions++;
          summary.totalSlotSessions++;
          totalEvaluatedSlots++;

          subjectFulfillment.putIfAbsent(
            subjectId,
            () => {'present': 0, 'absent': 0},
          );

          if (hasSetAttendance) {
            summary.presentCount++;
            tDayPresent++;
            dayP++;
            globalConductedSlots++;
            subjectFulfillment[subjectId]!['present'] = subjectFulfillment[subjectId]!['present']! + 1;
          } else {
            summary.absentCount++;
            summary.skippedSlotCount++;
            tDayAbsent++;
            dayA++;
            globalMissedSlots++;
            subjectFulfillment[subjectId]!['absent'] = subjectFulfillment[subjectId]!['absent']! + 1;
          }

          daySlotBriefs.add(
            SlotBriefItem(
              slotNumber: slotNumber,
              subjectName: '$sName ($cName)',
              teacherName: summary.name,
              status: status,
              note: hasSetAttendance ? 'Sudah mengisi absensi mata pelajaran' : 'Tidak / belum mengisi absensi di slot ini',
            ),
          );
        }

        final String dayOverallStatus = tDayAbsent == 0 ? 'present' : (tDayPresent > 0 ? 'late' : 'absent');

        summary.history.add(
          AttendanceHistoryItem(
            date: dateObj,
            title: tDayAbsent == 0 ? 'Hadir Mengajar Penuh ($tDayPresent/${teacherSlotsToday.length} Slot)' : (tDayPresent > 0 ? 'Mengajar Parsial ($tDayPresent Hadir • $tDayAbsent Kosong)' : 'Tidak Absen Mengajar (0/${teacherSlotsToday.length} Slot)'),
            subtitle: dayName,
            badgeText: '$tDayPresent/${teacherSlotsToday.length} Slot Terisi',
            status: dayOverallStatus,
            slotDetails: daySlotBriefs,
          ),
        );
      });

      if ((dayP + dayA) > 0) {
        dailyMap[dateStr] = AttendanceChartPoint(
          label: shortDateLabel,
          fullLabel: fullDateLabel,
          present: dayP,
          lateCount: 0,
          sickAndPermit: 0,
          absent: dayA,
        );
      }
    }

    for (var s in summaryMap.values) {
      s.history.sort((a, b) => b.date.compareTo(a.date));
    }

    final sortedDailyKeys = dailyMap.keys.toList()..sort();
    dailyTrendChartPoints.assignAll(sortedDailyKeys.map((k) => dailyMap[k]!).toList());

    final List<AttendanceChartPoint> subjChartList = [];
    subjectFulfillment.forEach((sId, counts) {
      final sModel = _subjectMap[sId];
      String code = sModel?.code ?? '';
      if (code.isEmpty || code == '-') {
        final name = sModel?.name ?? sId;
        code = name.length > 4 ? name.substring(0, 4).toUpperCase() : name.toUpperCase();
      }
      subjChartList.add(
        AttendanceChartPoint(
          label: code,
          fullLabel: sModel?.name ?? sId,
          present: counts['present'] ?? 0,
          lateCount: 0,
          sickAndPermit: 0,
          absent: counts['absent'] ?? 0,
        ),
      );
    });
    subjChartList.sort((a, b) => a.label.compareTo(b.label));
    groupComparisonChartPoints.assignAll(subjChartList);

    _finalizeSummaryLists(
      summaries: summaryMap.values.where((s) => s.totalSessions > 0 || _teachers.length <= 20).toList(),
      present: globalConductedSlots,
      lateCount: 0,
      sickPermit: 0,
      absent: globalMissedSlots,
      skipSlots: globalMissedSlots,
      notSet: 0,
      sessionsCount: totalEvaluatedSlots,
    );
  }

  // --- Helper Finalisasi Ranking & KPI ---

  void _finalizeSummaryLists({
    required List<PersonAttendanceSummary> summaries,
    required int present,
    required int lateCount,
    required int sickPermit,
    required int absent,
    required int skipSlots,
    required int notSet,
    required int sessionsCount,
  }) {
    allSummaries.assignAll(summaries);

    final int totalEvents = present + lateCount + sickPermit + absent + notSet;
    kpiOverallRate.value = totalEvents > 0 ? (((present + lateCount) / totalEvents) * 100).clamp(0.0, 100.0) : 0.0;
    kpiTotalPresent.value = present;
    kpiTotalLate.value = lateCount;
    kpiTotalSickPermit.value = sickPermit;
    kpiTotalAbsent.value = absent;
    kpiTotalSkipSlots.value = skipSlots;
    kpiTotalNotSet.value = notSet;
    kpiTotalSessionsCount.value = sessionsCount;

    final diligentCandidates = summaries.where((s) => s.totalSessions > 0 && s.totalAttended > 0).toList()
      ..sort((a, b) {
        final cmp = b.diligenceScore.compareTo(a.diligenceScore);
        if (cmp != 0) return cmp;
        return b.totalAttended.compareTo(a.totalAttended);
      });
    topDiligentList.assignAll(diligentCandidates.take(5).toList());

    final truantCandidates = summaries.where((s) => s.absentCount > 0 || s.skippedSlotCount > 0 || s.lateCount > 0).toList()
      ..sort((a, b) {
        final cmp = b.truancyScore.compareTo(a.truancyScore);
        if (cmp != 0) return cmp;
        return a.attendancePercentage.compareTo(b.attendancePercentage);
      });
    topTruantList.assignAll(truantCandidates.take(5).toList());
  }

  void _applyTableFilters() {
    final query = searchQuery.value.toLowerCase().trim();
    final filter = statusFilter.value;

    final results = allSummaries.where((item) {
      if (query.isNotEmpty) {
        final matchName = item.name.toLowerCase().contains(query);
        final matchSub = item.subtitle.toLowerCase().contains(query);
        if (!matchName && !matchSub) return false;
      }

      if (filter == 'diligent') {
        return item.isDiligent;
      } else if (filter == 'truant') {
        return item.absentCount > 0 || item.skippedSlotCount > 0;
      } else if (filter == 'late') {
        return item.lateCount > 0;
      } else if (filter == 'sick_permit') {
        return (item.sickCount + item.permissionCount) > 0;
      } else if (filter == 'not_set') {
        return item.notSetCount > 0;
      }
      return true;
    }).toList();

    if (filter == 'truant') {
      results.sort((a, b) => b.truancyScore.compareTo(a.truancyScore));
    } else if (filter == 'diligent') {
      results.sort((a, b) => b.diligenceScore.compareTo(a.diligenceScore));
    } else if (filter == 'not_set') {
      results.sort((a, b) => b.notSetCount.compareTo(a.notSetCount));
    } else {
      results.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }

    filteredSummaries.assignAll(results);
    if (currentPage.value >= totalPages) {
      currentPage.value = 0;
    }
  }

  // --- Export Excel ---

  Future<void> exportToExcel(BuildContext context) async {
    if (isExporting.value) return;
    if (filteredSummaries.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('no_data'));
      return;
    }

    isExporting.value = true;
    try {
      final excel = excel_package.Excel.createExcel();
      const String sheetName = 'Attendance_Report';
      final sheet = excel[sheetName];
      excel.setDefaultSheet(sheetName);
      if (excel.tables.keys.contains('Sheet1')) excel.delete('Sheet1');

      final headerStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.blue,
        fontColorHex: excel_package.ExcelColor.white,
      );
      final centerStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );
      final leftStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
      );

      final String modeTitle = reportCategory.value == 0 ? 'LAPORAN KEHADIRAN INSTITUSI' : 'LAPORAN KEHADIRAN MATA PELAJARAN';
      final String roleTitle = targetRole.value == 'student' ? 'SISWA' : 'GURU';
      final String rangeStr = selectedDateRange.value != null ? '${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.end)}' : '-';

      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_package.TextCellValue('$modeTitle ($roleTitle)');
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).value = excel_package.TextCellValue('Periode: $rangeStr');

      final List<String> headers = [
        'No',
        targetRole.value == 'student' ? 'Nama Siswa' : 'Nama Guru',
        targetRole.value == 'student' ? 'Kelas' : 'Mata Pelajaran / Info',
        'Total Sesi/Slot',
        'Hadir',
        'Terlambat',
        'Sakit',
        'Izin',
        'Alpa',
        'Not Set by Admin',
        'Bolos Slot',
        '% Kehadiran',
      ];

      const int startRow = 3;
      for (int c = 0; c < headers.length; c++) {
        final cell = sheet.cell(
          excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: startRow),
        );
        cell.value = excel_package.TextCellValue(headers[c]);
        cell.cellStyle = headerStyle;
      }

      for (int i = 0; i < filteredSummaries.length; i++) {
        final item = filteredSummaries[i];
        final rowIdx = startRow + 1 + i;
        final rowValues = [
          (i + 1).toString(),
          item.name,
          item.subtitle,
          item.totalSessions.toString(),
          (item.presentCount + item.earlyCount).toString(),
          item.lateCount.toString(),
          item.sickCount.toString(),
          item.permissionCount.toString(),
          item.absentCount.toString(),
          item.notSetCount.toString(),
          item.skippedSlotCount.toString(),
          '${item.attendancePercentage.toStringAsFixed(1)}%',
        ];

        for (int c = 0; c < rowValues.length; c++) {
          final cell = sheet.cell(
            excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIdx),
          );
          cell.value = excel_package.TextCellValue(rowValues[c]);
          cell.cellStyle = (c == 1 || c == 2) ? leftStyle : centerStyle;
        }
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        final String fileName = 'Laporan_Absensi_${roleTitle}_${DateFormat('ddMMyyyy').format(DateTime.now())}';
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
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('file_exported_successfully'));
        }
      }
    } catch (e) {
      debugPrint("Export error: $e");
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_export_excel'));
      }
    } finally {
      isExporting.value = false;
    }
  }

  // --- Helpers ---

  String _extractStatus(dynamic val) {
    if (val is Map) {
      return (val['status']?.toString() ?? '').toLowerCase();
    } else if (val is String) {
      return val.toLowerCase();
    }
    return '';
  }

  String? _extractNote(dynamic val) {
    if (val is Map) {
      final n = val['note']?.toString();
      return (n != null && n.isNotEmpty) ? n : null;
    }
    return null;
  }

  String _formatSlots(List<dynamic>? slots) {
    if (slots == null || slots.isEmpty) return '1 Jam';
    final nums = slots.map((e) => int.tryParse(e.toString()) ?? 0).where((e) => e > 0).toList()..sort();
    if (nums.isEmpty) return '1 Jam';
    if (nums.length == 1) return 'Jam ke-${nums.first}';
    return 'Jam ke ${nums.first}-${nums.last}';
  }

  // ===========================================================================
  // EXPORT VECTOR PDF (INFINITE RESOLUTION VECTOR CHARTS + AUTO-PAGINATED TABLE)
  // ===========================================================================
  Future<void> exportToPdf(BuildContext context) async {
    if (isExportingPdf.value || isExporting.value) return;
    if (filteredSummaries.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      }
      return;
    }

    isExportingPdf.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final range = selectedDateRange.value;
      final String rangeStr = range != null ? '${DateFormat('dd MMM yyyy').format(range.start)} - ${DateFormat('dd MMM yyyy').format(range.end)}' : '-';
      final String printedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());
      final String schoolName = settingController.schoolSetting.value?.name ?? 'SkulHub';
      final String modeTitle = reportCategory.value == 0 ? 'Laporan Kehadiran Institusi' : 'Laporan Kehadiran Mata Pelajaran';
      final String roleTitle = targetRole.value == 'teacher' ? 'Guru' : 'Siswa';
      final bool isTeacher = targetRole.value == 'teacher';

      final List<AttendanceChartPoint> activeChartPoints = chartViewMode.value == 0 ? dailyTrendChartPoints.toList() : groupComparisonChartPoints.toList();
      final String chartTitle = chartViewMode.value == 0 ? 'GRAFIK TREN KEHADIRAN HARIAN (%)' : (isTeacher ? 'GRAFIK KEHADIRAN PER MATA PELAJARAN (%)' : 'GRAFIK KEHADIRAN PER KELAS (%)');

      final Uint8List pdfBytes = _PureDartUnifiedAttendancePdfBuilder.buildReportPdf(
        schoolName: schoolName,
        reportTitle: '$modeTitle ($roleTitle)',
        periodLabel: rangeStr,
        classFilterLabel: selectedClassroomLabel,
        subjectFilterLabel: selectedSubjectLabel,
        printedAtLabel: printedAt,
        isTeacher: isTeacher,
        overallRate: kpiOverallRate.value,
        totalPresent: kpiTotalPresent.value,
        totalLate: kpiTotalLate.value,
        totalSickPermit: kpiTotalSickPermit.value,
        totalAbsent: kpiTotalAbsent.value,
        totalNotSet: kpiTotalNotSet.value,
        totalSessions: kpiTotalSessionsCount.value,
        chartTitle: chartTitle,
        chartPoints: activeChartPoints,
        topDiligent: topDiligentList.toList(),
        topTruant: topTruantList.toList(),
        summaries: filteredSummaries.toList(),
      );

      final String fileName = 'Laporan_Kehadiran_${roleTitle}_PDF_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}';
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
        AppSnackbar.success(context, AppHelper.translate('pdf_report_printed_successfully'));
      }
    } catch (e) {
      debugPrint('Export Attendance PDF Error: $e');
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isExportingPdf.value = false;
    }
  }
}

// =============================================================================
// PURE DART VECTOR PDF 1.4 BUILDER UNTUK ATTENDANCE REPORT
// - Grafik Donut Bezier Vektor (Distribusi Kehadiran)
// - Grafik Batang Vertikal Vektor (Tren Harian / Perbandingan Kelas & Mapel)
// - Kartu Sorotan Top 5 Rajin & Top 5 Perlu Perhatian
// - Tabel Auto-Paginated Rekapitulasi Individu + Inline Vector Progress Bar
// =============================================================================
class _PureDartUnifiedAttendancePdfBuilder {
  static const double pageW = 841.89; // A4 Landscape width
  static const double pageH = 595.28; // A4 Landscape height
  static const double margin = 30.0;

  static String _esc(String input) {
    final sanitized = input.replaceAll('–', '-').replaceAll('—', '-').replaceAll('•', '|').replaceAll('…', '..').replaceAll(RegExp(r'[^\x20-\x7E]'), '');
    return sanitized.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
  }

  static String _clip(String text, int maxChars) {
    if (text.length <= maxChars) return text;
    if (maxChars <= 2) return text.substring(0, maxChars);
    return '${text.substring(0, maxChars - 2)}..';
  }

  static void _drawText(
    StringBuffer sb, {
    required String font,
    required double size,
    required double x,
    required double y,
    required String text,
  }) {
    sb.writeln(
      'BT /$font $size Tf ${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} Td (${_esc(text)}) Tj ET',
    );
  }

  static void _drawBanner(
    StringBuffer sb, {
    required String schoolName,
    required String reportTitle,
    required String periodLabel,
    required String classFilterLabel,
    required String subjectFilterLabel,
    required String printedAtLabel,
    required double overallRate,
    required int totalSessions,
  }) {
    final double curY = pageH - margin;
    sb.writeln('0.96 0.97 0.99 rg');
    sb.writeln('$margin ${curY - 46} ${pageW - margin * 2} 46 re f');
    sb.writeln('0.36 0.55 0.94 rg');
    sb.writeln('$margin ${curY - 46} 4 46 re f');

    sb.writeln('0.10 0.14 0.22 rg');
    _drawText(sb, font: 'F2', size: 11.2, x: margin + 14, y: curY - 15, text: '$schoolName - $reportTitle');
    sb.writeln('0.39 0.45 0.55 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 7.8,
      x: margin + 14,
      y: curY - 28,
      text: 'Periode: $periodLabel   |   Kelas: $classFilterLabel   |   Mapel: $subjectFilterLabel   |   Dicetak: $printedAtLabel',
    );
    sb.writeln('0.15 0.23 0.36 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 7.8,
      x: margin + 14,
      y: curY - 40,
      text: 'Rata-rata Kehadiran: ${overallRate.toStringAsFixed(1)}%   |   Total Sesi Tercatat: $totalSessions',
    );
  }

  static void _drawVectorArc(
    StringBuffer sb, {
    required double cx,
    required double cy,
    required double r,
    required double startAngle,
    required double sweepAngle,
    required double strokeWidth,
    required String rgbStroke,
  }) {
    if (sweepAngle.abs() < 0.001) return;
    sb.writeln('$rgbStroke RG ${strokeWidth.toStringAsFixed(2)} w 0 J');
    final int segments = (sweepAngle.abs() / (math.pi / 2)).ceil().clamp(1, 16);
    final double segAngle = sweepAngle / segments;
    final double k = (4.0 / 3.0) * math.tan(segAngle / 4.0);

    double a1 = startAngle;
    sb.write('${(cx + r * math.cos(a1)).toStringAsFixed(2)} ${(cy + r * math.sin(a1)).toStringAsFixed(2)} m ');
    for (int i = 0; i < segments; i++) {
      final double a2 = a1 + segAngle;
      final double c1 = math.cos(a1), s1 = math.sin(a1);
      final double c2 = math.cos(a2), s2 = math.sin(a2);
      final double x0 = cx + r * c1, y0 = cy + r * s1;
      final double x3 = cx + r * c2, y3 = cy + r * s2;
      final double x1 = x0 - k * r * s1, y1 = y0 + k * r * c1;
      final double x2 = x3 + k * r * s2, y2 = y3 - k * r * c2;
      sb.write('${x1.toStringAsFixed(2)} ${y1.toStringAsFixed(2)} ${x2.toStringAsFixed(2)} ${y2.toStringAsFixed(2)} ${x3.toStringAsFixed(2)} ${y3.toStringAsFixed(2)} c ');
      a1 = a2;
    }
    sb.writeln('S');
  }

  static void _drawDonutCard(
    StringBuffer sb, {
    required double x,
    required double y,
    required double w,
    required double h,
    required String title,
    required String centerMain,
    required String centerSub,
    required List<({String label, int count, String rgb})> segments,
  }) {
    sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.8 w');
    sb.writeln('${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${w.toStringAsFixed(1)} ${h.toStringAsFixed(1)} re B');

    sb.writeln('0.12 0.16 0.24 rg');
    _drawText(sb, font: 'F2', size: 8.3, x: x + 12, y: y + h - 15, text: title);

    final double cx = x + 52;
    final double cy = y + (h - 14) / 2;
    const double r = 30.0;
    const double sw = 9.0;

    _drawVectorArc(sb, cx: cx, cy: cy, r: r, startAngle: 0, sweepAngle: math.pi * 2, strokeWidth: sw, rgbStroke: '0.90 0.92 0.95');
    final int total = segments.fold(0, (a, b) => a + b.count);
    if (total > 0) {
      double angle = math.pi / 2;
      for (final seg in segments) {
        if (seg.count <= 0) continue;
        final double sweep = -(seg.count / total) * math.pi * 2;
        _drawVectorArc(sb, cx: cx, cy: cy, r: r, startAngle: angle, sweepAngle: sweep, strokeWidth: sw, rgbStroke: seg.rgb);
        angle += sweep;
      }
    }

    sb.writeln('0.08 0.12 0.20 rg');
    _drawText(sb, font: 'F2', size: 10.2, x: cx - 15, y: cy + 1, text: centerMain);
    sb.writeln('0.45 0.50 0.58 rg');
    _drawText(sb, font: 'F1', size: 6.5, x: cx - 14, y: cy - 8, text: centerSub);

    double legY = y + h - 32;
    for (final seg in segments) {
      final double pct = total > 0 ? (seg.count / total) * 100 : 0.0;
      sb.writeln('${seg.rgb} rg');
      sb.writeln('${(x + 98).toStringAsFixed(1)} ${(legY + 1).toStringAsFixed(1)} 5.5 5.5 re f');
      sb.writeln('0.18 0.23 0.31 rg');
      _drawText(sb, font: 'F2', size: 7.1, x: x + 107, y: legY + 1, text: '${seg.label}: ${seg.count} (${pct.toStringAsFixed(0)}%)');
      legY -= 15.0;
    }
  }

  static void _drawVectorVerticalBarChartCard(
    StringBuffer sb, {
    required double x,
    required double y,
    required double w,
    required double h,
    required String title,
    required List<AttendanceChartPoint> points,
  }) {
    sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.8 w');
    sb.writeln('${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${w.toStringAsFixed(1)} ${h.toStringAsFixed(1)} re B');

    sb.writeln('0.12 0.16 0.24 rg');
    _drawText(sb, font: 'F2', size: 8.3, x: x + 12, y: y + h - 15, text: title);

    final double plotX = x + 28;
    final double plotY = y + 20;
    final double plotW = w - 40;
    final double plotH = h - 44;

    // Horizontal gridlines (0%, 50%, 100%)
    for (final level in [0, 50, 100]) {
      final double gy = plotY + (plotH * (level / 100.0));
      sb.writeln('0.88 0.91 0.95 RG 0.45 w');
      sb.writeln('${plotX.toStringAsFixed(1)} ${gy.toStringAsFixed(1)} m ${(plotX + plotW).toStringAsFixed(1)} ${gy.toStringAsFixed(1)} l S');
      sb.writeln('0.48 0.54 0.62 rg');
      _drawText(sb, font: 'F1', size: 6.2, x: x + 6, y: gy - 2, text: '$level%');
    }

    if (points.isEmpty) {
      sb.writeln('0.48 0.54 0.62 rg');
      _drawText(sb, font: 'F1', size: 7.5, x: plotX + plotW / 2 - 30, y: plotY + plotH / 2, text: 'Tidak ada data grafik');
      return;
    }

    final List<AttendanceChartPoint> sliced = points.length > 14 ? points.sublist(points.length - 14) : points;
    final double slotW = plotW / sliced.length;
    final double barW = (slotW * 0.55).clamp(6.0, 22.0);

    for (int i = 0; i < sliced.length; i++) {
      final p = sliced[i];
      final double pct = p.presentPercentage.clamp(0.0, 100.0);
      final double bx = plotX + i * slotW + (slotW - barW) / 2;
      final double bh = (plotH * (pct / 100.0)).clamp(1.0, plotH);

      // Background bar
      sb.writeln('0.92 0.94 0.97 rg');
      sb.writeln('${bx.toStringAsFixed(1)} ${plotY.toStringAsFixed(1)} ${barW.toStringAsFixed(1)} ${plotH.toStringAsFixed(1)} re f');

      // Value bar
      if (pct >= 85) {
        sb.writeln('0.14 0.76 0.42 rg');
      } else if (pct >= 70) {
        sb.writeln('0.36 0.55 0.94 rg');
      } else {
        sb.writeln('0.90 0.42 0.39 rg');
      }
      sb.writeln('${bx.toStringAsFixed(1)} ${plotY.toStringAsFixed(1)} ${barW.toStringAsFixed(1)} ${bh.toStringAsFixed(1)} re f');

      // Top value label
      sb.writeln('0.15 0.20 0.28 rg');
      _drawText(sb, font: 'F2', size: 5.8, x: bx - 1, y: plotY + bh + 2.5, text: '${pct.toStringAsFixed(0)}%');

      // Bottom x-axis label
      sb.writeln('0.40 0.46 0.55 rg');
      _drawText(sb, font: 'F1', size: 5.8, x: bx - 2, y: plotY - 9.5, text: _clip(p.label, 6));
    }
  }

  static void _drawInlineBar(
    StringBuffer sb, {
    required double x,
    required double y,
    required double width,
    required double height,
    required double percent,
  }) {
    final double p = percent.clamp(0.0, 100.0);
    sb.writeln('0.91 0.93 0.96 rg');
    sb.writeln('${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${width.toStringAsFixed(1)} ${height.toStringAsFixed(1)} re f');
    if (p >= 85) {
      sb.writeln('0.14 0.76 0.42 rg');
    } else if (p >= 70) {
      sb.writeln('0.96 0.76 0.24 rg');
    } else {
      sb.writeln('0.90 0.42 0.39 rg');
    }
    final double fw = (width * (p / 100.0)).clamp(0.0, width);
    if (fw > 0.5) {
      sb.writeln('${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${fw.toStringAsFixed(1)} ${height.toStringAsFixed(1)} re f');
    }
  }

  static Uint8List buildReportPdf({
    required String schoolName,
    required String reportTitle,
    required String periodLabel,
    required String classFilterLabel,
    required String subjectFilterLabel,
    required String printedAtLabel,
    required bool isTeacher,
    required double overallRate,
    required int totalPresent,
    required int totalLate,
    required int totalSickPermit,
    required int totalAbsent,
    required int totalNotSet,
    required int totalSessions,
    required String chartTitle,
    required List<AttendanceChartPoint> chartPoints,
    required List<PersonAttendanceSummary> topDiligent,
    required List<PersonAttendanceSummary> topTruant,
    required List<PersonAttendanceSummary> summaries,
  }) {
    final List<String> pages = [];
    final double contentW = pageW - margin * 2;

    final cols = [
      (title: 'No', width: 24.0),
      (title: isTeacher ? 'Nama Guru' : 'Nama Siswa', width: 170.0),
      (title: isTeacher ? 'Mapel / Keterangan' : 'Kelas', width: 112.0),
      (title: 'Hadir', width: 42.0),
      (title: 'Telat', width: 42.0),
      (title: 'Sakit', width: 42.0),
      (title: 'Izin', width: 42.0),
      (title: 'Alpa', width: 42.0),
      (title: 'Sesi', width: 42.0),
      (title: 'Status', width: 64.0),
      (title: 'Grafik % Kehadiran', width: 159.89),
    ];

    int rowIdx = 0;
    bool isFirstPage = true;

    while (rowIdx < summaries.length || isFirstPage) {
      final sb = StringBuffer();
      _drawBanner(
        sb,
        schoolName: schoolName,
        reportTitle: reportTitle,
        periodLabel: periodLabel,
        classFilterLabel: classFilterLabel,
        subjectFilterLabel: subjectFilterLabel,
        printedAtLabel: printedAtLabel,
        overallRate: overallRate,
        totalSessions: totalSessions,
      );

      double curY = pageH - margin - 56;

      if (isFirstPage) {
        const double cardH = 118.0;
        const double gap = 12.0;
        final double donutW = 225.0;
        final double rankW = 205.0;
        final double barW = contentW - donutW - rankW - gap * 2;

        // 1. Donut Distribusi Kehadiran
        _drawDonutCard(
          sb,
          x: margin,
          y: curY - cardH,
          w: donutW,
          h: cardH,
          title: 'DISTRIBUSI KEHADIRAN',
          centerMain: '${overallRate.toStringAsFixed(0)}%',
          centerSub: '$totalSessions Sesi',
          segments: [
            (label: 'Hadir', count: totalPresent, rgb: '0.14 0.76 0.42'),
            (label: 'Terlambat', count: totalLate, rgb: '0.96 0.76 0.24'),
            (label: 'Sakit/Izin', count: totalSickPermit, rgb: '0.36 0.55 0.94'),
            (label: 'Alpa', count: totalAbsent, rgb: '0.90 0.42 0.39'),
            if (isTeacher && totalNotSet > 0) (label: 'Belum Set', count: totalNotSet, rgb: '0.58 0.64 0.72'),
          ],
        );

        // 2. Vertical Vector Bar Chart
        _drawVectorVerticalBarChartCard(
          sb,
          x: margin + donutW + gap,
          y: curY - cardH,
          w: barW,
          h: cardH,
          title: chartTitle,
          points: chartPoints,
        );

        // 3. Top Diligent & Needs Attention Card
        final double rx = margin + donutW + gap + barW + gap;
        final double ry = curY - cardH;
        sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.8 w');
        sb.writeln('${rx.toStringAsFixed(1)} ${ry.toStringAsFixed(1)} ${rankW.toStringAsFixed(1)} ${cardH.toStringAsFixed(1)} re B');

        sb.writeln('0.06 0.55 0.38 rg');
        _drawText(sb, font: 'F2', size: 7.8, x: rx + 10, y: ry + cardH - 14, text: 'TOP PALING RAJIN');
        double ly = ry + cardH - 27;
        for (int i = 0; i < math.min(3, topDiligent.length); i++) {
          final p = topDiligent[i];
          sb.writeln('0.18 0.23 0.31 rg');
          _drawText(sb, font: 'F1', size: 7.0, x: rx + 10, y: ly, text: '${i + 1}. ${_clip(p.name, 22)} (${p.attendancePercentage.toStringAsFixed(0)}%)');
          ly -= 11.5;
        }
        if (topDiligent.isEmpty) {
          sb.writeln('0.48 0.54 0.62 rg');
          _drawText(sb, font: 'F1', size: 7.0, x: rx + 10, y: ly, text: '-');
        }

        sb.writeln('0.85 0.18 0.30 rg');
        _drawText(sb, font: 'F2', size: 7.8, x: rx + 10, y: ry + 48, text: 'PERLU PERHATIAN (ALPA/BOLOS)');
        double ty = ry + 35;
        for (int i = 0; i < math.min(3, topTruant.length); i++) {
          final p = topTruant[i];
          sb.writeln('0.18 0.23 0.31 rg');
          _drawText(sb, font: 'F1', size: 7.0, x: rx + 10, y: ty, text: '${i + 1}. ${_clip(p.name, 22)} (A:${p.absentCount})');
          ty -= 11.5;
        }
        if (topTruant.isEmpty) {
          sb.writeln('0.48 0.54 0.62 rg');
          _drawText(sb, font: 'F1', size: 7.0, x: rx + 10, y: ty, text: 'Tidak ada');
        }

        curY -= (cardH + 14);
        isFirstPage = false;
      }

      sb.writeln('0.12 0.16 0.24 rg');
      _drawText(sb, font: 'F2', size: 8.8, x: margin, y: curY - 10, text: 'REKAPITULASI KEHADIRAN INDIVIDU (${summaries.length} DATA)');
      curY -= 16;

      // Table Header
      const double headerH = 18.0;
      sb.writeln('0.14 0.22 0.38 rg');
      sb.writeln('$margin ${curY - headerH} $contentW $headerH re f');
      sb.writeln('1 1 1 rg');
      double colX = margin;
      for (final col in cols) {
        _drawText(sb, font: 'F2', size: 7.0, x: colX + 4, y: curY - 12, text: col.title);
        colX += col.width;
      }
      curY -= headerH;

      const double rowH = 17.5;
      while (rowIdx < summaries.length && curY - rowH >= margin + 22) {
        final p = summaries[rowIdx];
        if (rowIdx.isOdd) {
          sb.writeln('0.97 0.98 1.00 rg');
          sb.writeln('$margin ${curY - rowH} $contentW $rowH re f');
        }
        sb.writeln('0.90 0.92 0.95 RG 0.45 w');
        sb.writeln('$margin ${curY - rowH} m ${margin + contentW} ${curY - rowH} l S');

        final String statusText = p.isDiligent ? 'Rajin' : (p.needsAttention ? 'Perhatian' : 'Normal');
        final vals = [
          '${rowIdx + 1}',
          _clip(p.name, 30),
          _clip(p.subtitle, 20),
          '${p.presentCount}',
          '${p.lateCount}',
          '${p.sickCount}',
          '${p.permissionCount}',
          '${p.absentCount}',
          '${p.totalSessions}',
          statusText,
        ];
        sb.writeln('0.15 0.20 0.28 rg');
        double rx = margin;
        for (int i = 0; i < vals.length; i++) {
          _drawText(sb, font: i == 1 ? 'F2' : 'F1', size: 7.0, x: rx + 4, y: curY - 12, text: vals[i]);
          rx += cols[i].width;
        }
        _drawInlineBar(sb, x: rx + 4, y: curY - 12, width: 108, height: 6.5, percent: p.attendancePercentage);
        sb.writeln('0.15 0.20 0.28 rg');
        _drawText(sb, font: 'F2', size: 6.9, x: rx + 117, y: curY - 11.5, text: '${p.attendancePercentage.toStringAsFixed(1)}%');

        curY -= rowH;
        rowIdx++;
      }

      pages.add(sb.toString());
    }

    for (int i = 0; i < pages.length; i++) {
      final fSb = StringBuffer(pages[i]);
      fSb.writeln('0.48 0.54 0.62 rg');
      _drawText(fSb, font: 'F1', size: 7.2, x: margin, y: 16, text: '$reportTitle - $schoolName ($periodLabel)');
      _drawText(fSb, font: 'F2', size: 7.2, x: pageW - margin - 62, y: 16, text: 'Halaman ${i + 1} / ${pages.length}');
      pages[i] = fSb.toString();
    }

    return _compilePdfDocument(pages);
  }

  static Uint8List _compilePdfDocument(List<String> pageContents) {
    final out = StringBuffer();
    final List<int> offsets = [0];

    void writeObj(int id, String body) {
      offsets.add(out.length);
      out.write('$id 0 obj\n$body\nendobj\n');
    }

    out.write('%PDF-1.4\n');
    writeObj(1, '<< /Type /Catalog /Pages 2 0 R >>');

    final int pageCount = pageContents.length;
    final kids = List.generate(pageCount, (i) => '${5 + i * 2} 0 R').join(' ');
    writeObj(2, '<< /Type /Pages /Kids [$kids] /Count $pageCount >>');
    writeObj(3, '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>');
    writeObj(4, '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>');

    for (int i = 0; i < pageCount; i++) {
      final int pageObjId = 5 + i * 2;
      final int contentObjId = pageObjId + 1;
      final String streamData = pageContents[i];

      writeObj(
        pageObjId,
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $pageW $pageH] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> '
        '/Contents $contentObjId 0 R >>',
      );
      writeObj(
        contentObjId,
        '<< /Length ${streamData.length} >>\nstream\n$streamData\nendstream',
      );
    }

    final int xrefOffset = out.length;
    final int totalObjs = offsets.length;
    out.write('xref\n0 $totalObjs\n');
    out.write('0000000000 65535 f \n');
    for (int i = 1; i < totalObjs; i++) {
      out.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    out.write('trailer\n<< /Size $totalObjs /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF');

    return Uint8List.fromList(latin1.encode(out.toString()));
  }
}
