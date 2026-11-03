import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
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
  final String finalStatus; // 'present', 'late', 'early', 'late_and_early', 'permission', 'sick', 'absent'
  final DateTime? inTime;
  final DateTime? outTime;
  final String? scannedBy;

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
  final exportStatusMessage = ''.obs;

  final canManageRecords = false.obs;

  final RxList<CustomAttendanceSessionModel> allSessions = <CustomAttendanceSessionModel>[].obs;
  final RxString selectedCategoryFilter = 'all'.obs;

  /// Filter tipe jadwal: 'all' | 'recurring' | 'single' | 'date_range'
  final RxString selectedScheduleTypeFilter = 'all'.obs;

  final Rxn<CustomAttendanceSessionModel> activeSession = Rxn<CustomAttendanceSessionModel>();

  final selectedDateRange = Rxn<drp.DateRange>();
  final availableClassrooms = RxList<String>(['Semua Kelas']);
  final selectedClassroom = 'Semua Kelas'.obs;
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
      final cls = (entry.key.className != null && entry.key.className!.trim().isNotEmpty) ? entry.key.className!.trim() : 'Tanpa Kelas';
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
      if (st.absent > 0 || st.totalLateCombined >= 2 || (st.totalSessions > 0 && st.percent < 75.0)) {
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
          (e) => e.value.absent > 0 || e.value.totalLateCombined >= 2 || (e.value.totalSessions > 0 && e.value.percent < 75.0),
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
        return;
      }

      final role = (currentUser.role ?? '').toLowerCase();
      if (role == 'admin' || role == 'principal') {
        canManageRecords.value = true;
        return;
      }

      if (activeSession.value != null) {
        canManageRecords.value = activeSession.value!.canUserOverrideOrRecap(
          currentUser.id,
          role,
        );
      } else {
        canManageRecords.value = allSessions.any(
          (s) => s.canUserOverrideOrRecap(currentUser.id, role),
        );
      }
    } catch (e) {
      debugPrint('Error checking report permission: $e');
    }
  }

  Future<void> _fetchClassrooms() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      final classNames = classrooms.map((c) => c.name ?? 'Unknown').toSet().toList()..sort();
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

      final resultsPerOccurrence = await Future.wait(
        occurrences.map((occ) async {
          final dateStr = DateFormat('dd-MM-yyyy').format(occ.date);
          final pair = await Future.wait([
            occ.session.getRecordsCollection(dbRefs, dateStr).get(),
            dbRefs.customAttendancesRef.doc(occ.session.id).collection('daily_records').doc(dateStr).collection('recaps').get(),
          ]);
          return (recordsSnap: pair[0], recapsSnap: pair[1]);
        }),
      );

      for (int idx = 0; idx < occurrences.length; idx++) {
        final occ = occurrences[idx];
        final session = occ.session;
        final occDate = occ.date;
        final dateStrDdMmYyyy = DateFormat('dd-MM-yyyy').format(occDate);
        final snap = resultsPerOccurrence[idx].recordsSnap;
        final recapSnap = resultsPerOccurrence[idx].recapsSnap;

        final Map<String, AttendanceRecordModel> recordsMap = {};
        for (final doc in snap.docs) {
          final rec = AttendanceRecordModel.fromFirestore(doc);
          recordsMap[rec.id] = rec;
        }

        final Map<String, CustomAttendanceStudentDetail> recapStudentMap = {};
        for (final rDoc in recapSnap.docs) {
          final recapModel = CustomAttendanceRecapModel.fromFirestore(rDoc);
          recapStudentMap.addAll(recapModel.attendanceData);
        }

        int p = 0, e = 0, l = 0, le = 0, s = 0, perm = 0, a = 0;

        for (final student in activeStudents) {
          if (!_isStudentTargeted(student, session)) continue;
          final uid = student.userId ?? '';
          if (uid.isEmpty) continue;

          final rec = recordsMap[uid];
          final recapDetail = recapStudentMap[uid];

          String finalStatus = 'absent';
          DateTime? inTime = rec?.checkInTime?.toDate();
          DateTime? outTime = rec?.checkOutTime?.toDate();

          if (recapDetail != null) {
            finalStatus = recapDetail.finalStatus;
            inTime = recapDetail.checkIn.time?.toDate() ?? inTime;
            outTime = recapDetail.checkOut.time?.toDate() ?? outTime;
          } else if (rec != null) {
            final rawSt = (rec.checkInStatus ?? rec.status).toLowerCase();
            if (rawSt == 'present' || rawSt == 'late' || rawSt == 'early' || rawSt == 'late_and_early' || rawSt == 'sick' || rawSt == 'permission') {
              finalStatus = rawSt;
            } else if (rawSt == 'excused') {
              finalStatus = 'permission';
            } else if (rec.checkInTime != null) {
              finalStatus = 'present';
            }
          }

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
              scannedBy: rec?.scannedBy,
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
          } else {
            a++;
          }
        }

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
          },
        });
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
      if (classFilter != 'Semua Kelas' && student.className != classFilter) {
        return false;
      }
      return true;
    }).toList();

    int p = 0, e = 0, l = 0, le = 0, s = 0, perm = 0, a = 0;
    for (final entry in baseResults) {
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
          'student_name': student.name ?? 'Siswa',
          'barcode': uid,
          'check_in_time': detail.inTime != null ? Timestamp.fromDate(detail.inTime!) : nowTs,
          'check_in_status': newStatus,
          'status': newStatus,
          'scanned_by': 'Manual Recap Officer',
        };
        await docRef.set(payload, SetOptions(merge: true));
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
    exportStatusMessage.value = 'Menyusun Sheet 1: Statistik & Grafik Per Kelas...';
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

      final String sessionName = activeSession.value?.title ?? 'Semua Kegiatan & Ibadah';
      final String dateRangeStr = selectedDateRange.value != null ? "${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.end)}" : "Semua Waktu";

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

      statSheet.cell(excel_package.CellIndex.indexByString("A3")).value = excel_package.TextCellValue("Periode");
      statSheet.cell(excel_package.CellIndex.indexByString("B3")).value = excel_package.TextCellValue(": $dateRangeStr");
      statSheet.cell(excel_package.CellIndex.indexByString("A3")).cellStyle = metaLabelStyle;

      statSheet.cell(excel_package.CellIndex.indexByString("A4")).value = excel_package.TextCellValue("Rata-rata Kehadiran");
      statSheet.cell(excel_package.CellIndex.indexByString("B4")).value = excel_package.TextCellValue(": ${overallRate.toStringAsFixed(1)}%");
      statSheet.cell(excel_package.CellIndex.indexByString("A4")).cellStyle = metaLabelStyle;

      int sRow = 6;
      final List<String> statHeaders = [
        'No',
        'Nama Kelas',
        'Jml Siswa',
        'Hadir (P)',
        'Cepat',
        'Telat',
        'T&C',
        'Izin (I)',
        'Sakit (S)',
        'Alpa (A)',
        'Rata2 %',
        'Siswa Rajin',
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

      exportStatusMessage.value = 'Menyusun Sheet 2: Rekapitulasi Siswa Per Kelas...';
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
        'Nama Siswa',
        'Kelas',
        'Hadir (P)',
        'Cepat',
        'Telat',
        'Telat & Cepat',
        'Izin (I)',
        'Sakit (S)',
        'Alpa (A)',
        '% Hadir',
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
          "KELAS: ${cs.className} (${cs.studentCount} Siswa)  |  Rata-rata Kehadiran: ${cs.avgPercent.toStringAsFixed(1)}%",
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
          '${cs.studentCount} Siswa',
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
        'Nama Siswa',
        'Kelas',
        'Hadir Tepat',
        'Alpa / Absen',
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
        await FileSaver.instance.saveFile(
          name: 'laporan_kegiatan_${safeTitle}_${DateFormat('ddMMyyyy').format(DateTime.now())}',
          bytes: Uint8List.fromList(fileBytes),
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      }
    } catch (e) {
      debugPrint('Error exporting event report: $e');
    } finally {
      isExporting.value = false;
      exportStatusMessage.value = '';
    }
  }
}
