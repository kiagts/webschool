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
import 'package:skulhub/models/classroom/classroom_journal_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class JournalReportChartPoint {
  final String label;
  final String fullLabel;
  final int journalCount;
  final int teacherPresentCount;
  final int studentPresent;
  final int studentSickPermit;
  final int studentAbsent;
  final int suspiciousCount;

  JournalReportChartPoint({
    required this.label,
    required this.fullLabel,
    required this.journalCount,
    required this.teacherPresentCount,
    required this.studentPresent,
    required this.studentSickPermit,
    required this.studentAbsent,
    this.suspiciousCount = 0,
  });

  int get totalStudentMarks => studentPresent + studentSickPermit + studentAbsent;

  double get studentAttendancePercentage {
    if (totalStudentMarks <= 0) return 0.0;
    return ((studentPresent / totalStudentMarks) * 100).clamp(0.0, 100.0);
  }

  double get teacherPresencePercentage {
    if (journalCount <= 0) return 0.0;
    return ((teacherPresentCount / journalCount) * 100).clamp(0.0, 100.0);
  }
}

class ClassroomJournalSummaryItem {
  final String classroomId;
  final String classroomName;
  int journalCount = 0;
  int totalSlots = 0;
  int teacherPresent = 0;
  int teacherLate = 0;
  int teacherSubstitute = 0;
  int teacherAssignmentOnly = 0;
  int teacherAbsent = 0;
  int studentPresent = 0;
  int studentSick = 0;
  int studentPermission = 0;
  int studentAbsent = 0;
  int suspiciousCount = 0;

  ClassroomJournalSummaryItem({
    required this.classroomId,
    required this.classroomName,
  });

  int get totalStudentRecords => studentPresent + studentSick + studentPermission + studentAbsent;

  double get studentAttendanceRate {
    if (totalStudentRecords <= 0) return 0.0;
    return ((studentPresent / totalStudentRecords) * 100).clamp(0.0, 100.0);
  }

  double get teacherPresenceRate {
    if (journalCount <= 0) return 0.0;
    return (((teacherPresent + teacherLate) / journalCount) * 100).clamp(0.0, 100.0);
  }
}

/// Rekapitulasi kinerja kehadiran guru berbasis Jam Pelajaran (JP) unik & anti-duplikasi edit siswa
class TeacherJournalSummaryItem {
  final String teacherKey;
  final String teacherName;
  final Set<String> subjects = {};
  final Set<String> classrooms = {};
  final List<ClassroomJournalModel> journals = [];

  int totalJournals = 0;
  int totalSlots = 0; // Total Jam Pelajaran (JP) unik
  int presentSlots = 0;
  int lateSlots = 0;
  int substituteSlots = 0;
  int assignmentOnlySlots = 0;
  int absentSlots = 0;

  int presentCount = 0;
  int lateCount = 0;
  int substituteCount = 0;
  int assignmentOnlyCount = 0;
  int absentCount = 0;
  int suspiciousCount = 0;
  int editHistoryCount = 0;

  TeacherJournalSummaryItem({
    required this.teacherKey,
    required this.teacherName,
  });

  int get attendedSlots => presentSlots + lateSlots;
  int get leaveOrSubstituteSlots => substituteSlots + assignmentOnlySlots;
  int get attendedCount => presentCount + lateCount;
  int get leaveOrSubstituteCount => substituteCount + assignmentOnlyCount;
  int get issueCount => lateSlots + substituteSlots + assignmentOnlySlots + absentSlots;

  double get presenceRate {
    if (totalSlots <= 0) return 0.0;
    return ((attendedSlots / totalSlots) * 100).clamp(0.0, 100.0);
  }

  double get onTimeRate {
    if (totalSlots <= 0) return 0.0;
    return ((presentSlots / totalSlots) * 100).clamp(0.0, 100.0);
  }

  double get diligenceScore {
    if (totalSlots <= 0 || presentSlots <= 0) return 0.0;
    final double base = onTimeRate + (presentSlots * 2.0);
    final double penalty = (absentSlots * 20.0) + (leaveOrSubstituteSlots * 6.0) + (lateSlots * 3.0);
    return (base - penalty).clamp(0.0, 250.0);
  }

  String get subjectsLabel => subjects.isEmpty ? '-' : subjects.take(2).join(', ');
  String get classroomsLabel => classrooms.isEmpty ? '-' : classrooms.take(3).join(', ');
}

/// Rincian perbedaan status per siswa: Guru Mapel vs Petugas Kelas (Jurnal) vs Gerbang
class JournalStudentDiscrepancy {
  final String studentId;
  final String studentName;
  final String teacherStatus; // 'present' | 'sick' | 'permission' | 'absent' | 'late' | 'none'
  final String journalStatus; // status dari petugas kelas di jurnal
  final String gateStatus; // status dari rekap gerbang institusi
  final bool hasTeacherVsJournalMismatch;
  final bool hasGateVsJournalMismatch;

  const JournalStudentDiscrepancy({
    required this.studentId,
    required this.studentName,
    required this.teacherStatus,
    required this.journalStatus,
    required this.gateStatus,
    required this.hasTeacherVsJournalMismatch,
    required this.hasGateVsJournalMismatch,
  });
}

/// Hasil pembanding audit lengkap untuk 1 jurnal kelas (layaknya institution_attendance_recap)
class JournalAuditComparisonResult {
  final String journalId;
  final bool hasTeacherAttendanceDoc;
  final String teacherJournalStatus;
  final String teacherGateStatus; // 'present' | 'late' | 'none'
  final String teacherGateTime; // mis. '07:12'
  final bool hasTeacherGateMismatch;
  final List<JournalStudentDiscrepancy> studentDiscrepancies;
  final List<String> suspiciousEditSummaries;

  const JournalAuditComparisonResult({
    required this.journalId,
    required this.hasTeacherAttendanceDoc,
    required this.teacherJournalStatus,
    required this.teacherGateStatus,
    required this.teacherGateTime,
    required this.hasTeacherGateMismatch,
    required this.studentDiscrepancies,
    required this.suspiciousEditSummaries,
  });

  int get teacherVsJournalCount => studentDiscrepancies.where((d) => d.hasTeacherVsJournalMismatch).length;
  int get gateVsJournalCount => studentDiscrepancies.where((d) => d.hasGateVsJournalMismatch).length;

  /// Hanya dianggap janggal bila benar-benar ada perbedaan data (Guru vs Petugas atau Gerbang vs Jurnal), bukan sekadar edit biasa
  bool get hasAnyAnomaly => studentDiscrepancies.isNotEmpty;

  List<String> get shortReasons {
    final List<String> out = [];
    if (teacherVsJournalCount > 0) {
      out.add('$teacherVsJournalCount siswa berbeda status antara input Guru Mapel dan Petugas Kelas.');
    }
    if (gateVsJournalCount > 0) {
      out.add('$gateVsJournalCount siswa dicatat Hadir di jurnal, tapi belum tap gerbang / tidak hadir di gerbang.');
    }
    return out;
  }
}

/// Rekapitulasi kehadiran per siswa dari seluruh jurnal kelas
class StudentJournalSummaryItem {
  final String studentId;
  String studentName;
  String classroomName;

  int totalSessions = 0;
  int presentCount = 0;
  int sickCount = 0;
  int permissionCount = 0;
  int absentCount = 0;

  StudentJournalSummaryItem({
    required this.studentId,
    required this.studentName,
    required this.classroomName,
  });

  int get sickAndPermitCount => sickCount + permissionCount;

  double get attendanceRate {
    if (totalSessions <= 0) return 0.0;
    return ((presentCount / totalSessions) * 100).clamp(0.0, 100.0);
  }

  double get diligenceScore {
    if (totalSessions <= 0 || presentCount <= 0) return 0.0;
    final double base = attendanceRate + (presentCount * 1.5);
    final double penalty = (absentCount * 20.0) + (sickAndPermitCount * 3.0);
    return (base - penalty).clamp(0.0, 200.0);
  }
}

class _JournalReportCacheEntry {
  final DateTime cachedAt;
  final List<ClassroomJournalModel> journals;

  _JournalReportCacheEntry({
    required this.cachedAt,
    required this.journals,
  });

  bool get isFresh => DateTime.now().difference(cachedAt).inMinutes < 2;
}

class _JournalReportMasterCache {
  final DateTime cachedAt;
  final List<ClassroomModel> classrooms;
  final List<SubjectModel> subjects;

  _JournalReportMasterCache({
    required this.cachedAt,
    required this.classrooms,
    required this.subjects,
  });

  bool get isFresh => DateTime.now().difference(cachedAt).inMinutes < 15;
}

class ClassroomJournalReportController extends GetxController {
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  // --- Session Caches (Hemat Read & Instan saat Buka Ulang) ---
  static final Map<String, _JournalReportCacheEntry> _journalsRangeCache = {};
  static _JournalReportMasterCache? _masterCache;
  static bool _missingClassDateIndex = false;
  static final Map<String, String> _studentNameCache = {};

  // --- Access Guard ---
  bool get canAccessReport => userController.canAccessReports;

  // --- UI & Filter State ---
  final isLoading = true.obs;
  final isExporting = false.obs;
  final isExportingPdf = false.obs;

  /// Default = 1 (Hari Ini saja agar super cepat & hemat Firestore reads)
  final selectedPresetDays = 1.obs;
  final selectedDateRange = Rxn<drp.DateRange>();

  final classrooms = <ClassroomModel>[].obs;
  final subjects = <SubjectModel>[].obs;
  final selectedClassroomId = 'all'.obs;
  final selectedSubjectId = 'all'.obs;

  /// Filter status: 'all' | 'teacher_present' | 'teacher_issue' | 'suspicious' | 'has_absent'
  final statusFilter = 'all'.obs;
  final searchQuery = ''.obs;

  /// 0 = Per Kelas (diurutkan A-Z), 1 = Tren Harian
  final chartViewMode = 0.obs;

  /// Pagination untuk tabel virtualisasi (SliverList)
  final currentPage = 0.obs;
  final pageSize = 20.obs;
  final showAllRows = false.obs;

  // --- Raw & Computed Data ---
  final Map<String, ClassroomModel> _classroomMap = {};
  final Map<String, SubjectModel> _subjectMap = {};
  List<ClassroomJournalModel> _fetchedJournals = [];

  final filteredJournals = <ClassroomJournalModel>[].obs;
  final classSummaries = <ClassroomJournalSummaryItem>[].obs;
  final classChartPoints = <JournalReportChartPoint>[].obs;
  final dailyTrendChartPoints = <JournalReportChartPoint>[].obs;

  // --- Complete Teacher Analytics & Rankings ---
  final teacherSummaries = <TeacherJournalSummaryItem>[].obs;
  final topDiligentTeachers = <TeacherJournalSummaryItem>[].obs;
  final topAbsentTeachers = <TeacherJournalSummaryItem>[].obs;
  final topLeaveOrSubstituteTeachers = <TeacherJournalSummaryItem>[].obs;

  // --- Complete Student Analytics & Rankings ---
  final studentSummaries = <StudentJournalSummaryItem>[].obs;
  final topDiligentStudents = <StudentJournalSummaryItem>[].obs;
  final topAbsentStudents = <StudentJournalSummaryItem>[].obs;
  final topSickPermitStudents = <StudentJournalSummaryItem>[].obs;

  // --- Global KPI Counters ---
  final kpiTotalJournals = 0.obs;
  final kpiActiveClassesCount = 0.obs;
  final kpiTotalClassesCount = 0.obs;
  final kpiTeacherPresentCount = 0.obs;
  final kpiTeacherLateCount = 0.obs;
  final kpiTeacherSubstituteCount = 0.obs;
  final kpiTeacherAssignmentCount = 0.obs;
  final kpiTeacherAbsentCount = 0.obs;
  final kpiTeacherPresenceRate = 0.0.obs;

  final kpiStudentPresent = 0.obs;
  final kpiStudentSick = 0.obs;
  final kpiStudentPermission = 0.obs;
  final kpiStudentAbsent = 0.obs;
  final kpiStudentAttendanceRate = 0.0.obs;
  final kpiSuspiciousCount = 0.obs;

  int _fetchGeneration = 0;

  String get runningYear => settingController.schoolSetting.value?.runningYear ?? '${DateTime.now().year}-${DateTime.now().year + 1}';

  String get selectedClassroomLabel {
    if (selectedClassroomId.value == 'all') return AppHelper.translate('all_classrooms');
    return _classroomMap[selectedClassroomId.value]?.name ?? classrooms.firstWhereOrNull((c) => c.id == selectedClassroomId.value)?.name ?? AppHelper.translate('all_classrooms');
  }

  String get selectedSubjectLabel {
    if (selectedSubjectId.value == 'all') return AppHelper.translate('all_subjects');
    return _subjectMap[selectedSubjectId.value]?.name ?? subjects.firstWhereOrNull((s) => s.id == selectedSubjectId.value)?.name ?? AppHelper.translate('all_subjects');
  }

  String get dateRangeLabel {
    final range = selectedDateRange.value;
    if (range == null) return DateFormat('dd MMM yyyy').format(DateTime.now());
    final startStr = DateFormat('dd MMM yyyy').format(range.start);
    final endStr = DateFormat('dd MMM yyyy').format(range.end);
    if (startStr == endStr) return startStr;
    return '$startStr - $endStr';
  }

  int get totalPages {
    if (filteredJournals.isEmpty || showAllRows.value) return 1;
    return (filteredJournals.length / pageSize.value).ceil().clamp(1, 99999);
  }

  List<ClassroomJournalModel> get visiblePageJournals {
    final list = filteredJournals;
    if (list.isEmpty) return const [];
    if (showAllRows.value) return list;
    final int size = pageSize.value;
    final int safePage = currentPage.value.clamp(0, totalPages - 1);
    final int startIdx = safePage * size;
    if (startIdx >= list.length) return const [];
    final int endIdx = (startIdx + size).clamp(0, list.length);
    return list.sublist(startIdx, endIdx);
  }

  /// Natural ascending comparator (misal: X-1, X-2, X-10 berurutan rapi)
  static int _compareNaturalAsc(String a, String b) {
    final reg = RegExp(r'(\d+|\D+)');
    final aParts = reg.allMatches(a.trim().toLowerCase()).map((m) => m.group(0)!).toList();
    final bParts = reg.allMatches(b.trim().toLowerCase()).map((m) => m.group(0)!).toList();
    final int len = math.min(aParts.length, bParts.length);
    for (int i = 0; i < len; i++) {
      final aNum = int.tryParse(aParts[i]);
      final bNum = int.tryParse(bParts[i]);
      int cmp;
      if (aNum != null && bNum != null) {
        cmp = aNum.compareTo(bNum);
      } else {
        cmp = aParts[i].compareTo(bParts[i]);
      }
      if (cmp != 0) return cmp;
    }
    return aParts.length.compareTo(bParts.length);
  }

  @override
  void onInit() {
    super.onInit();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    selectedPresetDays.value = 1;
    selectedDateRange.value = drp.DateRange(today, today);
    if (canAccessReport) {
      loadInitialReport();
    } else {
      isLoading.value = false;
    }
  }

  Future<void> loadInitialReport({bool forceRefresh = false}) async {
    if (!canAccessReport) {
      isLoading.value = false;
      return;
    }
    await Future.wait([
      _loadMasterDataIfNeeded(forceRefresh: forceRefresh),
      fetchReportData(forceRefresh: forceRefresh),
    ]);
  }

  Future<void> _loadMasterDataIfNeeded({bool forceRefresh = false}) async {
    if (!forceRefresh && _masterCache != null && _masterCache!.isFresh) {
      _applyMasterData(_masterCache!.classrooms, _masterCache!.subjects);
      return;
    }
    try {
      final results = await Future.wait<dynamic>([
        AcademyService.getClassroom(),
        AcademyService.getSubject(''),
      ]);
      final loadedClasses = (results[0] as List<ClassroomModel>)..sort((a, b) => _compareNaturalAsc(a.name ?? '', b.name ?? ''));
      final loadedSubjects = (results[1] as List<SubjectModel>)..sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      _masterCache = _JournalReportMasterCache(
        cachedAt: DateTime.now(),
        classrooms: loadedClasses,
        subjects: loadedSubjects,
      );
      _applyMasterData(loadedClasses, loadedSubjects);
    } catch (e) {
      debugPrint('Error loading journal report master data: $e');
    }
  }

  void _applyMasterData(List<ClassroomModel> clsList, List<SubjectModel> subjList) {
    classrooms.assignAll(clsList);
    subjects.assignAll(subjList);
    _classroomMap
      ..clear()
      ..addEntries(clsList.where((c) => c.id != null).map((c) => MapEntry(c.id!, c)));
    _subjectMap
      ..clear()
      ..addEntries(subjList.where((s) => s.id != null).map((s) => MapEntry(s.id!, s)));
    kpiTotalClassesCount.value = clsList.length;
  }

  List<String> _buildDateStringsForRange(DateTime start, DateTime end) {
    final DateTime s = DateTime(start.year, start.month, start.day);
    final DateTime e = DateTime(end.year, end.month, end.day);
    final List<String> result = [];
    DateTime cursor = s;
    int guard = 0;
    while (!cursor.isAfter(e) && guard < 180) {
      result.add(DateFormat('dd-MM-yyyy').format(cursor));
      cursor = cursor.add(const Duration(days: 1));
      guard++;
    }
    return result;
  }

  Future<List<ClassroomJournalModel>> _queryJournalsForDateStrings(
      List<String> dateStrings, {
        String? classIdFilter,
      }) async {
    if (dateStrings.isEmpty) return const [];
    final CollectionReference col = dbRefs.classroomJournalRef;

    if (dateStrings.length == 1 && classIdFilter != null && classIdFilter != 'all') {
      if (!_missingClassDateIndex) {
        try {
          final snap = await col.where('classroom_id', isEqualTo: classIdFilter).where('date_str', isEqualTo: dateStrings.first).get();
          return snap.docs.map((d) => ClassroomJournalModel.fromFirestore(d)).where((j) => !j.isDeleted).toList();
        } catch (_) {
          _missingClassDateIndex = true;
        }
      }
      final snap = await col.where('date_str', isEqualTo: dateStrings.first).get();
      return snap.docs.map((d) => ClassroomJournalModel.fromFirestore(d)).where((j) => !j.isDeleted && j.classroomId == classIdFilter).toList();
    }

    if (dateStrings.length == 1) {
      final snap = await col.where('date_str', isEqualTo: dateStrings.first).get();
      return snap.docs.map((d) => ClassroomJournalModel.fromFirestore(d)).where((j) => !j.isDeleted).toList();
    }

    final List<Future<QuerySnapshot>> chunkFutures = [];
    for (int i = 0; i < dateStrings.length; i += 30) {
      final end = (i + 30).clamp(0, dateStrings.length);
      final chunk = dateStrings.sublist(i, end);
      chunkFutures.add(col.where('date_str', whereIn: chunk).get());
    }

    final snapshots = await Future.wait(chunkFutures);
    final List<ClassroomJournalModel> all = [];
    for (final snap in snapshots) {
      for (final doc in snap.docs) {
        final model = ClassroomJournalModel.fromFirestore(doc);
        if (!model.isDeleted) {
          all.add(model);
        }
      }
    }
    return all;
  }

  Future<void> fetchReportData({bool forceRefresh = false}) async {
    if (!canAccessReport) {
      isLoading.value = false;
      return;
    }

    final int generation = ++_fetchGeneration;
    final range = selectedDateRange.value;
    final now = DateTime.now();
    final DateTime start = range?.start ?? DateTime(now.year, now.month, now.day);
    final DateTime end = range?.end ?? DateTime(now.year, now.month, now.day);
    final List<String> dateStrings = _buildDateStringsForRange(start, end);
    final String cacheKey = '${dateStrings.first}_${dateStrings.last}_${selectedClassroomId.value == "all" || dateStrings.length > 1 ? "all" : selectedClassroomId.value}';

    if (!forceRefresh) {
      final cached = _journalsRangeCache[cacheKey];
      if (cached != null && cached.isFresh) {
        _fetchedJournals = cached.journals;
        _recomputeAnalytics();
        isLoading.value = false;
        return;
      }
    }

    isLoading.value = true;
    try {
      final fetched = await _queryJournalsForDateStrings(
        dateStrings,
        classIdFilter: dateStrings.length == 1 ? selectedClassroomId.value : null,
      );
      if (generation != _fetchGeneration) return;

      fetched.sort((a, b) {
        final cmpDate = b.dateTime.compareTo(a.dateTime);
        if (cmpDate != 0) return cmpDate;
        final cmpClass = _compareNaturalAsc(a.classroomName, b.classroomName);
        if (cmpClass != 0) return cmpClass;
        final aSlot = a.slotNumbers.isNotEmpty ? (a.slotNumbers.toList()..sort()).first : 999;
        final bSlot = b.slotNumbers.isNotEmpty ? (b.slotNumbers.toList()..sort()).first : 999;
        return aSlot.compareTo(bSlot);
      });

      _fetchedJournals = fetched;
      _journalsRangeCache[cacheKey] = _JournalReportCacheEntry(
        cachedAt: DateTime.now(),
        journals: fetched,
      );
      _recomputeAnalytics();
    } catch (e) {
      debugPrint('Error fetching classroom journal report: $e');
    } finally {
      if (generation == _fetchGeneration) {
        isLoading.value = false;
      }
    }
  }

  // --- Filter Actions ---
  void applyDatePreset(int days) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    selectedPresetDays.value = days;
    final start = days <= 1 ? today : today.subtract(Duration(days: days - 1));
    selectedDateRange.value = drp.DateRange(start, today);
    currentPage.value = 0;
    fetchReportData();
  }

  void applyCustomDateRange(drp.DateRange range) {
    selectedPresetDays.value = 0;
    selectedDateRange.value = drp.DateRange(
      DateTime(range.start.year, range.start.month, range.start.day),
      DateTime(range.end.year, range.end.month, range.end.day),
    );
    currentPage.value = 0;
    fetchReportData();
  }

  void setClassroomFilter(String classId) {
    if (selectedClassroomId.value == classId) return;
    final prev = selectedClassroomId.value;
    selectedClassroomId.value = classId;
    currentPage.value = 0;
    if (selectedPresetDays.value == 1 && prev != 'all') {
      fetchReportData();
    } else {
      _recomputeAnalytics();
    }
  }

  void setSubjectFilter(String subjectId) {
    if (selectedSubjectId.value == subjectId) return;
    selectedSubjectId.value = subjectId;
    currentPage.value = 0;
    _recomputeAnalytics();
  }

  void setStatusFilter(String filter) {
    if (statusFilter.value == filter) return;
    statusFilter.value = filter;
    currentPage.value = 0;
    _applyTableFiltersOnly();
  }

  void setSearchQuery(String query) {
    if (searchQuery.value == query) return;
    searchQuery.value = query;
    currentPage.value = 0;
    _applyTableFiltersOnly();
  }

  void setPage(int page) {
    currentPage.value = page.clamp(0, totalPages - 1);
  }

  void toggleShowAllRows() {
    showAllRows.value = !showAllRows.value;
    currentPage.value = 0;
  }

  // --- Analytics Computation (100% In-Memory, < 2ms) ---
  /// Daftar jurnal yang terverifikasi memiliki beda data nyata atau Guru Alpa (bukan sekadar edit biasa)
  List<ClassroomJournalModel> get suspiciousAndIssueJournals => _scopeFilteredJournals
      .where((j) =>
  j.teacherPresenceStatus.trim().toLowerCase() == 'absent' ||
      (_auditCompCache[j.id]?.hasAnyAnomaly == true))
      .toList();

  /// Verifikasi nyata seluruh jurnal pada periode aktif (hemat read karena data per tanggal di-cache)
  Future<List<ClassroomJournalModel>> loadVerifiedAuditJournals() async {
    final scoped = _scopeFilteredJournals;
    if (scoped.isEmpty) {
      kpiSuspiciousCount.value = 0;
      return const [];
    }
    final results = await Future.wait(scoped.map((j) => loadAuditComparisonForJournal(j)));
    final List<ClassroomJournalModel> verified = [];
    int realMismatchCount = 0;
    for (int i = 0; i < scoped.length; i++) {
      final j = scoped[i];
      final comp = results[i];
      if (comp.hasAnyAnomaly) realMismatchCount++;
      if (comp.hasAnyAnomaly || j.teacherPresenceStatus.trim().toLowerCase() == 'absent') {
        verified.add(j);
      }
    }
    kpiSuspiciousCount.value = realMismatchCount;
    return verified;
  }

  // --- Cache Pembanding Audit (Guru Mapel vs Petugas Kelas vs Tap Gerbang) ---
  final Map<String, JournalAuditComparisonResult> _auditCompCache = {};
  final Map<String, List<SubjectAttendanceModel>> _daySubjectAttCache = {};
  final Map<String, InstitutionAttendanceRecapModel?> _classGateRecapCache = {};
  final Map<String, Map<String, Map<String, dynamic>>> _dayGateRecordsCache = {};

  String formatShortStatusLabel(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'present':
        return 'Hadir';
      case 'late':
        return 'Telat';
      case 'early':
        return 'Pulang Cepat';
      case 'late_and_early':
        return 'Telat & Cepat';
      case 'sick':
        return 'Sakit';
      case 'permission':
      case 'excused':
        return 'Izin';
      case 'absent':
      case 'alpha':
        return 'Alpa';
      default:
        return 'Belum Diisi';
    }
  }

  String _normStudentStatus(String? raw) {
    final s = (raw ?? '').trim().toLowerCase();
    if (s == 'present' || s == 'hadir' || s == 'early' || s == 'pulang_cepat') return 'present';
    if (s == 'late' || s == 'terlambat' || s == 'late_and_early') return 'late';
    if (s == 'sick' || s == 'sakit') return 'sick';
    if (s == 'permission' || s == 'excused' || s == 'izin') return 'permission';
    if (s == 'absent' || s == 'alpha' || s == 'alpa' || s == 'absent_from_school') return 'absent';
    return 'none';
  }

  bool _isGateCheckedInRecord(Map<String, dynamic>? data) {
    if (data == null) return false;
    final ci = data['check_in'];
    if (ci is Map && (ci['time'] != null || ci['timestamp'] != null)) return true;
    if (data['check_in_time'] != null || data['timestamp'] != null || data['in_time'] != null) return true;
    final st = (data['final_status'] ?? data['status'] ?? '').toString().trim().toLowerCase();
    return st == 'present' || st == 'late' || st == 'early' || st == 'late_and_early' || st == 'in' || st == 'hadir';
  }

  /// Ringkasan singkat kejanggalan untuk ditampilkan langsung pada kartu daftar audit
  String quickAuditReasonForJournal(ClassroomJournalModel j) {
    final cached = _auditCompCache[j.id];
    if (cached != null && cached.shortReasons.isNotEmpty) {
      return cached.shortReasons.join(' • ');
    }
    if (j.teacherPresenceStatus.trim().toLowerCase() == 'absent') {
      return 'Guru tercatat tidak hadir tanpa keterangan';
    }
    return '';
  }

  /// Muat pembanding lengkap (Guru Mapel vs Petugas Kelas vs Tap Gerbang) dengan caching hemat read
  Future<JournalAuditComparisonResult> loadAuditComparisonForJournal(ClassroomJournalModel j) async {
    final cached = _auditCompCache[j.id];
    if (cached != null) return cached;

    final DateTime day = j.dateTime.toDate();
    final DateTime startOfDay = DateTime(day.year, day.month, day.day);
    final DateTime endOfDay = startOfDay.add(const Duration(days: 1));
    final String dateStr = j.dateStr.isNotEmpty ? j.dateStr : DateFormat('dd-MM-yyyy').format(startOfDay);

    // 1. Ambil SubjectAttendance (input Guru Mapel) untuk tanggal tersebut (cached per tanggal)
    if (!_daySubjectAttCache.containsKey(dateStr)) {
      try {
        final snap = await dbRefs.subjectAttendanceRef
            .where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
            .where('date_time', isLessThan: Timestamp.fromDate(endOfDay))
            .get();
        _daySubjectAttCache[dateStr] = snap.docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();
      } catch (_) {
        _daySubjectAttCache[dateStr] = [];
      }
    }

    // 2. Ambil Sumber Utama Tap Gerbang Harian (`daily_attendance/{dd-MM-yyyy}/records`) + Rekap (`institution_attendance_recaps`)
    final recapKey = '${dateStr}_${j.classroomId}';
    final futures = <Future<void>>[];
    if (!_dayGateRecordsCache.containsKey(dateStr)) {
      futures.add(() async {
        try {
          final snap = await dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).get();
          final Map<String, Map<String, dynamic>> recMap = {};
          for (final d in snap.docs) {
            final data = d.data() as Map<String, dynamic>? ?? {};
            final uid = (data['user_id'] ?? data['student_id'] ?? d.id).toString().trim();
            recMap[d.id.trim()] = data;
            if (uid.isNotEmpty) recMap[uid] = data;
            final nm = (data['user_name'] ?? data['student_name'] ?? data['name'] ?? '').toString().trim();
            if (nm.isNotEmpty) {
              _studentNameCache[d.id.trim()] = nm;
              if (uid.isNotEmpty) _studentNameCache[uid] = nm;
            }
          }
          _dayGateRecordsCache[dateStr] = recMap;
        } catch (_) {
          _dayGateRecordsCache[dateStr] = {};
        }
      }());
    }
    if (!_classGateRecapCache.containsKey(recapKey) && j.classroomId.isNotEmpty) {
      futures.add(() async {
        try {
          final doc = await dbRefs.institutionAttendanceRecapRef.doc(recapKey).get();
          _classGateRecapCache[recapKey] = doc.exists ? InstitutionAttendanceRecapModel.fromFirestore(doc) : null;
        } catch (_) {
          _classGateRecapCache[recapKey] = null;
        }
      }());
    }
    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }

    // Guru tidak menggunakan tap gerbang (hanya siswa yang tercatat di tap gerbang)
    const String tGateStatus = 'none';
    const String tGateTime = '';

    // 4. Ekstrak status siswa dari Absensi Guru Mapel untuk kelas & jam pelajaran yang cocok
    final Set<int> jSlots = j.slotNumbers.toSet();
    final List<SubjectAttendanceModel> matchingTeacherAtts = (_daySubjectAttCache[dateStr] ?? []).where((att) {
      if (att.classroomId != j.classroomId) return false;
      if (jSlots.isEmpty) return true;
      final attSlots = att.slotNumbers?.toSet() ?? <int>{};
      if (attSlots.isEmpty) return true;
      return attSlots.intersection(jSlots).isNotEmpty;
    }).toList();

    final Map<String, String> teacherStudentStatus = {};
    for (final att in matchingTeacherAtts) {
      final rawMap = att.attendanceData;
      if (rawMap == null) continue;
      rawMap.forEach((sid, val) {
        if (val is Map) {
          teacherStudentStatus[sid.trim()] = _normStudentStatus(val['status']?.toString());
        } else {
          teacherStudentStatus[sid.trim()] = _normStudentStatus(val?.toString());
        }
      });
    }

    // 5. Gabungkan status Gerbang Siswa secara KREDIBEL:
    //    Prioritas 1: Live Tap Gerbang (`daily_attendance/{dateStr}/records`)
    //    Prioritas 2: Rekap Harian (`institution_attendance_recaps`, termasuk cek `checkIn.time != null`!)
    final dayGateRecs = _dayGateRecordsCache[dateStr] ?? const {};
    final recap = _classGateRecapCache[recapKey];
    final bool hasGateSystemData = dayGateRecs.isNotEmpty || recap != null;

    final Map<String, String> gateStudentStatus = {};
    final Map<String, bool> gateHasCheckIn = {};

    if (recap != null) {
      recap.attendanceData.forEach((sid, detail) {
        final cleanSid = sid.trim();
        if (detail.name.trim().isNotEmpty) {
          _studentNameCache[cleanSid] = detail.name.trim();
        }
        final norm = _normStudentStatus(detail.finalStatus);
        final bool tapped = detail.checkIn.time != null || norm == 'present' || norm == 'late';
        gateHasCheckIn[cleanSid] = tapped;
        gateStudentStatus[cleanSid] = tapped ? (norm == 'late' ? 'late' : 'present') : norm;
      });
    }

    dayGateRecs.forEach((sid, data) {
      final cleanSid = sid.trim();
      if (_isGateCheckedInRecord(data)) {
        gateHasCheckIn[cleanSid] = true;
        final norm = _normStudentStatus((data['final_status'] ?? data['status'])?.toString());
        gateStudentStatus[cleanSid] = norm == 'late' ? 'late' : 'present';
      }
    });

    // 6. Bandingkan setiap siswa (Guru vs Petugas Kelas vs Gerbang)
    final Set<String> allSids = {...j.attendanceData.keys.map((e) => e.trim()), ...teacherStudentStatus.keys};
    final List<({String sid, String tSt, String jSt, String gSt, bool tVsJ, bool gVsJ})> rawDiscrepancies = [];

    for (final sid in allSids) {
      if (sid.isEmpty) continue;
      final jStatus = _normStudentStatus(j.attendanceData[sid]?['status']);
      final tStatus = teacherStudentStatus[sid] ?? 'none';
      final gStatus = gateStudentStatus[sid] ?? 'none';
      final bool tappedIn = gateHasCheckIn[sid] == true;

      // Beda Guru Mapel vs Petugas Kelas (hanya jika keduanya sudah mengisi dan berbeda)
      final bool tVsJ = tStatus != 'none' && jStatus != 'none' && tStatus != jStatus;

      // Beda Gerbang vs Jurnal: HANYA jika sistem gerbang aktif hari itu, siswa TIDAK tap masuk sama sekali,
      // tapi petugas kelas mencatat siswa Hadir!
      final bool gVsJ = hasGateSystemData && !tappedIn && jStatus == 'present';

      if (tVsJ || gVsJ) {
        rawDiscrepancies.add((sid: sid, tSt: tStatus, jSt: jStatus, gSt: gStatus, tVsJ: tVsJ, gVsJ: gVsJ));
      }
    }

    // Pastikan 100% nama siswa ter-resolve (JANGAN tampilkan raw ID!)
    final missingNameIds = rawDiscrepancies
        .map((d) => d.sid)
        .where((sid) => (_studentNameCache[sid] ?? '').trim().isEmpty)
        .toSet()
        .toList();
    if (missingNameIds.isNotEmpty) {
      for (int i = 0; i < missingNameIds.length; i += 10) {
        final chunk = missingNameIds.sublist(i, i + 10 > missingNameIds.length ? missingNameIds.length : i + 10);
        try {
          final uSnap = await dbRefs.userRef.where(FieldPath.documentId, whereIn: chunk).get();
          for (final doc in uSnap.docs) {
            final data = doc.data() as Map<String, dynamic>? ?? {};
            final nm = (data['name'] ?? '').toString().trim();
            if (nm.isNotEmpty) _studentNameCache[doc.id] = nm;
          }
        } catch (_) {}
      }
    }

    final List<JournalStudentDiscrepancy> discrepancies = rawDiscrepancies.map((d) {
      final sName = _studentNameCache[d.sid];
      return JournalStudentDiscrepancy(
        studentId: d.sid,
        studentName: (sName != null && sName.isNotEmpty) ? sName : d.sid,
        teacherStatus: d.tSt,
        journalStatus: d.jSt,
        gateStatus: d.gSt,
        hasTeacherVsJournalMismatch: d.tVsJ,
        hasGateVsJournalMismatch: d.gVsJ,
      );
    }).toList()
      ..sort((a, b) => a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase()));

    final String tJStatus = j.teacherPresenceStatus.trim().toLowerCase();
    const bool hasTeacherGateMismatch = false;

    final List<String> suspSummaries = j.auditLogs
        .where((l) => l.hasSuspiciousActivity)
        .map((l) => '${l.actorName} (${l.actorClassRole}): ${l.summary}')
        .toList();

    final result = JournalAuditComparisonResult(
      journalId: j.id,
      hasTeacherAttendanceDoc: matchingTeacherAtts.isNotEmpty,
      teacherJournalStatus: tJStatus,
      teacherGateStatus: tGateStatus,
      teacherGateTime: tGateTime,
      hasTeacherGateMismatch: hasTeacherGateMismatch,
      studentDiscrepancies: discrepancies,
      suspiciousEditSummaries: suspSummaries,
    );
    _auditCompCache[j.id] = result;
    return result;
  }

  List<ClassroomJournalModel> get _scopeFilteredJournals {
    final cFilter = selectedClassroomId.value;
    final sFilter = selectedSubjectId.value;
    return _fetchedJournals.where((j) {
      if (cFilter != 'all' && j.classroomId != cFilter) return false;
      if (sFilter != 'all' && j.subjectId != sFilter) return false;
      return true;
    }).toList();
  }

  void _recomputeAnalytics() {
    final scoped = _scopeFilteredJournals;

    int tPresent = 0;
    int tLate = 0;
    int tSub = 0;
    int tAssign = 0;
    int tAbsent = 0;
    int sPresent = 0;
    int sSick = 0;
    int sPerm = 0;
    int sAbsent = 0;
    int suspicious = 0;

    final Map<String, ClassroomJournalSummaryItem> byClass = {};
    final Map<String, TeacherJournalSummaryItem> byTeacher = {};
    final Map<String, Set<String>> teacherSeenSlotKeys = {};
    final Map<String, StudentJournalSummaryItem> byStudent = {};
    final Map<String, ({DateTime dt, int count, int tPres, int sPres, int sSp, int sAbs, int susp})> byDate = {};

    for (final j in scoped) {
      final tSt = j.teacherPresenceStatus.trim().toLowerCase();
      if (tSt == 'present') {
        tPresent++;
      } else if (tSt == 'late') {
        tLate++;
      } else if (tSt == 'substitute') {
        tSub++;
      } else if (tSt == 'assignment_only') {
        tAssign++;
      } else {
        tAbsent++;
      }

      sPresent += j.presentCount;
      sSick += j.sickCount;
      sPerm += j.permissionCount;
      sAbsent += j.absentCount;
      if (j.hasSuspiciousAudit) suspicious++;

      final int slotCount = j.slotNumbers.toSet().length;

      // 1. Rekap per Kelas
      final cid = j.classroomId.isNotEmpty ? j.classroomId : j.classroomName;
      final cname = j.classroomName.isNotEmpty ? j.classroomName : (_classroomMap[cid]?.name ?? cid);
      final cItem = byClass.putIfAbsent(
        cid,
            () => ClassroomJournalSummaryItem(classroomId: cid, classroomName: cname),
      );
      cItem.journalCount++;
      cItem.totalSlots += slotCount;
      if (tSt == 'present') cItem.teacherPresent++;
      if (tSt == 'late') cItem.teacherLate++;
      if (tSt == 'substitute') cItem.teacherSubstitute++;
      if (tSt == 'assignment_only') cItem.teacherAssignmentOnly++;
      if (tSt != 'present' && tSt != 'late' && tSt != 'substitute' && tSt != 'assignment_only') cItem.teacherAbsent++;
      cItem.studentPresent += j.presentCount;
      cItem.studentSick += j.sickCount;
      cItem.studentPermission += j.permissionCount;
      cItem.studentAbsent += j.absentCount;
      if (j.hasSuspiciousAudit) cItem.suspiciousCount++;

      // 2. Rekap per Guru berbasis Jam Pelajaran (JP) unik — anti-duplikasi jika siswa mengedit/menginput ulang jam yang sama
      final String tNameClean = j.teacherName.trim();
      final String tIdClean = j.teacherId.trim();
      if (tNameClean.isNotEmpty || tIdClean.isNotEmpty) {
        final String tKey = tIdClean.isNotEmpty ? tIdClean : tNameClean.toLowerCase();
        final String tDisplay = tNameClean.isNotEmpty ? tNameClean : tIdClean;
        final tItem = byTeacher.putIfAbsent(
          tKey,
              () => TeacherJournalSummaryItem(teacherKey: tKey, teacherName: tDisplay),
        );
        tItem.journals.add(j);
        tItem.editHistoryCount += j.auditLogs.length;
        if (j.subjectName.trim().isNotEmpty) tItem.subjects.add(j.subjectName.trim());
        if (cname.trim().isNotEmpty) tItem.classrooms.add(cname.trim());
        if (j.hasSuspiciousAudit) tItem.suspiciousCount++;

        // Hitung hanya slot Jam Pelajaran (JP) unik pada (tanggal + kelas + nomor jam)
        final seenSlots = teacherSeenSlotKeys.putIfAbsent(tKey, () => <String>{});
        final String dateKeyForSlot = j.dateStr.isNotEmpty ? j.dateStr : DateFormat('dd-MM-yyyy').format(j.dateTime.toDate());
        final Set<int> rawSlots = j.slotNumbers.toSet();
        if (rawSlots.isEmpty) rawSlots.add(0);
        int uniqueNewJp = 0;
        for (final sNum in rawSlots) {
          final uniqueKey = '$dateKeyForSlot|$cid|$sNum';
          if (seenSlots.add(uniqueKey)) {
            uniqueNewJp++;
          }
        }

        if (uniqueNewJp > 0) {
          tItem.totalJournals++;
          tItem.totalSlots += uniqueNewJp;
          if (tSt == 'present') {
            tItem.presentCount++;
            tItem.presentSlots += uniqueNewJp;
          } else if (tSt == 'late') {
            tItem.lateCount++;
            tItem.lateSlots += uniqueNewJp;
          } else if (tSt == 'substitute') {
            tItem.substituteCount++;
            tItem.substituteSlots += uniqueNewJp;
          } else if (tSt == 'assignment_only') {
            tItem.assignmentOnlyCount++;
            tItem.assignmentOnlySlots += uniqueNewJp;
          } else {
            tItem.absentCount++;
            tItem.absentSlots += uniqueNewJp;
          }
        }
      }

      // 2b. Rekap per Siswa dari attendanceData jurnal
      j.attendanceData.forEach((rawSid, val) {
        final sid = rawSid.trim();
        if (sid.isEmpty) return;
        final st = (val['status'] ?? 'present').trim().toLowerCase();
        final cachedName = _studentNameCache[sid];
        final sItem = byStudent.putIfAbsent(
          sid,
              () => StudentJournalSummaryItem(
            studentId: sid,
            studentName: (cachedName != null && cachedName.isNotEmpty) ? cachedName : sid,
            classroomName: cname,
          ),
        );
        sItem.totalSessions++;
        if (st == 'present') {
          sItem.presentCount++;
        } else if (st == 'sick') {
          sItem.sickCount++;
        } else if (st == 'permission') {
          sItem.permissionCount++;
        } else if (st == 'absent' || st == 'alpha') {
          sItem.absentCount++;
        }
      });

      // 3. Rekap per Tanggal
      final dKey = j.dateStr.isNotEmpty ? j.dateStr : DateFormat('dd-MM-yyyy').format(j.dateTime.toDate());
      final prevD = byDate[dKey];
      final bool isTPres = tSt == 'present' || tSt == 'late';
      byDate[dKey] = (
      dt: prevD?.dt ?? j.dateTime.toDate(),
      count: (prevD?.count ?? 0) + 1,
      tPres: (prevD?.tPres ?? 0) + (isTPres ? 1 : 0),
      sPres: (prevD?.sPres ?? 0) + j.presentCount,
      sSp: (prevD?.sSp ?? 0) + j.sickCount + j.permissionCount,
      sAbs: (prevD?.sAbs ?? 0) + j.absentCount,
      susp: (prevD?.susp ?? 0) + (j.hasSuspiciousAudit ? 1 : 0),
      );
    }

    final int totalJ = scoped.length;
    final int totalStudents = sPresent + sSick + sPerm + sAbsent;

    kpiTotalJournals.value = totalJ;
    kpiActiveClassesCount.value = byClass.length;
    kpiTotalClassesCount.value = classrooms.length;
    kpiTeacherPresentCount.value = tPresent;
    kpiTeacherLateCount.value = tLate;
    kpiTeacherSubstituteCount.value = tSub;
    kpiTeacherAssignmentCount.value = tAssign;
    kpiTeacherAbsentCount.value = tAbsent;
    kpiTeacherPresenceRate.value = totalJ > 0 ? (((tPresent + tLate) / totalJ) * 100).clamp(0.0, 100.0) : 0.0;

    kpiStudentPresent.value = sPresent;
    kpiStudentSick.value = sSick;
    kpiStudentPermission.value = sPerm;
    kpiStudentAbsent.value = sAbsent;
    kpiStudentAttendanceRate.value = totalStudents > 0 ? ((sPresent / totalStudents) * 100).clamp(0.0, 100.0) : 0.0;
    kpiSuspiciousCount.value = suspicious;

    // Order by classroom name ASCENDING (natural A -> Z)
    final sortedClasses = byClass.values.toList()..sort((a, b) => _compareNaturalAsc(a.classroomName, b.classroomName));
    classSummaries.assignAll(sortedClasses);

    classChartPoints.assignAll(
      sortedClasses.map(
            (c) => JournalReportChartPoint(
          label: c.classroomName.length > 10 ? '${c.classroomName.substring(0, 9)}..' : c.classroomName,
          fullLabel: c.classroomName,
          journalCount: c.journalCount,
          teacherPresentCount: c.teacherPresent + c.teacherLate,
          studentPresent: c.studentPresent,
          studentSickPermit: c.studentSick + c.studentPermission,
          studentAbsent: c.studentAbsent,
          suspiciousCount: c.suspiciousCount,
        ),
      ),
    );

    // Complete Teacher Rankings (berbasis Jam Pelajaran unik)
    final allTeachers = byTeacher.values.toList()
      ..sort((a, b) {
        final cmp = b.totalSlots.compareTo(a.totalSlots);
        if (cmp != 0) return cmp;
        return a.teacherName.toLowerCase().compareTo(b.teacherName.toLowerCase());
      });
    teacherSummaries.assignAll(allTeachers);

    final diligent = allTeachers.where((t) => t.presentSlots > 0 && t.absentSlots == 0).toList()
      ..sort((a, b) {
        final cmpScore = b.diligenceScore.compareTo(a.diligenceScore);
        if (cmpScore != 0) return cmpScore;
        final cmpPres = b.presentSlots.compareTo(a.presentSlots);
        if (cmpPres != 0) return cmpPres;
        return a.teacherName.toLowerCase().compareTo(b.teacherName.toLowerCase());
      });
    topDiligentTeachers.assignAll(diligent.take(5));

    final absentList = allTeachers.where((t) => t.absentSlots > 0).toList()
      ..sort((a, b) {
        final cmpAbs = b.absentSlots.compareTo(a.absentSlots);
        if (cmpAbs != 0) return cmpAbs;
        return a.presenceRate.compareTo(b.presenceRate);
      });
    topAbsentTeachers.assignAll(absentList.take(5));

    final leaveList = allTeachers.where((t) => (t.leaveOrSubstituteSlots + t.lateSlots) > 0).toList()
      ..sort((a, b) {
        final cmpLeave = b.leaveOrSubstituteSlots.compareTo(a.leaveOrSubstituteSlots);
        if (cmpLeave != 0) return cmpLeave;
        final cmpLate = b.lateSlots.compareTo(a.lateSlots);
        if (cmpLate != 0) return cmpLate;
        return a.teacherName.toLowerCase().compareTo(b.teacherName.toLowerCase());
      });
    topLeaveOrSubstituteTeachers.assignAll(leaveList.take(5));

    final sortedDates = byDate.entries.toList()..sort((a, b) => a.value.dt.compareTo(b.value.dt));
    dailyTrendChartPoints.assignAll(
      sortedDates.map(
            (e) => JournalReportChartPoint(
          label: DateFormat('dd/MM').format(e.value.dt),
          fullLabel: DateFormat('EEE, dd MMM yyyy').format(e.value.dt),
          journalCount: e.value.count,
          teacherPresentCount: e.value.tPres,
          studentPresent: e.value.sPres,
          studentSickPermit: e.value.sSp,
          studentAbsent: e.value.sAbs,
          suspiciousCount: e.value.susp,
        ),
      ),
    );

    // Complete Student Rankings (Urut Kelas A-Z, lalu Nama Siswa A-Z)
    final allStudents = byStudent.values.toList()
      ..sort((a, b) {
        final cmpClass = _compareNaturalAsc(a.classroomName, b.classroomName);
        if (cmpClass != 0) return cmpClass;
        return a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase());
      });
    studentSummaries.assignAll(allStudents);

    final diligentStudents = allStudents.where((s) => s.presentCount > 0 && s.absentCount == 0).toList()
      ..sort((a, b) {
        final cmpScore = b.diligenceScore.compareTo(a.diligenceScore);
        if (cmpScore != 0) return cmpScore;
        final cmpPres = b.presentCount.compareTo(a.presentCount);
        if (cmpPres != 0) return cmpPres;
        return a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase());
      });
    topDiligentStudents.assignAll(diligentStudents.take(5));

    final absentStudents = allStudents.where((s) => s.absentCount > 0).toList()
      ..sort((a, b) {
        final cmpAbs = b.absentCount.compareTo(a.absentCount);
        if (cmpAbs != 0) return cmpAbs;
        return a.attendanceRate.compareTo(b.attendanceRate);
      });
    topAbsentStudents.assignAll(absentStudents.take(5));

    final sickPermStudents = allStudents.where((s) => s.sickAndPermitCount > 0).toList()
      ..sort((a, b) {
        final cmpSp = b.sickAndPermitCount.compareTo(a.sickAndPermitCount);
        if (cmpSp != 0) return cmpSp;
        return a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase());
      });
    topSickPermitStudents.assignAll(sickPermStudents.take(5));

    // Hydrate nama siswa yang belum ada di cache secara asinkron (tanpa blokir render)
    _hydrateMissingStudentNamesAsync(byStudent.keys.toList());

    _applyTableFiltersOnly();
  }

  Future<void> _hydrateMissingStudentNamesAsync(List<String> studentIds) async {
    final missing = studentIds.where((id) => id.isNotEmpty && !_studentNameCache.containsKey(id)).toSet().toList();
    if (missing.isEmpty) return;
    try {
      final List<UserModel> users = await UserService.getUserByListId(missing);
      bool updated = false;
      for (final u in users) {
        final uid = (u.id ?? '').trim();
        final uname = (u.name ?? '').trim();
        if (uid.isNotEmpty && uname.isNotEmpty) {
          _studentNameCache[uid] = uname;
          updated = true;
        }
      }
      if (updated) {
        for (final s in studentSummaries) {
          final n = _studentNameCache[s.studentId];
          if (n != null && n.isNotEmpty) s.studentName = n;
        }
        studentSummaries.sort((a, b) {
          final cmpClass = _compareNaturalAsc(a.classroomName, b.classroomName);
          if (cmpClass != 0) return cmpClass;
          return a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase());
        });
        studentSummaries.refresh();
        topDiligentStudents.refresh();
        topAbsentStudents.refresh();
        topSickPermitStudents.refresh();
      }
    } catch (e) {
      debugPrint('Error hydrating student names for journal report: $e');
    }
  }

  void _applyTableFiltersOnly() {
    final scoped = _scopeFilteredJournals;
    final stFilter = statusFilter.value;
    final q = searchQuery.value.trim().toLowerCase();

    final result = scoped.where((j) {
      final tSt = j.teacherPresenceStatus.trim().toLowerCase();
      if (stFilter == 'teacher_present' && tSt != 'present') return false;
      if (stFilter == 'teacher_issue' && tSt == 'present') return false;
      if (stFilter == 'suspicious' && !j.hasSuspiciousAudit) return false;
      if (stFilter == 'has_absent' && j.absentCount <= 0) return false;

      if (q.isNotEmpty) {
        final hay = '${j.classroomName} ${j.subjectName} ${j.teacherName} ${j.lessonTopic} ${j.createdByName} ${j.substituteTeacherName}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    filteredJournals.assignAll(result);
    if (currentPage.value >= totalPages) {
      currentPage.value = 0;
    }
  }

  String teacherPresenceLabel(String status) {
    switch (status.trim().toLowerCase()) {
      case 'present':
        return AppHelper.translate('teacher_present_in_class');
      case 'late':
        return AppHelper.translate('teacher_late_in_class');
      case 'substitute':
        return AppHelper.translate('substitute_teacher');
      case 'assignment_only':
        return AppHelper.translate('teacher_assignment_only');
      default:
        return AppHelper.translate('teacher_absent_no_info');
    }
  }

  // --- Export Vector PDF (Pure Dart Vector PDF 1.4, Infinite Resolution Charts) ---
  Future<void> exportToPdf(BuildContext context) async {
    if (isExportingPdf.value || isExporting.value) return;
    if (filteredJournals.isEmpty && classSummaries.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      }
      return;
    }

    isExportingPdf.value = true;
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      await _hydrateMissingStudentNamesAsync(studentSummaries.map((s) => s.studentId).toList());
      final String schoolName = settingController.schoolSetting.value?.name ?? 'SkulHub';
      final String printedAt = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

      final Uint8List pdfBytes = _PureDartJournalReportPdfBuilder.buildReportPdf(
        schoolName: schoolName,
        periodLabel: dateRangeLabel,
        classFilterLabel: selectedClassroomLabel,
        subjectFilterLabel: selectedSubjectLabel,
        printedAtLabel: printedAt,
        totalJournals: kpiTotalJournals.value,
        activeClasses: kpiActiveClassesCount.value,
        totalClasses: kpiTotalClassesCount.value,
        teacherPresenceRate: kpiTeacherPresenceRate.value,
        studentAttendanceRate: kpiStudentAttendanceRate.value,
        teacherPresent: kpiTeacherPresentCount.value,
        teacherLate: kpiTeacherLateCount.value,
        teacherSubstitute: kpiTeacherSubstituteCount.value,
        teacherAssignment: kpiTeacherAssignmentCount.value,
        teacherAbsent: kpiTeacherAbsentCount.value,
        studentPresent: kpiStudentPresent.value,
        studentSick: kpiStudentSick.value,
        studentPermission: kpiStudentPermission.value,
        studentAbsent: kpiStudentAbsent.value,
        suspiciousCount: kpiSuspiciousCount.value,
        classSummaries: classSummaries.toList(),
        teacherSummaries: teacherSummaries.toList(),
        topDiligentTeachers: topDiligentTeachers.toList(),
        topAbsentTeachers: topAbsentTeachers.toList(),
        topLeaveTeachers: topLeaveOrSubstituteTeachers.toList(),
        studentSummaries: studentSummaries.toList(),
        journals: filteredJournals.toList(),
        teacherStatusLabelFn: teacherPresenceLabel,
      );

      final String fileName = 'Laporan_Jurnal_Kelas_PDF_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}';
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
      debugPrint('Error exporting journal report PDF: $e');
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isExportingPdf.value = false;
    }
  }

  // --- Export Excel (.xlsx) ---
  Future<void> exportToExcel(BuildContext context) async {
    if (isExporting.value || isExportingPdf.value) return;
    if (filteredJournals.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      }
      return;
    }

    isExporting.value = true;
    try {
      await _hydrateMissingStudentNamesAsync(studentSummaries.map((s) => s.studentId).toList());
      final excel = excel_package.Excel.createExcel();
      final String sheetName = excel.getDefaultSheet() ?? 'Sheet1';
      final sheet = excel[sheetName];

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

      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_package.TextCellValue(AppHelper.translate('classroom_journal_report'));
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).value = excel_package.TextCellValue('Periode: $dateRangeLabel • Kelas: $selectedClassroomLabel • Mapel: $selectedSubjectLabel');

      final headers = [
        'No',
        'Tanggal',
        'Kelas',
        'Jam Ke',
        'Mata Pelajaran',
        'Guru',
        'Kehadiran Guru',
        'Materi / Topik',
        'Hadir',
        'Sakit',
        'Izin',
        'Alpa',
        '% Hadir',
        'Petugas Jurnal',
        'Audit',
      ];

      const int startRow = 3;
      for (int c = 0; c < headers.length; c++) {
        final cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: startRow));
        cell.value = excel_package.TextCellValue(headers[c]);
        cell.cellStyle = headerStyle;
      }

      for (int i = 0; i < filteredJournals.length; i++) {
        final j = filteredJournals[i];
        final slots = j.slotNumbers.toSet().toList()..sort();
        final totalSt = j.presentCount + j.sickCount + j.permissionCount + j.absentCount;
        final pct = totalSt > 0 ? '${((j.presentCount / totalSt) * 100).toStringAsFixed(1)}%' : '-';
        final rowValues = [
          '${i + 1}',
          j.dateStr,
          j.classroomName,
          slots.join(', '),
          j.subjectName,
          j.teacherName.isNotEmpty ? j.teacherName : '-',
          teacherPresenceLabel(j.teacherPresenceStatus),
          j.lessonTopic,
          '${j.presentCount}',
          '${j.sickCount}',
          '${j.permissionCount}',
          '${j.absentCount}',
          pct,
          j.createdByName.isNotEmpty ? j.createdByName : '-',
          j.hasSuspiciousAudit ? 'Perlu Dicek' : 'Normal',
        ];
        final int rowIdx = startRow + 1 + i;
        for (int c = 0; c < rowValues.length; c++) {
          final cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIdx));
          cell.value = excel_package.TextCellValue(rowValues[c]);
          cell.cellStyle = (c == 0 || c == 1 || c == 3 || (c >= 8 && c <= 12) || c == 14) ? centerStyle : leftStyle;
        }
      }

      // Sheet 2: Rekapitulasi Kehadiran Guru
      if (teacherSummaries.isNotEmpty) {
        final tSheet = excel['Rekap Guru'];
        tSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_package.TextCellValue('Rekapitulasi Kehadiran Guru ($dateRangeLabel)');
        final tHeaders = ['No', 'Nama Guru', 'Mata Pelajaran', 'Total Sesi', 'Total Jam', 'Hadir', 'Terlambat', 'Pengganti', 'Tugas Mandiri', 'Alpa', '% Hadir'];
        for (int c = 0; c < tHeaders.length; c++) {
          final cell = tSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 2));
          cell.value = excel_package.TextCellValue(tHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < teacherSummaries.length; i++) {
          final t = teacherSummaries[i];
          final rowVals = [
            '${i + 1}',
            t.teacherName,
            t.subjects.join(', '),
            '${t.totalJournals}',
            '${t.totalSlots}',
            '${t.presentCount}',
            '${t.lateCount}',
            '${t.substituteCount}',
            '${t.assignmentOnlyCount}',
            '${t.absentCount}',
            '${t.presenceRate.toStringAsFixed(1)}%',
          ];
          for (int c = 0; c < rowVals.length; c++) {
            final cell = tSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 3 + i));
            cell.value = excel_package.TextCellValue(rowVals[c]);
            cell.cellStyle = (c == 0 || c >= 3) ? centerStyle : leftStyle;
          }
        }
      }

      // Sheet 3: Rekapitulasi Kehadiran Siswa
      if (studentSummaries.isNotEmpty) {
        final sSheet = excel['Rekap Siswa'];
        sSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_package.TextCellValue('Rekapitulasi Kehadiran Siswa ($dateRangeLabel)');
        final sHeaders = ['No', 'Nama Siswa', 'Kelas', 'Total Sesi', 'Hadir', 'Sakit', 'Izin', 'Alpa', '% Hadir', 'Kategori'];
        for (int c = 0; c < sHeaders.length; c++) {
          final cell = sSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 2));
          cell.value = excel_package.TextCellValue(sHeaders[c]);
          cell.cellStyle = headerStyle;
        }
        for (int i = 0; i < studentSummaries.length; i++) {
          final s = studentSummaries[i];
          final kategori = s.absentCount > 0 ? 'Perlu Perhatian' : (s.attendanceRate >= 90 ? 'Rajin' : 'Normal');
          final rowVals = [
            '${i + 1}',
            s.studentName,
            s.classroomName,
            '${s.totalSessions}',
            '${s.presentCount}',
            '${s.sickCount}',
            '${s.permissionCount}',
            '${s.absentCount}',
            '${s.attendanceRate.toStringAsFixed(1)}%',
            kategori,
          ];
          for (int c = 0; c < rowVals.length; c++) {
            final cell = sSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 3 + i));
            cell.value = excel_package.TextCellValue(rowVals[c]);
            cell.cellStyle = (c == 0 || c >= 3) ? centerStyle : leftStyle;
          }
        }
      }

      final bytes = excel.encode();
      if (bytes == null) throw Exception('Failed to encode Excel file');
      final fileBytes = Uint8List.fromList(bytes);
      final fileName = 'Laporan_Jurnal_Kelas_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}';

      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: fileName,
          bytes: fileBytes,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      } else {
        await FileSaver.instance.saveAs(
          name: fileName,
          bytes: fileBytes,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      }

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('export_excel_success'));
      }
    } catch (e) {
      debugPrint('Error exporting journal report excel: $e');
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isExporting.value = false;
    }
  }
}

// =============================================================================
// PURE DART VECTOR PDF 1.4 BUILDER UNTUK LAPORAN JURNAL KELAS
// - Grafik Donut Bezier Vektor (Kehadiran Guru & Kehadiran Siswa)
// - Grafik Batang Vektor Per Kelas (Urut A-Z)
// - Peringkat Guru (Rajin Hadir, Alpa Terbanyak, Izin/Pengganti/Tugas)
// - Tabel Auto-Paginated: Rekap Per Kelas, Rekap Per Guru, & Rincian Jurnal
// =============================================================================
class _PureDartJournalReportPdfBuilder {
  static const double pageW = 841.89; // A4 Landscape width (pt)
  static const double pageH = 595.28; // A4 Landscape height (pt)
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
        required String subtitle,
        required String periodLabel,
        required String classFilterLabel,
        required String subjectFilterLabel,
        required String printedAtLabel,
        required double teacherPresenceRate,
        required double studentAttendanceRate,
      }) {
    final double curY = pageH - margin;
    sb.writeln('0.96 0.97 0.99 rg');
    sb.writeln('$margin ${curY - 46} ${pageW - margin * 2} 46 re f');
    sb.writeln('0.23 0.51 0.96 rg');
    sb.writeln('$margin ${curY - 46} 4 46 re f');

    sb.writeln('0.10 0.14 0.22 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 11.2,
      x: margin + 14,
      y: curY - 15,
      text: '$schoolName - $subtitle',
    );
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
      text: 'Kehadiran Guru: ${teacherPresenceRate.toStringAsFixed(1)}%   |   Rata-rata Kehadiran Siswa: ${studentAttendanceRate.toStringAsFixed(1)}%',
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
    _drawText(sb, font: 'F2', size: 8.5, x: x + 12, y: y + h - 15, text: title);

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
      legY -= 14.5;
    }
  }

  static void _drawInlineBar(
      StringBuffer sb, {
        required double x,
        required double y,
        required double width,
        required double height,
        required double percent,
        String? rgb,
      }) {
    final double p = percent.clamp(0.0, 100.0);
    sb.writeln('0.91 0.93 0.96 rg');
    sb.writeln('${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${width.toStringAsFixed(1)} ${height.toStringAsFixed(1)} re f');
    if (rgb != null) {
      sb.writeln('$rgb rg');
    } else if (p >= 85) {
      sb.writeln('0.06 0.73 0.51 rg');
    } else if (p >= 70) {
      sb.writeln('0.96 0.62 0.04 rg');
    } else {
      sb.writeln('0.96 0.25 0.37 rg');
    }
    final double fw = (width * (p / 100.0)).clamp(0.0, width);
    if (fw > 0.5) {
      sb.writeln('${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${fw.toStringAsFixed(1)} ${height.toStringAsFixed(1)} re f');
    }
  }

  static Uint8List buildReportPdf({
    required String schoolName,
    required String periodLabel,
    required String classFilterLabel,
    required String subjectFilterLabel,
    required String printedAtLabel,
    required int totalJournals,
    required int activeClasses,
    required int totalClasses,
    required double teacherPresenceRate,
    required double studentAttendanceRate,
    required int teacherPresent,
    required int teacherLate,
    required int teacherSubstitute,
    required int teacherAssignment,
    required int teacherAbsent,
    required int studentPresent,
    required int studentSick,
    required int studentPermission,
    required int studentAbsent,
    required int suspiciousCount,
    required List<ClassroomJournalSummaryItem> classSummaries,
    required List<TeacherJournalSummaryItem> teacherSummaries,
    required List<TeacherJournalSummaryItem> topDiligentTeachers,
    required List<TeacherJournalSummaryItem> topAbsentTeachers,
    required List<TeacherJournalSummaryItem> topLeaveTeachers,
    required List<StudentJournalSummaryItem> studentSummaries,
    required List<ClassroomJournalModel> journals,
    required String Function(String) teacherStatusLabelFn,
  }) {
    final List<String> pages = [];
    final double contentW = pageW - margin * 2;

    // =========================================================================
    // HALAMAN 1+: DASHBOARD VEKTOR & TABEL REKAP PER KELAS (URUT A-Z)
    // =========================================================================
    final classCols = [
      (title: 'No', width: 24.0),
      (title: 'Kelas', width: 112.0),
      (title: 'Jurnal', width: 42.0),
      (title: 'Slot', width: 38.0),
      (title: 'G.Hadir', width: 46.0),
      (title: 'G.Telat', width: 44.0),
      (title: 'G.Ganti', width: 46.0),
      (title: 'G.Tugas', width: 46.0),
      (title: 'G.Alpa', width: 44.0),
      (title: '% Guru', width: 50.0),
      (title: 'S.Hadir', width: 48.0),
      (title: 'S.S/I', width: 44.0),
      (title: 'S.Alpa', width: 44.0),
      (title: 'Grafik Kehadiran Siswa', width: 153.89),
    ];

    int cIdx = 0;
    bool firstClassPage = true;
    while (cIdx < classSummaries.length || firstClassPage) {
      final sb = StringBuffer();
      _drawBanner(
        sb,
        schoolName: schoolName,
        subtitle: 'LAPORAN JURNAL KELAS & GRAFIK ANALITIK',
        periodLabel: periodLabel,
        classFilterLabel: classFilterLabel,
        subjectFilterLabel: subjectFilterLabel,
        printedAtLabel: printedAtLabel,
        teacherPresenceRate: teacherPresenceRate,
        studentAttendanceRate: studentAttendanceRate,
      );

      double curY = pageH - margin - 56;

      if (firstClassPage) {
        const double cardH = 114.0;
        const double gap = 12.0;
        final double cardW = (contentW - gap * 2) / 3;

        // Card 1: Donut Kehadiran Guru
        _drawDonutCard(
          sb,
          x: margin,
          y: curY - cardH,
          w: cardW,
          h: cardH,
          title: 'DISTRIBUSI KEHADIRAN GURU',
          centerMain: '${teacherPresenceRate.toStringAsFixed(0)}%',
          centerSub: '$totalJournals Sesi',
          segments: [
            (label: 'Hadir', count: teacherPresent, rgb: '0.06 0.73 0.51'),
            (label: 'Telat', count: teacherLate, rgb: '0.96 0.62 0.04'),
            (label: 'Pengganti', count: teacherSubstitute, rgb: '0.23 0.51 0.96'),
            (label: 'Tugas', count: teacherAssignment, rgb: '0.55 0.36 0.96'),
            (label: 'Alpa', count: teacherAbsent, rgb: '0.96 0.25 0.37'),
          ],
        );

        // Card 2: Donut Kehadiran Siswa
        _drawDonutCard(
          sb,
          x: margin + cardW + gap,
          y: curY - cardH,
          w: cardW,
          h: cardH,
          title: 'DISTRIBUSI KEHADIRAN SISWA',
          centerMain: '${studentAttendanceRate.toStringAsFixed(0)}%',
          centerSub: 'Rata-rata',
          segments: [
            (label: 'Hadir', count: studentPresent, rgb: '0.06 0.73 0.51'),
            (label: 'Sakit', count: studentSick, rgb: '0.96 0.62 0.04'),
            (label: 'Izin', count: studentPermission, rgb: '0.23 0.51 0.96'),
            (label: 'Alpa', count: studentAbsent, rgb: '0.96 0.25 0.37'),
          ],
        );

        // Card 3: Ringkasan Eksekutif & Sorotan
        final double c3x = margin + (cardW + gap) * 2;
        final double c3y = curY - cardH;
        sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.8 w');
        sb.writeln('${c3x.toStringAsFixed(1)} ${c3y.toStringAsFixed(1)} ${cardW.toStringAsFixed(1)} ${cardH.toStringAsFixed(1)} re B');
        sb.writeln('0.12 0.16 0.24 rg');
        _drawText(sb, font: 'F2', size: 8.5, x: c3x + 12, y: c3y + cardH - 15, text: 'RINGKASAN EKSEKUTIF');
        sb.writeln('0.20 0.26 0.36 rg');
        _drawText(sb, font: 'F1', size: 7.5, x: c3x + 12, y: c3y + cardH - 32, text: 'Total Jurnal Terisi: $totalJournals entri ($activeClasses / $totalClasses kelas)');
        _drawText(sb, font: 'F1', size: 7.5, x: c3x + 12, y: c3y + cardH - 46, text: 'Audit Mencurigakan: $suspiciousCount jurnal  |  Guru Alpa: $teacherAbsent sesi');
        final String topRajin = topDiligentTeachers.isNotEmpty ? '${_clip(topDiligentTeachers.first.teacherName, 22)} (${topDiligentTeachers.first.presentSlots}/${topDiligentTeachers.first.totalSlots} JP)' : '-';
        final String topAlpa = topAbsentTeachers.isNotEmpty ? '${_clip(topAbsentTeachers.first.teacherName, 22)} (${topAbsentTeachers.first.absentCount}x)' : 'Tidak ada';
        final String topIzin = topLeaveTeachers.isNotEmpty ? '${_clip(topLeaveTeachers.first.teacherName, 22)} (${topLeaveTeachers.first.leaveOrSubstituteCount + topLeaveTeachers.first.lateCount}x)' : 'Tidak ada';
        sb.writeln('0.06 0.55 0.38 rg');
        _drawText(sb, font: 'F2', size: 7.2, x: c3x + 12, y: c3y + cardH - 64, text: 'Guru Paling Rajin: $topRajin');
        sb.writeln('0.85 0.18 0.30 rg');
        _drawText(sb, font: 'F2', size: 7.2, x: c3x + 12, y: c3y + cardH - 78, text: 'Guru Alpa Terbanyak: $topAlpa');
        sb.writeln('0.78 0.48 0.04 rg');
        _drawText(sb, font: 'F2', size: 7.2, x: c3x + 12, y: c3y + cardH - 92, text: 'Izin/Ganti/Telat Terbanyak: $topIzin');

        curY -= (cardH + 14);
        firstClassPage = false;
      }

      sb.writeln('0.12 0.16 0.24 rg');
      _drawText(sb, font: 'F2', size: 9.0, x: margin, y: curY - 10, text: 'REKAPITULASI JURNAL & KEHADIRAN PER KELAS (URUT NAMA A - Z)');
      curY -= 16;

      // Table Header
      const double headerH = 18.0;
      sb.writeln('0.14 0.22 0.38 rg');
      sb.writeln('$margin ${curY - headerH} $contentW $headerH re f');
      sb.writeln('1 1 1 rg');
      double colX = margin;
      for (final col in classCols) {
        _drawText(sb, font: 'F2', size: 7.0, x: colX + 4, y: curY - 12, text: col.title);
        colX += col.width;
      }
      curY -= headerH;

      const double rowH = 17.5;
      while (cIdx < classSummaries.length && curY - rowH >= margin + 22) {
        final c = classSummaries[cIdx];
        if (cIdx.isOdd) {
          sb.writeln('0.97 0.98 1.00 rg');
          sb.writeln('$margin ${curY - rowH} $contentW $rowH re f');
        }
        sb.writeln('0.90 0.92 0.95 RG 0.5 w');
        sb.writeln('$margin ${curY - rowH} m ${margin + contentW} ${curY - rowH} l S');

        final vals = [
          '${cIdx + 1}',
          _clip(c.classroomName, 20),
          '${c.journalCount}',
          '${c.totalSlots}',
          '${c.teacherPresent}',
          '${c.teacherLate}',
          '${c.teacherSubstitute}',
          '${c.teacherAssignmentOnly}',
          '${c.teacherAbsent}',
          '${c.teacherPresenceRate.toStringAsFixed(0)}%',
          '${c.studentPresent}',
          '${c.studentSick + c.studentPermission}',
          '${c.studentAbsent}',
        ];
        sb.writeln('0.15 0.20 0.28 rg');
        double rx = margin;
        for (int i = 0; i < vals.length; i++) {
          _drawText(sb, font: i == 1 ? 'F2' : 'F1', size: 7.1, x: rx + 4, y: curY - 12, text: vals[i]);
          rx += classCols[i].width;
        }
        // Inline vector bar for student attendance %
        _drawInlineBar(sb, x: rx + 4, y: curY - 12, width: 102, height: 6.5, percent: c.studentAttendanceRate);
        sb.writeln('0.15 0.20 0.28 rg');
        _drawText(sb, font: 'F2', size: 6.9, x: rx + 111, y: curY - 11.5, text: '${c.studentAttendanceRate.toStringAsFixed(1)}%');

        curY -= rowH;
        cIdx++;
      }

      pages.add(sb.toString());
    }

    // =========================================================================
    // HALAMAN 2+: REKAPITULASI KINERJA KEHADIRAN GURU (LENGKAP)
    // =========================================================================
    if (teacherSummaries.isNotEmpty) {
      final tCols = [
        (title: 'No', width: 24.0),
        (title: 'Nama Guru', width: 165.0),
        (title: 'Mata Pelajaran', width: 135.0),
        (title: 'Sesi', width: 40.0),
        (title: 'Slot', width: 40.0),
        (title: 'Hadir', width: 44.0),
        (title: 'Telat', width: 44.0),
        (title: 'Pengganti', width: 52.0),
        (title: 'Tugas', width: 44.0),
        (title: 'Alpa', width: 42.0),
        (title: 'Grafik % Kehadiran Guru', width: 151.89),
      ];

      int tIdx = 0;
      while (tIdx < teacherSummaries.length) {
        final sb = StringBuffer();
        _drawBanner(
          sb,
          schoolName: schoolName,
          subtitle: 'REKAPITULASI KEHADIRAN GURU (${teacherSummaries.length} GURU)',
          periodLabel: periodLabel,
          classFilterLabel: classFilterLabel,
          subjectFilterLabel: subjectFilterLabel,
          printedAtLabel: printedAtLabel,
          teacherPresenceRate: teacherPresenceRate,
          studentAttendanceRate: studentAttendanceRate,
        );

        double curY = pageH - margin - 56;
        const double headerH = 18.0;
        sb.writeln('0.14 0.22 0.38 rg');
        sb.writeln('$margin ${curY - headerH} $contentW $headerH re f');
        sb.writeln('1 1 1 rg');
        double colX = margin;
        for (final col in tCols) {
          _drawText(sb, font: 'F2', size: 7.0, x: colX + 4, y: curY - 12, text: col.title);
          colX += col.width;
        }
        curY -= headerH;

        const double rowH = 17.5;
        while (tIdx < teacherSummaries.length && curY - rowH >= margin + 22) {
          final t = teacherSummaries[tIdx];
          if (tIdx.isOdd) {
            sb.writeln('0.97 0.98 1.00 rg');
            sb.writeln('$margin ${curY - rowH} $contentW $rowH re f');
          }
          sb.writeln('0.90 0.92 0.95 RG 0.5 w');
          sb.writeln('$margin ${curY - rowH} m ${margin + contentW} ${curY - rowH} l S');

          final vals = [
            '${tIdx + 1}',
            _clip(t.teacherName, 30),
            _clip(t.subjectsLabel, 24),
            '${t.totalJournals}',
            '${t.totalSlots}',
            '${t.presentCount}',
            '${t.lateCount}',
            '${t.substituteCount}',
            '${t.assignmentOnlyCount}',
            '${t.absentCount}',
          ];
          sb.writeln('0.15 0.20 0.28 rg');
          double rx = margin;
          for (int i = 0; i < vals.length; i++) {
            _drawText(sb, font: i == 1 ? 'F2' : 'F1', size: 7.1, x: rx + 4, y: curY - 12, text: vals[i]);
            rx += tCols[i].width;
          }
          _drawInlineBar(sb, x: rx + 4, y: curY - 12, width: 100, height: 6.5, percent: t.presenceRate);
          sb.writeln('0.15 0.20 0.28 rg');
          _drawText(sb, font: 'F2', size: 6.9, x: rx + 109, y: curY - 11.5, text: '${t.presenceRate.toStringAsFixed(1)}%');

          curY -= rowH;
          tIdx++;
        }
        pages.add(sb.toString());
      }
    }

    // =========================================================================
    // HALAMAN 2B+: REKAPITULASI KEHADIRAN SISWA (AUTO-PAGINATED)
    // =========================================================================
    if (studentSummaries.isNotEmpty) {
      final sCols = [
        (title: 'No', width: 26.0),
        (title: 'Nama Siswa', width: 190.0),
        (title: 'Kelas', width: 100.0),
        (title: 'Sesi', width: 44.0),
        (title: 'Hadir', width: 48.0),
        (title: 'Sakit', width: 46.0),
        (title: 'Izin', width: 46.0),
        (title: 'Alpa', width: 46.0),
        (title: 'Kategori', width: 76.0),
        (title: 'Grafik % Kehadiran Siswa', width: 159.89),
      ];

      int sIdx = 0;
      while (sIdx < studentSummaries.length) {
        final sb = StringBuffer();
        _drawBanner(
          sb,
          schoolName: schoolName,
          subtitle: 'REKAPITULASI KEHADIRAN SISWA (${studentSummaries.length} SISWA)',
          periodLabel: periodLabel,
          classFilterLabel: classFilterLabel,
          subjectFilterLabel: subjectFilterLabel,
          printedAtLabel: printedAtLabel,
          teacherPresenceRate: teacherPresenceRate,
          studentAttendanceRate: studentAttendanceRate,
        );

        double curY = pageH - margin - 56;
        const double headerH = 18.0;
        sb.writeln('0.14 0.22 0.38 rg');
        sb.writeln('$margin ${curY - headerH} $contentW $headerH re f');
        sb.writeln('1 1 1 rg');
        double colX = margin;
        for (final col in sCols) {
          _drawText(sb, font: 'F2', size: 7.0, x: colX + 4, y: curY - 12, text: col.title);
          colX += col.width;
        }
        curY -= headerH;

        const double rowH = 17.0;
        while (sIdx < studentSummaries.length && curY - rowH >= margin + 22) {
          final s = studentSummaries[sIdx];
          if (sIdx.isOdd) {
            sb.writeln('0.97 0.98 1.00 rg');
            sb.writeln('$margin ${curY - rowH} $contentW $rowH re f');
          }
          sb.writeln('0.90 0.92 0.95 RG 0.45 w');
          sb.writeln('$margin ${curY - rowH} m ${margin + contentW} ${curY - rowH} l S');

          final String kat = s.absentCount > 0 ? 'Perhatian' : (s.attendanceRate >= 90 ? 'Rajin' : 'Normal');
          final vals = [
            '${sIdx + 1}',
            _clip(s.studentName, 34),
            _clip(s.classroomName, 18),
            '${s.totalSessions}',
            '${s.presentCount}',
            '${s.sickCount}',
            '${s.permissionCount}',
            '${s.absentCount}',
            kat,
          ];
          sb.writeln('0.15 0.20 0.28 rg');
          double rx = margin;
          for (int i = 0; i < vals.length; i++) {
            _drawText(sb, font: i == 1 ? 'F2' : 'F1', size: 7.0, x: rx + 4, y: curY - 11.5, text: vals[i]);
            rx += sCols[i].width;
          }
          _drawInlineBar(sb, x: rx + 4, y: curY - 11.5, width: 108, height: 6.5, percent: s.attendanceRate);
          sb.writeln('0.15 0.20 0.28 rg');
          _drawText(sb, font: 'F2', size: 6.9, x: rx + 117, y: curY - 11.0, text: '${s.attendanceRate.toStringAsFixed(1)}%');

          curY -= rowH;
          sIdx++;
        }
        pages.add(sb.toString());
      }
    }

    // =========================================================================
    // HALAMAN 3+: RINCIAN ENTRI JURNAL KELAS (AUTO-PAGINATED)
    // =========================================================================
    if (journals.isNotEmpty) {
      final jCols = [
        (title: 'No', width: 22.0),
        (title: 'Tanggal', width: 54.0),
        (title: 'Kelas', width: 64.0),
        (title: 'Jam', width: 34.0),
        (title: 'Mapel', width: 92.0),
        (title: 'Guru', width: 98.0),
        (title: 'Status Guru', width: 74.0),
        (title: 'Materi / Topik', width: 158.0),
        (title: 'H/S/I/A', width: 66.0),
        (title: 'Petugas', width: 78.0),
        (title: 'Audit', width: 41.89),
      ];

      int jIdx = 0;
      while (jIdx < journals.length) {
        final sb = StringBuffer();
        _drawBanner(
          sb,
          schoolName: schoolName,
          subtitle: 'RINCIAN ENTRI JURNAL KELAS (${journals.length} ENTRI)',
          periodLabel: periodLabel,
          classFilterLabel: classFilterLabel,
          subjectFilterLabel: subjectFilterLabel,
          printedAtLabel: printedAtLabel,
          teacherPresenceRate: teacherPresenceRate,
          studentAttendanceRate: studentAttendanceRate,
        );

        double curY = pageH - margin - 56;
        const double headerH = 18.0;
        sb.writeln('0.14 0.22 0.38 rg');
        sb.writeln('$margin ${curY - headerH} $contentW $headerH re f');
        sb.writeln('1 1 1 rg');
        double colX = margin;
        for (final col in jCols) {
          _drawText(sb, font: 'F2', size: 6.9, x: colX + 3, y: curY - 12, text: col.title);
          colX += col.width;
        }
        curY -= headerH;

        const double rowH = 16.5;
        while (jIdx < journals.length && curY - rowH >= margin + 22) {
          final j = journals[jIdx];
          if (jIdx.isOdd) {
            sb.writeln('0.97 0.98 1.00 rg');
            sb.writeln('$margin ${curY - rowH} $contentW $rowH re f');
          }
          sb.writeln('0.90 0.92 0.95 RG 0.45 w');
          sb.writeln('$margin ${curY - rowH} m ${margin + contentW} ${curY - rowH} l S');

          final slots = (j.slotNumbers.toSet().toList()..sort()).join(',');
          final vals = [
            '${jIdx + 1}',
            j.dateStr,
            _clip(j.classroomName, 12),
            _clip(slots, 7),
            _clip(j.subjectName, 18),
            _clip(j.teacherName.isNotEmpty ? j.teacherName : '-', 18),
            _clip(teacherStatusLabelFn(j.teacherPresenceStatus), 14),
            _clip(j.lessonTopic, 32),
            '${j.presentCount}/${j.sickCount}/${j.permissionCount}/${j.absentCount}',
            _clip(j.createdByName.isNotEmpty ? j.createdByName : '-', 15),
            j.hasSuspiciousAudit ? 'CEK' : 'OK',
          ];
          sb.writeln('0.15 0.20 0.28 rg');
          double rx = margin;
          for (int i = 0; i < vals.length; i++) {
            _drawText(sb, font: (i == 2 || (i == 10 && j.hasSuspiciousAudit)) ? 'F2' : 'F1', size: 6.7, x: rx + 3, y: curY - 11.5, text: vals[i]);
            rx += jCols[i].width;
          }

          curY -= rowH;
          jIdx++;
        }
        pages.add(sb.toString());
      }
    }

    // Add page footers
    for (int i = 0; i < pages.length; i++) {
      final fSb = StringBuffer(pages[i]);
      fSb.writeln('0.48 0.54 0.62 rg');
      _drawText(
        fSb,
        font: 'F1',
        size: 7.2,
        x: margin,
        y: 16,
        text: 'Dokumen Laporan Jurnal Kelas - $schoolName ($periodLabel)',
      );
      _drawText(
        fSb,
        font: 'F2',
        size: 7.2,
        x: pageW - margin - 62,
        y: 16,
        text: 'Halaman ${i + 1} / ${pages.length}',
      );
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