// attendance_report_controller.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
}
