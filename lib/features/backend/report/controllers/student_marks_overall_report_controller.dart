// student_marks_overall_report_controller.dart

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
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Detail per sesi penilaian (untuk modal drill-down siswa maupun guru)
class MarkAssessmentDetailItem {
  final String markId;
  final String title;
  final String markTypeLabel;
  final String subjectId;
  final String subjectName;
  final String classroomId;
  final String classroomName;
  final String teacherId;
  final String teacherName;
  final DateTime? dateTime;
  final double score;
  final double maxScore;
  final double weight;
  final double normalizedPercent; // (score / maxScore) * 100
  final String note;

  // Untuk tampilan sesi guru (rata-rata kelas pada sesi tersebut)
  final int gradedStudentCount;
  final int totalClassStudents;
  final double sessionAveragePercent;
  final double sessionHighestPercent;
  final double sessionLowestPercent;

  MarkAssessmentDetailItem({
    required this.markId,
    required this.title,
    required this.markTypeLabel,
    required this.subjectId,
    required this.subjectName,
    required this.classroomId,
    required this.classroomName,
    required this.teacherId,
    required this.teacherName,
    this.dateTime,
    this.score = 0.0,
    this.maxScore = 100.0,
    this.weight = 0.0,
    this.normalizedPercent = 0.0,
    this.note = '',
    this.gradedStudentCount = 0,
    this.totalClassStudents = 0,
    this.sessionAveragePercent = 0.0,
    this.sessionHighestPercent = 0.0,
    this.sessionLowestPercent = 0.0,
  });
}

/// Ringkasan nilai per mata pelajaran untuk seorang siswa
class StudentSubjectMarkSummary {
  final String subjectId;
  final String subjectName;
  final String teacherName;
  final int assessmentsCount;
  final double totalWeightedScore;
  final double totalWeightAttempted;
  final double averagePercent;
  final double highestPercent;
  final double lowestPercent;

  StudentSubjectMarkSummary({
    required this.subjectId,
    required this.subjectName,
    required this.teacherName,
    required this.assessmentsCount,
    required this.totalWeightedScore,
    required this.totalWeightAttempted,
    required this.averagePercent,
    required this.highestPercent,
    required this.lowestPercent,
  });
}

/// Model rekapitulasi komprehensif per Siswa (Tab 1)
class StudentOverallMarkSummary {
  final String studentId;
  final String studentName;
  final String studentImage;
  final String regId;
  final String classroomId;
  final String classroomName;

  int totalAssessmentsGraded = 0;
  int subjectsGradedCount = 0;
  double overallAveragePercent = 0.0;
  double highestScorePercent = 0.0;
  double lowestScorePercent = 0.0;

  final List<double> trendPoints = [];
  final List<StudentSubjectMarkSummary> subjectSummaries = [];
  final List<MarkAssessmentDetailItem> assessmentDetails = [];

  StudentOverallMarkSummary({
    required this.studentId,
    required this.studentName,
    required this.studentImage,
    required this.regId,
    required this.classroomId,
    required this.classroomName,
  });

  /// Predikat huruf: A (>=85), B (75-84.9), C (60-74.9), D (<60)
  String get gradeLetter {
    if (totalAssessmentsGraded == 0) return '-';
    if (overallAveragePercent >= 85) return 'A';
    if (overallAveragePercent >= 75) return 'B';
    if (overallAveragePercent >= 60) return 'C';
    return 'D';
  }

  /// Kategori tier: 'excellent' (>=85), 'good' (75..84.9), 'average' (60..74.9), 'poor' (<60)
  String get performanceTier {
    if (totalAssessmentsGraded == 0) return 'poor';
    if (overallAveragePercent >= 85) return 'excellent';
    if (overallAveragePercent >= 75) return 'good';
    if (overallAveragePercent >= 60) return 'average';
    return 'poor';
  }
}

/// Model evaluasi penilaian oleh Guru & Mata Pelajaran (Tab 2)
class TeacherSubjectGradingSummary {
  final String key; // teacherId_subjectId_classroomId
  final String teacherId;
  final String teacherName;
  final String teacherImage;
  final String subjectId;
  final String subjectName;
  final String classroomId;
  final String classroomName;

  int totalSessionsCreated = 0;
  int totalStudentsInClass = 0;
  int totalStudentGradesEntered = 0;
  double gradingCoveragePercent = 0.0; // % siswa di kelas yang mendapat nilai

  double classAveragePercent = 0.0;
  double highestPercent = 0.0;
  double lowestPercent = 0.0;

  int excellentCount = 0; // >=85
  int goodCount = 0; // 75..84.9
  int averageCount = 0; // 60..74.9
  int poorCount = 0; // <60

  final List<double> sessionTrendPoints = [];
  final List<MarkAssessmentDetailItem> sessionDetails = [];

  TeacherSubjectGradingSummary({
    required this.key,
    required this.teacherId,
    required this.teacherName,
    required this.teacherImage,
    required this.subjectId,
    required this.subjectName,
    required this.classroomId,
    required this.classroomName,
  });
}

/// Model perbandingan performa antar Kelas (Tab 3)
class ClassroomMarkComparisonSummary {
  final String classroomId;
  final String classroomName;
  final int totalStudents;
  int gradedStudentsCount = 0;
  int totalAssessmentSessions = 0;
  int activeSubjectsCount = 0;
  int activeTeachersCount = 0;

  double classAveragePercent = 0.0;
  double highestStudentAvg = 0.0;
  double lowestStudentAvg = 0.0;
  String topStudentName = '-';

  int excellentStudents = 0;
  int goodStudents = 0;
  int averageStudents = 0;
  int poorStudents = 0;

  final List<StudentOverallMarkSummary> studentRankings = [];

  ClassroomMarkComparisonSummary({
    required this.classroomId,
    required this.classroomName,
    required this.totalStudents,
  });

  double get passRatePercent {
    if (gradedStudentsCount == 0) return 0.0;
    return ((excellentStudents + goodStudents + averageStudents) / gradedStudentsCount) * 100.0;
  }
}

/// Titik data untuk grafik Bar / Line perbandingan (Kelas / Mapel / Tren Bulanan)
class MarksChartDataPoint {
  final String id;
  final String label;
  final String shortLabel;
  final double averagePercent;
  final int count; // jumlah siswa atau sesi penilaian
  final double highestPercent;
  final double lowestPercent;

  MarksChartDataPoint({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.averagePercent,
    required this.count,
    this.highestPercent = 0.0,
    this.lowestPercent = 0.0,
  });
}

class StudentMarksOverallReportController extends GetxController {
  final dbRefs = FirestoreReferences.instance;
  final instCtrl = Get.find<InstitutionSettingController>();
  final userCtrl = Get.find<UserController>();

  // --- States ---
  final firstLoading = true.obs;
  final isLoading = false.obs;
  final isExporting = false.obs;

  // --- Active View & Chart Toggles ---
  // 'students' (Ringkasan Siswa) | 'teachers' (Evaluasi Guru & Mapel) | 'classrooms' (Perbandingan Kelas)
  final activeTab = 'students'.obs;
  // 'classrooms' (Per Kelas) | 'subjects' (Per Mapel) | 'monthly' (Tren Bulanan)
  final activeChartMode = 'classrooms'.obs;

  // --- Filters ---
  final selectedClassroomId = 'all'.obs;
  final selectedSubjectId = 'all'.obs;
  final selectedTeacherId = 'all'.obs;
  final activeDatePreset = 'all_time'.obs; // 'all_time' | 'this_month' | '30_days' | 'semester' | 'custom'
  final selectedDateRange = Rxn<drp.DateRange>();
  final selectedTierFilter = 'all'.obs; // 'all' | 'excellent' | 'good' | 'average' | 'poor'
  final searchQuery = ''.obs;

  // --- Smart View Pagination ---
  static const int pageSize = 25;
  final visibleCount = 25.obs;

  // --- Master Lists for Filter BottomSheets ---
  final classrooms = <ClassroomModel>[].obs;
  final subjects = <SubjectModel>[].obs;
  final teachers = <UserModel>[].obs;

  // --- Cached Indexed Maps for O(1) Lookup ---
  final Map<String, ClassroomModel> _classroomMap = {};
  final Map<String, SubjectModel> _subjectMap = {};
  final Map<String, UserModel> _teacherMap = {};
  final Map<String, UserModel> _studentMap = {};
  final Map<String, String> _studentToClassroomId = {};
  final Map<String, Set<String>> _classroomStudentsMap = {};

  List<TeachingAssignmentModel> _teachingAssignments = [];
  List<StudentMarksModel> _allMarks = [];

  // --- Computed Results ---
  final allStudentSummaries = <StudentOverallMarkSummary>[].obs;
  final filteredStudentSummaries = <StudentOverallMarkSummary>[].obs;

  final allTeacherSummaries = <TeacherSubjectGradingSummary>[].obs;
  final filteredTeacherSummaries = <TeacherSubjectGradingSummary>[].obs;

  final allClassroomSummaries = <ClassroomMarkComparisonSummary>[].obs;
  final filteredClassroomSummaries = <ClassroomMarkComparisonSummary>[].obs;

  // --- Chart Data Points ---
  final chartDataPoints = <MarksChartDataPoint>[].obs;

  // --- Global KPIs ---
  final overallSchoolAverage = 0.0.obs;
  final totalAssessmentSessions = 0.obs;
  final totalGradedStudents = 0.obs;
  final totalRegisteredStudents = 0.obs;
  final activeGradingTeachersCount = 0.obs;
  final activeGradedSubjectsCount = 0.obs;
  final overallPassRate = 0.0.obs; // % siswa dengan rata-rata >= 60%

  // --- Distribution Counts (Donut Chart) ---
  final countExcellent = 0.obs; // >= 85% (Grade A)
  final countGood = 0.obs; // 75% - 84.9% (Grade B)
  final countAverage = 0.obs; // 60% - 74.9% (Grade C)
  final countPoor = 0.obs; // < 60% (Grade D)

  String get runningYear => instCtrl.schoolSetting.value?.runningYear ?? '';

  bool get isAuthorized {
    final role = (userCtrl.userData.value?.role ?? '').toLowerCase();
    return role == 'admin' || role == 'principal' || role == 'headmaster' || role == 'kepala_sekolah';
  }

  // --- Helper Getters for Filter Labels ---
  String get selectedClassroomName {
    if (selectedClassroomId.value == 'all') {
      return AppHelper.translate('all_classrooms');
    }
    return _classroomMap[selectedClassroomId.value]?.name ?? 'Classroom';
  }

  String get selectedSubjectName {
    if (selectedSubjectId.value == 'all') {
      return AppHelper.translate('all_subjects');
    }
    return _subjectMap[selectedSubjectId.value]?.name ?? 'Subject';
  }

  String get selectedTeacherName {
    if (selectedTeacherId.value == 'all') {
      return 'Semua Guru';
    }
    return _teacherMap[selectedTeacherId.value]?.name ?? 'Guru';
  }

  String get dateRangeLabel {
    if (activeDatePreset.value == 'all_time' || selectedDateRange.value == null) {
      return 'Semua Waktu';
    }
    final r = selectedDateRange.value!;
    return '${DateFormat('dd MMM yy').format(r.start)} - ${DateFormat('dd MMM yy').format(r.end)}';
  }

  // --- Smart View Slice Getters ---
  int get currentTotalFilteredCount {
    if (activeTab.value == 'students') return filteredStudentSummaries.length;
    if (activeTab.value == 'teachers') return filteredTeacherSummaries.length;
    return filteredClassroomSummaries.length;
  }

  bool get hasMoreItems => visibleCount.value < currentTotalFilteredCount;

  List<StudentOverallMarkSummary> get visibleStudentSummaries {
    final total = filteredStudentSummaries.length;
    final end = visibleCount.value < total ? visibleCount.value : total;
    return filteredStudentSummaries.sublist(0, end);
  }

  List<TeacherSubjectGradingSummary> get visibleTeacherSummaries {
    final total = filteredTeacherSummaries.length;
    final end = visibleCount.value < total ? visibleCount.value : total;
    return filteredTeacherSummaries.sublist(0, end);
  }

  List<ClassroomMarkComparisonSummary> get visibleClassroomSummaries {
    final total = filteredClassroomSummaries.length;
    final end = visibleCount.value < total ? visibleCount.value : total;
    return filteredClassroomSummaries.sublist(0, end);
  }

  @override
  void onInit() {
    super.onInit();
    initReportData();
  }

  void loadMoreItems() {
    if (hasMoreItems) {
      visibleCount.value += pageSize;
    }
  }

  void showAllItems() {
    visibleCount.value = currentTotalFilteredCount;
  }

  void _resetPagination() {
    visibleCount.value = pageSize;
  }

  // ===========================================================================
  // 🔹 FILTER ACTIONS
  // ===========================================================================
  void setTab(String tab) {
    if (activeTab.value != tab) {
      activeTab.value = tab;
      _resetPagination();
    }
  }

  void setChartMode(String mode) {
    if (activeChartMode.value != mode) {
      activeChartMode.value = mode;
      _rebuildChartDataPoints();
    }
  }

  void setTierFilter(String tier) {
    if (selectedTierFilter.value == tier) {
      selectedTierFilter.value = 'all';
    } else {
      selectedTierFilter.value = tier;
    }
    _applySearchAndTierFilters();
  }

  void onSearchChanged(String query) {
    searchQuery.value = query;
    _applySearchAndTierFilters();
  }

  void onClassroomChanged(String classroomId) {
    if (selectedClassroomId.value != classroomId) {
      selectedClassroomId.value = classroomId;
      _recalculateAggregations();
    }
  }

  void onSubjectChanged(String subjectId) {
    if (selectedSubjectId.value != subjectId) {
      selectedSubjectId.value = subjectId;
      _recalculateAggregations();
    }
  }

  void onTeacherChanged(String teacherId) {
    if (selectedTeacherId.value != teacherId) {
      selectedTeacherId.value = teacherId;
      _recalculateAggregations();
    }
  }

  Future<void> applyDatePreset(String preset) async {
    activeDatePreset.value = preset;
    final now = DateTime.now();

    if (preset == 'all_time') {
      selectedDateRange.value = null;
    } else if (preset == 'this_month') {
      selectedDateRange.value = drp.DateRange(
        DateTime(now.year, now.month, 1),
        DateTime(now.year, now.month + 1, 0, 23, 59, 59),
      );
    } else if (preset == '30_days') {
      selectedDateRange.value = drp.DateRange(
        now.subtract(const Duration(days: 29)),
        DateTime(now.year, now.month, now.day, 23, 59, 59),
      );
    } else if (preset == 'semester') {
      selectedDateRange.value = drp.DateRange(
        DateTime(now.year, now.month - 5, 1),
        DateTime(now.year, now.month + 1, 0, 23, 59, 59),
      );
    }
    await fetchMarksAndRecalculate();
  }

  Future<void> applyCustomDateRange(drp.DateRange range) async {
    activeDatePreset.value = 'custom';
    selectedDateRange.value = drp.DateRange(
      DateTime(range.start.year, range.start.month, range.start.day, 0, 0, 0),
      DateTime(range.end.year, range.end.month, range.end.day, 23, 59, 59),
    );
    await fetchMarksAndRecalculate();
  }

  // ===========================================================================
  // 🔹 DATABASE FETCHING (PARALLEL & FAST)
  // ===========================================================================
  Future<void> initReportData() async {
    firstLoading.value = true;
    isLoading.value = true;

    try {
      final schoolId = dbRefs.schoolId.value;
      final year = runningYear;

      // Ambil seluruh master data secara paralel dalam 1 round-trip
      final results = await Future.wait([
        AcademyService.getClassroom(),
        dbRefs.subjectRef.get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'teacher').get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'student').get(),
        dbRefs.studentAdmissionRef.where('running_year', isEqualTo: year).get(),
        dbRefs.teachingAssignmentRef.where('running_year', isEqualTo: year).get(),
      ]);

      // 1. Classrooms
      final classList = (results[0] as List<ClassroomModel>)..sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      classrooms.assignAll(classList);
      _classroomMap.clear();
      for (var c in classList) {
        final cid = c.id ?? '';
        if (cid.isNotEmpty) _classroomMap[cid] = c;
      }

      // 2. Subjects
      final subjSnap = results[1] as QuerySnapshot;
      final subjList = subjSnap.docs.map((d) => SubjectModel.fromFirestore(d)).toList()..sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      subjects.assignAll(subjList);
      _subjectMap.clear();
      for (var s in subjList) {
        final sid = s.id ?? '';
        if (sid.isNotEmpty) _subjectMap[sid] = s;
      }

      // 3. Teachers
      final teacherSnap = results[2] as QuerySnapshot;
      final teacherList = teacherSnap.docs.map((d) => UserModel.fromFirestore(d)).toList()..sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      teachers.assignAll(teacherList);
      _teacherMap.clear();
      for (var t in teacherList) {
        final tid = t.id ?? '';
        if (tid.isNotEmpty) _teacherMap[tid] = t;
      }

      // 4. Students
      final studentSnap = results[3] as QuerySnapshot;
      _studentMap.clear();
      for (var doc in studentSnap.docs) {
        final st = UserModel.fromFirestore(doc);
        final stId = st.id ?? '';
        if (stId.isNotEmpty) _studentMap[stId] = st;
      }

      // 5. Student Admissions (Mapping Siswa <-> Kelas)
      final admSnap = results[4] as QuerySnapshot;
      _studentToClassroomId.clear();
      _classroomStudentsMap.clear();
      for (var doc in admSnap.docs) {
        final adm = StudentAdmissionModel.fromFirestore(doc);
        final uid = adm.userId ?? '';
        final cid = adm.classroomId ?? '';
        if (uid.isNotEmpty && cid.isNotEmpty) {
          _studentToClassroomId[uid] = cid;
          _classroomStudentsMap.putIfAbsent(cid, () => <String>{}).add(uid);
        }
      }

      // 6. Teaching Assignments
      final taSnap = results[5] as QuerySnapshot;
      _teachingAssignments = taSnap.docs.map((d) => TeachingAssignmentModel.fromFirestore(d)).toList();

      // 7. Fetch Student Marks untuk Running Year
      await _fetchStudentMarksFromFirestore();
      _recalculateAggregations();
    } catch (e) {
      debugPrint('Error initializing StudentMarksOverallReportController: $e');
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> fetchMarksAndRecalculate() async {
    isLoading.value = true;
    try {
      await _fetchStudentMarksFromFirestore();
      _recalculateAggregations();
    } catch (e) {
      debugPrint('Error fetching marks data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchStudentMarksFromFirestore() async {
    Query query = dbRefs.studentMarksRef.where('running_year', isEqualTo: runningYear);

    final range = selectedDateRange.value;
    if (range != null) {
      query = query.where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(range.start)).where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(range.end));
    }

    final snap = await query.get();
    _allMarks = snap.docs.map((d) => StudentMarksModel.fromFirestore(d)).toList();
    // Urutkan kronologis dari terlama ke terbaru agar grafik tren akurat
    _allMarks.sort((a, b) {
      final da = a.dateTime?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      final db = b.dateTime?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      return da.compareTo(db);
    });
  }

  // ===========================================================================
  // 🔹 CORE ANALYTICS & MULTI-PERSPECTIVE AGGREGATION (O(1) INDEXED)
  // ===========================================================================
  void _recalculateAggregations() {
    final classFilter = selectedClassroomId.value;
    final subjFilter = selectedSubjectId.value;
    final teacherFilter = selectedTeacherId.value;

    // 1. Petakan (classroomId_subjectId) -> teacherId fallback dari TeachingAssignment
    final Map<String, String> classSubjTeacherFallback = {};
    for (var ta in _teachingAssignments) {
      final cid = ta.classroomId ?? '';
      final sid = ta.subjectId ?? '';
      final tid = ta.teacherId ?? '';
      if (cid.isNotEmpty && sid.isNotEmpty && tid.isNotEmpty) {
        classSubjTeacherFallback['${cid}_$sid'] = tid;
      }
    }

    // 2. Filter daftar StudentMarks sesuai filter aktif
    final List<StudentMarksModel> filteredMarks = [];
    final Set<String> activeTeacherIds = {};
    final Set<String> activeSubjectIds = {};

    for (var mark in _allMarks) {
      final cid = mark.classroomId ?? '';
      final sid = mark.subjectId ?? '';
      String tid = mark.teacherId ?? '';
      if (tid.isEmpty) {
        tid = classSubjTeacherFallback['${cid}_$sid'] ?? '';
      }

      if (classFilter != 'all' && cid != classFilter) continue;
      if (subjFilter != 'all' && sid != subjFilter) continue;
      if (teacherFilter != 'all' && tid != teacherFilter) continue;

      filteredMarks.add(mark);
      if (tid.isNotEmpty) activeTeacherIds.add(tid);
      if (sid.isNotEmpty) activeSubjectIds.add(sid);
    }

    totalAssessmentSessions.value = filteredMarks.length;
    activeGradingTeachersCount.value = activeTeacherIds.length;
    activeGradedSubjectsCount.value = activeSubjectIds.length;

    // 3. Siapkan struktur agregasi Siswa, Guru-Mapel, dan Kelas
    final Map<String, StudentOverallMarkSummary> studentSummaryMap = {};

    // Inisialisasi siswa yang terdaftar di kelas yang relevan
    _studentToClassroomId.forEach((studentId, cid) {
      if (classFilter != 'all' && cid != classFilter) return;
      final stUser = _studentMap[studentId];
      if (stUser == null) return;

      final cName = _classroomMap[cid]?.name ?? 'Kelas';
      studentSummaryMap[studentId] = StudentOverallMarkSummary(
        studentId: studentId,
        studentName: stUser.name ?? 'Siswa',
        studentImage: stUser.image ?? '',
        regId: stUser.regId ?? '-',
        classroomId: cid,
        classroomName: cName,
      );
    });

    // Akumulator nilai per (studentId -> subjectId)
    final Map<String, Map<String, List<MarkAssessmentDetailItem>>> studentSubjectItems = {};

    // Akumulator evaluasi per (teacherId_subjectId_classroomId)
    final Map<String, TeacherSubjectGradingSummary> teacherSummaryMap = {};

    // Inisialisasi TeacherSubjectGradingSummary dari TeachingAssignments agar guru yang belum input nilai tetap terlihat (0 sesi)
    for (var ta in _teachingAssignments) {
      final cid = ta.classroomId ?? '';
      final sid = ta.subjectId ?? '';
      final tid = ta.teacherId ?? '';
      if (cid.isEmpty || sid.isEmpty || tid.isEmpty) continue;
      if (classFilter != 'all' && cid != classFilter) continue;
      if (subjFilter != 'all' && sid != subjFilter) continue;
      if (teacherFilter != 'all' && tid != teacherFilter) continue;

      final key = '${tid}_${sid}_$cid';
      final tUser = _teacherMap[tid];
      final sModel = _subjectMap[sid];
      final cModel = _classroomMap[cid];
      final classStudentSet = _classroomStudentsMap[cid] ?? const <String>{};

      teacherSummaryMap[key] = TeacherSubjectGradingSummary(
        key: key,
        teacherId: tid,
        teacherName: tUser?.name ?? 'Guru',
        teacherImage: tUser?.image ?? '',
        subjectId: sid,
        subjectName: sModel?.name ?? 'Mata Pelajaran',
        classroomId: cid,
        classroomName: cModel?.name ?? 'Kelas',
      )..totalStudentsInClass = classStudentSet.length;
    }

    // 4. Loop utama melalui seluruh dokumen StudentMarks yang lolos filter
    for (var mark in filteredMarks) {
      final markId = mark.id ?? '';
      final cid = mark.classroomId ?? '';
      final sid = mark.subjectId ?? '';
      String tid = mark.teacherId ?? '';
      if (tid.isEmpty) {
        tid = classSubjTeacherFallback['${cid}_$sid'] ?? '';
      }

      final String cName = _classroomMap[cid]?.name ?? 'Kelas';
      final String sName = _subjectMap[sid]?.name ?? 'Mata Pelajaran';
      final String tName = _teacherMap[tid]?.name ?? 'Guru Pengampu';
      final String markTitle = (mark.title ?? '').trim().isNotEmpty ? mark.title! : 'Penilaian';
      final String markTypeLabel = (StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toUpperCase();
      final double maxScore = mark.maxScore > 0 ? mark.maxScore : 100.0;
      final double weight = mark.weight > 0 ? mark.weight : 10.0;
      final DateTime? markDate = mark.dateTime?.toDate();

      final classStudentSet = _classroomStudentsMap[cid] ?? const <String>{};
      final int classSize = classStudentSet.length;

      // Pastikan entri TeacherSubjectGradingSummary tersedia
      final String tsKey = '${tid}_${sid}_$cid';
      final tSummary = teacherSummaryMap.putIfAbsent(tsKey, () {
        final tUser = _teacherMap[tid];
        return TeacherSubjectGradingSummary(
          key: tsKey,
          teacherId: tid,
          teacherName: tName,
          teacherImage: tUser?.image ?? '',
          subjectId: sid,
          subjectName: sName,
          classroomId: cid,
          classroomName: cName,
        )..totalStudentsInClass = classSize;
      });

      tSummary.totalSessionsCreated++;

      // Hitung statistik sesi ini & distribusikan ke masing-masing siswa
      int sessionGradedCount = 0;
      double sessionSumPercent = 0.0;
      double sessionHigh = 0.0;
      double sessionLow = 100.0;

      final Map<String, dynamic> rawMarksData = mark.marksData ?? const {};
      rawMarksData.forEach((studentId, rawEntry) {
        if (rawEntry is! Map) return;
        final rawScore = rawEntry['score'];
        if (rawScore == null || rawScore is! num) return;

        final double scoreVal = rawScore.toDouble();
        final double normPercent = ((scoreVal / maxScore) * 100.0).clamp(0.0, 100.0);
        final String noteStr = (rawEntry['note'] ?? '').toString().trim();

        sessionGradedCount++;
        sessionSumPercent += normPercent;
        if (normPercent > sessionHigh) sessionHigh = normPercent;
        if (normPercent < sessionLow) sessionLow = normPercent;

        // Pastikan siswa ada di studentSummaryMap
        final stSummary = studentSummaryMap.putIfAbsent(studentId, () {
          final stUser = _studentMap[studentId];
          return StudentOverallMarkSummary(
            studentId: studentId,
            studentName: stUser?.name ?? 'Siswa',
            studentImage: stUser?.image ?? '',
            regId: stUser?.regId ?? '-',
            classroomId: cid,
            classroomName: cName,
          );
        });

        final detailItem = MarkAssessmentDetailItem(
          markId: markId,
          title: markTitle,
          markTypeLabel: markTypeLabel,
          subjectId: sid,
          subjectName: sName,
          classroomId: cid,
          classroomName: cName,
          teacherId: tid,
          teacherName: tName,
          dateTime: markDate,
          score: scoreVal,
          maxScore: maxScore,
          weight: weight,
          normalizedPercent: normPercent,
          note: noteStr,
        );

        stSummary.assessmentDetails.add(detailItem);
        studentSubjectItems.putIfAbsent(studentId, () => {}).putIfAbsent(sid, () => []).add(detailItem);

        // Akumulasi distribusi nilai pada guru
        tSummary.totalStudentGradesEntered++;
        if (normPercent >= 85) {
          tSummary.excellentCount++;
        } else if (normPercent >= 75) {
          tSummary.goodCount++;
        } else if (normPercent >= 60) {
          tSummary.averageCount++;
        } else {
          tSummary.poorCount++;
        }
      });

      final double sessionAvg = sessionGradedCount > 0 ? sessionSumPercent / sessionGradedCount : 0.0;
      if (sessionGradedCount == 0) sessionLow = 0.0;

      if (sessionGradedCount > 0) {
        tSummary.sessionTrendPoints.add(sessionAvg);
      }

      tSummary.sessionDetails.add(
        MarkAssessmentDetailItem(
          markId: markId,
          title: markTitle,
          markTypeLabel: markTypeLabel,
          subjectId: sid,
          subjectName: sName,
          classroomId: cid,
          classroomName: cName,
          teacherId: tid,
          teacherName: tName,
          dateTime: markDate,
          maxScore: maxScore,
          weight: weight,
          gradedStudentCount: sessionGradedCount,
          totalClassStudents: classSize > 0 ? classSize : sessionGradedCount,
          sessionAveragePercent: sessionAvg,
          sessionHighestPercent: sessionHigh,
          sessionLowestPercent: sessionLow,
        ),
      );
    }

    // 5. Finalisasi ringkasan per Siswa
    int exc = 0, gd = 0, avg = 0, pr = 0;
    double sumAllStudentsAvg = 0.0;
    int gradedStudentsCounter = 0;

    final List<StudentOverallMarkSummary> finalizedStudents = [];

    studentSummaryMap.forEach((studentId, stSummary) {
      final subjMap = studentSubjectItems[studentId] ?? const {};
      stSummary.totalAssessmentsGraded = stSummary.assessmentDetails.length;
      stSummary.subjectsGradedCount = subjMap.length;

      if (stSummary.totalAssessmentsGraded > 0) {
        double sumSubjectAvgs = 0.0;
        double highestSubj = 0.0;
        double lowestSubj = 100.0;

        subjMap.forEach((sid, items) {
          double tWeighted = 0.0;
          double tWeight = 0.0;
          double sHigh = 0.0;
          double sLow = 100.0;

          for (var item in items) {
            final w = item.weight > 0 ? item.weight : 10.0;
            tWeighted += (item.normalizedPercent / 100.0) * w;
            tWeight += w;
            if (item.normalizedPercent > sHigh) sHigh = item.normalizedPercent;
            if (item.normalizedPercent < sLow) sLow = item.normalizedPercent;
          }

          final double subjAvg = tWeight > 0 ? (tWeighted / tWeight) * 100.0 : 0.0;
          sumSubjectAvgs += subjAvg;
          if (subjAvg > highestSubj) highestSubj = subjAvg;
          if (subjAvg < lowestSubj) lowestSubj = subjAvg;

          stSummary.subjectSummaries.add(
            StudentSubjectMarkSummary(
              subjectId: sid,
              subjectName: items.first.subjectName,
              teacherName: items.first.teacherName,
              assessmentsCount: items.length,
              totalWeightedScore: tWeighted,
              totalWeightAttempted: tWeight,
              averagePercent: subjAvg,
              highestPercent: sHigh,
              lowestPercent: sLow,
            ),
          );
        });

        stSummary.subjectSummaries.sort((a, b) => b.averagePercent.compareTo(a.averagePercent));

        stSummary.overallAveragePercent = stSummary.subjectsGradedCount > 0 ? sumSubjectAvgs / stSummary.subjectsGradedCount : 0.0;
        stSummary.highestScorePercent = highestSubj;
        stSummary.lowestScorePercent = lowestSubj;

        // Bangun kurva tren kumulatif siswa
        double runWeighted = 0.0;
        double runWeight = 0.0;
        for (var d in stSummary.assessmentDetails) {
          final w = d.weight > 0 ? d.weight : 10.0;
          runWeighted += (d.normalizedPercent / 100.0) * w;
          runWeight += w;
          stSummary.trendPoints.add((runWeighted / runWeight) * 100.0);
        }

        // Balik urutan detail penilaian agar yang terbaru muncul di paling atas pada modal
        stSummary.assessmentDetails.sort((a, b) {
          final da = a.dateTime ?? DateTime.fromMillisecondsSinceEpoch(0);
          final db = b.dateTime ?? DateTime.fromMillisecondsSinceEpoch(0);
          return db.compareTo(da);
        });

        gradedStudentsCounter++;
        sumAllStudentsAvg += stSummary.overallAveragePercent;

        if (stSummary.overallAveragePercent >= 85) {
          exc++;
        } else if (stSummary.overallAveragePercent >= 75) {
          gd++;
        } else if (stSummary.overallAveragePercent >= 60) {
          avg++;
        } else {
          pr++;
        }
      }

      // Jika sedang memfilter mapel atau guru spesifik, hanya tampilkan siswa yang punya nilai atau berada di kelas terkait
      if ((subjFilter != 'all' || teacherFilter != 'all') && stSummary.totalAssessmentsGraded == 0) {
        return;
      }

      finalizedStudents.add(stSummary);
    });

    // Urutkan siswa dari rata-rata tertinggi ke terendah
    finalizedStudents.sort((a, b) {
      if (a.totalAssessmentsGraded == 0 && b.totalAssessmentsGraded > 0) return 1;
      if (b.totalAssessmentsGraded == 0 && a.totalAssessmentsGraded > 0) return -1;
      final cmp = b.overallAveragePercent.compareTo(a.overallAveragePercent);
      if (cmp != 0) return cmp;
      return a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase());
    });

    allStudentSummaries.assignAll(finalizedStudents);

    // Update KPI global
    totalRegisteredStudents.value = finalizedStudents.length;
    totalGradedStudents.value = gradedStudentsCounter;
    overallSchoolAverage.value = gradedStudentsCounter > 0 ? sumAllStudentsAvg / gradedStudentsCounter : 0.0;
    countExcellent.value = exc;
    countGood.value = gd;
    countAverage.value = avg;
    countPoor.value = pr;
    overallPassRate.value = gradedStudentsCounter > 0 ? ((exc + gd + avg) / gradedStudentsCounter) * 100.0 : 0.0;

    // 6. Finalisasi Evaluasi Guru & Mapel (Tab 2)
    final List<TeacherSubjectGradingSummary> finalizedTeachers = [];
    for (var ts in teacherSummaryMap.values) {
      if (ts.sessionDetails.isNotEmpty) {
        double sumSessAvg = 0.0;
        double high = 0.0;
        double low = 100.0;
        int validSessions = 0;

        for (var sess in ts.sessionDetails) {
          if (sess.gradedStudentCount > 0) {
            validSessions++;
            sumSessAvg += sess.sessionAveragePercent;
            if (sess.sessionHighestPercent > high) high = sess.sessionHighestPercent;
            if (sess.sessionLowestPercent < low) low = sess.sessionLowestPercent;
          }
        }

        ts.classAveragePercent = validSessions > 0 ? sumSessAvg / validSessions : 0.0;
        ts.highestPercent = high;
        ts.lowestPercent = validSessions > 0 ? low : 0.0;

        final int expectedGrades = ts.totalStudentsInClass * ts.totalSessionsCreated;
        ts.gradingCoveragePercent = expectedGrades > 0 ? ((ts.totalStudentGradesEntered / expectedGrades) * 100.0).clamp(0.0, 100.0) : (ts.totalStudentGradesEntered > 0 ? 100.0 : 0.0);

        // Urutkan sesi terbaru di atas untuk modal
        ts.sessionDetails.sort((a, b) {
          final da = a.dateTime ?? DateTime.fromMillisecondsSinceEpoch(0);
          final db = b.dateTime ?? DateTime.fromMillisecondsSinceEpoch(0);
          return db.compareTo(da);
        });
      }
      finalizedTeachers.add(ts);
    }

    finalizedTeachers.sort((a, b) {
      final sessionCmp = b.totalSessionsCreated.compareTo(a.totalSessionsCreated);
      if (sessionCmp != 0) return sessionCmp;
      return b.classAveragePercent.compareTo(a.classAveragePercent);
    });
    allTeacherSummaries.assignAll(finalizedTeachers);

    // 7. Finalisasi Perbandingan Antar Kelas (Tab 3)
    final Map<String, ClassroomMarkComparisonSummary> classCompMap = {};
    for (var c in classrooms) {
      final cid = c.id ?? '';
      if (cid.isEmpty) continue;
      if (classFilter != 'all' && cid != classFilter) continue;

      final studentSet = _classroomStudentsMap[cid] ?? const <String>{};
      classCompMap[cid] = ClassroomMarkComparisonSummary(
        classroomId: cid,
        classroomName: c.name ?? 'Kelas',
        totalStudents: studentSet.length,
      );
    }

    // Hitung sesi, mapel, dan guru aktif per kelas
    final Map<String, Set<String>> classActiveSubj = {};
    final Map<String, Set<String>> classActiveTeach = {};
    for (var mark in filteredMarks) {
      final cid = mark.classroomId ?? '';
      final sid = mark.subjectId ?? '';
      String tid = mark.teacherId ?? '';
      if (tid.isEmpty) tid = classSubjTeacherFallback['${cid}_$sid'] ?? '';

      final cComp = classCompMap[cid];
      if (cComp != null) {
        cComp.totalAssessmentSessions++;
        if (sid.isNotEmpty) classActiveSubj.putIfAbsent(cid, () => <String>{}).add(sid);
        if (tid.isNotEmpty) classActiveTeach.putIfAbsent(cid, () => <String>{}).add(tid);
      }
    }

    // Masukkan siswa ke kelas masing-masing
    for (var st in finalizedStudents) {
      final cComp = classCompMap[st.classroomId];
      if (cComp == null) continue;
      cComp.studentRankings.add(st);
      if (st.totalAssessmentsGraded > 0) {
        cComp.gradedStudentsCount++;
        if (st.overallAveragePercent >= 85) {
          cComp.excellentStudents++;
        } else if (st.overallAveragePercent >= 75) {
          cComp.goodStudents++;
        } else if (st.overallAveragePercent >= 60) {
          cComp.averageStudents++;
        } else {
          cComp.poorStudents++;
        }
      }
    }

    final List<ClassroomMarkComparisonSummary> finalizedClassrooms = [];
    classCompMap.forEach((cid, cComp) {
      cComp.activeSubjectsCount = classActiveSubj[cid]?.length ?? 0;
      cComp.activeTeachersCount = classActiveTeach[cid]?.length ?? 0;

      final gradedList = cComp.studentRankings.where((s) => s.totalAssessmentsGraded > 0).toList();
      if (gradedList.isNotEmpty) {
        double sum = 0.0;
        double high = 0.0;
        double low = 100.0;
        for (var s in gradedList) {
          sum += s.overallAveragePercent;
          if (s.overallAveragePercent > high) high = s.overallAveragePercent;
          if (s.overallAveragePercent < low) low = s.overallAveragePercent;
        }
        cComp.classAveragePercent = sum / gradedList.length;
        cComp.highestStudentAvg = high;
        cComp.lowestStudentAvg = low;
        cComp.topStudentName = gradedList.first.studentName;
      }
      finalizedClassrooms.add(cComp);
    });

    finalizedClassrooms.sort((a, b) => b.classAveragePercent.compareTo(a.classAveragePercent));
    allClassroomSummaries.assignAll(finalizedClassrooms);

    // 8. Bangun Data Grafik & Terapkan Filter Pencarian/Tier
    _rebuildChartDataPoints();
    _applySearchAndTierFilters();
  }

  // ===========================================================================
  // 🔹 BUILD CHART DATA POINTS (PER KELAS / PER MAPEL / TREN BULANAN)
  // ===========================================================================
  void _rebuildChartDataPoints() {
    final List<MarksChartDataPoint> points = [];

    if (activeChartMode.value == 'classrooms') {
      for (var c in allClassroomSummaries) {
        if (c.totalAssessmentSessions == 0 && c.gradedStudentsCount == 0) continue;
        final String name = c.classroomName;
        final String shortName = name.length > 8 ? '${name.substring(0, 7)}…' : name;
        points.add(
          MarksChartDataPoint(
            id: c.classroomId,
            label: name,
            shortLabel: shortName,
            averagePercent: c.classAveragePercent,
            count: c.gradedStudentsCount,
            highestPercent: c.highestStudentAvg,
            lowestPercent: c.lowestStudentAvg,
          ),
        );
      }
    } else if (activeChartMode.value == 'subjects') {
      // Agregasi rata-rata per mata pelajaran dari seluruh siswa yang dinilai
      final Map<String, List<double>> subjScores = {};
      for (var st in allStudentSummaries) {
        for (var sm in st.subjectSummaries) {
          subjScores.putIfAbsent(sm.subjectId, () => []).add(sm.averagePercent);
        }
      }

      subjScores.forEach((sid, scores) {
        if (scores.isEmpty) return;
        double sum = 0.0;
        double high = 0.0;
        double low = 100.0;
        for (var val in scores) {
          sum += val;
          if (val > high) high = val;
          if (val < low) low = val;
        }
        final String name = _subjectMap[sid]?.name ?? 'Mapel';
        final String shortName = name.length > 8 ? '${name.substring(0, 7)}…' : name;
        points.add(
          MarksChartDataPoint(
            id: sid,
            label: name,
            shortLabel: shortName,
            averagePercent: sum / scores.length,
            count: scores.length,
            highestPercent: high,
            lowestPercent: low,
          ),
        );
      });
      points.sort((a, b) => b.averagePercent.compareTo(a.averagePercent));
    } else {
      // 'monthly': Tren rata-rata nilai per bulan
      final Map<String, List<double>> monthScores = {};
      final Map<String, DateTime> monthDates = {};

      for (var st in allStudentSummaries) {
        for (var d in st.assessmentDetails) {
          final dt = d.dateTime;
          if (dt == null) continue;
          final key = DateFormat('yyyy-MM').format(dt);
          monthDates.putIfAbsent(key, () => DateTime(dt.year, dt.month, 1));
          monthScores.putIfAbsent(key, () => []).add(d.normalizedPercent);
        }
      }

      final sortedKeys = monthScores.keys.toList()..sort();
      for (var key in sortedKeys) {
        final scores = monthScores[key]!;
        final dt = monthDates[key]!;
        double sum = 0.0;
        double high = 0.0;
        double low = 100.0;
        for (var s in scores) {
          sum += s;
          if (s > high) high = s;
          if (s < low) low = s;
        }
        points.add(
          MarksChartDataPoint(
            id: key,
            label: DateFormat('MMMM yyyy').format(dt),
            shortLabel: DateFormat('MMM yy').format(dt),
            averagePercent: sum / scores.length,
            count: scores.length,
            highestPercent: high,
            lowestPercent: low,
          ),
        );
      }
    }

    // Batasi maksimal 12 bar di grafik agar tetap proporsional dan rapi
    chartDataPoints.assignAll(points.take(12).toList());
  }

  void _applySearchAndTierFilters() {
    final q = searchQuery.value.trim().toLowerCase();
    final tier = selectedTierFilter.value;

    // 1. Filter Siswa
    filteredStudentSummaries.assignAll(
      allStudentSummaries.where((s) {
        if (tier != 'all' && s.performanceTier != tier) return false;
        if (q.isNotEmpty) {
          return s.studentName.toLowerCase().contains(q) || s.classroomName.toLowerCase().contains(q) || s.regId.toLowerCase().contains(q);
        }
        return true;
      }).toList(),
    );

    // 2. Filter Guru & Mapel
    filteredTeacherSummaries.assignAll(
      allTeacherSummaries.where((t) {
        if (tier != 'all') {
          if (tier == 'excellent' && t.classAveragePercent < 85) return false;
          if (tier == 'good' && (t.classAveragePercent < 75 || t.classAveragePercent >= 85)) return false;
          if (tier == 'average' && (t.classAveragePercent < 60 || t.classAveragePercent >= 75)) return false;
          if (tier == 'poor' && t.classAveragePercent >= 60) return false;
        }
        if (q.isNotEmpty) {
          return t.teacherName.toLowerCase().contains(q) || t.subjectName.toLowerCase().contains(q) || t.classroomName.toLowerCase().contains(q);
        }
        return true;
      }).toList(),
    );

    // 3. Filter Kelas
    filteredClassroomSummaries.assignAll(
      allClassroomSummaries.where((c) {
        if (q.isNotEmpty) {
          return c.classroomName.toLowerCase().contains(q) || c.topStudentName.toLowerCase().contains(q);
        }
        return true;
      }).toList(),
    );

    _resetPagination();
  }

  // ===========================================================================
  // 🔹 MULTI-SHEET EXCEL EXPORT
  // ===========================================================================
  Future<void> exportToExcel(BuildContext context) async {
    if (isExporting.value) return;
    if (allStudentSummaries.isEmpty && allTeacherSummaries.isEmpty) {
      AppSnackbar.error(context, 'Tidak ada data nilai untuk diekspor.');
      return;
    }

    isExporting.value = true;
    try {
      final excel = excel_package.Excel.createExcel();
      final String defaultSheet = excel.getDefaultSheet()!;

      // Sheet 1: Ringkasan Nilai Siswa
      excel.rename(defaultSheet, 'Ringkasan Nilai Siswa');
      final sheetStudents = excel['Ringkasan Nilai Siswa'];

      final headerStyle = excel_package.CellStyle(
        bold: true,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#E8EEF5'),
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );

      final studentHeaders = [
        'No',
        'Nama Siswa',
        'NIS / Reg ID',
        'Kelas',
        'Jumlah Mapel Dinilai',
        'Total Sesi Penilaian',
        'Rata-rata Nilai (%)',
        'Predikat',
        'Nilai Tertinggi (%)',
        'Nilai Terendah (%)',
      ];

      for (int c = 0; c < studentHeaders.length; c++) {
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0))
          ..value = excel_package.TextCellValue(studentHeaders[c])
          ..cellStyle = headerStyle;
      }

      for (int i = 0; i < filteredStudentSummaries.length; i++) {
        final s = filteredStudentSummaries[i];
        final row = i + 1;
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = excel_package.IntCellValue(i + 1);
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = excel_package.TextCellValue(s.studentName);
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = excel_package.TextCellValue(s.regId);
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = excel_package.TextCellValue(s.classroomName);
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value = excel_package.IntCellValue(s.subjectsGradedCount);
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value = excel_package.IntCellValue(s.totalAssessmentsGraded);
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: row)).value = excel_package.DoubleCellValue(double.parse(s.overallAveragePercent.toStringAsFixed(1)));
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: row)).value = excel_package.TextCellValue(s.gradeLetter);
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: row)).value = excel_package.DoubleCellValue(double.parse(s.highestScorePercent.toStringAsFixed(1)));
        sheetStudents.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: row)).value = excel_package.DoubleCellValue(double.parse(s.lowestScorePercent.toStringAsFixed(1)));
      }

      // Sheet 2: Evaluasi Penilaian Guru & Mapel
      final sheetTeachers = excel['Evaluasi Guru & Mapel'];
      final teacherHeaders = [
        'No',
        'Nama Guru',
        'Mata Pelajaran',
        'Kelas',
        'Total Sesi Penilaian',
        'Total Nilai Diinput',
        'Cakupan Penilaian (%)',
        'Rata-rata Kelas (%)',
        'Tertinggi (%)',
        'Terendah (%)',
      ];

      for (int c = 0; c < teacherHeaders.length; c++) {
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0))
          ..value = excel_package.TextCellValue(teacherHeaders[c])
          ..cellStyle = headerStyle;
      }

      for (int i = 0; i < filteredTeacherSummaries.length; i++) {
        final t = filteredTeacherSummaries[i];
        final row = i + 1;
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = excel_package.IntCellValue(i + 1);
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = excel_package.TextCellValue(t.teacherName);
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = excel_package.TextCellValue(t.subjectName);
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = excel_package.TextCellValue(t.classroomName);
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value = excel_package.IntCellValue(t.totalSessionsCreated);
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value = excel_package.IntCellValue(t.totalStudentGradesEntered);
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: row)).value = excel_package.DoubleCellValue(double.parse(t.gradingCoveragePercent.toStringAsFixed(1)));
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: row)).value = excel_package.DoubleCellValue(double.parse(t.classAveragePercent.toStringAsFixed(1)));
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: row)).value = excel_package.DoubleCellValue(double.parse(t.highestPercent.toStringAsFixed(1)));
        sheetTeachers.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: row)).value = excel_package.DoubleCellValue(double.parse(t.lowestPercent.toStringAsFixed(1)));
      }

      // Sheet 3: Perbandingan Antar Kelas
      final sheetClasses = excel['Perbandingan Kelas'];
      final classHeaders = [
        'No',
        'Nama Kelas',
        'Total Siswa',
        'Siswa Dinilai',
        'Total Sesi Penilaian',
        'Mapel Aktif',
        'Rata-rata Kelas (%)',
        'Tingkat Ketuntasan (%)',
        'Siswa Terbaik',
      ];

      for (int c = 0; c < classHeaders.length; c++) {
        sheetClasses.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0))
          ..value = excel_package.TextCellValue(classHeaders[c])
          ..cellStyle = headerStyle;
      }

      for (int i = 0; i < filteredClassroomSummaries.length; i++) {
        final cl = filteredClassroomSummaries[i];
        final row = i + 1;
        sheetClasses.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = excel_package.IntCellValue(i + 1);
        sheetClasses.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = excel_package.TextCellValue(cl.classroomName);
        sheetClasses.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = excel_package.IntCellValue(cl.totalStudents);
        sheetClasses.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = excel_package.IntCellValue(cl.gradedStudentsCount);
        sheetClasses.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value = excel_package.IntCellValue(cl.totalAssessmentSessions);
        sheetClasses.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value = excel_package.IntCellValue(cl.activeSubjectsCount);
        sheetClasses.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: row)).value = excel_package.DoubleCellValue(double.parse(cl.classAveragePercent.toStringAsFixed(1)));
        sheetClasses.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: row)).value = excel_package.DoubleCellValue(double.parse(cl.passRatePercent.toStringAsFixed(1)));
        sheetClasses.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: row)).value = excel_package.TextCellValue(cl.topStudentName);
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        final String fileName = 'Laporan_Nilai_Siswa_Komprehensif_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}';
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
          AppSnackbar.success(context, 'Laporan nilai berhasil diekspor ke Excel.');
        }
      }
    } catch (e) {
      debugPrint('Error exporting overall marks report: $e');
      if (context.mounted) {
        AppSnackbar.error(context, 'Gagal mengekspor laporan: $e');
      }
    } finally {
      isExporting.value = false;
    }
  }
}
