import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Detail riwayat per sesi/tanggal kegiatan untuk seorang siswa
class EventSessionAttendanceDetail {
  final String sessionId;
  final String dateKeyDdMmYyyy;
  final DateTime date;
  final String title;
  final String category;
  final bool isRecurring;
  final String finalStatus; // 'present', 'late', 'early', 'late_and_early', 'permission', 'sick', 'skipping_activity', 'absent_from_school', 'absent'
  final DateTime? inTime;
  final DateTime? outTime;
  final String? scannedBy;
  final String? classroomId;
  final String? notes;

  EventSessionAttendanceDetail({
    required this.sessionId,
    required this.dateKeyDdMmYyyy,
    required this.date,
    required this.title,
    required this.category,
    required this.isRecurring,
    required this.finalStatus,
    this.inTime,
    this.outTime,
    this.scannedBy,
    this.classroomId,
    this.notes,
  });
}

/// Statistik akumulasi per siswa untuk kegiatan/event
class StudentEventStats {
  int present = 0;
  int early = 0;
  int late = 0;
  int lateAndEarly = 0;
  int sick = 0;
  int permit = 0;
  int absent = 0;
  int skippingActivity = 0;
  int absentFromSchool = 0;
  int totalSessions = 0;

  List<EventSessionAttendanceDetail> history = [];

  void incrementStatus(String finalStatus) {
    if (finalStatus == 'present') {
      present++;
    } else if (finalStatus == 'early') {
      early++;
    } else if (finalStatus == 'late') {
      late++;
    } else if (finalStatus == 'late_and_early') {
      lateAndEarly++;
    } else if (finalStatus == 'sick') {
      sick++;
    } else if (finalStatus == 'permission' || finalStatus == 'excused') {
      permit++;
    } else if (finalStatus == 'skipping_activity') {
      skippingActivity++;
      absent++;
    } else if (finalStatus == 'absent_from_school') {
      absentFromSchool++;
      absent++;
    } else if (finalStatus == 'absent') {
      absent++;
    }

    if (finalStatus != 'none' && finalStatus != '-') {
      totalSessions++;
    }
  }

  int get totalLateCombined => late + lateAndEarly;
  int get totalEarlyCombined => early + lateAndEarly;

  double get percent => totalSessions == 0 ? 0.0 : ((present + early + late + lateAndEarly) / totalSessions) * 100.0;

  double get diligenceScore {
    if (totalSessions == 0) return 0.0;
    final double exactPresentRate = (present / totalSessions) * 100.0;
    final double penalty = (absent * 15.0) + (totalLateCombined * 3.0);
    return (exactPresentRate - penalty).clamp(0.0, 100.0);
  }

  double get truancyScore {
    return (absent * 10.0) + (totalLateCombined * 2.0) + (totalEarlyCombined * 1.0);
  }
}

/// Ringkasan rata-rata & akumulasi per kelas pada kegiatan
class EventClassGroupSummary {
  final String className;
  final int studentCount;
  final int totalPresent;
  final int totalEarly;
  final int totalLate;
  final int totalLateAndEarly;
  final int totalPermit;
  final int totalSick;
  final int totalAbsent;
  final double avgPercent;
  final int diligentCount;
  final int truantCount;

  EventClassGroupSummary({
    required this.className,
    required this.studentCount,
    required this.totalPresent,
    required this.totalEarly,
    required this.totalLate,
    required this.totalLateAndEarly,
    required this.totalPermit,
    required this.totalSick,
    required this.totalAbsent,
    required this.avgPercent,
    required this.diligentCount,
    required this.truantCount,
  });
}

class CustomAttendanceReportController extends GetxController {
  final BuildContext context;
  final CustomAttendanceSessionModel? initialSession;

  CustomAttendanceReportController({
    required this.context,
    this.initialSession,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final settingController = Get.find<InstitutionSettingController>();
  final userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isExporting = false.obs;
  final isExportingPdf = false.obs;
  final exportStatusMessage = ''.obs;

  final canManageRecords = false.obs;
  final canManageActivities = false.obs;
  final canAccessRecap = false.obs;
  final canAccessAttendanceRecords = false.obs;

  final RxList<CustomAttendanceSessionModel> allSessions = <CustomAttendanceSessionModel>[].obs;
  final RxString selectedCategoryFilter = 'all'.obs;

  /// Filter tipe jadwal: 'all' | 'recurring' | 'single' | 'date_range'
  final RxString selectedScheduleTypeFilter = 'all'.obs;

  final Rxn<CustomAttendanceSessionModel> activeSession = Rxn<CustomAttendanceSessionModel>();

  final selectedDateRange = Rxn<drp.DateRange>();
  final availableClassrooms = RxList<String>([AppHelper.translate('all_classes')]);
  final selectedClassroom = AppHelper.translate('all_classes').obs;
  final searchQuery = ''.obs;

  final smartViewMode = 'compact'.obs;
  final expandedClassGroups = <String>{}.obs;

  final activeFilters = <String>{}.obs;

  List<StudentAdmissionModel> activeStudents = [];
  Map<StudentAdmissionModel, StudentEventStats> rawStudentStats = {};

  final filteredStudentDetails = RxList<MapEntry<StudentAdmissionModel, StudentEventStats>>([]);
  final summarizedSessions = RxList<Map<String, dynamic>>([]);

  final totalPresent = 0.obs;
  final totalEarly = 0.obs;
  final totalLate = 0.obs;
  final totalLateAndEarly = 0.obs;
  final totalPermission = 0.obs;
  final totalSick = 0.obs;
  final totalAbsent = 0.obs;
  final totalSkippingActivity = 0.obs;
  final totalAbsentFromSchool = 0.obs;

  double get overallRate {
    final attended = totalPresent.value + totalEarly.value + totalLate.value + totalLateAndEarly.value;
    final total = attended + totalPermission.value + totalSick.value + totalAbsent.value;
    if (total == 0) return 0.0;
    return (attended / total) * 100.0;
  }

  static String scheduleTypeOf(CustomAttendanceSessionModel s) {
    if (s.isRecurring || s.scheduleType == 'recurring') return 'recurring';
    if (s.isDateRange) return 'date_range';
    return 'single';
  }

  static String _formatCategoryLabel(String cat) {
    switch (cat.toLowerCase()) {
      case 'prayer':
        return 'Ibadah / Sholat';
      case 'routine':
        return 'Pembiasaan / Apel';
      case 'extracurricular':
        return 'Ekstrakurikuler';
      case 'event':
        return 'Acara / Seminar';
      default:
        return cat.isNotEmpty ? cat.toUpperCase() : AppHelper.translate('activity');
    }
  }

  List<CustomAttendanceSessionModel> get _categoryFilteredSessions {
    final cat = selectedCategoryFilter.value;
    if (cat == 'all') return allSessions;
    return allSessions.where((s) => s.category == cat).toList();
  }

  List<CustomAttendanceSessionModel> get recurringSessions => _categoryFilteredSessions.where((s) => scheduleTypeOf(s) == 'recurring').toList();

  List<CustomAttendanceSessionModel> get singleDateSessions => _categoryFilteredSessions.where((s) => scheduleTypeOf(s) == 'single').toList();

  List<CustomAttendanceSessionModel> get dateRangeSessions => _categoryFilteredSessions.where((s) => scheduleTypeOf(s) == 'date_range').toList();

  List<CustomAttendanceSessionModel> get filteredSessions {
    final sched = selectedScheduleTypeFilter.value;
    final base = _categoryFilteredSessions;
    if (sched == 'all') return base;
    return base.where((s) => scheduleTypeOf(s) == sched).toList();
  }

  Map<String, List<MapEntry<StudentAdmissionModel, StudentEventStats>>> get groupedByClass {
    final map = <String, List<MapEntry<StudentAdmissionModel, StudentEventStats>>>{};
    for (final entry in filteredStudentDetails) {
      final cls = (entry.key.className != null && entry.key.className!.trim().isNotEmpty) ? entry.key.className!.trim() : AppHelper.translate('unassigned_class');
      map.putIfAbsent(cls, () => []).add(entry);
    }
    final sortedKeys = map.keys.toList()..sort();
    for (final k in sortedKeys) {
      map[k]!.sort((a, b) => (a.key.name ?? '').compareTo(b.key.name ?? ''));
    }
    return {for (final k in sortedKeys) k: map[k]!};
  }

  EventClassGroupSummary computeClassSummary(
    String className,
    List<MapEntry<StudentAdmissionModel, StudentEventStats>> entries,
  ) {
    int p = 0, e = 0, l = 0, le = 0, perm = 0, s = 0, a = 0;
    int diligent = 0, truant = 0;
    double sumPct = 0.0;
    int activeCount = 0;

    for (final item in entries) {
      final st = item.value;
      p += st.present;
      e += st.early;
      l += st.late;
      le += st.lateAndEarly;
      perm += st.permit;
      s += st.sick;
      a += st.absent;

      if (st.totalSessions > 0) {
        sumPct += st.percent;
        activeCount++;
      }
      if (st.totalSessions > 0 && st.absent == 0 && st.percent >= 85.0) {
        diligent++;
      }
      if (st.absent > 0 || st.skippingActivity > 0 || st.absentFromSchool > 0 || st.totalLateCombined >= 2 || st.totalEarlyCombined >= 2) {
        truant++;
      }
    }

    return EventClassGroupSummary(
      className: className,
      studentCount: entries.length,
      totalPresent: p,
      totalEarly: e,
      totalLate: l,
      totalLateAndEarly: le,
      totalPermit: perm,
      totalSick: s,
      totalAbsent: a,
      avgPercent: activeCount > 0 ? sumPct / activeCount : 0.0,
      diligentCount: diligent,
      truantCount: truant,
    );
  }

  List<MapEntry<StudentAdmissionModel, StudentEventStats>> get diligentStudentsList {
    final candidates = filteredStudentDetails
        .where(
          (e) => e.value.totalSessions > 0 && e.value.absent == 0 && e.value.percent >= 85.0,
        )
        .toList();

    candidates.sort((a, b) {
      final cmpScore = b.value.diligenceScore.compareTo(a.value.diligenceScore);
      if (cmpScore != 0) return cmpScore;
      final cmpPres = b.value.present.compareTo(a.value.present);
      if (cmpPres != 0) return cmpPres;
      return (a.key.name ?? '').compareTo(b.key.name ?? '');
    });
    return candidates;
  }

  List<MapEntry<StudentAdmissionModel, StudentEventStats>> get truantStudentsList {
    final candidates = filteredStudentDetails
        .where(
          (e) => e.value.absent > 0 || e.value.skippingActivity > 0 || e.value.absentFromSchool > 0 || e.value.totalLateCombined >= 2 || e.value.totalEarlyCombined >= 2,
        )
        .toList();

    candidates.sort((a, b) {
      final cmpTruancy = b.value.truancyScore.compareTo(a.value.truancyScore);
      if (cmpTruancy != 0) return cmpTruancy;
      return a.value.percent.compareTo(b.value.percent);
    });
    return candidates;
  }

  void toggleClassGroup(String className) {
    if (expandedClassGroups.contains(className)) {
      expandedClassGroups.remove(className);
    } else {
      expandedClassGroups.add(className);
    }
  }

  List<
    ({
      String label,
      double presentRatio,
      double permitSickRatio,
    })
  >
  get sessionTrendBars {
    if (summarizedSessions.isEmpty) return const [];
    final list = summarizedSessions.length > 10 ? summarizedSessions.sublist(summarizedSessions.length - 10) : summarizedSessions.toList();

    return list.map((s) {
      final stats = s['stats'] as Map<String, dynamic>;
      final int gp = (stats['present'] as int? ?? 0) + (stats['early'] as int? ?? 0) + (stats['late'] as int? ?? 0) + (stats['late_and_early'] as int? ?? 0);
      final int gps = (stats['permission'] as int? ?? 0) + (stats['sick'] as int? ?? 0);
      final int ga = stats['absent'] as int? ?? 0;
      final int gTotal = gp + gps + ga;

      final String rawDate = (s['date'] ?? '').toString();
      final String shortLabel = rawDate.length >= 6 ? rawDate.substring(0, 6).trim() : rawDate;

      return (
        label: shortLabel,
        presentRatio: gTotal > 0 ? gp / gTotal : 0.0,
        permitSickRatio: gTotal > 0 ? gps / gTotal : 0.0,
      );
    }).toList();
  }

  drp.DateRange _defaultRangeForSession(CustomAttendanceSessionModel session) {
    final today = DateTime.now();
    if (session.isRecurring) {
      return drp.DateRange(today, today);
    }
    if (session.isDateRange && session.endDate != null) {
      return drp.DateRange(session.date.toDate(), session.endDate!.toDate());
    }
    final d = session.date.toDate();
    return drp.DateRange(d, d);
  }

  @override
  void onInit() {
    super.onInit();
    final today = DateTime.now();
    if (initialSession != null) {
      activeSession.value = initialSession;
      selectedDateRange.value = _defaultRangeForSession(initialSession!);
    } else {
      selectedDateRange.value = drp.DateRange(today, today);
    }

    debounce(
      searchQuery,
      (_) => applyFilters(),
      time: const Duration(milliseconds: 250),
    );
    _fetchInitialData();
  }

  Future<void> _fetchInitialData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchClassrooms(),
        _fetchStudents(),
        fetchAllSessions(),
      ]);
      _updateManagePermission();
      await fetchReportData();
    } catch (e) {
      debugPrint("Error fetching initial custom report data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  void _updateManagePermission() {
    try {
      final currentUser = userController.userData.value;
      if (currentUser == null || currentUser.id == null) {
        canManageRecords.value = false;
        canManageActivities.value = false;
        canAccessRecap.value = false;
        canAccessAttendanceRecords.value = false;
        return;
      }

      final role = (currentUser.role ?? '').trim().toLowerCase();
      final isAdminOrPrincipal = CustomAttendanceSessionModel.isAdminOrPrincipalRole(role);

      // Tombol Manage Activities (Kelola Kegiatan) HANYA untuk Admin atau Principal
      canManageActivities.value = isAdminOrPrincipal;

      if (isAdminOrPrincipal) {
        canManageRecords.value = true;
        canAccessRecap.value = true;
        canAccessAttendanceRecords.value = true;
        return;
      }

      // Tombol Recap HANYA untuk Guru atau Staff yang ditugaskan & memiliki izin rekap
      final isTeacherOrStaff = CustomAttendanceSessionModel.isTeacherOrStaffRole(role);

      if (activeSession.value != null) {
        final s = activeSession.value!;
        final hasRecap = isTeacherOrStaff && s.canUserOverrideOrRecap(currentUser.id, role);
        canManageRecords.value = hasRecap;
        canAccessRecap.value = hasRecap;
        canAccessAttendanceRecords.value = hasRecap || s.canUserActAsOfficer(currentUser.id, role);
      } else {
        final hasRecap = isTeacherOrStaff && allSessions.any((s) => s.canUserOverrideOrRecap(currentUser.id, role));
        canManageRecords.value = hasRecap;
        canAccessRecap.value = hasRecap;
        canAccessAttendanceRecords.value = hasRecap || allSessions.any((s) => s.canUserActAsOfficer(currentUser.id, role));
      }
    } catch (e) {
      debugPrint('Error checking report permission: $e');
    }
  }

  Future<void> _fetchClassrooms() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      final classNames = classrooms.map((c) => c.name ?? 'Unknown').toSet().toList()..sort();
      availableClassrooms.assignAll([AppHelper.translate('all_classes'), ...classNames]);
    } catch (e) {
      availableClassrooms.assignAll([AppHelper.translate('all_classes')]);
    }
  }

  Future<void> _fetchStudents() async {
    final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
    final snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
    activeStudents = snap.docs.map((d) => StudentAdmissionModel.fromFirestore(d)).toList();
  }

  Future<void> fetchAllSessions() async {
    try {
      final snap = await dbRefs.customAttendancesRef.orderBy('date', descending: true).get();
      final list = snap.docs.map((doc) => CustomAttendanceSessionModel.fromFirestore(doc)).toList();

      list.sort((a, b) {
        if (a.isClosed != b.isClosed) return a.isClosed ? 1 : -1;
        if (a.isRecurring != b.isRecurring) return a.isRecurring ? -1 : 1;
        return b.date.compareTo(a.date);
      });

      allSessions.assignAll(list);

      if (activeSession.value == null && list.isNotEmpty) {
        final first = list.first;
        activeSession.value = first;
        selectedDateRange.value = _defaultRangeForSession(first);
      } else if (activeSession.value != null) {
        final updated = list.firstWhereOrNull(
          (s) => s.id == activeSession.value!.id,
        );
        if (updated != null) {
          activeSession.value = updated;
        }
      }
      _updateManagePermission();
    } catch (e) {
      debugPrint('Error fetching custom attendance sessions: $e');
    }
  }

  void updateDateRange(drp.DateRange range) {
    selectedDateRange.value = range;
    fetchReportData();
  }

  Future<void> selectSession(CustomAttendanceSessionModel? session) async {
    activeSession.value = session;
    _updateManagePermission();
    if (session != null && !session.isRecurring) {
      selectedDateRange.value = _defaultRangeForSession(session);
    }
    await fetchReportData();
  }

  void setCategoryFilter(String category) {
    selectedCategoryFilter.value = category;
    final currentList = filteredSessions;
    if (currentList.isNotEmpty && activeSession.value != null && !currentList.any((s) => s.id == activeSession.value?.id)) {
      selectSession(currentList.first);
    } else {
      fetchReportData();
    }
  }

  void setScheduleTypeFilter(String scheduleType) {
    selectedScheduleTypeFilter.value = scheduleType;
    final currentList = filteredSessions;
    if (currentList.isNotEmpty && activeSession.value != null && !currentList.any((s) => s.id == activeSession.value?.id)) {
      selectSession(currentList.first);
    } else {
      fetchReportData();
    }
  }

  void updateClassFilter(String className) {
    selectedClassroom.value = className;
    activeFilters.clear();
    applyFilters();
  }

  void toggleFilter(String mode) {
    if (mode == 'all') {
      activeFilters.clear();
    } else if (activeFilters.contains(mode)) {
      activeFilters.remove(mode);
    } else {
      activeFilters.add(mode);
    }
    applyFilters();
  }

  bool _isStudentTargeted(
    StudentAdmissionModel student,
    CustomAttendanceSessionModel session,
  ) {
    if (session.targetParticipants == 'teacher') return false;
    if (session.targetParticipants == 'selected_groups') {
      final groups = session.targetGroupIds ?? const [];
      if (groups.isEmpty) return true;
      return groups.contains(student.classroomId);
    }
    return true;
  }

  Future<void> fetchReportData() async {
    if (selectedDateRange.value == null) return;
    isLoading.value = true;

    try {
      rawStudentStats.clear();
      for (final student in activeStudents) {
        rawStudentStats[student] = StudentEventStats();
      }

      final DateTime start = DateTime(
        selectedDateRange.value!.start.year,
        selectedDateRange.value!.start.month,
        selectedDateRange.value!.start.day,
      );
      final DateTime end = DateTime(
        selectedDateRange.value!.end.year,
        selectedDateRange.value!.end.month,
        selectedDateRange.value!.end.day,
      );

      final List<CustomAttendanceSessionModel> targetSessions = activeSession.value != null ? [activeSession.value!] : filteredSessions;

      final List<({CustomAttendanceSessionModel session, DateTime date})> occurrences = [];

      int totalDays = end.difference(start).inDays + 1;
      if (totalDays > 45) totalDays = 45;

      for (final session in targetSessions) {
        if (!session.usesDateSubcollection) {
          final d = session.date.toDate();
          final dOnly = DateTime(d.year, d.month, d.day);
          if ((activeSession.value?.id == session.id) || (!dOnly.isBefore(start) && !dOnly.isAfter(end))) {
            occurrences.add((session: session, date: dOnly));
          }
        } else {
          for (int i = 0; i < totalDays; i++) {
            final cur = start.add(Duration(days: i));
            if (session.isActiveOnDate(cur)) {
              occurrences.add((session: session, date: cur));
            }
          }
          if (occurrences.where((o) => o.session.id == session.id).isEmpty && activeSession.value?.id == session.id) {
            final fallbackDate = session.isDateRange
                ? DateTime(
                    session.date.toDate().year,
                    session.date.toDate().month,
                    session.date.toDate().day,
                  )
                : start;
            occurrences.add((session: session, date: fallbackDate));
          }
        }
      }

      occurrences.sort((a, b) => a.date.compareTo(b.date));

      final sessionsSummaryList = <Map<String, dynamic>>[];

      final Map<String, StudentAdmissionModel> studentMap = {};
      for (final student in activeStudents) {
        final uid = student.userId ?? '';
        if (uid.isNotEmpty) {
          studentMap[uid] = student;
        }
      }

      // Ambil dokumen rekap per kelas (daily_records/{dd-MM-yyyy}/recaps/{classroomId})
      // Hanya rekap yang sudah difinalisasi (isFinalized == true) yang dihitung ke dalam laporan,
      // sama persis dengan InstitutionAttendanceReportController sehingga hari libur / tanggal
      // yang belum direkap tidak pernah menjadikan siswa Alpa.
      final resultsPerOccurrence = await Future.wait(
        occurrences.map((occ) async {
          final dateStr = DateFormat('dd-MM-yyyy').format(occ.date);
          final recapsSnap = await occ.session.getRecapsCollection(dbRefs, dateStr).get();
          return recapsSnap;
        }),
      );

      for (int idx = 0; idx < occurrences.length; idx++) {
        final occ = occurrences[idx];
        final session = occ.session;
        final occDate = occ.date;
        final dateStrDdMmYyyy = DateFormat('dd-MM-yyyy').format(occDate);
        final recapSnap = resultsPerOccurrence[idx];

        final List<CustomAttendanceRecapModel> finalizedClassRecaps = recapSnap.docs.map((rDoc) => CustomAttendanceRecapModel.fromFirestore(rDoc)).where((recapModel) => recapModel.isFinalized).toList();

        // Jika pada tanggal tersebut belum ada rekap kelas yang difinalisasi (misal hari libur),
        // lewati tanggal tersebut agar siswa tidak masuk ke status Alpa.
        if (finalizedClassRecaps.isEmpty) continue;

        int p = 0, e = 0, l = 0, le = 0, s = 0, perm = 0, a = 0, skip = 0, absSchool = 0;

        for (final recapModel in finalizedClassRecaps) {
          recapModel.attendanceData.forEach((uid, recapDetail) {
            final student = studentMap[uid];
            if (student == null) return;
            if (!_isStudentTargeted(student, session)) return;

            String finalStatus = recapDetail.finalStatus.trim().toLowerCase();
            if (finalStatus.isEmpty || finalStatus == 'none' || finalStatus == 'not_set') {
              return;
            }
            if (finalStatus == 'excused' || finalStatus == 'menstruation' || finalStatus == 'dispensation') {
              finalStatus = 'permission';
            }

            final DateTime? inTime = recapDetail.checkIn.time?.toDate();
            final DateTime? outTime = recapDetail.checkOut.time?.toDate();

            rawStudentStats[student]?.incrementStatus(finalStatus);
            rawStudentStats[student]?.history.add(
              EventSessionAttendanceDetail(
                sessionId: session.id,
                dateKeyDdMmYyyy: dateStrDdMmYyyy,
                date: occDate,
                title: session.title,
                category: session.category,
                isRecurring: session.usesDateSubcollection,
                finalStatus: finalStatus,
                inTime: inTime,
                outTime: outTime,
                scannedBy: recapDetail.editedByName ?? (recapDetail.checkIn.scanned ? 'QR Scanner' : null),
                classroomId: recapModel.classroomId,
                notes: recapDetail.notes,
              ),
            );

            if (finalStatus == 'present') {
              p++;
            } else if (finalStatus == 'early') {
              e++;
            } else if (finalStatus == 'late') {
              l++;
            } else if (finalStatus == 'late_and_early') {
              le++;
            } else if (finalStatus == 'sick') {
              s++;
            } else if (finalStatus == 'permission') {
              perm++;
            } else if (finalStatus == 'skipping_activity') {
              skip++;
              a++;
            } else if (finalStatus == 'absent_from_school') {
              absSchool++;
              a++;
            } else {
              a++;
            }
          });
        }

        if (p + e + l + le + s + perm + a > 0) {
          sessionsSummaryList.add({
            'session_id': session.id,
            'date_key': dateStrDdMmYyyy,
            'date': DateFormat('dd MMM yyyy').format(occDate),
            'title': session.title,
            'category': session.category,
            'stats': {
              'present': p,
              'early': e,
              'late': l,
              'late_and_early': le,
              'sick': s,
              'permission': perm,
              'absent': a,
              'skipping_activity': skip,
              'absent_from_school': absSchool,
            },
          });
        }
      }

      summarizedSessions.assignAll(sessionsSummaryList);
      activeFilters.clear();
      applyFilters();
    } catch (e) {
      debugPrint("Error calculating custom attendance report: $e");
    } finally {
      isLoading.value = false;
    }
  }

  void applyFilters() {
    final query = searchQuery.value.toLowerCase().trim();
    final classFilter = selectedClassroom.value;

    final baseResults = rawStudentStats.entries.where((entry) {
      final student = entry.key;
      final stats = entry.value;
      if (stats.totalSessions == 0 && activeSession.value != null) {
        if (!_isStudentTargeted(student, activeSession.value!)) {
          return false;
        }
      }
      if (query.isNotEmpty && !(student.name?.toLowerCase().contains(query) ?? false) && !(student.className?.toLowerCase().contains(query) ?? false)) {
        return false;
      }
      if (classFilter != AppHelper.translate('all_classes') && classFilter != 'Semua Kelas' && classFilter != 'All Classes' && student.className != classFilter) {
        return false;
      }
      return true;
    }).toList();

    int p = 0, e = 0, l = 0, le = 0, s = 0, perm = 0, a = 0, skip = 0, absSchool = 0;
    for (final entry in baseResults) {
      p += entry.value.present;
      e += entry.value.early;
      l += entry.value.late;
      le += entry.value.lateAndEarly;
      s += entry.value.sick;
      perm += entry.value.permit;
      a += entry.value.absent;
      skip += entry.value.skippingActivity;
      absSchool += entry.value.absentFromSchool;
    }

    totalPresent.value = p;
    totalEarly.value = e;
    totalLate.value = l;
    totalLateAndEarly.value = le;
    totalSick.value = s;
    totalPermission.value = perm;
    totalAbsent.value = a;
    totalSkippingActivity.value = skip;
    totalAbsentFromSchool.value = absSchool;

    var finalResults = baseResults;
    if (activeFilters.isNotEmpty) {
      finalResults = baseResults.where((entry) {
        bool match = false;
        if (activeFilters.contains('present') && entry.value.present > 0) {
          match = true;
        }
        if (activeFilters.contains('early') && entry.value.early > 0) {
          match = true;
        }
        if (activeFilters.contains('late') && entry.value.late > 0) {
          match = true;
        }
        if (activeFilters.contains('late_and_early') && entry.value.lateAndEarly > 0) {
          match = true;
        }
        if (activeFilters.contains('permission') && entry.value.permit > 0) {
          match = true;
        }
        if (activeFilters.contains('sick') && entry.value.sick > 0) {
          match = true;
        }
        if (activeFilters.contains('skipping_activity') && entry.value.skippingActivity > 0) {
          match = true;
        }
        if (activeFilters.contains('absent_from_school') && entry.value.absentFromSchool > 0) {
          match = true;
        }
        if (activeFilters.contains('absent') && entry.value.absent > 0) {
          match = true;
        }
        return match;
      }).toList();
    }

    finalResults.sort((a, b) => (a.key.name ?? '').compareTo(b.key.name ?? ''));
    filteredStudentDetails.assignAll(finalResults);

    if (expandedClassGroups.isEmpty && finalResults.isNotEmpty) {
      final classes = finalResults.map((e) => e.key.className ?? '-').toSet().toList()..sort();
      expandedClassGroups.addAll(classes.take(2));
    }
  }

  Future<void> updateStudentSessionStatus({
    required StudentAdmissionModel student,
    required EventSessionAttendanceDetail detail,
    required String newStatus, // 'present', 'late', 'permission', 'sick', 'absent'
  }) async {
    if (!canManageRecords.value) return;
    final uid = student.userId ?? '';
    if (uid.isEmpty) return;

    try {
      final session = allSessions.firstWhereOrNull(
        (s) => s.id == detail.sessionId,
      );

      final currentUser = userController.userData.value;
      if (session != null && !session.canUserOverrideOrRecap(currentUser?.id, currentUser?.role)) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            AppHelper.translate('not_authorized_officer_modify_recap'),
          );
        }
        return;
      }

      final CollectionReference colRef = session != null ? session.getRecordsCollection(dbRefs, detail.dateKeyDdMmYyyy) : dbRefs.customAttendanceRecordsRef(sessionId: detail.sessionId);

      final docRef = colRef.doc(uid);

      if (newStatus == 'absent') {
        await docRef.delete();
      } else {
        final nowTs = Timestamp.now();
        // Pastikan dokumen perantara `daily_records/{date}` tercatat jika menggunakan subcollection
        if (session != null && session.usesDateSubcollection) {
          await dbRefs.customAttendancesRef.doc(session.id).collection('daily_records').doc(detail.dateKeyDdMmYyyy).set({
            'date_id': detail.dateKeyDdMmYyyy,
            'updated_at': nowTs,
          }, SetOptions(merge: true));
        }

        final payload = <String, dynamic>{
          'student_name': student.name ?? AppHelper.translate('students'),
          'barcode': uid,
          'check_in_time': detail.inTime != null ? Timestamp.fromDate(detail.inTime!) : nowTs,
          'check_in_status': newStatus,
          'status': newStatus,
          'scanned_by': 'Manual Recap Officer',
        };
        await docRef.set(payload, SetOptions(merge: true));
      }

      // Sinkronkan juga ke dokumen rekap per kelas yang sudah difinalisasi agar laporan langsung ter-update
      if (session != null && detail.classroomId != null && detail.classroomId!.isNotEmpty) {
        final recapRef = session.getRecapsCollection(dbRefs, detail.dateKeyDdMmYyyy).doc(detail.classroomId);
        await recapRef.set({
          'updated_at': Timestamp.now(),
          'attendance_data': {
            uid: {
              'final_status': newStatus,
            },
          },
        }, SetOptions(merge: true));
      }

      await fetchReportData();
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("data_updated"));
      }
    } catch (e) {
      debugPrint('Error updating student event status: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_to_save_data"));
      }
    }
  }

  String _buildUnicodeBar(double percent, {int width = 10}) {
    final clamped = percent.clamp(0.0, 100.0);
    final filled = ((clamped / 100.0) * width).round().clamp(0, width);
    final empty = width - filled;
    return '${'█' * filled}${'░' * empty} ${clamped.toStringAsFixed(1)}%';
  }

  Future<void> exportToExcel() async {
    if (isExporting.value) return;
    if (filteredStudentDetails.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("no_data_to_export"));
      }
      return;
    }

    isExporting.value = true;
    exportStatusMessage.value = AppHelper.translate('preparing_sheet_1_class_stats');
    await Future.delayed(const Duration(milliseconds: 60));

    try {
      final excel = excel_package.Excel.createExcel();
      const String classStatSheetName = 'Statistik_Per_Kelas';
      const String summarySheetName = 'Rekap_Siswa_Per_Kelas';
      const String insightSheetName = 'Analitik_Rajin_&_Bolos';

      final excel_package.Sheet statSheet = excel[classStatSheetName];
      final excel_package.Sheet sheet = excel[summarySheetName];
      final excel_package.Sheet insightSheet = excel[insightSheetName];

      excel.setDefaultSheet(classStatSheetName);
      if (excel.tables.keys.contains('Sheet1')) {
        excel.delete('Sheet1');
      }

      final titleStyle = excel_package.CellStyle(
        bold: true,
        fontSize: 14,
        fontColorHex: excel_package.ExcelColor.fromHexString('#1E293B'),
      );
      final metaLabelStyle = excel_package.CellStyle(
        bold: true,
        fontColorHex: excel_package.ExcelColor.fromHexString('#475569'),
      );
      final headerStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#4F46E5'),
        fontColorHex: excel_package.ExcelColor.white,
      );
      final classBannerStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#EEF2FF'),
        fontColorHex: excel_package.ExcelColor.fromHexString('#312E81'),
      );
      final classAverageStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#F1F5F9'),
        fontColorHex: excel_package.ExcelColor.fromHexString('#0F172A'),
      );
      final centerDataStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
      );
      final leftDataStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
      );
      final greenGraphStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
        fontColorHex: excel_package.ExcelColor.fromHexString('#059669'),
        bold: true,
      );
      final amberGraphStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
        fontColorHex: excel_package.ExcelColor.fromHexString('#D97706'),
        bold: true,
      );
      final redGraphStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
        fontColorHex: excel_package.ExcelColor.fromHexString('#E11D48'),
        bold: true,
      );

      final filledGreenBarCell = excel_package.CellStyle(
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#10B981'),
        fontColorHex: excel_package.ExcelColor.white,
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );
      final filledAmberBarCell = excel_package.CellStyle(
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#F59E0B'),
        fontColorHex: excel_package.ExcelColor.white,
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );
      final filledRedBarCell = excel_package.CellStyle(
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#F43F5E'),
        fontColorHex: excel_package.ExcelColor.white,
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );
      final emptyBarCell = excel_package.CellStyle(
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#F1F5F9'),
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );

      final String sessionName = activeSession.value?.title ?? AppHelper.translate('all_activities');
      final String dateRangeStr = selectedDateRange.value != null ? "${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.end)}" : AppHelper.translate('all_time');

      final grouped = groupedByClass;
      final List<EventClassGroupSummary> classSummaries = grouped.entries.map((e) => computeClassSummary(e.key, e.value)).toList();

      statSheet.setColumnWidth(0, 6.0);
      statSheet.setColumnWidth(1, 20.0);
      for (int c = 2; c <= 12; c++) {
        statSheet.setColumnWidth(c, 13.0);
      }
      statSheet.setColumnWidth(13, 22.0);
      for (int c = 14; c <= 23; c++) {
        statSheet.setColumnWidth(c, 4.5);
      }

      statSheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue(
        "LAPORAN KEHADIRAN KEGIATAN: ${sessionName.toUpperCase()}",
      );
      statSheet.cell(excel_package.CellIndex.indexByString("A1")).cellStyle = titleStyle;

      statSheet.cell(excel_package.CellIndex.indexByString("A3")).value = excel_package.TextCellValue(AppHelper.translate('period_label'));
      statSheet.cell(excel_package.CellIndex.indexByString("B3")).value = excel_package.TextCellValue(": $dateRangeStr");
      statSheet.cell(excel_package.CellIndex.indexByString("A3")).cellStyle = metaLabelStyle;

      statSheet.cell(excel_package.CellIndex.indexByString("A4")).value = excel_package.TextCellValue(AppHelper.translate('average_attendance'));
      statSheet.cell(excel_package.CellIndex.indexByString("B4")).value = excel_package.TextCellValue(": ${overallRate.toStringAsFixed(1)}%");
      statSheet.cell(excel_package.CellIndex.indexByString("A4")).cellStyle = metaLabelStyle;

      int sRow = 6;
      final List<String> statHeaders = [
        'No',
        AppHelper.translate('class_name_col'),
        AppHelper.translate('student_count_col'),
        AppHelper.translate('present_p_col'),
        AppHelper.translate('early_short'),
        AppHelper.translate('late_short'),
        'T&C',
        AppHelper.translate('permit_i_col'),
        AppHelper.translate('sick_s_col'),
        AppHelper.translate('absent_a_col'),
        'Rata2 %',
        AppHelper.translate('diligent_students_col'),
        'Rawan Absen',
        'Grafik Kehadiran',
        '10%',
        '20%',
        '30%',
        '40%',
        '50%',
        '60%',
        '70%',
        '80%',
        '90%',
        '100%',
      ];

      for (int c = 0; c < statHeaders.length; c++) {
        final cell = statSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: c,
            rowIndex: sRow,
          ),
        );
        cell.value = excel_package.TextCellValue(statHeaders[c]);
        cell.cellStyle = headerStyle;
      }
      sRow++;

      for (int i = 0; i < classSummaries.length; i++) {
        final cs = classSummaries[i];
        final List<dynamic> baseVals = [
          (i + 1).toString(),
          cs.className,
          cs.studentCount,
          cs.totalPresent,
          cs.totalEarly,
          cs.totalLate,
          cs.totalLateAndEarly,
          cs.totalPermit,
          cs.totalSick,
          cs.totalAbsent,
          '${cs.avgPercent.toStringAsFixed(1)}%',
          cs.diligentCount,
          cs.truantCount,
          _buildUnicodeBar(cs.avgPercent),
        ];

        for (int c = 0; c < baseVals.length; c++) {
          final cell = statSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: sRow,
            ),
          );
          cell.value = excel_package.TextCellValue(baseVals[c].toString());
          if (c == 13) {
            cell.cellStyle = cs.avgPercent >= 80 ? greenGraphStyle : (cs.avgPercent >= 60 ? amberGraphStyle : redGraphStyle);
          } else {
            cell.cellStyle = (c == 1) ? leftDataStyle : centerDataStyle;
          }
        }

        final int activeBlocks = ((cs.avgPercent / 10.0).round()).clamp(0, 10);
        final activeStyle = cs.avgPercent >= 80 ? filledGreenBarCell : (cs.avgPercent >= 60 ? filledAmberBarCell : filledRedBarCell);

        for (int b = 0; b < 10; b++) {
          final barCell = statSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: 14 + b,
              rowIndex: sRow,
            ),
          );
          barCell.value = excel_package.TextCellValue(
            b < activeBlocks ? '■' : '',
          );
          barCell.cellStyle = b < activeBlocks ? activeStyle : emptyBarCell;
        }
        sRow++;
      }

      exportStatusMessage.value = AppHelper.translate('preparing_sheet_2_student_recap');
      await Future.delayed(const Duration(milliseconds: 40));

      sheet.setColumnWidth(0, 6.0);
      sheet.setColumnWidth(1, 32.0);
      sheet.setColumnWidth(2, 14.0);
      for (int i = 3; i <= 10; i++) {
        sheet.setColumnWidth(i, 12.0);
      }
      sheet.setColumnWidth(11, 22.0);

      sheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue(
        "REKAPITULASI KEHADIRAN KEGIATAN PER KELAS: ${sessionName.toUpperCase()}",
      );
      sheet.cell(excel_package.CellIndex.indexByString("A1")).cellStyle = titleStyle;

      int rowIndex = 3;
      final List<String> headers = [
        'No',
        AppHelper.translate('student_name'),
        AppHelper.translate('class_label'),
        AppHelper.translate('present_p_col'),
        AppHelper.translate('early_short'),
        AppHelper.translate('late_short'),
        AppHelper.translate('late_and_early_short'),
        AppHelper.translate('permit_i_col'),
        AppHelper.translate('sick_s_col'),
        AppHelper.translate('absent_a_col'),
        AppHelper.translate('present_pct_col'),
        'Grafik Kehadiran',
      ];

      for (final cs in classSummaries) {
        final entries = grouped[cs.className]!;

        final bannerCell = sheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: 0,
            rowIndex: rowIndex,
          ),
        );
        bannerCell.value = excel_package.TextCellValue(
          "${AppHelper.translate('class_label').toUpperCase()}: ${cs.className} (${cs.studentCount} ${AppHelper.translate('students')})  |  ${AppHelper.translate('average_attendance')}: ${cs.avgPercent.toStringAsFixed(1)}%",
        );
        for (int c = 0; c < headers.length; c++) {
          sheet
                  .cell(
                    excel_package.CellIndex.indexByColumnRow(
                      columnIndex: c,
                      rowIndex: rowIndex,
                    ),
                  )
                  .cellStyle =
              classBannerStyle;
        }
        rowIndex++;

        for (int i = 0; i < headers.length; i++) {
          final cell = sheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: i,
              rowIndex: rowIndex,
            ),
          );
          cell.value = excel_package.TextCellValue(headers[i]);
          cell.cellStyle = headerStyle;
        }
        rowIndex++;

        int no = 1;
        for (final entry in entries) {
          final student = entry.key;
          final stats = entry.value;

          final List<dynamic> rowData = [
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
            _buildUnicodeBar(stats.percent),
          ];

          for (int colIndex = 0; colIndex < rowData.length; colIndex++) {
            final cell = sheet.cell(
              excel_package.CellIndex.indexByColumnRow(
                columnIndex: colIndex,
                rowIndex: rowIndex,
              ),
            );
            cell.value = excel_package.TextCellValue(
              rowData[colIndex].toString(),
            );
            if (colIndex == 11) {
              cell.cellStyle = stats.percent >= 80 ? greenGraphStyle : (stats.percent >= 60 ? amberGraphStyle : redGraphStyle);
            } else {
              cell.cellStyle = (colIndex == 1) ? leftDataStyle : centerDataStyle;
            }
          }
          rowIndex++;
          no++;
        }

        final List<dynamic> avgRow = [
          '',
          'TOTAL & RATA-RATA KELAS ${cs.className}',
          '${cs.studentCount} ${AppHelper.translate('students')}',
          cs.totalPresent,
          cs.totalEarly,
          cs.totalLate,
          cs.totalLateAndEarly,
          cs.totalPermit,
          cs.totalSick,
          cs.totalAbsent,
          '${cs.avgPercent.toStringAsFixed(1)}%',
          _buildUnicodeBar(cs.avgPercent),
        ];

        for (int c = 0; c < avgRow.length; c++) {
          final cell = sheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: rowIndex,
            ),
          );
          cell.value = excel_package.TextCellValue(avgRow[c].toString());
          cell.cellStyle = classAverageStyle;
        }
        rowIndex += 2;
      }

      insightSheet.setColumnWidth(0, 6.0);
      insightSheet.setColumnWidth(1, 30.0);
      insightSheet.setColumnWidth(2, 14.0);
      insightSheet.setColumnWidth(3, 14.0);
      insightSheet.setColumnWidth(4, 14.0);
      insightSheet.setColumnWidth(5, 16.0);

      insightSheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue(
        "ANALITIK SISWA TELADAN & RAWAN ABSEN KEGIATAN",
      );
      insightSheet.cell(excel_package.CellIndex.indexByString("A1")).cellStyle = titleStyle;

      int iRow = 3;
      final insightHeaders = [
        'No',
        AppHelper.translate('student_name'),
        AppHelper.translate('class_label'),
        AppHelper.translate('on_time_present'),
        AppHelper.translate('absent_a_col'),
        '% Kehadiran',
      ];

      insightSheet
          .cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: 0,
              rowIndex: iRow,
            ),
          )
          .value = excel_package.TextCellValue(
        "A. DAFTAR SISWA PALING RAJIN / TELADAN",
      );
      iRow++;

      for (int c = 0; c < insightHeaders.length; c++) {
        final cell = insightSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: c,
            rowIndex: iRow,
          ),
        );
        cell.value = excel_package.TextCellValue(insightHeaders[c]);
        cell.cellStyle = headerStyle;
      }
      iRow++;

      final diligent = diligentStudentsList.take(30).toList();
      for (int i = 0; i < diligent.length; i++) {
        final st = diligent[i].key;
        final s = diligent[i].value;
        final vals = [
          (i + 1).toString(),
          st.name ?? '-',
          st.className ?? '-',
          s.present.toString(),
          s.absent.toString(),
          '${s.percent.toStringAsFixed(1)}%',
        ];
        for (int c = 0; c < vals.length; c++) {
          final cell = insightSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: iRow,
            ),
          );
          cell.value = excel_package.TextCellValue(vals[c]);
          cell.cellStyle = c == 1 ? leftDataStyle : centerDataStyle;
        }
        iRow++;
      }

      iRow += 2;
      insightSheet
          .cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: 0,
              rowIndex: iRow,
            ),
          )
          .value = excel_package.TextCellValue(
        "B. DAFTAR SISWA SERING ABSEN / PERLU PEMBINAAN",
      );
      iRow++;

      for (int c = 0; c < insightHeaders.length; c++) {
        final cell = insightSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: c,
            rowIndex: iRow,
          ),
        );
        cell.value = excel_package.TextCellValue(insightHeaders[c]);
        cell.cellStyle = headerStyle;
      }
      iRow++;

      final truant = truantStudentsList.take(30).toList();
      for (int i = 0; i < truant.length; i++) {
        final st = truant[i].key;
        final s = truant[i].value;
        final vals = [
          (i + 1).toString(),
          st.name ?? '-',
          st.className ?? '-',
          s.present.toString(),
          s.absent.toString(),
          '${s.percent.toStringAsFixed(1)}%',
        ];
        for (int c = 0; c < vals.length; c++) {
          final cell = insightSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: iRow,
            ),
          );
          cell.value = excel_package.TextCellValue(vals[c]);
          cell.cellStyle = c == 1 ? leftDataStyle : centerDataStyle;
        }
        iRow++;
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        final safeTitle = sessionName.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_').toLowerCase();
        final fileName = 'laporan_kegiatan_${safeTitle}_${DateFormat('ddMMyyyy').format(DateTime.now())}';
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
          AppSnackbar.success(
            context,
            AppHelper.translate("excel_exported_successfully"),
          );
        }
      }
    } catch (e) {
      debugPrint('Error exporting event report: $e');
    } finally {
      isExporting.value = false;
      exportStatusMessage.value = '';
    }
  }

  // ===========================================================================
  // 2. EXPORT / PRINT PDF:
  //    - GRAFIK VEKTOR RESOLUSI INFINITE (DONUT BEZIER + TREND BAR SESI KEGIATAN)
  //    - TABEL STATISTIK MENCAKUP 100% SEMUA KELAS (AUTO-PAGINATED)
  //    - ANALISIS KEDISIPLINAN SISWA TELADAN VS RAWAN / PRIORITAS PEMBINAAN
  //    - REKAPITULASI PER KELAS & MATRIKS SESI KEGIATAN DINAMIS (S1..SN)
  // ===========================================================================
  Future<void> exportToPdf() async {
    if (isExporting.value || isExportingPdf.value) return;

    if (filteredStudentDetails.isEmpty) {
      if (context.mounted) {
        AppSnackbar.warning(
          context,
          AppHelper.translate("no_data_to_export"),
        );
      }
      return;
    }

    isExportingPdf.value = true;
    exportStatusMessage.value = AppHelper.translate("compiling_vector_graphics_and_layout");
    await Future.delayed(const Duration(milliseconds: 80));

    try {
      final schoolName = settingController.schoolSetting.value?.name ?? 'Institusi Pendidikan';
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '-';
      final range = selectedDateRange.value;
      final periodStr = range != null ? "${DateFormat('dd MMM yyyy').format(range.start)} - ${DateFormat('dd MMM yyyy').format(range.end)}" : "-";

      final sessionObj = activeSession.value;
      final String activityTitle = sessionObj != null ? sessionObj.title : "${AppHelper.translate('all_activities')} (${filteredSessions.length} ${AppHelper.translate('session')})";
      final String scheduleTypeLabel = sessionObj != null
          ? (sessionObj.isRecurring ? "Rutin / Mingguan (${sessionObj.formattedScheduleLabel})" : (sessionObj.isDateRange ? "Rentang Tanggal (${sessionObj.formattedScheduleLabel})" : "Satu Tanggal (${sessionObj.formattedScheduleLabel})"))
          : (selectedScheduleTypeFilter.value == 'recurring'
                ? AppHelper.translate('recurring_short')
                : (selectedScheduleTypeFilter.value == 'single' ? AppHelper.translate('one_time_date') : (selectedScheduleTypeFilter.value == 'date_range' ? AppHelper.translate('date_range') : AppHelper.translate('all_schedules'))));

      final String categoryLabel = sessionObj != null ? _formatCategoryLabel(sessionObj.category) : (selectedCategoryFilter.value == 'all' ? AppHelper.translate('all') : _formatCategoryLabel(selectedCategoryFilter.value));

      final grouped = groupedByClass;
      final classSummaries = <EventClassGroupSummary>[];
      for (final entry in grouped.entries) {
        classSummaries.add(computeClassSummary(entry.key, entry.value));
      }

      exportStatusMessage.value = AppHelper.translate("rendering_pages_and_tables_to_pdf");
      await Future.delayed(const Duration(milliseconds: 60));

      final pdfBuilder = _PureDartCustomAttendancePdfBuilder(
        schoolName: schoolName,
        runningYear: runningYear,
        periodStr: periodStr,
        activityTitle: activityTitle,
        scheduleTypeLabel: scheduleTypeLabel,
        categoryLabel: categoryLabel,
        classFilter: selectedClassroom.value,
        overallRate: overallRate,
        totalPresent: totalPresent.value,
        totalEarly: totalEarly.value,
        totalLate: totalLate.value,
        totalLateAndEarly: totalLateAndEarly.value,
        totalPermission: totalPermission.value,
        totalSick: totalSick.value,
        totalAbsent: totalAbsent.value,
        totalStudentsCount: filteredStudentDetails.length,
        totalSessionsCount: summarizedSessions.length,
        groupedByClass: grouped,
        classSummaries: classSummaries,
        diligentStudents: diligentStudentsList,
        truantStudents: truantStudentsList,
        summarizedSessions: summarizedSessions.toList(),
        trendBars: sessionTrendBars,
      );

      final Uint8List pdfBytes = pdfBuilder.buildPdfBytes();

      exportStatusMessage.value = AppHelper.translate("saving_pdf_document");
      await Future.delayed(const Duration(milliseconds: 40));

      final String safeSession = (sessionObj?.title ?? 'Semua_Kegiatan').replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_').toLowerCase();
      final String safeDate = DateFormat('dd-MM-yyyy').format(DateTime.now());
      final String fileName = 'Laporan_Kegiatan_PDF_${safeSession}_$safeDate';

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
        AppSnackbar.success(
          context,
          AppHelper.translate("pdf_report_printed_successfully"),
        );
      }
    } catch (e) {
      debugPrint("Export Custom Attendance PDF Error: $e");
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate("failed_export_pdf")}: $e",
        );
      }
    } finally {
      isExportingPdf.value = false;
      exportStatusMessage.value = '';
    }
  }
}

// =============================================================================
// PURE DART PDF 1.4 VECTOR GENERATOR ENGINE (CUSTOM ATTENDANCE REPORT)
// Mendukung Grafik Vektor Resolusi Tak Terbatas (Donut Chart Cubic Bezier,
// Stacked Bar Chart Tren Sesi Kegiatan, Inline Progress Bar, Auto-Pagination
// 100% Kelas, Analisis Siswa Teladan vs Rawan, Rekap Kelas, & Matriks Sesi).
// =============================================================================
class _PureDartCustomAttendancePdfBuilder {
  final String schoolName;
  final String runningYear;
  final String periodStr;
  final String activityTitle;
  final String scheduleTypeLabel;
  final String categoryLabel;
  final String classFilter;
  final double overallRate;

  final int totalPresent;
  final int totalEarly;
  final int totalLate;
  final int totalLateAndEarly;
  final int totalPermission;
  final int totalSick;
  final int totalAbsent;
  final int totalStudentsCount;
  final int totalSessionsCount;

  final Map<String, List<MapEntry<StudentAdmissionModel, StudentEventStats>>> groupedByClass;
  final List<EventClassGroupSummary> classSummaries;
  final List<MapEntry<StudentAdmissionModel, StudentEventStats>> diligentStudents;
  final List<MapEntry<StudentAdmissionModel, StudentEventStats>> truantStudents;
  final List<Map<String, dynamic>> summarizedSessions;
  final List<
    ({
      String label,
      double presentRatio,
      double permitSickRatio,
    })
  >
  trendBars;

  static const double pageW = 841.89; // A4 Landscape width (pt)
  static const double pageH = 595.28; // A4 Landscape height (pt)
  static const double margin = 24.0;

  final List<StringBuffer> _pages = [];

  _PureDartCustomAttendancePdfBuilder({
    required this.schoolName,
    required this.runningYear,
    required this.periodStr,
    required this.activityTitle,
    required this.scheduleTypeLabel,
    required this.categoryLabel,
    required this.classFilter,
    required this.overallRate,
    required this.totalPresent,
    required this.totalEarly,
    required this.totalLate,
    required this.totalLateAndEarly,
    required this.totalPermission,
    required this.totalSick,
    required this.totalAbsent,
    required this.totalStudentsCount,
    required this.totalSessionsCount,
    required this.groupedByClass,
    required this.classSummaries,
    required this.diligentStudents,
    required this.truantStudents,
    required this.summarizedSessions,
    required this.trendBars,
  });

  StringBuffer _newPage() {
    final buf = StringBuffer();
    _pages.add(buf);
    return buf;
  }

  static double _py(double topY, [double h = 0]) => pageH - topY - h;

  static String _esc(String text) {
    final sanitized = text.replaceAll('•', '-').replaceAll('–', '-').replaceAll('—', '-').replaceAll('’', "'").replaceAll('“', '"').replaceAll('”', '"').replaceAll('≥', '>=').replaceAll('≤', '<=').replaceAll(RegExp(r'[^\x20-\x7E\xA0-\xFF]'), '');
    return sanitized.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
  }

  static String _trunc(String s, int maxChars) {
    final clean = s.trim();
    if (clean.length <= maxChars) return clean;
    if (maxChars <= 3) return clean.substring(0, maxChars);
    return '${clean.substring(0, maxChars - 2)}..';
  }

  static double _estTextW(String text, double fontSize) {
    return text.length * fontSize * 0.50;
  }

  void _fillRect(
    StringBuffer b,
    double x,
    double topY,
    double w,
    double h,
    String rgb,
  ) {
    b.writeln(
      '$rgb rg ${x.toStringAsFixed(2)} ${_py(topY, h).toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re f',
    );
  }

  void _strokeRect(
    StringBuffer b,
    double x,
    double topY,
    double w,
    double h,
    String rgb, [
    double lineW = 0.5,
  ]) {
    b.writeln(
      '${lineW.toStringAsFixed(2)} w $rgb RG ${x.toStringAsFixed(2)} ${_py(topY, h).toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re S',
    );
  }

  void _fillAndStrokeRect(
    StringBuffer b,
    double x,
    double topY,
    double w,
    double h,
    String fillRgb,
    String strokeRgb, [
    double lineW = 0.5,
  ]) {
    b.writeln(
      '${lineW.toStringAsFixed(2)} w $fillRgb rg $strokeRgb RG ${x.toStringAsFixed(2)} ${_py(topY, h).toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re B',
    );
  }

  void _drawLine(
    StringBuffer b,
    double x1,
    double topY1,
    double x2,
    double topY2,
    String rgb, [
    double lineW = 0.5,
  ]) {
    b.writeln(
      '${lineW.toStringAsFixed(2)} w $rgb RG ${x1.toStringAsFixed(2)} ${_py(topY1).toStringAsFixed(2)} m ${x2.toStringAsFixed(2)} ${_py(topY2).toStringAsFixed(2)} l S',
    );
  }

  void _drawText(
    StringBuffer b,
    String text,
    double x,
    double topY, {
    double size = 8.0,
    bool bold = false,
    String rgb = '0.06 0.09 0.16',
    String align = 'left',
    double? maxW,
  }) {
    String display = text;
    if (maxW != null && maxW > 0) {
      final int maxChars = (maxW / (size * 0.50)).floor();
      if (maxChars > 0 && display.length > maxChars) {
        display = _trunc(display, maxChars);
      }
    }
    double drawX = x;
    if (align == 'center' || align == 'right') {
      final double tw = _estTextW(display, size);
      if (align == 'center') drawX = x - (tw / 2.0);
      if (align == 'right') drawX = x - tw;
    }
    final String fontRef = bold ? '/F2' : '/F1';
    final double baselineY = _py(topY) - (size * 0.78);
    b.writeln(
      'BT $fontRef ${size.toStringAsFixed(2)} Tf $rgb rg ${drawX.toStringAsFixed(2)} ${baselineY.toStringAsFixed(2)} Td (${_esc(display)}) Tj ET',
    );
  }

  void _drawVectorArc(
    StringBuffer b,
    double cx,
    double topCy,
    double r,
    double startAngle,
    double sweepAngle,
    String strokeRgb,
    double strokeWidth,
  ) {
    if (sweepAngle.abs() < 0.001) return;
    final double cy = _py(topCy);
    final int segments = (sweepAngle.abs() / (math.pi / 2)).ceil().clamp(1, 16);
    final double segAngle = sweepAngle / segments;

    b.writeln('${strokeWidth.toStringAsFixed(2)} w 0 J $strokeRgb RG');

    for (int i = 0; i < segments; i++) {
      final double a0 = startAngle + i * segAngle;
      final double a1 = a0 + segAngle;
      final double k = (4.0 / 3.0) * math.tan((a1 - a0) / 4.0);

      final double x0 = cx + r * math.cos(a0);
      final double y0 = cy - r * math.sin(a0);
      final double x3 = cx + r * math.cos(a1);
      final double y3 = cy - r * math.sin(a1);

      final double x1 = x0 - k * r * math.sin(a0);
      final double y1 = y0 - k * r * math.cos(a0);
      final double x2 = x3 + k * r * math.sin(a1);
      final double y2 = y3 + k * r * math.cos(a1);

      if (i == 0) {
        b.writeln('${x0.toStringAsFixed(2)} ${y0.toStringAsFixed(2)} m');
      }
      b.writeln(
        '${x1.toStringAsFixed(2)} ${y1.toStringAsFixed(2)} ${x2.toStringAsFixed(2)} ${y2.toStringAsFixed(2)} ${x3.toStringAsFixed(2)} ${y3.toStringAsFixed(2)} c',
      );
    }
    b.writeln('S');
  }

  void _drawInlineVectorBar(
    StringBuffer b,
    double x,
    double topY,
    double w,
    double h,
    double pct,
  ) {
    _fillRect(b, x, topY, w, h, '0.91 0.93 0.96');
    final double ratio = (pct / 100.0).clamp(0.0, 1.0);
    if (ratio > 0) {
      final String fillRgb = pct >= 85.0 ? '0.06 0.73 0.51' : (pct >= 70.0 ? '0.96 0.62 0.04' : '0.96 0.25 0.37');
      _fillRect(b, x, topY, w * ratio, h, fillRgb);
    }
  }

  void _drawTopReportBanner(
    StringBuffer b,
    String sectionSubtitle,
  ) {
    const double x = margin;
    const double y = margin;
    const double w = pageW - (margin * 2);
    const double h = 48.0;

    _fillRect(b, x, y, w, h, '0.12 0.16 0.36'); // Deep Indigo Slate
    _fillRect(b, x, y + h - 3.0, w, 3.0, '0.31 0.27 0.90'); // Indigo Accent Strip

    _drawText(
      b,
      schoolName.toUpperCase(),
      x + 12,
      y + 7,
      size: 11.0,
      bold: true,
      rgb: '1 1 1',
    );
    _drawText(
      b,
      'LAPORAN KEHADIRAN KEGIATAN & CUSTOM ATTENDANCE - $sectionSubtitle',
      x + 12,
      y + 21,
      size: 8.5,
      bold: true,
      rgb: '0.78 0.82 0.99',
    );
    _drawText(
      b,
      '${AppHelper.translate('activity')}: $activityTitle  |  ${AppHelper.translate('period_label')}: $periodStr  |  ${AppHelper.translate('class_label')}: $classFilter',
      x + 12,
      y + 34,
      size: 7.0,
      rgb: '0.80 0.84 0.94',
      maxW: w - 155,
    );

    // Badge Persentase Kehadiran di Kanan Banner
    const double badgeW = 132.0;
    const double badgeH = 34.0;
    final double badgeX = x + w - badgeW - 10;
    const double badgeY = y + 6.0;
    _fillAndStrokeRect(
      b,
      badgeX,
      badgeY,
      badgeW,
      badgeH,
      '0.19 0.23 0.48',
      '0.39 0.40 0.95',
      0.8,
    );
    _drawText(
      b,
      'RATA-RATA HADIR KEGIATAN',
      badgeX + badgeW / 2,
      badgeY + 5,
      size: 6.2,
      bold: true,
      rgb: '0.78 0.82 0.99',
      align: 'center',
    );
    _drawText(
      b,
      '${overallRate.toStringAsFixed(1)}%',
      badgeX + badgeW / 2,
      badgeY + 15,
      size: 13.0,
      bold: true,
      rgb: overallRate >= 85.0 ? '0.20 0.83 0.60' : (overallRate >= 70.0 ? '0.98 0.75 0.14' : '0.98 0.44 0.52'),
      align: 'center',
    );
  }

  void _drawVectorDonutCard({
    required StringBuffer b,
    required double x,
    required double topY,
    required double w,
    required double h,
  }) {
    _fillAndStrokeRect(
      b,
      x,
      topY,
      w,
      h,
      '0.98 0.98 0.99',
      '0.84 0.87 0.92',
      0.7,
    );
    _fillRect(b, x, topY, w, 20.0, '0.19 0.23 0.48');
    _drawText(
      b,
      'GRAFIK VEKTOR DISTRIBUSI STATUS KEHADIRAN KEGIATAN',
      x + 10,
      topY + 5.5,
      size: 7.8,
      bold: true,
      rgb: '1 1 1',
    );

    final int attendedTotal = totalPresent + totalEarly + totalLate + totalLateAndEarly;
    final int grandTotal = attendedTotal + totalPermission + totalSick + totalAbsent;

    // Vector Donut Ring
    final double cx = x + 64.0;
    final double cy = topY + 78.0;
    const double radius = 37.0;
    const double strokeW = 11.5;

    _drawVectorArc(
      b,
      cx,
      cy,
      radius,
      0,
      math.pi * 2,
      '0.89 0.91 0.95',
      strokeW,
    );

    if (grandTotal > 0) {
      final segments = <({int count, String rgb})>[
        (count: totalPresent, rgb: '0.06 0.73 0.51'), // Hadir Tepat - Emerald
        (count: totalEarly, rgb: '0.05 0.65 0.91'), // Cepat - Sky
        (count: totalLate, rgb: '0.96 0.62 0.04'), // Telat - Amber
        (count: totalLateAndEarly, rgb: '0.98 0.45 0.09'), // Telat & Cepat - Orange
        (count: totalPermission, rgb: '0.31 0.27 0.90'), // Izin - Indigo
        (count: totalSick, rgb: '0.55 0.36 0.96'), // Sakit - Violet
        (count: totalAbsent, rgb: '0.96 0.25 0.37'), // Alpa - Rose
      ];
      double startAngle = -math.pi / 2;
      for (final seg in segments) {
        if (seg.count <= 0) continue;
        final double sweep = (seg.count / grandTotal) * (math.pi * 2);
        _drawVectorArc(b, cx, cy, radius, startAngle, sweep, seg.rgb, strokeW);
        startAngle += sweep;
      }
    }

    _drawText(
      b,
      '${overallRate.toStringAsFixed(1)}%',
      cx,
      cy - 9,
      size: 10.5,
      bold: true,
      rgb: '0.06 0.09 0.16',
      align: 'center',
    );
    _drawText(
      b,
      'Kehadiran',
      cx,
      cy + 4,
      size: 6.3,
      rgb: '0.39 0.45 0.55',
      align: 'center',
    );

    // Legend & Vector Bars on Right Side of Card
    final double legX = x + 126.0;
    final double legW = w - 136.0;
    final items = <({String label, int val, String rgb})>[
      (label: AppHelper.translate('present_p_col'), val: totalPresent, rgb: '0.06 0.73 0.51'),
      (label: AppHelper.translate('early_leave'), val: totalEarly, rgb: '0.05 0.65 0.91'),
      (label: 'Terlambat (L)', val: totalLate, rgb: '0.96 0.62 0.04'),
      (label: AppHelper.translate('late_and_early_short'), val: totalLateAndEarly, rgb: '0.98 0.45 0.09'),
      (label: AppHelper.translate('permit_i_col'), val: totalPermission, rgb: '0.31 0.27 0.90'),
      (label: AppHelper.translate('sick_s_col'), val: totalSick, rgb: '0.55 0.36 0.96'),
      (label: AppHelper.translate('absent_a_col'), val: totalAbsent, rgb: '0.96 0.25 0.37'),
    ];

    double curY = topY + 26.0;
    for (final it in items) {
      final double pct = grandTotal > 0 ? (it.val / grandTotal) * 100.0 : 0.0;
      _fillRect(b, legX, curY + 1.5, 6.5, 6.5, it.rgb);
      _drawText(
        b,
        it.label,
        legX + 10,
        curY,
        size: 6.8,
        bold: true,
        rgb: '0.12 0.16 0.23',
      );
      _drawText(
        b,
        '${it.val} (${pct.toStringAsFixed(1)}%)',
        legX + legW,
        curY,
        size: 6.8,
        bold: true,
        rgb: '0.20 0.25 0.33',
        align: 'right',
      );

      // Mini Vector Bar
      final double barY = curY + 9.0;
      _fillRect(b, legX + 10, barY, legW - 10, 3.0, '0.89 0.91 0.95');
      if (pct > 0) {
        _fillRect(
          b,
          legX + 10,
          barY,
          (legW - 10) * (pct / 100.0).clamp(0.0, 1.0),
          3.0,
          it.rgb,
        );
      }
      curY += 14.8;
    }
  }

  void _drawSessionTrendVectorCard({
    required StringBuffer b,
    required double x,
    required double topY,
    required double w,
    required double h,
  }) {
    _fillAndStrokeRect(
      b,
      x,
      topY,
      w,
      h,
      '0.98 0.98 0.99',
      '0.84 0.87 0.92',
      0.7,
    );
    _fillRect(b, x, topY, w, 20.0, '0.19 0.23 0.48');
    _drawText(
      b,
      'GRAFIK VEKTOR TREN KEHADIRAN PER SESI KEGIATAN & RINGKASAN EKSEKUTIF',
      x + 10,
      topY + 5.5,
      size: 7.8,
      bold: true,
      rgb: '1 1 1',
    );

    // KPI Summary Boxes at Top of Right Card
    final double kpiY = topY + 25.0;
    final double kpiW = (w - 28.0) / 4.0;
    final kpis = <({String title, String val, String sub, String rgb})>[
      (
        title: 'TOTAL PESERTA',
        val: '$totalStudentsCount ${AppHelper.translate('students')}',
        sub: '${groupedByClass.length} ${AppHelper.translate('class_label')}',
        rgb: '0.31 0.27 0.90',
      ),
      (
        title: 'TOTAL SESI',
        val: '$totalSessionsCount ${AppHelper.translate('session')}',
        sub: categoryLabel,
        rgb: '0.05 0.65 0.91',
      ),
      (
        title: 'SISWA TELADAN',
        val: '${diligentStudents.length} ${AppHelper.translate('students')}',
        sub: AppHelper.translate('zero_absent_and_85_pct'),
        rgb: '0.06 0.73 0.51',
      ),
      (
        title: 'RAWAN / ABSEN',
        val: '${truantStudents.length} ${AppHelper.translate('students')}',
        sub: 'Perlu Pembinaan',
        rgb: '0.96 0.25 0.37',
      ),
    ];

    for (int i = 0; i < kpis.length; i++) {
      final double kx = x + 8.0 + i * (kpiW + 4.0);
      final k = kpis[i];
      _fillAndStrokeRect(b, kx, kpiY, kpiW, 31.0, '1 1 1', '0.86 0.89 0.94', 0.5);
      _fillRect(b, kx, kpiY, 2.5, 31.0, k.rgb);
      _drawText(b, k.title, kx + 6, kpiY + 3.5, size: 5.8, bold: true, rgb: '0.39 0.45 0.55');
      _drawText(b, k.val, kx + 6, kpiY + 11.5, size: 8.5, bold: true, rgb: k.rgb, maxW: kpiW - 8);
      _drawText(b, k.sub, kx + 6, kpiY + 22.0, size: 5.8, rgb: '0.45 0.50 0.60', maxW: kpiW - 8);
    }

    // Vector Stacked Bar Chart for Session Trends
    final double chartX = x + 32.0;
    final double chartY = topY + 64.0;
    final double chartW = w - 44.0;
    final double chartH = 54.0;

    // Horizontal grid lines (100%, 50%, 0%)
    for (int g = 0; g <= 2; g++) {
      final double gy = chartY + (chartH * (g / 2.0));
      final String label = '${100 - (g * 50)}%';
      _drawLine(b, chartX, gy, chartX + chartW, gy, '0.88 0.91 0.95', 0.4);
      _drawText(b, label, chartX - 4, gy - 3.5, size: 5.8, rgb: '0.45 0.50 0.60', align: 'right');
    }

    if (trendBars.isEmpty) {
      _drawText(
        b,
        AppHelper.translate('no_session_history_in_date_range'),
        chartX + chartW / 2,
        chartY + chartH / 2 - 4,
        size: 7.5,
        rgb: '0.45 0.50 0.60',
        align: 'center',
      );
    } else {
      final int n = trendBars.length;
      final double slotW = chartW / n;
      final double barW = math.min(18.0, slotW * 0.52);

      for (int i = 0; i < n; i++) {
        final bar = trendBars[i];
        final double bx = chartX + (i + 0.5) * slotW - (barW / 2.0);

        // Background track
        _fillRect(b, bx, chartY, barW, chartH, '0.91 0.93 0.97');

        final double pRatio = bar.presentRatio.clamp(0.0, 1.0);
        final double psRatio = bar.permitSickRatio.clamp(0.0, 1.0);
        final double combined = (pRatio + psRatio).clamp(0.0, 1.0);

        if (combined > 0) {
          final double ch = chartH * combined;
          _fillRect(b, bx, chartY + chartH - ch, barW, ch, '0.23 0.51 0.96');
        }
        if (pRatio > 0) {
          final double ph = chartH * pRatio;
          _fillRect(b, bx, chartY + chartH - ph, barW, ph, '0.06 0.73 0.51');
        }

        // Percentage label above bar
        final double pctVal = pRatio * 100.0;
        _drawText(
          b,
          '${pctVal.toStringAsFixed(0)}%',
          bx + barW / 2,
          chartY - 6.5,
          size: 5.5,
          bold: true,
          rgb: '0.15 0.23 0.35',
          align: 'center',
        );

        // Date label below bar
        _drawText(
          b,
          bar.label,
          bx + barW / 2,
          chartY + chartH + 2.5,
          size: 5.8,
          rgb: '0.35 0.41 0.52',
          align: 'center',
        );
      }
    }
  }

  void _drawPageFooter(StringBuffer b, int pageNum, int totalPages) {
    const double y = pageH - 18.0;
    _drawLine(b, margin, y - 3, pageW - margin, y - 3, '0.84 0.87 0.92', 0.5);
    _drawText(
      b,
      '$schoolName • ${AppHelper.translate('custom_attendance_report')} ($activityTitle) • ${AppHelper.translate('printed_label')}: ${DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())}',
      margin,
      y,
      size: 6.5,
      rgb: '0.45 0.50 0.60',
    );
    _drawText(
      b,
      'Halaman $pageNum dari $totalPages',
      pageW - margin,
      y,
      size: 6.8,
      bold: true,
      rgb: '0.25 0.31 0.42',
      align: 'right',
    );
  }

  double _drawClassComparisonTableHeader(StringBuffer b, double topY, {bool isContinuation = false}) {
    const double x = margin;
    const double w = pageW - (margin * 2);

    _fillRect(b, x, topY, w, 16.0, '0.12 0.16 0.36');
    _drawText(
      b,
      isContinuation ? 'TABEL 1: RINGKASAN STATISTIK & GRAFIK VEKTOR PERBANDINGAN ANTAR KELAS (LANJUTAN)' : 'TABEL 1: RINGKASAN STATISTIK & GRAFIK VEKTOR PERBANDINGAN ANTAR KELAS (100% KELAS)',
      x + 8,
      topY + 4.0,
      size: 7.5,
      bold: true,
      rgb: '1 1 1',
    );

    final double hy = topY + 16.0;
    const double hh = 15.0;
    _fillAndStrokeRect(b, x, hy, w, hh, '0.91 0.93 0.98', '0.78 0.82 0.90', 0.5);

    final cols = <({String label, double w, String align})>[
      (label: 'No', w: 24, align: 'center'),
      (label: AppHelper.translate('class_name_col'), w: 96, align: 'left'),
      (label: AppHelper.translate('students'), w: 38, align: 'center'),
      (label: AppHelper.translate('present_p_col'), w: 46, align: 'center'),
      (label: AppHelper.translate('early_short'), w: 38, align: 'center'),
      (label: AppHelper.translate('late_short'), w: 38, align: 'center'),
      (label: 'T&C', w: 34, align: 'center'),
      (label: AppHelper.translate('permit_i_col'), w: 38, align: 'center'),
      (label: AppHelper.translate('sick_s_col'), w: 40, align: 'center'),
      (label: AppHelper.translate('absent_a_col'), w: 42, align: 'center'),
      (label: AppHelper.translate('present_pct_col'), w: 50, align: 'center'),
      (label: 'Rajin', w: 38, align: 'center'),
      (label: 'Rawan', w: 38, align: 'center'),
      (label: AppHelper.translate('class_attendance_vector_chart_col'), w: w - 560, align: 'left'),
    ];

    double cx = x;
    for (final col in cols) {
      final double tx = col.align == 'center' ? cx + col.w / 2 : (col.align == 'right' ? cx + col.w - 4 : cx + 5);
      _drawText(
        b,
        col.label,
        tx,
        hy + 4.0,
        size: 6.5,
        bold: true,
        rgb: '0.12 0.16 0.36',
        align: col.align,
      );
      cx += col.w;
    }
    return hy + hh;
  }

  void _buildSection1AndExecutivePages() {
    StringBuffer b = _newPage();
    _drawTopReportBanner(b, 'RINGKASAN EKSEKUTIF & PERBANDINGAN KELAS');

    const double cardsY = margin + 54.0;
    const double cardsH = 136.0;
    const double totalW = pageW - (margin * 2);
    const double leftW = 355.0;
    final double rightW = totalW - leftW - 10.0;

    _drawVectorDonutCard(b: b, x: margin, topY: cardsY, w: leftW, h: cardsH);
    _drawSessionTrendVectorCard(
      b: b,
      x: margin + leftW + 10.0,
      topY: cardsY,
      w: rightW,
      h: cardsH,
    );

    double curY = cardsY + cardsH + 8.0;
    curY = _drawClassComparisonTableHeader(b, curY, isContinuation: false);

    const double rowH = 14.5;
    const double maxBottomY = pageH - 36.0;
    const double tableW = pageW - (margin * 2);

    int sumStudents = 0, sumP = 0, sumE = 0, sumL = 0, sumLE = 0, sumI = 0, sumS = 0, sumA = 0, sumDil = 0, sumTru = 0;

    for (int i = 0; i < classSummaries.length; i++) {
      if (curY + rowH > maxBottomY) {
        b = _newPage();
        _drawTopReportBanner(b, 'PERBANDINGAN ANTAR KELAS (LANJUTAN)');
        curY = _drawClassComparisonTableHeader(b, margin + 54.0, isContinuation: true);
      }

      final cs = classSummaries[i];
      sumStudents += cs.studentCount;
      sumP += cs.totalPresent;
      sumE += cs.totalEarly;
      sumL += cs.totalLate;
      sumLE += cs.totalLateAndEarly;
      sumI += cs.totalPermit;
      sumS += cs.totalSick;
      sumA += cs.totalAbsent;
      sumDil += cs.diligentCount;
      sumTru += cs.truantCount;

      final String rowBg = i.isEven ? '1 1 1' : '0.97 0.98 1.00';
      _fillAndStrokeRect(b, margin, curY, tableW, rowH, rowBg, '0.88 0.90 0.95', 0.4);

      final vals = <({String text, double w, String align, String rgb, bool bold})>[
        (text: '${i + 1}', w: 24, align: 'center', rgb: '0.35 0.41 0.52', bold: false),
        (text: cs.className, w: 96, align: 'left', rgb: '0.06 0.09 0.16', bold: true),
        (text: '${cs.studentCount}', w: 38, align: 'center', rgb: '0.20 0.25 0.33', bold: false),
        (text: '${cs.totalPresent}', w: 46, align: 'center', rgb: '0.04 0.55 0.38', bold: true),
        (text: '${cs.totalEarly}', w: 38, align: 'center', rgb: '0.05 0.52 0.75', bold: false),
        (text: '${cs.totalLate}', w: 38, align: 'center', rgb: '0.82 0.48 0.02', bold: false),
        (text: '${cs.totalLateAndEarly}', w: 34, align: 'center', rgb: '0.85 0.35 0.05', bold: false),
        (text: '${cs.totalPermit}', w: 38, align: 'center', rgb: '0.31 0.27 0.90', bold: false),
        (text: '${cs.totalSick}', w: 40, align: 'center', rgb: '0.50 0.30 0.85', bold: false),
        (text: '${cs.totalAbsent}', w: 42, align: 'center', rgb: cs.totalAbsent > 0 ? '0.88 0.18 0.30' : '0.45 0.50 0.60', bold: cs.totalAbsent > 0),
        (
          text: '${cs.avgPercent.toStringAsFixed(1)}%',
          w: 50,
          align: 'center',
          rgb: cs.avgPercent >= 85 ? '0.04 0.55 0.38' : (cs.avgPercent >= 70 ? '0.82 0.48 0.02' : '0.88 0.18 0.30'),
          bold: true,
        ),
        (text: '${cs.diligentCount}', w: 38, align: 'center', rgb: '0.04 0.55 0.38', bold: false),
        (text: '${cs.truantCount}', w: 38, align: 'center', rgb: cs.truantCount > 0 ? '0.88 0.18 0.30' : '0.45 0.50 0.60', bold: cs.truantCount > 0),
      ];

      double cx = margin;
      for (final v in vals) {
        final double tx = v.align == 'center' ? cx + v.w / 2 : cx + 5;
        _drawText(b, v.text, tx, curY + 3.8, size: 6.6, bold: v.bold, rgb: v.rgb, align: v.align, maxW: v.w - 6);
        cx += v.w;
      }

      // Vector Progress Bar Column
      final double barColW = tableW - 560;
      _drawInlineVectorBar(b, cx + 6, curY + 4.2, barColW - 58, 5.8, cs.avgPercent);
      final String statusTag = cs.avgPercent >= 85.0 ? 'Sangat Baik' : (cs.avgPercent >= 70.0 ? 'Cukup' : 'Perlu Evaluasi');
      _drawText(
        b,
        statusTag,
        cx + barColW - 6,
        curY + 3.8,
        size: 6.0,
        bold: true,
        rgb: cs.avgPercent >= 85.0 ? '0.04 0.55 0.38' : (cs.avgPercent >= 70.0 ? '0.82 0.48 0.02' : '0.88 0.18 0.30'),
        align: 'right',
      );

      curY += rowH;
    }

    // Grand Total Row
    if (curY + 16.0 > maxBottomY) {
      b = _newPage();
      _drawTopReportBanner(b, 'PERBANDINGAN ANTAR KELAS (TOTAL)');
      curY = _drawClassComparisonTableHeader(b, margin + 54.0, isContinuation: true);
    }
    _fillAndStrokeRect(b, margin, curY, tableW, 16.0, '0.91 0.93 0.98', '0.70 0.75 0.85', 0.6);
    final totalCols = <({String text, double w, String align})>[
      (text: '', w: 24, align: 'center'),
      (text: 'TOTAL / RATA-RATA', w: 96, align: 'left'),
      (text: '$sumStudents', w: 38, align: 'center'),
      (text: '$sumP', w: 46, align: 'center'),
      (text: '$sumE', w: 38, align: 'center'),
      (text: '$sumL', w: 38, align: 'center'),
      (text: '$sumLE', w: 34, align: 'center'),
      (text: '$sumI', w: 38, align: 'center'),
      (text: '$sumS', w: 40, align: 'center'),
      (text: '$sumA', w: 42, align: 'center'),
      (text: '${overallRate.toStringAsFixed(1)}%', w: 50, align: 'center'),
      (text: '$sumDil', w: 38, align: 'center'),
      (text: '$sumTru', w: 38, align: 'center'),
    ];
    double cx = margin;
    for (final tc in totalCols) {
      final double tx = tc.align == 'center' ? cx + tc.w / 2 : cx + 5;
      _drawText(b, tc.text, tx, curY + 4.2, size: 6.7, bold: true, rgb: '0.12 0.16 0.36', align: tc.align);
      cx += tc.w;
    }
    _drawInlineVectorBar(b, cx + 6, curY + 4.8, (tableW - 560) - 14, 6.2, overallRate);
  }

  void _buildSection2DiligentVsTruantPage() {
    final StringBuffer b = _newPage();
    _drawTopReportBanner(b, 'ANALISIS KEDISIPLINAN: SISWA TELADAN VS PRIORITAS PEMBINAAN');

    const double topY = margin + 54.0;
    const double totalW = pageW - (margin * 2);
    final double colW = (totalW - 12.0) / 2.0;

    // LEFT TABLE: DILIGENT STUDENTS
    _fillRect(b, margin, topY, colW, 18.0, '0.04 0.55 0.38');
    _drawText(
      b,
      'DAFTAR SISWA PALING RAJIN / TELADAN KEGIATAN (0 ALPA & >= 85%)',
      margin + 8,
      topY + 4.8,
      size: 7.4,
      bold: true,
      rgb: '1 1 1',
    );

    // RIGHT TABLE: TRUANT / AT-RISK STUDENTS
    final double rightX = margin + colW + 12.0;
    _fillRect(b, rightX, topY, colW, 18.0, '0.82 0.16 0.29');
    _drawText(
      b,
      'DAFTAR SISWA SERING ABSEN / PRIORITAS PEMBINAAN (BK / WALI KELAS)',
      rightX + 8,
      topY + 4.8,
      size: 7.4,
      bold: true,
      rgb: '1 1 1',
    );

    final double subHeaderY = topY + 18.0;
    const double hh = 14.5;
    _fillAndStrokeRect(b, margin, subHeaderY, colW, hh, '0.90 0.97 0.94', '0.75 0.88 0.82', 0.4);
    _fillAndStrokeRect(b, rightX, subHeaderY, colW, hh, '0.99 0.91 0.93', '0.92 0.78 0.82', 0.4);

    final leftCols = <({String label, double w, String align})>[
      (label: '#', w: 20, align: 'center'),
      (label: AppHelper.translate('student_name'), w: 122, align: 'left'),
      (label: AppHelper.translate('class_label'), w: 52, align: 'center'),
      (label: AppHelper.translate('present'), w: 34, align: 'center'),
      (label: AppHelper.translate('session'), w: 32, align: 'center'),
      (label: 'Skor', w: 36, align: 'center'),
      (label: 'Grafik & Predikat', w: colW - 296, align: 'left'),
    ];
    double lx = margin;
    for (final c in leftCols) {
      final double tx = c.align == 'center' ? lx + c.w / 2 : lx + 4;
      _drawText(b, c.label, tx, subHeaderY + 3.8, size: 6.3, bold: true, rgb: '0.04 0.42 0.29', align: c.align);
      lx += c.w;
    }

    final rightCols = <({String label, double w, String align})>[
      (label: '#', w: 20, align: 'center'),
      (label: AppHelper.translate('student_name'), w: 122, align: 'left'),
      (label: AppHelper.translate('class_label'), w: 52, align: 'center'),
      (label: AppHelper.translate('absent'), w: 32, align: 'center'),
      (label: AppHelper.translate('late_short'), w: 32, align: 'center'),
      (label: AppHelper.translate('present_pct_col'), w: 38, align: 'center'),
      (label: 'Tindak Lanjut', w: colW - 296, align: 'left'),
    ];
    double rx = rightX;
    for (final c in rightCols) {
      final double tx = c.align == 'center' ? rx + c.w / 2 : rx + 4;
      _drawText(b, c.label, tx, subHeaderY + 3.8, size: 6.3, bold: true, rgb: '0.68 0.12 0.24', align: c.align);
      rx += c.w;
    }

    const int maxRows = 28;
    const double rowH = 14.2;
    final double startRowsY = subHeaderY + hh;

    // Populate Left Rows
    if (diligentStudents.isEmpty) {
      _fillAndStrokeRect(b, margin, startRowsY, colW, 36.0, '1 1 1', '0.86 0.89 0.94', 0.4);
      _drawText(
        b,
        AppHelper.translate('no_exemplary_students_in_period'),
        margin + colW / 2,
        startRowsY + 14.0,
        size: 6.8,
        rgb: '0.45 0.50 0.60',
        align: 'center',
      );
    } else {
      final list = diligentStudents.take(maxRows).toList();
      for (int i = 0; i < list.length; i++) {
        final double ry = startRowsY + i * rowH;
        final st = list[i].key;
        final s = list[i].value;
        _fillAndStrokeRect(b, margin, ry, colW, rowH, i.isEven ? '1 1 1' : '0.97 0.99 0.98', '0.88 0.92 0.90', 0.35);

        double cx = margin;
        _drawText(b, '${i + 1}', cx + 10, ry + 3.6, size: 6.3, rgb: '0.35 0.41 0.52', align: 'center');
        cx += 20;
        _drawText(b, st.name ?? '-', cx + 4, ry + 3.6, size: 6.5, bold: true, rgb: '0.06 0.09 0.16', maxW: 116);
        cx += 122;
        _drawText(b, st.className ?? '-', cx + 26, ry + 3.6, size: 6.2, rgb: '0.25 0.31 0.42', align: 'center', maxW: 48);
        cx += 52;
        _drawText(b, '${s.present}', cx + 17, ry + 3.6, size: 6.4, bold: true, rgb: '0.04 0.55 0.38', align: 'center');
        cx += 34;
        _drawText(b, '${s.totalSessions}', cx + 16, ry + 3.6, size: 6.3, rgb: '0.25 0.31 0.42', align: 'center');
        cx += 32;
        _drawText(b, s.diligenceScore.toStringAsFixed(0), cx + 18, ry + 3.6, size: 6.4, bold: true, rgb: '0.04 0.55 0.38', align: 'center');
        cx += 36;

        final double remW = colW - 296;
        _drawInlineVectorBar(b, cx + 4, ry + 4.2, 34.0, 5.2, s.percent);
        final String badge = (s.totalLateCombined == 0 && s.percent >= 99.9) ? AppHelper.translate('exemplary_100_tag') : AppHelper.translate('predicate_very_diligent');
        _drawText(b, badge, cx + remW - 4, ry + 3.6, size: 5.9, bold: true, rgb: '0.04 0.55 0.38', align: 'right');
      }
    }

    // Populate Right Rows
    if (truantStudents.isEmpty) {
      _fillAndStrokeRect(b, rightX, startRowsY, colW, 36.0, '1 1 1', '0.86 0.89 0.94', 0.4);
      _drawText(
        b,
        AppHelper.translate('no_truant_students_in_activity'),
        rightX + colW / 2,
        startRowsY + 14.0,
        size: 6.8,
        rgb: '0.45 0.50 0.60',
        align: 'center',
      );
    } else {
      final list = truantStudents.take(maxRows).toList();
      for (int i = 0; i < list.length; i++) {
        final double ry = startRowsY + i * rowH;
        final st = list[i].key;
        final s = list[i].value;
        _fillAndStrokeRect(b, rightX, ry, colW, rowH, i.isEven ? '1 1 1' : '0.99 0.97 0.98', '0.92 0.88 0.90', 0.35);

        double cx = rightX;
        _drawText(b, '${i + 1}', cx + 10, ry + 3.6, size: 6.3, rgb: '0.35 0.41 0.52', align: 'center');
        cx += 20;
        _drawText(b, st.name ?? '-', cx + 4, ry + 3.6, size: 6.5, bold: true, rgb: '0.06 0.09 0.16', maxW: 116);
        cx += 122;
        _drawText(b, st.className ?? '-', cx + 26, ry + 3.6, size: 6.2, rgb: '0.25 0.31 0.42', align: 'center', maxW: 48);
        cx += 52;
        _drawText(b, '${s.absent}', cx + 16, ry + 3.6, size: 6.4, bold: true, rgb: '0.88 0.18 0.30', align: 'center');
        cx += 32;
        _drawText(b, '${s.totalLateCombined}', cx + 16, ry + 3.6, size: 6.3, rgb: '0.82 0.48 0.02', align: 'center');
        cx += 32;
        _drawText(b, '${s.percent.toStringAsFixed(0)}%', cx + 19, ry + 3.6, size: 6.3, bold: true, rgb: '0.88 0.18 0.30', align: 'center');
        cx += 38;

        final double remW = colW - 296;
        _drawInlineVectorBar(b, cx + 4, ry + 4.2, 30.0, 5.2, s.percent);
        final String action = s.absent >= 3 ? AppHelper.translate('bk_call_tag') : (s.absent >= 1 ? AppHelper.translate('homeroom_teacher_tag') : AppHelper.translate('monitoring_tag'));
        _drawText(b, action, cx + remW - 4, ry + 3.6, size: 5.9, bold: true, rgb: '0.82 0.16 0.29', align: 'right');
      }
    }
  }

  double _drawPerClassStudentHeader(
    StringBuffer b,
    double topY,
    EventClassGroupSummary summary, {
    bool isContinuation = false,
  }) {
    const double x = margin;
    const double w = pageW - (margin * 2);

    _fillRect(b, x, topY, w, 18.0, '0.19 0.23 0.48');
    _drawText(
      b,
      isContinuation ? 'REKAPITULASI KEHADIRAN KEGIATAN KELAS: ${summary.className} (LANJUTAN)' : 'REKAPITULASI KEHADIRAN KEGIATAN KELAS: ${summary.className} (${summary.studentCount} SISWA)',
      x + 8,
      topY + 4.8,
      size: 7.6,
      bold: true,
      rgb: '1 1 1',
    );
    _drawText(
      b,
      '${AppHelper.translate('average_short')}: ${summary.avgPercent.toStringAsFixed(1)}%  |  P: ${summary.totalPresent}  |  L: ${summary.totalLate}  |  I: ${summary.totalPermit}  |  S: ${summary.totalSick}  |  A: ${summary.totalAbsent}',
      x + w - 8,
      topY + 5.2,
      size: 6.5,
      bold: true,
      rgb: '0.82 0.86 0.99',
      align: 'right',
    );

    final double hy = topY + 18.0;
    const double hh = 15.0;
    _fillAndStrokeRect(b, x, hy, w, hh, '0.91 0.93 0.98', '0.78 0.82 0.90', 0.5);

    final cols = <({String label, double w, String align})>[
      (label: 'No', w: 26, align: 'center'),
      (label: AppHelper.translate('student_name'), w: 194, align: 'left'),
      (label: AppHelper.translate('class_label'), w: 68, align: 'center'),
      (label: AppHelper.translate('present_p_col'), w: 46, align: 'center'),
      (label: AppHelper.translate('early_short'), w: 44, align: 'center'),
      (label: AppHelper.translate('late_short'), w: 44, align: 'center'),
      (label: 'T&C', w: 36, align: 'center'),
      (label: AppHelper.translate('permit_i_col'), w: 40, align: 'center'),
      (label: AppHelper.translate('sick_s_col'), w: 40, align: 'center'),
      (label: AppHelper.translate('absent_a_col'), w: 42, align: 'center'),
      (label: AppHelper.translate('session'), w: 36, align: 'center'),
      (label: AppHelper.translate('present_pct_col'), w: 48, align: 'center'),
      (label: 'Grafik Vektor & Evaluasi', w: w - 664, align: 'left'),
    ];

    double cx = x;
    for (final c in cols) {
      final double tx = c.align == 'center' ? cx + c.w / 2 : cx + 5;
      _drawText(b, c.label, tx, hy + 4.0, size: 6.4, bold: true, rgb: '0.12 0.16 0.36', align: c.align);
      cx += c.w;
    }
    return hy + hh;
  }

  void _buildSection3PerClassStudentTables() {
    const double rowH = 14.5;
    const double maxBottomY = pageH - 36.0;
    const double tableW = pageW - (margin * 2);

    for (final classEntry in groupedByClass.entries) {
      final String className = classEntry.key;
      final students = classEntry.value;
      final summary = classSummaries.firstWhere(
        (s) => s.className == className,
        orElse: () => EventClassGroupSummary(
          className: className,
          studentCount: students.length,
          totalPresent: 0,
          totalEarly: 0,
          totalLate: 0,
          totalLateAndEarly: 0,
          totalPermit: 0,
          totalSick: 0,
          totalAbsent: 0,
          avgPercent: 0,
          diligentCount: 0,
          truantCount: 0,
        ),
      );

      StringBuffer b = _newPage();
      _drawTopReportBanner(b, 'REKAPITULASI INDIVIDU PER KELAS - $className');
      double curY = _drawPerClassStudentHeader(b, margin + 54.0, summary, isContinuation: false);

      for (int i = 0; i < students.length; i++) {
        if (curY + rowH > maxBottomY) {
          b = _newPage();
          _drawTopReportBanner(b, 'REKAPITULASI INDIVIDU PER KELAS - $className (LANJUTAN)');
          curY = _drawPerClassStudentHeader(b, margin + 54.0, summary, isContinuation: true);
        }

        final st = students[i].key;
        final s = students[i].value;
        final String rowBg = i.isEven ? '1 1 1' : '0.97 0.98 1.00';
        _fillAndStrokeRect(b, margin, curY, tableW, rowH, rowBg, '0.88 0.90 0.95', 0.35);

        final rowCells = <({String text, double w, String align, String rgb, bool bold})>[
          (text: '${i + 1}', w: 26, align: 'center', rgb: '0.35 0.41 0.52', bold: false),
          (text: st.name ?? '-', w: 194, align: 'left', rgb: '0.06 0.09 0.16', bold: true),
          (text: st.className ?? '-', w: 68, align: 'center', rgb: '0.35 0.41 0.52', bold: false),
          (text: '${s.present}', w: 46, align: 'center', rgb: '0.04 0.55 0.38', bold: true),
          (text: '${s.early}', w: 44, align: 'center', rgb: '0.05 0.52 0.75', bold: false),
          (text: '${s.late}', w: 44, align: 'center', rgb: '0.82 0.48 0.02', bold: false),
          (text: '${s.lateAndEarly}', w: 36, align: 'center', rgb: '0.85 0.35 0.05', bold: false),
          (text: '${s.permit}', w: 40, align: 'center', rgb: '0.31 0.27 0.90', bold: false),
          (text: '${s.sick}', w: 40, align: 'center', rgb: '0.50 0.30 0.85', bold: false),
          (text: '${s.absent}', w: 42, align: 'center', rgb: s.absent > 0 ? '0.88 0.18 0.30' : '0.45 0.50 0.60', bold: s.absent > 0),
          (text: '${s.totalSessions}', w: 36, align: 'center', rgb: '0.25 0.31 0.42', bold: false),
          (
            text: '${s.percent.toStringAsFixed(1)}%',
            w: 48,
            align: 'center',
            rgb: s.percent >= 85 ? '0.04 0.55 0.38' : (s.percent >= 70 ? '0.82 0.48 0.02' : '0.88 0.18 0.30'),
            bold: true,
          ),
        ];

        double cx = margin;
        for (final cell in rowCells) {
          final double tx = cell.align == 'center' ? cx + cell.w / 2 : cx + 5;
          _drawText(b, cell.text, tx, curY + 3.8, size: 6.5, bold: cell.bold, rgb: cell.rgb, align: cell.align, maxW: cell.w - 6);
          cx += cell.w;
        }

        final double barColW = tableW - 664;
        _drawInlineVectorBar(b, cx + 5, curY + 4.2, barColW - 56, 5.5, s.percent);
        final String evalTag = (s.absent == 0 && s.percent >= 85.0) ? AppHelper.translate('exemplary_short') : (s.absent >= 3 ? AppHelper.translate('bk_call_tag') : (s.absent >= 1 ? AppHelper.translate('monitoring_tag') : AppHelper.translate('good_status')));
        _drawText(
          b,
          evalTag,
          cx + barColW - 5,
          curY + 3.8,
          size: 5.9,
          bold: true,
          rgb: s.absent >= 1 ? '0.82 0.16 0.29' : '0.04 0.55 0.38',
          align: 'right',
        );

        curY += rowH;
      }

      // Class Footer Summary Row
      if (curY + 15.5 <= maxBottomY) {
        _fillAndStrokeRect(b, margin, curY, tableW, 15.5, '0.91 0.93 0.98', '0.75 0.80 0.88', 0.5);
        _drawText(b, 'TOTAL / RATA-RATA KELAS ${summary.className}', margin + 8, curY + 4.0, size: 6.6, bold: true, rgb: '0.12 0.16 0.36');
        double cx = margin + 288;
        final totals = [
          '${summary.totalPresent}',
          '${summary.totalEarly}',
          '${summary.totalLate}',
          '${summary.totalLateAndEarly}',
          '${summary.totalPermit}',
          '${summary.totalSick}',
          '${summary.totalAbsent}',
          '$totalSessionsCount',
          '${summary.avgPercent.toStringAsFixed(1)}%',
        ];
        final widths = [46.0, 44.0, 44.0, 36.0, 40.0, 40.0, 42.0, 36.0, 48.0];
        for (int idx = 0; idx < totals.length; idx++) {
          _drawText(b, totals[idx], cx + widths[idx] / 2, curY + 4.0, size: 6.5, bold: true, rgb: '0.12 0.16 0.36', align: 'center');
          cx += widths[idx];
        }
        _drawInlineVectorBar(b, cx + 5, curY + 4.5, (tableW - 664) - 12, 5.8, summary.avgPercent);
      }
    }
  }

  void _buildSection4SessionMatrixPages() {
    if (summarizedSessions.isEmpty) return;

    const int maxSessionsPerPage = 10;
    const double rowH = 14.5;
    const double maxBottomY = pageH - 36.0;
    const double tableW = pageW - (margin * 2);

    for (final classEntry in groupedByClass.entries) {
      final String className = classEntry.key;
      final students = classEntry.value;

      for (int chunkStart = 0; chunkStart < summarizedSessions.length; chunkStart += maxSessionsPerPage) {
        final int chunkEnd = math.min(chunkStart + maxSessionsPerPage, summarizedSessions.length);
        final sessionSlice = summarizedSessions.sublist(chunkStart, chunkEnd);

        StringBuffer b = _newPage();
        _drawTopReportBanner(
          b,
          'MATRIKS RIWAYAT SESI KEGIATAN (S${chunkStart + 1}-S$chunkEnd) - KELAS $className',
        );

        double curY = _drawSessionMatrixHeader(
          b: b,
          topY: margin + 54.0,
          className: className,
          sessionSlice: sessionSlice,
          chunkStart: chunkStart,
        );

        for (int i = 0; i < students.length; i++) {
          if (curY + rowH > maxBottomY) {
            b = _newPage();
            _drawTopReportBanner(
              b,
              'MATRIKS RIWAYAT SESI KEGIATAN (S${chunkStart + 1}-S$chunkEnd) - KELAS $className (LANJUTAN)',
            );
            curY = _drawSessionMatrixHeader(
              b: b,
              topY: margin + 54.0,
              className: className,
              sessionSlice: sessionSlice,
              chunkStart: chunkStart,
            );
          }

          final st = students[i].key;
          final s = students[i].value;
          final String rowBg = i.isEven ? '1 1 1' : '0.97 0.98 1.00';
          _fillAndStrokeRect(b, margin, curY, tableW, rowH, rowBg, '0.88 0.90 0.95', 0.35);

          double cx = margin;
          _drawText(b, '${i + 1}', cx + 11, curY + 3.8, size: 6.3, rgb: '0.35 0.41 0.52', align: 'center');
          cx += 22;
          _drawText(b, st.name ?? '-', cx + 5, curY + 3.8, size: 6.5, bold: true, rgb: '0.06 0.09 0.16', maxW: 148);
          cx += 156;

          final Map<String, EventSessionAttendanceDetail> historyMap = {};
          for (final h in s.history) {
            historyMap['${h.sessionId}_${h.dateKeyDdMmYyyy}'] = h;
          }

          const double slotW = 46.0;
          for (int sIdx = 0; sIdx < sessionSlice.length; sIdx++) {
            final sess = sessionSlice[sIdx];
            final String key = '${sess['session_id']}_${sess['date_key']}';
            final detail = historyMap[key];

            String code = '-';
            String badgeFill = '0.94 0.95 0.97';
            String textRgb = '0.50 0.55 0.65';

            if (detail != null) {
              final stCode = detail.finalStatus;
              if (stCode == 'present') {
                code = detail.inTime != null ? DateFormat('HH:mm').format(detail.inTime!) : 'P';
                badgeFill = '0.86 0.97 0.92';
                textRgb = '0.04 0.52 0.35';
              } else if (stCode == 'early') {
                code = AppHelper.translate('early_short');
                badgeFill = '0.88 0.95 0.99';
                textRgb = '0.04 0.48 0.72';
              } else if (stCode == 'late') {
                code = detail.inTime != null ? '${DateFormat('HH:mm').format(detail.inTime!)}*' : AppHelper.translate('late_short');
                badgeFill = '0.99 0.95 0.84';
                textRgb = '0.78 0.45 0.02';
              } else if (stCode == 'late_and_early') {
                code = 'T&C';
                badgeFill = '0.99 0.91 0.85';
                textRgb = '0.82 0.33 0.04';
              } else if (stCode == 'permission') {
                code = 'I';
                badgeFill = '0.91 0.90 0.99';
                textRgb = '0.31 0.27 0.90';
              } else if (stCode == 'sick') {
                code = 'S';
                badgeFill = '0.94 0.90 0.99';
                textRgb = '0.50 0.30 0.85';
              } else if (stCode == 'absent') {
                code = 'A';
                badgeFill = '0.99 0.89 0.91';
                textRgb = '0.85 0.16 0.28';
              }
            }

            _fillRect(b, cx + 2.5, curY + 2.2, slotW - 5.0, rowH - 4.4, badgeFill);
            _drawText(
              b,
              code,
              cx + slotW / 2,
              curY + 3.8,
              size: 5.9,
              bold: true,
              rgb: textRgb,
              align: 'center',
            );
            cx += slotW;
          }

          cx = margin + 178 + (sessionSlice.length * slotW);
          final double remW = tableW - (178 + sessionSlice.length * slotW);
          _drawText(
            b,
            '${s.percent.toStringAsFixed(0)}%',
            cx + 22,
            curY + 3.8,
            size: 6.4,
            bold: true,
            rgb: s.percent >= 85 ? '0.04 0.55 0.38' : (s.percent >= 70 ? '0.82 0.48 0.02' : '0.88 0.18 0.30'),
            align: 'center',
          );
          if (remW > 56) {
            _drawInlineVectorBar(b, cx + 44, curY + 4.4, math.min(72.0, remW - 52), 5.2, s.percent);
          }

          curY += rowH;
        }
      }
    }
  }

  double _drawSessionMatrixHeader({
    required StringBuffer b,
    required double topY,
    required String className,
    required List<Map<String, dynamic>> sessionSlice,
    required int chunkStart,
  }) {
    const double x = margin;
    const double w = pageW - (margin * 2);

    _fillAndStrokeRect(b, x, topY, w, 18.0, '0.95 0.96 0.99', '0.82 0.85 0.92', 0.4);
    final legendParts = <String>[];
    for (int i = 0; i < sessionSlice.length; i++) {
      final s = sessionSlice[i];
      final String d = (s['date'] ?? '').toString();
      final String t = _trunc((s['title'] ?? '').toString(), 14);
      legendParts.add('S${chunkStart + i + 1}: $d ($t)');
    }
    _drawText(
      b,
      '${AppHelper.translate('session')}:  ${legendParts.join('   |   ')}',
      x + 6,
      topY + 5.0,
      size: 6.0,
      bold: true,
      rgb: '0.20 0.25 0.38',
      maxW: w - 12,
    );

    final double hy = topY + 18.0;
    const double hh = 15.5;
    _fillAndStrokeRect(b, x, hy, w, hh, '0.19 0.23 0.48', '0.12 0.16 0.36', 0.5);

    double cx = x;
    _drawText(b, 'No', cx + 11, hy + 4.2, size: 6.4, bold: true, rgb: '1 1 1', align: 'center');
    cx += 22;
    _drawText(b, '${AppHelper.translate('student_name')} ($className)', cx + 5, hy + 4.2, size: 6.4, bold: true, rgb: '1 1 1');
    cx += 156;

    const double slotW = 46.0;
    for (int i = 0; i < sessionSlice.length; i++) {
      final String d = (sessionSlice[i]['date'] ?? '').toString();
      final String shortD = d.length >= 6 ? d.substring(0, 6).trim() : d;
      _drawText(
        b,
        'S${chunkStart + i + 1} ($shortD)',
        cx + slotW / 2,
        hy + 4.2,
        size: 6.0,
        bold: true,
        rgb: '0.84 0.88 1.0',
        align: 'center',
      );
      cx += slotW;
    }

    _drawText(b, AppHelper.translate('present_pct_col'), cx + 6, hy + 4.2, size: 6.3, bold: true, rgb: '1 1 1');
    return hy + hh;
  }

  Uint8List buildPdfBytes() {
    _buildSection1AndExecutivePages();
    _buildSection2DiligentVsTruantPage();
    _buildSection3PerClassStudentTables();
    _buildSection4SessionMatrixPages();

    final int totalPages = _pages.length;
    for (int i = 0; i < totalPages; i++) {
      _drawPageFooter(_pages[i], i + 1, totalPages);
    }

    final out = StringBuffer();
    final offsets = <int>[0];

    void writeObj(int id, String body) {
      offsets.add(out.toString().length);
      out.write('$id 0 obj\n$body\nendobj\n');
    }

    out.write('%PDF-1.4\n');
    writeObj(1, '<< /Type /Catalog /Pages 2 0 R >>');

    final int firstPageObjId = 5;
    final pageObjIds = <int>[];
    for (int i = 0; i < totalPages; i++) {
      pageObjIds.add(firstPageObjId + (i * 2));
    }

    final kidsRef = pageObjIds.map((id) => '$id 0 R').join(' ');
    writeObj(
      2,
      '<< /Type /Pages /Kids [$kidsRef] /Count $totalPages >>',
    );
    writeObj(
      3,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    );
    writeObj(
      4,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    );

    for (int i = 0; i < totalPages; i++) {
      final int pageId = firstPageObjId + (i * 2);
      final int contentId = pageId + 1;
      final String streamContent = _pages[i].toString();
      final int streamLen = streamContent.length;

      writeObj(
        pageId,
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageW.toStringAsFixed(2)} ${pageH.toStringAsFixed(2)}] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents $contentId 0 R >>',
      );
      writeObj(
        contentId,
        '<< /Length $streamLen >>\nstream\n$streamContent\nendstream',
      );
    }

    final int xrefOffset = out.toString().length;
    final int totalObjs = offsets.length;
    out.write('xref\n0 $totalObjs\n');
    out.write('0000000000 65535 f \n');
    for (int i = 1; i < totalObjs; i++) {
      out.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    out.write(
      'trailer\n<< /Size $totalObjs /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF\n',
    );

    return Uint8List.fromList(latin1.encode(out.toString()));
  }
}
