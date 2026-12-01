// learning_activity_report_controller.dart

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
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Model detail aktivitas individual (untuk ditampilkan saat drill-down modal)
class LearningDetailRecord {
  final String title;
  final String subtitle;
  final String badgeText;
  final String status; // 'active', 'graded', 'submitted', 'pending', 'missing', 'info'
  final double? score;

  LearningDetailRecord({
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.status,
    this.score,
  });
}

/// Model rekapitulasi keaktifan pembelajaran per Individu (Guru maupun Siswa)
class LearningActivityPersonSummary {
  final String id;
  final String name;
  String subtitle; // Kelas (untuk Siswa) atau Kode + Mapel (untuk Guru)
  String classroomId;
  String classroomName;
  final bool isTeacher;

  // --- Metrik Umum / Skor Gabungan ---
  double overallEngagementScore = 0.0; // 0..100

  // --- Metrik Khusus Guru ---
  int scheduledSlotsCount = 0;
  int conductedSlotsCount = 0;
  double teachingAttendanceRate = 0.0; // % Kepatuhan mengajar & absen mapel

  int totalModulesCreated = 0; // Materi + Tugas + Kuis yang ditugaskan ke kelas
  int tasksAssignedCount = 0;
  int quizzesAssignedCount = 0;

  int totalIncomingSubmissions = 0;
  int gradedSubmissionsCount = 0;
  double gradingResponsivenessRate = 0.0; // % Tugas siswa yang sudah dinilai guru

  int manualMarksSessionsCount = 0; // Jumlah sesi input nilai manual (StudentMarks)
  double contentProductivityScore = 0.0; // 0..100

  // --- Metrik Khusus Siswa ---
  int studentTotalSessions = 0;
  int studentAttendedSessions = 0;
  double subjectAttendanceRate = 0.0; // % Kehadiran di mata pelajaran

  int studentAssignedTasks = 0;
  int studentSubmittedTasks = 0;
  int studentGradedTasks = 0;
  double taskSubmissionRate = 0.0; // % Pengumpulan tugas
  double avgTaskScore = 0.0; // Rata-rata nilai tugas

  int studentAssignedQuizzes = 0;
  int studentTakenQuizzes = 0;
  double quizParticipationRate = 0.0; // % Partisipasi kuis
  double avgQuizScore = 0.0; // Rata-rata nilai kuis

  int studentTotalActivities = 0;
  int studentLearnedActivities = 0;
  double moduleProgressRate = 0.0; // % Penyelesaian modul (isLearned)

  int manualMarksCount = 0;
  double avgManualMarksScore = 0.0; // Rata-rata nilai evaluasi guru

  // --- Detail Riwayat untuk Modal Bottom Sheet ---
  final List<LearningDetailRecord> taskRecords = [];
  final List<LearningDetailRecord> quizRecords = [];
  final List<LearningDetailRecord> markRecords = [];
  final List<LearningDetailRecord> attendanceRecords = [];

  LearningActivityPersonSummary({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.classroomId,
    required this.classroomName,
    required this.isTeacher,
  });

  /// Kategori status keaktifan
  /// 'very_active' (>=80), 'active' (65..79), 'moderate' (45..64), 'passive' (<45)
  String get engagementTier {
    if (overallEngagementScore >= 80) return 'very_active';
    if (overallEngagementScore >= 65) return 'active';
    if (overallEngagementScore >= 45) return 'moderate';
    return 'passive';
  }

  bool get isHighlyActive => overallEngagementScore >= 75.0;

  bool get needsFollowUp => overallEngagementScore < 55.0;
}

/// Titik data grafik perbandingan antar Kelas atau Mata Pelajaran
class LearningGroupChartPoint {
  final String id;
  final String shortLabel;
  final String fullLabel;
  final double attendanceAvg;
  final double taskAvg;
  final double quizAvg;
  final double moduleProgressAvg;
  final double overallScore;
  final int memberCount;

  LearningGroupChartPoint({
    required this.id,
    required this.shortLabel,
    required this.fullLabel,
    required this.attendanceAvg,
    required this.taskAvg,
    required this.quizAvg,
    required this.moduleProgressAvg,
    required this.overallScore,
    required this.memberCount,
  });
}

class LearningActivityReportController extends GetxController {
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  // --- UI & Mode State ---
  final isLoading = true.obs;
  final isExporting = false.obs;

  /// 'teacher' = Keaktifan Guru, 'student' = Keaktifan Siswa
  final targetRole = 'teacher'.obs;

  /// 0 = Perbandingan Antar Kelas, 1 = Perbandingan Antar Mata Pelajaran
  final chartGroupBy = 0.obs;

  /// Filter status: 'all', 'very_active', 'passive', 'pending_action'
  final statusFilter = 'all'.obs;
  final searchQuery = ''.obs;

  // --- Smart View Pagination & Lazy Virtualization ---
  final showAllRows = false.obs;
  final currentPage = 0.obs;
  final pageSize = 20.obs;

  // --- Filter Waktu, Kelas, Mapel ---
  final selectedDateRange = Rxn<drp.DateRange>();
  final selectedPresetDays = 30.obs; // 7, 14, 30, atau 0 (kustom)
  final classrooms = <ClassroomModel>[].obs;
  final subjects = <SubjectModel>[].obs;
  final selectedClassroomId = 'all'.obs;
  final selectedSubjectId = 'all'.obs;

  // --- Master Caches (In-Memory O(1) Lookups) ---
  List<DayConfig> _dayConfigs = [];
  List<StudentAdmissionModel> _activeStudents = [];
  List<UserModel> _teachers = [];
  List<ScheduleSlot> _allScheduleSlots = [];
  List<TeachingAssignmentModel> _teachingAssignments = [];
  List<StudyProgram> _allStudyPrograms = [];
  List<Activity> _allActivities = [];

  final Map<String, ClassroomModel> _classroomMap = {};
  final Map<String, SubjectModel> _subjectMap = {};
  final Map<String, UserModel> _teacherMap = {};
  final Map<String, StudyProgram> _programMap = {};

  // --- Period / Running Year Raw Data Caches ---
  List<SubjectAttendanceModel> _subjectAttendances = [];
  List<TaskSubmission> _taskSubmissions = [];
  List<QuizResultModel> _quizResults = [];
  List<StudentMarksModel> _studentMarks = [];
  List<StudentStudyProgramRelation> _studentProgramRelations = [];

  // --- Computed Output Lists ---
  final allSummaries = <LearningActivityPersonSummary>[].obs;
  final filteredSummaries = <LearningActivityPersonSummary>[].obs;
  final topActiveList = <LearningActivityPersonSummary>[].obs;
  final lowActiveList = <LearningActivityPersonSummary>[].obs;

  final classComparisonChartPoints = <LearningGroupChartPoint>[].obs;
  final subjectComparisonChartPoints = <LearningGroupChartPoint>[].obs;

  // --- Global KPI Counters ---
  final kpiOverallEngagement = 0.0.obs;
  final kpiMetric1Value = 0.0.obs; // Guru: % Mengajar | Siswa: % Absen Mapel
  final kpiMetric1Sub = ''.obs;
  final kpiMetric2Value = 0.0.obs; // Guru: % Tugas Dinilai | Siswa: % Tugas Dikumpul
  final kpiMetric2Sub = ''.obs;
  final kpiMetric3Value = 0.0.obs; // Guru: Total Modul/Konten | Siswa: Rata2 Kuis & Modul
  final kpiMetric3Sub = ''.obs;

  // Distribusi Tier untuk Donut Chart
  final tierVeryActiveCount = 0.obs;
  final tierActiveCount = 0.obs;
  final tierModerateCount = 0.obs;
  final tierPassiveCount = 0.obs;

  String get runningYear => settingController.schoolSetting.value?.runningYear ?? '${DateTime.now().year}-${DateTime.now().year + 1}';

  String get selectedClassroomLabel {
    if (selectedClassroomId.value == 'all') return 'Semua Kelas';
    return _classroomMap[selectedClassroomId.value]?.name ?? classrooms.firstWhereOrNull((c) => c.id == selectedClassroomId.value)?.name ?? 'Semua Kelas';
  }

  String get selectedSubjectLabel {
    if (selectedSubjectId.value == 'all') return 'Semua Mapel';
    return _subjectMap[selectedSubjectId.value]?.name ?? subjects.firstWhereOrNull((s) => s.id == selectedSubjectId.value)?.name ?? 'Semua Mapel';
  }

  int get totalPages {
    if (filteredSummaries.isEmpty) return 1;
    if (showAllRows.value) return 1;
    return (filteredSummaries.length / pageSize.value).ceil().clamp(1, 99999);
  }

  List<LearningActivityPersonSummary> get visiblePageSummaries {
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
    selectedPresetDays.value = 30;
    selectedDateRange.value = drp.DateRange(now.subtract(const Duration(days: 29)), now);
    debounce(
      searchQuery,
      (_) {
        currentPage.value = 0;
        _applyTableFilters();
      },
      time: const Duration(milliseconds: 250),
    );
    fetchInitialMasterAndActivityData();
  }

  // --- Filter & Smart View Actions ---

  void setTargetRole(String role) {
    if (targetRole.value == role) return;
    targetRole.value = role;
    statusFilter.value = 'all';
    showAllRows.value = false;
    currentPage.value = 0;
    _recalculateActiveView();
  }

  void setChartGroupBy(int mode) {
    chartGroupBy.value = mode;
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

  void setPageSize(int size) {
    showAllRows.value = false;
    pageSize.value = size;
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

  Future<void> setDateRange(drp.DateRange range, {int presetDays = 0}) async {
    selectedPresetDays.value = presetDays;
    selectedDateRange.value = range;
    currentPage.value = 0;
    await fetchPeriodDataOnly();
  }

  Future<void> setQuickDatePreset(int days) async {
    final now = DateTime.now();
    final start = now.subtract(Duration(days: days - 1));
    await setDateRange(drp.DateRange(start, now), presetDays: days);
  }

  // --- Fast Parallel Database Fetching ---

  Future<void> fetchInitialMasterAndActivityData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchDayConfigs(),
        _fetchClassrooms(),
        _fetchSubjects(),
        _fetchStudents(),
        _fetchTeachers(),
        _fetchScheduleSlots(),
        _fetchTeachingAssignments(),
        _fetchStudyProgramsAndActivities(),
        _fetchRunningYearSubmissionsAndRelations(),
      ]);

      await _fetchDateFilteredCollections();

      await Future.delayed(Duration.zero);
      _recalculateActiveView();
    } catch (e) {
      debugPrint("Error fetching learning activity report: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchPeriodDataOnly() async {
    isLoading.value = true;
    try {
      await _fetchDateFilteredCollections();
      await Future.delayed(Duration.zero);
      _recalculateActiveView();
    } catch (e) {
      debugPrint("Error fetching period data: $e");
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
        final cid = c.id ?? '';
        if (cid.isNotEmpty) _classroomMap[cid] = c;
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
        final sid = s.id ?? '';
        if (sid.isNotEmpty) _subjectMap[sid] = s;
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
      debugPrint("Error fetching active students: $e");
    }
  }

  Future<void> _fetchTeachers() async {
    try {
      final list = await UserService.getUserByType('teacher');
      list.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      _teachers = list;
      _teacherMap.clear();
      for (var t in list) {
        final tid = t.id ?? '';
        if (tid.isNotEmpty) _teacherMap[tid] = t;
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

  Future<void> _fetchTeachingAssignments() async {
    try {
      final snap = await dbRefs.teachingAssignmentRef.where('running_year', isEqualTo: runningYear).get();
      _teachingAssignments = snap.docs.map((d) => TeachingAssignmentModel.fromFirestore(d)).toList();
    } catch (e) {
      debugPrint("Error fetching teaching assignments: $e");
    }
  }

  Future<void> _fetchStudyProgramsAndActivities() async {
    try {
      final results = await Future.wait([
        dbRefs.studyProgramRef.get(),
        dbRefs.activityRef.get(),
      ]);
      _allStudyPrograms = results[0].docs.map((d) => StudyProgram.fromFirestore(d)).toList();
      _programMap.clear();
      for (var p in _allStudyPrograms) {
        final pid = p.id ?? '';
        if (pid.isNotEmpty) _programMap[pid] = p;
      }
      _allActivities = results[1].docs.map((d) => Activity.fromFirebase(d)).toList();
    } catch (e) {
      debugPrint("Error fetching study programs & activities: $e");
    }
  }

  Future<void> _fetchRunningYearSubmissionsAndRelations() async {
    try {
      final results = await Future.wait([
        dbRefs.taskSubmissionsRef.where('runningYear', isEqualTo: runningYear).get(),
        dbRefs.quizResultRef.where('runningYear', isEqualTo: runningYear).where('isValidated', isEqualTo: true).get(),
        dbRefs.studentStudyProgramRelationRef.get(),
      ]);

      _taskSubmissions = results[0].docs.map((d) => TaskSubmission.fromFirestore(d)).toList();
      _quizResults = results[1].docs.map((d) => QuizResultModel.fromFirestore(d)).toList();
      _studentProgramRelations = results[2].docs.map((d) => StudentStudyProgramRelation.fromFirestore(d)).toList();
    } catch (e) {
      debugPrint("Error fetching submissions & relations: $e");
    }
  }

  Future<void> _fetchDateFilteredCollections() async {
    final range = selectedDateRange.value;
    if (range == null) return;

    final startTs = Timestamp.fromDate(
      DateTime(range.start.year, range.start.month, range.start.day, 0, 0, 0),
    );
    final endTs = Timestamp.fromDate(
      DateTime(range.end.year, range.end.month, range.end.day, 23, 59, 59),
    );

    try {
      final results = await Future.wait([
        dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('date_time', isGreaterThanOrEqualTo: startTs).where('date_time', isLessThanOrEqualTo: endTs).get(),
        dbRefs.studentMarksRef.where('running_year', isEqualTo: runningYear).where('date_time', isGreaterThanOrEqualTo: startTs).where('date_time', isLessThanOrEqualTo: endTs).get(),
      ]);

      _subjectAttendances = results[0].docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();
      _studentMarks = results[1].docs.map((d) => StudentMarksModel.fromFirestore(d)).toList();
    } catch (e) {
      debugPrint("Error fetching date-filtered collections: $e");
    }
  }

  // --- Core Calculation Dispatcher (O(1) Indexed Aggregation) ---

  void _recalculateActiveView() {
    if (targetRole.value == 'teacher') {
      _calculateTeacherLearningActivity();
    } else {
      _calculateStudentLearningActivity();
    }
    _applyTableFilters();
  }

  // =========================================================================
  // 1. ANALITIK KEAKTIFAN GURU (LINTAS KELAS & MATA PELAJARAN)
  // =========================================================================
  void _calculateTeacherLearningActivity() {
    final classFilter = selectedClassroomId.value;
    final subjFilter = selectedSubjectId.value;

    // Petakan StudyProgram -> SubjectId (Null-safe)
    final Map<String, String> programToSubjectId = {};
    for (var p in _allStudyPrograms) {
      final pid = p.id ?? '';
      final sid = p.subjectId ?? '';
      if (pid.isNotEmpty && sid.isNotEmpty) {
        programToSubjectId[pid] = sid;
      }
    }

    // Petakan (classroomId + subjectId) -> Set<teacherId> dari jadwal dan teachingAssignment
    final Map<String, Set<String>> classSubjTeachers = {};
    final Map<String, Set<String>> teacherSubjectsMap = {};
    final Map<String, Set<String>> teacherClassroomsMap = {};

    for (var ta in _teachingAssignments) {
      final tid = ta.teacherId ?? '';
      final cid = ta.classroomId ?? '';
      final sid = ta.subjectId ?? '';
      if (tid.isEmpty) continue;
      if (classFilter != 'all' && cid != classFilter) continue;
      if (subjFilter != 'all' && sid != subjFilter) continue;

      if (cid.isNotEmpty && sid.isNotEmpty) {
        classSubjTeachers.putIfAbsent('$cid-$sid', () => <String>{}).add(tid);
      }
      if (sid.isNotEmpty) teacherSubjectsMap.putIfAbsent(tid, () => <String>{}).add(sid);
      if (cid.isNotEmpty) teacherClassroomsMap.putIfAbsent(tid, () => <String>{}).add(cid);
    }

    final Map<String, List<ScheduleSlot>> teacherScheduleMap = {};
    for (var slot in _allScheduleSlots) {
      final tid = slot.teacherId ?? '';
      final cid = slot.classroomId ?? '';
      final sid = slot.subjectId ?? '';
      if (tid.isEmpty || slot.slotNumber == null || cid.isEmpty || sid.isEmpty) continue;
      if (classFilter != 'all' && cid != classFilter) continue;
      if (subjFilter != 'all' && sid != subjFilter) continue;

      teacherScheduleMap.putIfAbsent(tid, () => []).add(slot);
      classSubjTeachers.putIfAbsent('$cid-$sid', () => <String>{}).add(tid);
      teacherSubjectsMap.putIfAbsent(tid, () => <String>{}).add(sid);
      teacherClassroomsMap.putIfAbsent(tid, () => <String>{}).add(cid);
    }

    // Indeks Submissions berdasarkan activityId (Null-safe)
    final Map<String, List<TaskSubmission>> submissionsByActivity = {};
    for (var sub in _taskSubmissions) {
      final subCid = sub.classroomId ?? '';
      final subAid = sub.activityId ?? '';
      if (subAid.isEmpty) continue;
      if (classFilter != 'all' && subCid != classFilter) continue;
      submissionsByActivity.putIfAbsent(subAid, () => []).add(sub);
    }

    // Indeks SubjectAttendance berdasarkan '$teacherId-$subjectId-$dateStr'
    final Map<String, Set<int>> teacherConductedSlotsMap = {};
    for (var sa in _subjectAttendances) {
      final saTid = sa.teacherId ?? '';
      final saSid = sa.subjectId ?? '';
      final saCid = sa.classroomId ?? '';
      if (saTid.isEmpty || saSid.isEmpty || sa.dateTime == null) continue;
      if (classFilter != 'all' && saCid != classFilter) continue;
      if (subjFilter != 'all' && saSid != subjFilter) continue;

      final dStr = DateFormat('yyyy-MM-dd').format(sa.dateTime!.toDate());
      final key = '$saTid-$saSid-$dStr';
      final slots = (sa.slotNumbers ?? []).map((e) => int.tryParse(e.toString()) ?? 0).toSet();
      teacherConductedSlotsMap.putIfAbsent(key, () => <int>{}).addAll(slots);
    }

    final activeDates = _getActiveSchoolDatesInRange();
    final Map<String, LearningActivityPersonSummary> summaryMap = {};

    for (var t in _teachers) {
      final tid = t.id ?? '';
      if (tid.isEmpty) continue;

      final sIds = teacherSubjectsMap[tid] ?? <String>{};
      final cIds = teacherClassroomsMap[tid] ?? <String>{};

      if ((classFilter != 'all' && cIds.isEmpty) || (subjFilter != 'all' && sIds.isEmpty)) {
        continue;
      }

      final subjNames = sIds.map((id) => _subjectMap[id]?.name).whereType<String>().take(2).join(', ');
      final classNames = cIds.map((id) => _classroomMap[id]?.name).whereType<String>().take(3).join(', ');
      final codePrefix = (t.teacherCode != null && t.teacherCode!.isNotEmpty) ? '[${t.teacherCode}] ' : '';

      summaryMap[tid] = LearningActivityPersonSummary(
        id: tid,
        name: t.name ?? 'Guru',
        subtitle: subjNames.isNotEmpty ? '$codePrefix$subjNames' : '${codePrefix}Tenaga Pendidik',
        classroomId: cIds.isNotEmpty ? cIds.first : '',
        classroomName: classNames.isNotEmpty ? classNames : 'Semua Kelas',
        isTeacher: true,
      );
    }

    // 1. Hitung Kepatuhan Mengajar & Absensi Mapel per Guru
    for (var dateObj in activeDates) {
      final dateStr = DateFormat('yyyy-MM-dd').format(dateObj);
      final dayName = DateFormat('EEEE', 'en_US').format(dateObj);
      final readableDate = DateFormat('dd MMM yyyy').format(dateObj);

      summaryMap.forEach((tid, summary) {
        final slotsToday = (teacherScheduleMap[tid] ?? []).where((s) => (s.day ?? '').toLowerCase() == dayName.toLowerCase()).toList();

        for (var slot in slotsToday) {
          final slotNum = slot.slotNumber!;
          final sid = slot.subjectId ?? '';
          final cid = slot.classroomId ?? '';
          final key = '$tid-$sid-$dateStr';
          final conducted = teacherConductedSlotsMap[key]?.contains(slotNum) ?? false;

          summary.scheduledSlotsCount++;
          if (conducted) {
            summary.conductedSlotsCount++;
          }

          final sName = _subjectMap[sid]?.name ?? 'Mapel';
          final cName = _classroomMap[cid]?.name ?? 'Kelas';
          summary.attendanceRecords.add(
            LearningDetailRecord(
              title: '$sName ($cName) • Slot $slotNum',
              subtitle: readableDate,
              badgeText: conducted ? 'TERLAKSANA' : 'KOSONG',
              status: conducted ? 'active' : 'missing',
            ),
          );
        }
      });
    }

    // 2. Hitung Keaktifan Pembuatan Modul/Tugas/Kuis & Kecepatan Penilaian Tugas
    for (var act in _allActivities) {
      final String actId = act.id ?? '';
      final String actProgId = act.studyProgramId ?? '';
      final String actTitle = act.title ?? 'Aktivitas';
      final String subjId = programToSubjectId[actProgId] ?? '';
      if (subjFilter != 'all' && subjId != subjFilter) continue;

      final List<String> assignedClasses = (act.assignedClassIds ?? const <String>[]).where((cid) => classFilter == 'all' || cid == classFilter).toList();
      if (assignedClasses.isEmpty) continue;

      // Cari guru pengampu dari kelas & mapel aktivitas tersebut
      final Set<String> matchedTeachers = {};
      for (var cid in assignedClasses) {
        final teachersForPair = classSubjTeachers['$cid-$subjId'];
        if (teachersForPair != null) {
          matchedTeachers.addAll(teachersForPair);
        }
      }
      if (matchedTeachers.isEmpty && subjId.isNotEmpty) {
        teacherSubjectsMap.forEach((tid, sSet) {
          if (sSet.contains(subjId)) matchedTeachers.add(tid);
        });
      }

      final subs = submissionsByActivity[actId] ?? const [];
      final int totalSubs = subs.length;
      final int gradedSubs = subs.where((s) => s.grade != null).length;
      final String progName = _programMap[actProgId]?.name ?? 'Program Studi';

      for (var tid in matchedTeachers) {
        final summary = summaryMap[tid];
        if (summary == null) continue;

        summary.totalModulesCreated++;
        if (act.type == ActivityType.task) {
          summary.tasksAssignedCount++;
          summary.totalIncomingSubmissions += totalSubs;
          summary.gradedSubmissionsCount += gradedSubs;

          summary.taskRecords.add(
            LearningDetailRecord(
              title: actTitle,
              subtitle: '$progName • $totalSubs Pengumpulan',
              badgeText: totalSubs > 0 ? '$gradedSubs/$totalSubs Dinilai' : '0 Kumpul',
              status: totalSubs == 0 ? 'info' : (gradedSubs == totalSubs ? 'graded' : 'pending'),
            ),
          );
        } else if (act.type == ActivityType.quiz) {
          summary.quizzesAssignedCount++;
          final quizAttempts = _quizResults.where((q) => (q.activityId ?? '') == actId).length;
          summary.quizRecords.add(
            LearningDetailRecord(
              title: actTitle,
              subtitle: progName,
              badgeText: '$quizAttempts Siswa Mengerjakan',
              status: quizAttempts > 0 ? 'active' : 'info',
            ),
          );
        }
      }
    }

    // 3. Hitung Keaktifan Input Nilai Manual (StudentMarks)
    for (var mark in _studentMarks) {
      final cid = mark.classroomId ?? '';
      final sid = mark.subjectId ?? '';
      final markTid = mark.teacherId ?? '';
      final markTitle = mark.title ?? 'Penilaian';
      if (classFilter != 'all' && cid != classFilter) continue;
      if (subjFilter != 'all' && sid != subjFilter) continue;

      final Set<String> teachersForMark = {};
      if (markTid.isNotEmpty) {
        teachersForMark.add(markTid);
      } else {
        teachersForMark.addAll(classSubjTeachers['$cid-$sid'] ?? const {});
      }

      final String dateLabel = mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-';
      final String cName = _classroomMap[cid]?.name ?? 'Kelas';

      for (var tid in teachersForMark) {
        final summary = summaryMap[tid];
        if (summary == null) continue;
        summary.manualMarksSessionsCount++;
        summary.markRecords.add(
          LearningDetailRecord(
            title: markTitle,
            subtitle: '$cName • $dateLabel',
            badgeText: '${mark.marksData?.length ?? 0} Nilai Siswa',
            status: 'graded',
          ),
        );
      }
    }

    // 4. Finalisasi Skor Komposit Guru & Agregasi Grafik Antar Kelas / Mapel
    int totalScheduledSlotsAll = 0;
    int totalConductedSlotsAll = 0;
    int totalIncomingSubsAll = 0;
    int totalGradedSubsAll = 0;
    int totalModulesAll = 0;

    for (var s in summaryMap.values) {
      totalScheduledSlotsAll += s.scheduledSlotsCount;
      totalConductedSlotsAll += s.conductedSlotsCount;
      totalIncomingSubsAll += s.totalIncomingSubmissions;
      totalGradedSubsAll += s.gradedSubmissionsCount;
      totalModulesAll += s.totalModulesCreated;

      s.teachingAttendanceRate = s.scheduledSlotsCount > 0 ? ((s.conductedSlotsCount / s.scheduledSlotsCount) * 100).clamp(0.0, 100.0) : 0.0;

      s.gradingResponsivenessRate = s.totalIncomingSubmissions > 0 ? ((s.gradedSubmissionsCount / s.totalIncomingSubmissions) * 100).clamp(0.0, 100.0) : (s.tasksAssignedCount > 0 ? 100.0 : 0.0);

      final int totalAcademicOutputs = s.totalModulesCreated + s.manualMarksSessionsCount;
      s.contentProductivityScore = ((totalAcademicOutputs / 5.0) * 100).clamp(0.0, 100.0);

      if (s.scheduledSlotsCount == 0 && totalAcademicOutputs == 0) {
        s.overallEngagementScore = 0.0;
      } else if (s.totalIncomingSubmissions > 0) {
        s.overallEngagementScore = ((s.teachingAttendanceRate * 0.45) + (s.contentProductivityScore * 0.30) + (s.gradingResponsivenessRate * 0.25)).clamp(0.0, 100.0);
      } else {
        s.overallEngagementScore = ((s.teachingAttendanceRate * 0.60) + (s.contentProductivityScore * 0.40)).clamp(0.0, 100.0);
      }
    }

    final summariesList = summaryMap.values.toList();
    _buildComparisonChartsFromSummaries(summariesList, isTeacherMode: true);

    final double avgEngagement = summariesList.isNotEmpty ? summariesList.map((e) => e.overallEngagementScore).reduce((a, b) => a + b) / summariesList.length : 0.0;

    final double globalTeachingRate = totalScheduledSlotsAll > 0 ? (totalConductedSlotsAll / totalScheduledSlotsAll) * 100 : 0.0;

    final double globalGradingRate = totalIncomingSubsAll > 0 ? (totalGradedSubsAll / totalIncomingSubsAll) * 100 : 100.0;

    kpiOverallEngagement.value = avgEngagement;
    kpiMetric1Value.value = globalTeachingRate;
    kpiMetric1Sub.value = '$totalConductedSlotsAll / $totalScheduledSlotsAll Slot Terlaksana';
    kpiMetric2Value.value = globalGradingRate;
    kpiMetric2Sub.value = '$totalGradedSubsAll / $totalIncomingSubsAll Tugas Dinilai';
    kpiMetric3Value.value = totalModulesAll.toDouble();
    kpiMetric3Sub.value = '${_studentMarks.length} Sesi Nilai Manual';

    _finalizeRankingsAndTiers(summariesList);
  }

  // =========================================================================
  // 2. ANALITIK KEAKTIFAN SISWA (LINTAS KELAS & MATA PELAJARAN — MENGACU STUDENT SUBJECT REPORT)
  // =========================================================================
  void _calculateStudentLearningActivity() {
    final classFilter = selectedClassroomId.value;
    final subjFilter = selectedSubjectId.value;

    // 1. Petakan StudyProgram yang sesuai filter mata pelajaran (Null-safe)
    final Set<String> validProgramIds = {};
    final Map<String, String> programToSubjectId = {};
    for (var p in _allStudyPrograms) {
      final pid = p.id ?? '';
      final sid = p.subjectId ?? '';
      if (pid.isEmpty) continue;
      if (sid.isNotEmpty) {
        programToSubjectId[pid] = sid;
      }
      if (subjFilter == 'all' || sid == subjFilter) {
        validProgramIds.add(pid);
      }
    }

    // 2. Kelompokkan Activity per Kelas (assignedClassIds) untuk O(1) lookup per kelas
    final Map<String, List<Activity>> classAllActivities = {};
    final Map<String, List<Activity>> classTaskActivities = {};
    final Map<String, List<Activity>> classQuizActivities = {};

    for (var act in _allActivities) {
      final actProgId = act.studyProgramId ?? '';
      if (!validProgramIds.contains(actProgId)) continue;
      for (var cid in (act.assignedClassIds ?? const <String>[])) {
        if (classFilter != 'all' && cid != classFilter) continue;
        classAllActivities.putIfAbsent(cid, () => []).add(act);
        if (act.type == ActivityType.task) {
          classTaskActivities.putIfAbsent(cid, () => []).add(act);
        } else if (act.type == ActivityType.quiz) {
          classQuizActivities.putIfAbsent(cid, () => []).add(act);
        }
      }
    }

    // 3. Indeks TaskSubmission per '$activityId-$studentId'
    final Map<String, TaskSubmission> studentTaskSubMap = {};
    for (var sub in _taskSubmissions) {
      final subCid = sub.classroomId ?? '';
      final subAid = sub.activityId ?? '';
      if (subAid.isEmpty) continue;
      if (classFilter != 'all' && subCid != classFilter) continue;
      for (var uid in (sub.studentIds ?? const <String>[])) {
        studentTaskSubMap['$subAid-$uid'] = sub;
      }
    }

    // 4. Indeks QuizResult per '$activityId-$studentId' (simpan nilai terbaik & jumlah percobaan)
    final Map<String, List<double>> studentQuizScoresMap = {};
    for (var qr in _quizResults) {
      if (qr.status != QuizResultStatus.finish) continue;
      final qrCid = qr.classroomId ?? '';
      if (classFilter != 'all' && qrCid != classFilter) continue;
      final uid = qr.userId ?? '';
      final aid = qr.activityId ?? '';
      if (uid.isEmpty || aid.isEmpty) continue;

      double score = qr.markPercentage ?? 0.0;
      if (score == 0.0 && (qr.maxMark ?? 0) > 0) {
        score = ((qr.totalMark ?? 0) / qr.maxMark!) * 100.0;
      }
      studentQuizScoresMap.putIfAbsent('$aid-$uid', () => []).add(score);
    }

    // 5. Indeks Progress Modul (StudentStudyProgramRelation) per studentId
    final Map<String, int> studentLearnedCountMap = {};
    for (var rel in _studentProgramRelations) {
      final relCid = rel.classroomId ?? '';
      final relPid = rel.studyProgramId ?? '';
      final relUid = rel.studentId ?? '';
      if (relUid.isEmpty) continue;
      if (classFilter != 'all' && relCid != classFilter) continue;
      if (!validProgramIds.contains(relPid)) continue;
      final learned = (rel.activityProgress ?? const []).where((p) => p.isLearned == true).length;
      if (learned > 0) {
        studentLearnedCountMap[relUid] = (studentLearnedCountMap[relUid] ?? 0) + learned;
      }
    }

    // 6. Indeks Kehadiran Mapel (SubjectAttendance) per studentId
    final Map<String, Map<String, int>> studentAttCounts = {};
    final Map<String, List<LearningDetailRecord>> studentAttRecords = {};

    for (var att in _subjectAttendances) {
      final attCid = att.classroomId ?? '';
      final attSid = att.subjectId ?? '';
      if (classFilter != 'all' && attCid != classFilter) continue;
      if (subjFilter != 'all' && attSid != subjFilter) continue;
      if (att.attendanceData == null) continue;

      final String subjName = _subjectMap[attSid]?.name ?? 'Mata Pelajaran';
      final String dateStr = att.dateTime != null ? DateFormat('dd MMM yyyy').format(att.dateTime!.toDate()) : '-';

      att.attendanceData!.forEach((uid, raw) {
        final String status = (raw is Map ? raw['status'] : (raw is String ? raw : 'present')).toString().toLowerCase();
        if (status.isEmpty || status == 'none' || status == '-') return;

        final bucket = studentAttCounts.putIfAbsent(
          uid,
          () => {'total': 0, 'present': 0, 'sick_permit': 0, 'absent': 0},
        );
        bucket['total'] = bucket['total']! + 1;
        if (status == 'present' || status == 'late') {
          bucket['present'] = bucket['present']! + 1;
        } else if (status == 'sick' || status == 'permission') {
          bucket['sick_permit'] = bucket['sick_permit']! + 1;
        } else {
          bucket['absent'] = bucket['absent']! + 1;
        }

        final list = studentAttRecords.putIfAbsent(uid, () => []);
        if (list.length < 35) {
          list.add(
            LearningDetailRecord(
              title: subjName,
              subtitle: dateStr,
              badgeText: status.toUpperCase(),
              status: (status == 'present' || status == 'late') ? 'active' : (status == 'absent' ? 'missing' : 'pending'),
            ),
          );
        }
      });
    }

    // 7. Indeks Nilai Manual (StudentMarks) per studentId
    final Map<String, List<double>> studentMarkPercentages = {};
    final Map<String, List<LearningDetailRecord>> studentMarkRecords = {};

    for (var mark in _studentMarks) {
      final markCid = mark.classroomId ?? '';
      final markSid = mark.subjectId ?? '';
      final markTitle = mark.title ?? 'Penilaian';
      final double maxScore = (mark.maxScore ?? 100).toDouble();
      if (classFilter != 'all' && markCid != classFilter) continue;
      if (subjFilter != 'all' && markSid != subjFilter) continue;
      if (mark.marksData == null || maxScore <= 0) continue;

      final String subjName = _subjectMap[markSid]?.name ?? 'Mapel';
      final String dateStr = mark.dateTime != null ? DateFormat('dd MMM').format(mark.dateTime!.toDate()) : '-';

      mark.marksData!.forEach((uid, val) {
        final rawScore = val is Map ? val['score'] : null;
        if (rawScore is num) {
          final pct = ((rawScore.toDouble() / maxScore) * 100.0).clamp(0.0, 100.0);
          studentMarkPercentages.putIfAbsent(uid, () => []).add(pct);
          studentMarkRecords
              .putIfAbsent(uid, () => [])
              .add(
                LearningDetailRecord(
                  title: '$markTitle ($subjName)',
                  subtitle: dateStr,
                  badgeText: '${rawScore.toDouble().toStringAsFixed(1)} / ${maxScore.toStringAsFixed(0)}',
                  status: pct >= 60 ? 'graded' : 'missing',
                  score: pct,
                ),
              );
        }
      });
    }

    // 8. Bangun Rekapitulasi per Siswa Aktif
    final List<LearningActivityPersonSummary> summariesList = [];
    int globalTasksAssigned = 0;
    int globalTasksSubmitted = 0;

    for (var s in _activeStudents) {
      final uid = s.userId ?? '';
      final cid = s.classroomId ?? '';
      if (uid.isEmpty || cid.isEmpty) continue;
      if (classFilter != 'all' && cid != classFilter) continue;

      final String cName = _classroomMap[cid]?.name ?? s.className ?? 'Kelas';
      final summary = LearningActivityPersonSummary(
        id: uid,
        name: s.name ?? 'Siswa',
        subtitle: cName,
        classroomId: cid,
        classroomName: cName,
        isTeacher: false,
      );

      // A. Kehadiran Mapel
      final attBucket = studentAttCounts[uid];
      if (attBucket != null && attBucket['total']! > 0) {
        summary.studentTotalSessions = attBucket['total']!;
        summary.studentAttendedSessions = attBucket['present']!;
        final double earned = attBucket['present']! + (attBucket['sick_permit']! * 0.5);
        summary.subjectAttendanceRate = ((earned / summary.studentTotalSessions) * 100.0).clamp(0.0, 100.0);
        summary.attendanceRecords.addAll(studentAttRecords[uid] ?? const []);
      } else {
        summary.subjectAttendanceRate = 0.0;
      }

      // B. Tugas (Tasks) di kelas siswa tersebut
      final tasksForClass = classTaskActivities[cid] ?? const [];
      summary.studentAssignedTasks = tasksForClass.length;
      double sumTaskScore = 0.0;

      for (var tAct in tasksForClass) {
        final tActId = tAct.id ?? '';
        final tActProgId = tAct.studyProgramId ?? '';
        final tActTitle = tAct.title ?? 'Tugas';
        final sub = studentTaskSubMap['$tActId-$uid'];
        final String subjIdForTask = programToSubjectId[tActProgId] ?? '';
        final String subjName = _subjectMap[subjIdForTask]?.name ?? 'Mapel';

        if (sub != null) {
          summary.studentSubmittedTasks++;
          if (sub.grade != null) {
            final g = sub.grade!.toDouble();
            summary.studentGradedTasks++;
            sumTaskScore += g;
            summary.taskRecords.add(
              LearningDetailRecord(
                title: tActTitle,
                subtitle: subjName,
                badgeText: '${g.toStringAsFixed(0)}%',
                status: 'graded',
                score: g,
              ),
            );
          } else {
            summary.taskRecords.add(
              LearningDetailRecord(
                title: tActTitle,
                subtitle: subjName,
                badgeText: 'MENUNGGU NILAI',
                status: 'submitted',
              ),
            );
          }
        } else {
          summary.taskRecords.add(
            LearningDetailRecord(
              title: tActTitle,
              subtitle: subjName,
              badgeText: 'BELUM KUMPUL',
              status: 'missing',
            ),
          );
        }
      }

      summary.taskSubmissionRate = summary.studentAssignedTasks > 0 ? ((summary.studentSubmittedTasks / summary.studentAssignedTasks) * 100.0).clamp(0.0, 100.0) : 0.0;
      summary.avgTaskScore = summary.studentGradedTasks > 0 ? (sumTaskScore / summary.studentGradedTasks).clamp(0.0, 100.0) : summary.taskSubmissionRate;

      globalTasksAssigned += summary.studentAssignedTasks;
      globalTasksSubmitted += summary.studentSubmittedTasks;

      // C. Kuis (Quizzes) di kelas siswa tersebut
      final quizzesForClass = classQuizActivities[cid] ?? const [];
      summary.studentAssignedQuizzes = quizzesForClass.length;
      double sumQuizBest = 0.0;

      for (var qAct in quizzesForClass) {
        final qActId = qAct.id ?? '';
        final qActProgId = qAct.studyProgramId ?? '';
        final qActTitle = qAct.title ?? 'Kuis';
        final attempts = studentQuizScoresMap['$qActId-$uid'] ?? const [];
        final String subjIdForQuiz = programToSubjectId[qActProgId] ?? '';
        final String subjName = _subjectMap[subjIdForQuiz]?.name ?? 'Mapel';

        if (attempts.isNotEmpty) {
          summary.studentTakenQuizzes++;
          final best = attempts.reduce((a, b) => a > b ? a : b);
          sumQuizBest += best;
          summary.quizRecords.add(
            LearningDetailRecord(
              title: qActTitle,
              subtitle: '$subjName • ${attempts.length}x Percobaan',
              badgeText: '${best.toStringAsFixed(0)}%',
              status: best >= 60 ? 'graded' : 'pending',
              score: best,
            ),
          );
        } else {
          summary.quizRecords.add(
            LearningDetailRecord(
              title: qActTitle,
              subtitle: subjName,
              badgeText: 'BELUM DIKERJAKAN',
              status: 'missing',
            ),
          );
        }
      }

      summary.quizParticipationRate = summary.studentAssignedQuizzes > 0 ? ((summary.studentTakenQuizzes / summary.studentAssignedQuizzes) * 100.0).clamp(0.0, 100.0) : 0.0;
      summary.avgQuizScore = summary.studentAssignedQuizzes > 0 ? (sumQuizBest / summary.studentAssignedQuizzes).clamp(0.0, 100.0) : 0.0;

      // D. Penyelesaian Modul (StudyProgram Activity Progress)
      final allActsForClass = classAllActivities[cid] ?? const [];
      summary.studentTotalActivities = allActsForClass.length;
      summary.studentLearnedActivities = studentLearnedCountMap[uid] ?? 0;
      summary.moduleProgressRate = summary.studentTotalActivities > 0 ? ((summary.studentLearnedActivities / summary.studentTotalActivities) * 100.0).clamp(0.0, 100.0) : 0.0;

      // E. Nilai Manual (StudentMarks)
      final mList = studentMarkPercentages[uid] ?? const [];
      summary.manualMarksCount = mList.length;
      summary.avgManualMarksScore = mList.isNotEmpty ? (mList.reduce((a, b) => a + b) / mList.length).clamp(0.0, 100.0) : 0.0;
      summary.markRecords.addAll(studentMarkRecords[uid] ?? const []);

      // F. Skor Keaktifan Komposit Siswa
      int activeDimensions = 0;
      double weightedSum = 0.0;

      if (summary.studentTotalSessions > 0) {
        weightedSum += summary.subjectAttendanceRate;
        activeDimensions++;
      }
      if (summary.studentAssignedTasks > 0) {
        final taskEngagement = (summary.taskSubmissionRate * 0.6) + (summary.avgTaskScore * 0.4);
        weightedSum += taskEngagement;
        activeDimensions++;
      }
      if (summary.studentAssignedQuizzes > 0) {
        final quizEngagement = (summary.quizParticipationRate * 0.5) + (summary.avgQuizScore * 0.5);
        weightedSum += quizEngagement;
        activeDimensions++;
      }
      if (summary.studentTotalActivities > 0) {
        weightedSum += summary.moduleProgressRate;
        activeDimensions++;
      }
      if (summary.manualMarksCount > 0) {
        weightedSum += summary.avgManualMarksScore;
        activeDimensions++;
      }

      summary.overallEngagementScore = activeDimensions > 0 ? (weightedSum / activeDimensions).clamp(0.0, 100.0) : 0.0;

      summariesList.add(summary);
    }

    _buildComparisonChartsFromSummaries(summariesList, isTeacherMode: false);

    final int count = summariesList.length;
    final double avgOverall = count > 0 ? summariesList.map((e) => e.overallEngagementScore).reduce((a, b) => a + b) / count : 0.0;
    final double avgSubjAtt = count > 0 ? summariesList.map((e) => e.subjectAttendanceRate).reduce((a, b) => a + b) / count : 0.0;
    final double avgTaskSub = globalTasksAssigned > 0 ? (globalTasksSubmitted / globalTasksAssigned) * 100.0 : 0.0;
    final double avgQuizAndMod = count > 0 ? summariesList.map((e) => (e.avgQuizScore + e.moduleProgressRate) / 2).reduce((a, b) => a + b) / count : 0.0;

    kpiOverallEngagement.value = avgOverall;
    kpiMetric1Value.value = avgSubjAtt;
    kpiMetric1Sub.value = '${_subjectAttendances.length} Sesi Absen Mapel';
    kpiMetric2Value.value = avgTaskSub;
    kpiMetric2Sub.value = '$globalTasksSubmitted / $globalTasksAssigned Tugas Terkumpul';
    kpiMetric3Value.value = avgQuizAndMod;
    kpiMetric3Sub.value = 'Rata-rata Kuis & Progres Modul';

    _finalizeRankingsAndTiers(summariesList);
  }

  // --- Agregasi Grafik Perbandingan Antar Kelas & Mata Pelajaran ---

  void _buildComparisonChartsFromSummaries(
    List<LearningActivityPersonSummary> summaries, {
    required bool isTeacherMode,
  }) {
    // 1. Perbandingan Antar Kelas
    final Map<String, List<LearningActivityPersonSummary>> byClass = {};
    for (var s in summaries) {
      if (s.classroomId.isEmpty) continue;
      byClass.putIfAbsent(s.classroomId, () => []).add(s);
    }

    final List<LearningGroupChartPoint> classPoints = [];
    byClass.forEach((cid, members) {
      if (members.isEmpty) return;
      final cModel = _classroomMap[cid];
      final String fullLabel = cModel?.name ?? members.first.classroomName;
      final String shortLabel = (cModel?.code != null && cModel!.code!.isNotEmpty) ? cModel.code! : (fullLabel.length > 8 ? fullLabel.substring(0, 8) : fullLabel);

      final n = members.length;
      final attAvg = members.map((m) => isTeacherMode ? m.teachingAttendanceRate : m.subjectAttendanceRate).reduce((a, b) => a + b) / n;
      final taskAvg = members.map((m) => isTeacherMode ? m.gradingResponsivenessRate : m.taskSubmissionRate).reduce((a, b) => a + b) / n;
      final quizAvg = members.map((m) => isTeacherMode ? m.contentProductivityScore : m.avgQuizScore).reduce((a, b) => a + b) / n;
      final modAvg = members.map((m) => isTeacherMode ? m.overallEngagementScore : m.moduleProgressRate).reduce((a, b) => a + b) / n;
      final overall = members.map((m) => m.overallEngagementScore).reduce((a, b) => a + b) / n;

      classPoints.add(
        LearningGroupChartPoint(
          id: cid,
          shortLabel: shortLabel,
          fullLabel: fullLabel,
          attendanceAvg: attAvg,
          taskAvg: taskAvg,
          quizAvg: quizAvg,
          moduleProgressAvg: modAvg,
          overallScore: overall,
          memberCount: n,
        ),
      );
    });
    classPoints.sort((a, b) => b.overallScore.compareTo(a.overallScore));
    classComparisonChartPoints.assignAll(classPoints);

    // 2. Perbandingan Antar Mata Pelajaran
    final Map<String, List<double>> subjAttMap = {};
    final Map<String, int> subjContentCount = {};

    for (var sa in _subjectAttendances) {
      final sid = sa.subjectId ?? '';
      final saCid = sa.classroomId ?? '';
      if (sid.isEmpty) continue;
      if (selectedClassroomId.value != 'all' && saCid != selectedClassroomId.value) {
        continue;
      }
      int p = 0, tot = 0;
      sa.attendanceData?.forEach((_, raw) {
        final st = (raw is Map ? raw['status'] : raw).toString().toLowerCase();
        if (st != 'none' && st != '-') {
          tot++;
          if (st == 'present' || st == 'late') p++;
        }
      });
      if (tot > 0) {
        subjAttMap.putIfAbsent(sid, () => []).add((p / tot) * 100.0);
      }
    }

    for (var p in _allStudyPrograms) {
      final pid = p.id ?? '';
      final sid = p.subjectId ?? '';
      if (pid.isNotEmpty && sid.isNotEmpty) {
        final acts = _allActivities.where((a) => (a.studyProgramId ?? '') == pid).length;
        subjContentCount[sid] = (subjContentCount[sid] ?? 0) + acts;
      }
    }

    final List<LearningGroupChartPoint> subjPoints = [];
    for (var s in subjects) {
      final sid = s.id ?? '';
      if (sid.isEmpty) continue;
      if (selectedSubjectId.value != 'all' && sid != selectedSubjectId.value) continue;

      final attList = subjAttMap[sid] ?? const [];
      final int modules = subjContentCount[sid] ?? 0;
      if (attList.isEmpty && modules == 0) continue;

      final double attAvg = attList.isNotEmpty ? attList.reduce((a, b) => a + b) / attList.length : 0.0;
      final double contentScore = ((modules / 6.0) * 100.0).clamp(0.0, 100.0);
      final double overall = attList.isNotEmpty ? ((attAvg * 0.65) + (contentScore * 0.35)).clamp(0.0, 100.0) : contentScore;

      String shortCode = s.code ?? '';
      if (shortCode.isEmpty || shortCode == '-') {
        final nm = s.name ?? sid;
        shortCode = nm.length > 5 ? nm.substring(0, 5).toUpperCase() : nm.toUpperCase();
      }

      subjPoints.add(
        LearningGroupChartPoint(
          id: sid,
          shortLabel: shortCode,
          fullLabel: s.name ?? sid,
          attendanceAvg: attAvg,
          taskAvg: contentScore,
          quizAvg: overall,
          moduleProgressAvg: contentScore,
          overallScore: overall,
          memberCount: modules,
        ),
      );
    }
    subjPoints.sort((a, b) => b.overallScore.compareTo(a.overallScore));
    subjectComparisonChartPoints.assignAll(subjPoints.take(15).toList());
  }

  void _finalizeRankingsAndTiers(List<LearningActivityPersonSummary> summaries) {
    allSummaries.assignAll(summaries);

    int vActive = 0, active = 0, mod = 0, passive = 0;
    for (var s in summaries) {
      final tier = s.engagementTier;
      if (tier == 'very_active') {
        vActive++;
      } else if (tier == 'active') {
        active++;
      } else if (tier == 'moderate') {
        mod++;
      } else {
        passive++;
      }
    }
    tierVeryActiveCount.value = vActive;
    tierActiveCount.value = active;
    tierModerateCount.value = mod;
    tierPassiveCount.value = passive;

    final sortedActive = List<LearningActivityPersonSummary>.from(summaries)..sort((a, b) => b.overallEngagementScore.compareTo(a.overallEngagementScore));
    topActiveList.assignAll(
      sortedActive.where((s) => s.overallEngagementScore > 0).take(5).toList(),
    );

    final sortedPassive = List<LearningActivityPersonSummary>.from(summaries)..sort((a, b) => a.overallEngagementScore.compareTo(b.overallEngagementScore));
    lowActiveList.assignAll(
      sortedPassive.where((s) => s.overallEngagementScore < 75.0).take(5).toList(),
    );
  }

  void _applyTableFilters() {
    final q = searchQuery.value.toLowerCase().trim();
    final filter = statusFilter.value;

    final results = allSummaries.where((item) {
      if (q.isNotEmpty) {
        final matchName = item.name.toLowerCase().contains(q);
        final matchSub = item.subtitle.toLowerCase().contains(q);
        final matchClass = item.classroomName.toLowerCase().contains(q);
        if (!matchName && !matchSub && !matchClass) return false;
      }

      if (filter == 'very_active') {
        return item.overallEngagementScore >= 75.0;
      } else if (filter == 'passive') {
        return item.overallEngagementScore < 55.0;
      } else if (filter == 'pending_action') {
        if (item.isTeacher) {
          return item.totalIncomingSubmissions > item.gradedSubmissionsCount;
        } else {
          return item.studentAssignedTasks > item.studentSubmittedTasks;
        }
      }
      return true;
    }).toList();

    if (filter == 'very_active') {
      results.sort((a, b) => b.overallEngagementScore.compareTo(a.overallEngagementScore));
    } else if (filter == 'passive') {
      results.sort((a, b) => a.overallEngagementScore.compareTo(b.overallEngagementScore));
    } else {
      results.sort((a, b) => b.overallEngagementScore.compareTo(a.overallEngagementScore));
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
      const String sheetName = 'Learning_Activity';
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

      final bool isTeacher = targetRole.value == 'teacher';
      final String roleLabel = isTeacher ? 'GURU' : 'SISWA';
      final String rangeStr = selectedDateRange.value != null ? '${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.end)}' : '-';

      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_package.TextCellValue('LAPORAN KEAKTIFAN PEMBELAJARAN ($roleLabel)');
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).value = excel_package.TextCellValue(
        'Periode: $rangeStr • Filter: $selectedClassroomLabel / $selectedSubjectLabel',
      );

      final List<String> headers = isTeacher
          ? [
              'No',
              'Nama Guru',
              'Mata Pelajaran',
              'Kelas Diampu',
              'Slot Terlaksana',
              '% Mengajar',
              'Modul/Tugas/Kuis Dibuat',
              'Tugas Masuk / Dinilai',
              '% Penilaian Tugas',
              'Sesi Nilai Manual',
              'Skor Keaktifan (%)',
            ]
          : [
              'No',
              'Nama Siswa',
              'Kelas',
              '% Absen Mapel',
              'Tugas (Kumpul/Total)',
              'Rata-rata Tugas (%)',
              'Kuis (Ikut/Total)',
              'Rata-rata Kuis (%)',
              'Progres Modul (%)',
              'Rata-rata Nilai Guru (%)',
              'Skor Keaktifan (%)',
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
        final List<String> rowValues = isTeacher
            ? [
                (i + 1).toString(),
                item.name,
                item.subtitle,
                item.classroomName,
                '${item.conductedSlotsCount}/${item.scheduledSlotsCount}',
                '${item.teachingAttendanceRate.toStringAsFixed(1)}%',
                item.totalModulesCreated.toString(),
                '${item.gradedSubmissionsCount}/${item.totalIncomingSubmissions}',
                '${item.gradingResponsivenessRate.toStringAsFixed(1)}%',
                item.manualMarksSessionsCount.toString(),
                '${item.overallEngagementScore.toStringAsFixed(1)}%',
              ]
            : [
                (i + 1).toString(),
                item.name,
                item.classroomName,
                '${item.subjectAttendanceRate.toStringAsFixed(1)}%',
                '${item.studentSubmittedTasks}/${item.studentAssignedTasks}',
                '${item.avgTaskScore.toStringAsFixed(1)}%',
                '${item.studentTakenQuizzes}/${item.studentAssignedQuizzes}',
                '${item.avgQuizScore.toStringAsFixed(1)}%',
                '${item.moduleProgressRate.toStringAsFixed(1)}%',
                '${item.avgManualMarksScore.toStringAsFixed(1)}%',
                '${item.overallEngagementScore.toStringAsFixed(1)}%',
              ];

        for (int c = 0; c < rowValues.length; c++) {
          final cell = sheet.cell(
            excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIdx),
          );
          cell.value = excel_package.TextCellValue(rowValues[c]);
          cell.cellStyle = (c == 1 || c == 2 || c == 3) ? leftStyle : centerStyle;
        }
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        final String fileName = 'Keaktifan_Pembelajaran_${roleLabel}_${DateFormat('ddMMyyyy').format(DateTime.now())}';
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
}
