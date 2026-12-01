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
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Ringkasan Akumulasi & Rata-Rata Poin per Kelas (`PointClassGroupSummary`)
/// untuk tampilan Smart View Per Kelas, PDF Report, dan Excel Multi-Sheet.
class PointClassGroupSummary {
  final String className;
  final int studentCount;
  final double totalPositivePoints;
  final double totalNegativePoints;
  final double avgNetScore;
  final int skippingActivityCount;
  final int absentSchoolDaysCount;
  final int exemplaryCount;
  final int coachingAndSpCount;

  const PointClassGroupSummary({
    required this.className,
    required this.studentCount,
    required this.totalPositivePoints,
    required this.totalNegativePoints,
    required this.avgNetScore,
    required this.skippingActivityCount,
    required this.absentSchoolDaysCount,
    required this.exemplaryCount,
    required this.coachingAndSpCount,
  });
}

/// Controller Laporan Analitik Poin & Kedisiplinan Siswa (`StudentPointReportController`).
///
/// Dirancang selaras dengan `InstitutionAttendanceReportController` & `CustomAttendanceReportController`:
/// - Berada di dalam `BackendWrapper` sebagai halaman utama menu Sidebar **Poin & Kedisiplinan Siswa**
/// - Mendukung **Smart Lazy Load (`visibleLimit` + infinite scroll)** agar bebas lag saat ratusan/ribuan siswa
/// - Mendukung **3 Smart View Modes**: `'compact'` (Ringkas), `'by_class'` (Per Kelas), dan `'insights'` (Teladan & Pembinaan)
/// - Mendukung **Mode Filter Analitik**: `'all'` (Semua Poin), `'attendance'` (Khusus Kehadiran & Bolos), `'achievement_sanction'` (Prestasi & Sanksi)
/// - Dilengkapi **Cetak PDF Vektor + Grafik Canvas** dan **Export Excel Multi-Sheet (4 Sheet)**.
class StudentPointReportController extends GetxController {
  final BuildContext context;

  StudentPointReportController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  /// Hanya Admin, Kepala Sekolah (Principal), Admin Department, atau Guru/Staf BK (isCounselor)
  /// yang dapat membuka halaman Rekap & Kelola Poin Siswa (seragam dengan StudentPermissionController).
  bool get canManagePoints {
    final user = userController.userData.value;
    if (user == null) return false;
    final role = (user.role ?? '').trim().toLowerCase();
    final isCounselor = user.isCounselor == true;
    return role == 'admin' || role == 'principal' || role == 'admindepartment' || ((role == 'teacher' || role == 'staff') && isCounselor);
  }

  final isLoading = true.obs;
  final isLoadingMore = false.obs;
  final isExporting = false.obs;
  final isExportingPdf = false.obs;
  final exportStatusMessage = ''.obs;

  // --- SMART LAZY LOAD UNTUK BIG DATA ---
  static const int _pageStep = 40;
  final visibleLimit = 40.obs;

  // --- FILTER RENTANG TANGGAL, KELAS, & PENCARIAN ---
  final selectedDateRange = Rxn<drp.DateRange>();
  final availableClassrooms = RxList<String>([AppHelper.translate('all_classes')]);
  final selectedClassroom = AppHelper.translate('all_classes').obs;
  final searchQuery = ''.obs;

  /// Mode Analitik Kartu Atas: `'all'` | `'attendance'` | `'achievement_sanction'`
  final analyticsScopeMode = 'all'.obs;

  /// Smart View Mode: `'compact'` | `'by_class'` | `'insights'`
  final smartViewMode = 'compact'.obs;
  final expandedClassGroups = <String>{}.obs;

  /// Chip Filter Multi-Select:
  /// `'positive'`, `'negative'`, `'skipping_activity'`, `'absent_school'`, `'exemplary'`, `'coaching_sp'`
  final activeFilters = <String>{}.obs;

  final globalPolicy = const GlobalPointPolicyConfig().obs;

  List<StudentAdmissionModel> activeStudents = [];
  List<StudentPointModel> rawPointRecords = [];

  /// Seluruh siswa yang lolos filter saat ini
  final filteredStudentSummaries = RxList<StudentPointSummaryItem>([]);

  /// Potongan daftar `filteredStudentSummaries` yang di-render ke UI secara reaktif (Smart Lazy Load)
  final displayedStudentSummaries = RxList<StudentPointSummaryItem>([]);

  List<StudentPointSummaryItem> get visibleStudentSummaries => displayedStudentSummaries;

  bool get hasMoreToLoad => filteredStudentSummaries.length > displayedStudentSummaries.length;

  void _syncDisplayedReportSummaries() {
    final total = filteredStudentSummaries.length;
    final lim = visibleLimit.value;
    if (total <= lim) {
      displayedStudentSummaries.assignAll(filteredStudentSummaries);
    } else {
      displayedStudentSummaries.assignAll(
        filteredStudentSummaries.sublist(0, lim),
      );
    }
  }

  void loadMoreStudents() {
    if (!hasMoreToLoad || isLoadingMore.value) return;
    isLoadingMore.value = true;
    visibleLimit.value = (visibleLimit.value + _pageStep).clamp(
      0,
      filteredStudentSummaries.length + _pageStep,
    );
    _syncDisplayedReportSummaries();
    isLoadingMore.value = false;
  }

  /// Ringkasan per tanggal untuk BottomSheet Riwayat Tanggal & Grafik Tren
  final summarizedDates = RxList<Map<String, dynamic>>([]);

  // --- METRIK GLOBAL ---
  final totalPositivePoints = 0.0.obs;
  final totalNegativePoints = 0.0.obs;
  final totalSkippingIncidents = 0.obs;
  final totalAbsentSchoolDays = 0.obs;
  final totalExemplaryStudents = 0.obs;
  final totalSafeStudents = 0.obs;
  final totalCoachingSpStudents = 0.obs;

  /// Persentase Siswa Berstatus Baik/Teladan (Digunakan pada Radial Donut Ring)
  double get overallDisciplineHealthRate {
    final total = filteredStudentSummaries.length;
    if (total == 0) return 100.0;
    final good = totalExemplaryStudents.value + totalSafeStudents.value;
    return (good / total) * 100.0;
  }

  String? get selectedClassroomId {
    final clsName = selectedClassroom.value;
    if (clsName == AppHelper.translate('all_classes') || clsName.isEmpty) return null;
    final match = activeStudents.firstWhereOrNull(
      (s) => (s.className ?? '').trim() == clsName,
    );
    return match?.classroomId;
  }

  @override
  void onInit() {
    super.onInit();
    final today = DateTime.now();
    selectedDateRange.value = drp.DateRange(
      today.subtract(const Duration(days: 29)),
      today,
    );
    debounce(
      searchQuery,
      (_) => applyFilters(),
      time: const Duration(milliseconds: 220),
    );
    _fetchInitialData();
  }

  Future<void> _fetchInitialData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchPolicyAndStudents(),
        _fetchClassrooms(),
      ]);
      await fetchReportData();
    } catch (e) {
      debugPrint('Error initializing StudentPointReportController: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchPolicyAndStudents() async {
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final results = await Future.wait([
        dbRefs.settingRef.get(),
        if (runningYear.isNotEmpty) dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get() else dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: 'active').get(),
      ]);

      final settingDoc = results[0] as DocumentSnapshot;
      if (settingDoc.exists) {
        final sData = settingDoc.data() as Map<String, dynamic>? ?? {};
        if (sData['point_policy_config'] is Map) {
          globalPolicy.value = GlobalPointPolicyConfig.fromMap(
            Map<String, dynamic>.from(sData['point_policy_config'] as Map),
          );
        }
      }

      final studentSnap = results[1] as QuerySnapshot;
      final Map<String, StudentAdmissionModel> unique = {};
      for (final d in studentSnap.docs) {
        final st = StudentAdmissionModel.fromFirestore(d);
        final uid = (st.userId ?? '').trim();
        if (uid.isNotEmpty) unique[uid] = st;
      }
      activeStudents = unique.values.toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
    } catch (e) {
      debugPrint('Error fetching policy & active students: $e');
    }
  }

  Future<void> _fetchClassrooms() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      final names = classrooms.map((c) => (c.name ?? '').trim()).where((n) => n.isNotEmpty).toSet().toList()..sort();
      availableClassrooms.assignAll([AppHelper.translate('all_classes'), ...names]);
    } catch (e) {
      availableClassrooms.assignAll([AppHelper.translate('all_classes')]);
    }
  }

  void updateDateRange(drp.DateRange range) {
    selectedDateRange.value = range;
    fetchReportData();
  }

  void updateClassFilter(String className) {
    selectedClassroom.value = className;
    applyFilters();
  }

  void setAnalyticsScopeMode(String mode) {
    analyticsScopeMode.value = mode;
    applyFilters();
  }

  void toggleFilter(String key) {
    if (key == 'all') {
      activeFilters.clear();
    } else if (activeFilters.contains(key)) {
      activeFilters.remove(key);
    } else {
      activeFilters.add(key);
    }
    applyFilters();
  }

  void toggleClassGroup(String className) {
    if (expandedClassGroups.contains(className)) {
      expandedClassGroups.remove(className);
    } else {
      expandedClassGroups.add(className);
    }
  }

  Future<void> fetchReportData() async {
    final range = selectedDateRange.value;
    if (range == null) return;

    isLoading.value = true;
    try {
      final sDate = DateTime(
        range.start.year,
        range.start.month,
        range.start.day,
      );
      final eDate = DateTime(
        range.end.year,
        range.end.month,
        range.end.day,
        23,
        59,
        59,
      );

      final snap = await dbRefs.studentPointsRef.where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(sDate)).where('date', isLessThanOrEqualTo: Timestamp.fromDate(eDate)).get();

      final List<StudentPointModel> loaded = [];
      for (final doc in snap.docs) {
        final m = StudentPointModel.fromFirestore(doc);
        if (m.points > 0 || m.isSkippingActivity || m.isAbsentFromSchool || m.isSkippedSlot) {
          loaded.add(m);
        }
      }
      loaded.sort((a, b) => b.date.compareTo(a.date));
      rawPointRecords = loaded;

      applyFilters();
    } catch (e) {
      debugPrint('Error fetching student point report data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void applyFilters() {
    visibleLimit.value = _pageStep;
    final scope = analyticsScopeMode.value;
    final clsFilter = selectedClassroom.value;
    final q = searchQuery.value.trim().toLowerCase();
    final policy = globalPolicy.value;

    // 1. Filter rawPointRecords sesuai analyticsScopeMode
    final List<StudentPointModel> scopedRecords = rawPointRecords.where((r) {
      if (scope == 'attendance' && r.type != StudentPointType.attendance) {
        return false;
      }
      if (scope == 'achievement_sanction' && r.type == StudentPointType.attendance) {
        return false;
      }
      return true;
    }).toList();

    // 2. Bangun ringkasan per tanggal untuk grafik tren & bottom sheet
    final Map<String, Map<String, dynamic>> dateMap = {};
    for (final r in scopedRecords) {
      if (clsFilter != AppHelper.translate('all_classes') && r.className.trim() != clsFilter) {
        continue;
      }
      final d = r.date.toDate();
      final key = DateFormat('yyyy-MM-dd').format(d);
      final entry = dateMap.putIfAbsent(
        key,
        () => {
          'date_obj': DateTime(d.year, d.month, d.day),
          'date': DateFormat('dd MMM yyyy').format(d),
          'short_label': DateFormat('dd MMM').format(d),
          'pos_points': 0.0,
          'neg_points': 0.0,
          'skipping_count': 0,
          'absent_school_count': 0,
          'records_count': 0,
        },
      );
      if (r.isPositive) {
        entry['pos_points'] = (entry['pos_points'] as double) + r.points;
      } else {
        entry['neg_points'] = (entry['neg_points'] as double) + r.points;
      }
      if (r.isSkippingActivity) {
        entry['skipping_count'] = (entry['skipping_count'] as int) + 1;
      }
      if (r.isAbsentFromSchool) {
        entry['absent_school_count'] = (entry['absent_school_count'] as int) + 1;
      }
      entry['records_count'] = (entry['records_count'] as int) + 1;
    }

    final sortedDateEntries = dateMap.values.toList()
      ..sort(
        (a, b) => (a['date_obj'] as DateTime).compareTo(b['date_obj'] as DateTime),
      );
    summarizedDates.assignAll(sortedDateEntries);

    // 3. Kelompokkan catatan poin per siswa
    final Map<String, List<StudentPointModel>> recordsByStudent = {};
    for (final r in scopedRecords) {
      recordsByStudent.putIfAbsent(r.studentId, () => []).add(r);
    }

    // Gabungkan seluruh siswa aktif + siswa yang punya catatan poin
    final Map<String, StudentAdmissionModel> studentLookup = {
      for (final s in activeStudents)
        if ((s.userId ?? '').trim().isNotEmpty) (s.userId ?? '').trim(): s,
    };

    final Set<String> allCandidateIds = {
      ...studentLookup.keys,
      ...recordsByStudent.keys,
    };

    final List<StudentPointSummaryItem> baseSummaries = [];
    double sumPos = 0.0;
    double sumNeg = 0.0;
    int sumSkip = 0;
    int sumAbsSchool = 0;
    int cntExemplary = 0;
    int cntSafe = 0;
    int cntCoachingSp = 0;

    for (final studentId in allCandidateIds) {
      final stModel = studentLookup[studentId];
      final recs = recordsByStudent[studentId] ?? const [];

      // Jika siswa tidak punya catatan poin dan hanya ingin menampilkan siswa aktif di kelasnya
      final String sName = stModel?.name ?? (recs.isNotEmpty ? recs.first.studentName : AppHelper.translate('students'));
      final String sClass = stModel?.className ?? (recs.isNotEmpty ? recs.first.className : '-');
      final String sClassId = stModel?.classroomId ?? (recs.isNotEmpty ? recs.first.classroomId : '');
      final String? sNisn = recs.isNotEmpty ? recs.first.nisn : null;

      if (clsFilter != AppHelper.translate('all_classes') && sClass.trim() != clsFilter) {
        continue;
      }
      if (q.isNotEmpty) {
        final matchName = sName.toLowerCase().contains(q);
        final matchClass = sClass.toLowerCase().contains(q);
        final matchNisn = (sNisn ?? '').toLowerCase().contains(q);
        if (!matchName && !matchClass && !matchNisn) continue;
      }

      double posPts = 0.0;
      double negPts = 0.0;
      double dailyNegPts = 0.0;
      double customNegPts = 0.0;
      double streakAndAchPts = 0.0;
      double manualSancPts = 0.0;
      int skippingCount = 0;
      final Set<String> absentSchoolDates = {};
      int absentSlots = 0;
      int lateEarly = 0;
      int rewardsCount = 0;

      for (final r in recs) {
        if (r.isPositive) {
          posPts += r.points;
          streakAndAchPts += r.points;
          if (r.points > 0) rewardsCount++;
        } else {
          negPts += r.points;
          if (r.isDailyAttendance) {
            dailyNegPts += r.points;
            absentSlots += r.metadataAbsentSlotsCount;
            if (r.isAbsentFromSchool) absentSchoolDates.add(r.dateKey);
          } else if (r.isCustomActivityAttendance) {
            customNegPts += r.points;
            if (r.isSkippingActivity) {
              skippingCount++;
            } else if (r.isAbsentFromSchool) {
              absentSchoolDates.add(r.dateKey);
            }
          } else if (r.isSanctionType) {
            manualSancPts += r.points;
          }
        }
        if (r.isLateOrEarly) lateEarly++;
      }

      double net = 0.0;
      if (policy.pointCalculationMode == 'credit_score') {
        net = policy.initialCreditScore + posPts - negPts;
      } else if (policy.pointCalculationMode == 'net_offset') {
        net = posPts - negPts;
      } else {
        net = negPts > 0 ? -negPts : posPts;
      }

      final evalStatus = policy.evaluateStudentStatus(
        totalPositivePoints: posPts,
        totalNegativePoints: negPts,
      );

      final summary = StudentPointSummaryItem(
        studentId: studentId,
        studentName: sName,
        nisn: sNisn,
        classroomId: sClassId,
        className: sClass,
        totalPositivePoints: double.parse(posPts.toStringAsFixed(2)),
        totalNegativePoints: double.parse(negPts.toStringAsFixed(2)),
        netScore: double.parse(net.toStringAsFixed(2)),
        dailyPoints: double.parse(dailyNegPts.toStringAsFixed(2)),
        customPoints: double.parse(customNegPts.toStringAsFixed(2)),
        streakAndAchievementPoints: double.parse(
          streakAndAchPts.toStringAsFixed(2),
        ),
        manualSanctionPoints: double.parse(manualSancPts.toStringAsFixed(2)),
        skippingActivityCount: skippingCount,
        absentFromSchoolDaysCount: absentSchoolDates.length,
        totalAbsentSlotsCount: absentSlots,
        lateOrEarlyCount: lateEarly,
        rewardCount: rewardsCount,
        statusCode: evalStatus.code,
        statusLabel: evalStatus.label,
        records: recs,
      );

      sumPos += summary.totalPositivePoints;
      sumNeg += summary.totalNegativePoints;
      sumSkip += summary.skippingActivityCount;
      sumAbsSchool += summary.absentFromSchoolDaysCount;

      if (summary.statusCode == 'exemplary' || summary.statusCode == 'discipline_star' || summary.totalPositivePoints > 0 && summary.totalNegativePoints == 0) {
        cntExemplary++;
      } else if (summary.statusCode == 'safe') {
        cntSafe++;
      } else {
        cntCoachingSp++;
      }

      baseSummaries.add(summary);
    }

    totalPositivePoints.value = double.parse(sumPos.toStringAsFixed(1));
    totalNegativePoints.value = double.parse(sumNeg.toStringAsFixed(1));
    totalSkippingIncidents.value = sumSkip;
    totalAbsentSchoolDays.value = sumAbsSchool;
    totalExemplaryStudents.value = cntExemplary;
    totalSafeStudents.value = cntSafe;
    totalCoachingSpStudents.value = cntCoachingSp;

    // 4. Terapkan activeFilters (jika ada chip yang diklik)
    List<StudentPointSummaryItem> finalSummaries = baseSummaries;
    if (activeFilters.isNotEmpty) {
      finalSummaries = baseSummaries.where((s) {
        bool match = false;
        if (activeFilters.contains('positive') && s.totalPositivePoints > 0) {
          match = true;
        }
        if (activeFilters.contains('negative') && s.totalNegativePoints > 0) {
          match = true;
        }
        if (activeFilters.contains('skipping_activity') && s.skippingActivityCount > 0) {
          match = true;
        }
        if (activeFilters.contains('absent_school') && s.absentFromSchoolDaysCount > 0) {
          match = true;
        }
        if (activeFilters.contains('exemplary') && (s.statusCode == 'exemplary' || s.statusCode == 'discipline_star' || (s.totalPositivePoints > 0 && s.totalNegativePoints == 0))) {
          match = true;
        }
        if (activeFilters.contains('coaching_sp') && (s.statusCode != 'safe' && s.statusCode != 'exemplary' && s.statusCode != 'discipline_star')) {
          match = true;
        }
        return match;
      }).toList();
    } else {
      // Default: urutkan siswa yang memiliki catatan poin terlebih dahulu, lalu abjad nama
      finalSummaries.sort((a, b) {
        final aHas = a.records.isNotEmpty ? 1 : 0;
        final bHas = b.records.isNotEmpty ? 1 : 0;
        if (aHas != bHas) return bHas.compareTo(aHas);
        final cmpNeg = b.totalNegativePoints.compareTo(a.totalNegativePoints);
        if (cmpNeg != 0) return cmpNeg;
        final cmpPos = b.totalPositivePoints.compareTo(a.totalPositivePoints);
        if (cmpPos != 0) return cmpPos;
        return a.studentName.toLowerCase().compareTo(
          b.studentName.toLowerCase(),
        );
      });
    }

    filteredStudentSummaries.assignAll(finalSummaries);
    _syncDisplayedReportSummaries();

    if (expandedClassGroups.isEmpty && finalSummaries.isNotEmpty) {
      final classes = finalSummaries.map((e) => e.className).toSet().toList()..sort();
      expandedClassGroups.addAll(classes.take(2));
    }
  }

  /// Pengelompokan per kelas untuk mode Smart View `'by_class'`, PDF, dan Excel
  Map<String, List<StudentPointSummaryItem>> get groupedByClass {
    final map = <String, List<StudentPointSummaryItem>>{};
    for (final item in filteredStudentSummaries) {
      final cls = item.className.trim().isNotEmpty && item.className != '-' ? item.className.trim() : AppHelper.translate('without_class');
      map.putIfAbsent(cls, () => []).add(item);
    }
    final sortedKeys = map.keys.toList()..sort();
    return {for (final k in sortedKeys) k: map[k]!};
  }

  PointClassGroupSummary computeClassSummary(
    String className,
    List<StudentPointSummaryItem> entries,
  ) {
    double pos = 0.0;
    double neg = 0.0;
    double sumNet = 0.0;
    int skip = 0;
    int absSchool = 0;
    int exemp = 0;
    int coachSp = 0;

    for (final s in entries) {
      pos += s.totalPositivePoints;
      neg += s.totalNegativePoints;
      sumNet += s.netScore;
      skip += s.skippingActivityCount;
      absSchool += s.absentFromSchoolDaysCount;
      if (s.statusCode == 'exemplary' || s.statusCode == 'discipline_star' || (s.totalPositivePoints > 0 && s.totalNegativePoints == 0)) {
        exemp++;
      } else if (s.statusCode != 'safe') {
        coachSp++;
      }
    }

    return PointClassGroupSummary(
      className: className,
      studentCount: entries.length,
      totalPositivePoints: double.parse(pos.toStringAsFixed(1)),
      totalNegativePoints: double.parse(neg.toStringAsFixed(1)),
      avgNetScore: entries.isNotEmpty ? double.parse((sumNet / entries.length).toStringAsFixed(1)) : 0.0,
      skippingActivityCount: skip,
      absentSchoolDaysCount: absSchool,
      exemplaryCount: exemp,
      coachingAndSpCount: coachSp,
    );
  }

  /// Daftar Siswa Teladan / Poin Positif Tertinggi (untuk tab `'insights'`)
  List<StudentPointSummaryItem> get exemplaryStudentsList {
    final list = filteredStudentSummaries.where((s) => s.totalPositivePoints > 0 && s.totalNegativePoints == 0).toList();
    list.sort((a, b) {
      final cmp = b.totalPositivePoints.compareTo(a.totalPositivePoints);
      if (cmp != 0) return cmp;
      return a.studentName.compareTo(b.studentName);
    });
    return list;
  }

  /// Daftar Siswa Butuh Pembinaan / SP / Sering Bolos (untuk tab `'insights'`)
  List<StudentPointSummaryItem> get coachingNeededStudentsList {
    final list = filteredStudentSummaries
        .where(
          (s) => s.totalNegativePoints > 0 || s.skippingActivityCount > 0 || s.absentFromSchoolDaysCount > 0,
        )
        .toList();
    list.sort((a, b) {
      final cmp = b.totalNegativePoints.compareTo(a.totalNegativePoints);
      if (cmp != 0) return cmp;
      final cmpSkip = b.skippingActivityCount.compareTo(
        a.skippingActivityCount,
      );
      if (cmpSkip != 0) return cmpSkip;
      return a.studentName.compareTo(b.studentName);
    });
    return list;
  }

  /// Tren Bar per Tanggal (Maks 10 tanggal terakhir dalam periode) untuk Grafik Kartu Analitik
  List<({String label, double posRatio, double negRatio})> get dateTrendBars {
    if (summarizedDates.isEmpty) return const [];
    final list = summarizedDates.length > 10 ? summarizedDates.sublist(summarizedDates.length - 10) : summarizedDates.toList();

    double maxTotal = 1.0;
    for (final d in list) {
      final tot = (d['pos_points'] as double? ?? 0.0) + (d['neg_points'] as double? ?? 0.0);
      if (tot > maxTotal) maxTotal = tot;
    }

    return list.map((d) {
      final pos = d['pos_points'] as double? ?? 0.0;
      final neg = d['neg_points'] as double? ?? 0.0;
      return (
        label: (d['short_label'] ?? '').toString(),
        posRatio: (pos / maxTotal).clamp(0.0, 1.0),
        negRatio: (neg / maxTotal).clamp(0.0, 1.0),
      );
    }).toList();
  }

  // ===========================================================================
  // EXPORT EXCEL MULTI-SHEET (4 SHEET: STATISTIK KELAS, REKAP SISWA, TELADAN/SP, LOG RINCIAN)
  // ===========================================================================
  Future<void> exportToExcel() async {
    if (isExporting.value) return;
    if (filteredStudentSummaries.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      }
      return;
    }

    isExporting.value = true;
    exportStatusMessage.value = AppHelper.translate('preparing_sheet_1_class_stats');
    await Future.delayed(const Duration(milliseconds: 50));

    try {
      final excel = excel_package.Excel.createExcel();
      const String classSheetName = 'Statistik_Per_Kelas';
      const String studentSheetName = 'Rekap_Poin_Siswa';
      const String insightSheetName = 'Analitik_Teladan_&_SP';
      const String logSheetName = 'Log_Rincian_Poin';

      final excel_package.Sheet classSheet = excel[classSheetName];
      final excel_package.Sheet studentSheet = excel[studentSheetName];
      final excel_package.Sheet insightSheet = excel[insightSheetName];
      final excel_package.Sheet logSheet = excel[logSheetName];

      if (excel.tables.containsKey('Sheet1')) {
        excel.delete('Sheet1');
      }

      // 1. Sheet Statistik Per Kelas
      classSheet.appendRow([
        excel_package.TextCellValue(AppHelper.translate('class_label')),
        excel_package.TextCellValue(AppHelper.translate('student_count_col')),
        excel_package.TextCellValue('Total Poin Positif (+)'),
        excel_package.TextCellValue('Total Poin Negatif (-)'),
        excel_package.TextCellValue(AppHelper.translate('net_score_label')),
        excel_package.TextCellValue(AppHelper.translate('filter_skipping_activity')),
        excel_package.TextCellValue(AppHelper.translate('filter_absent_from_school')),
        excel_package.TextCellValue(AppHelper.translate('exemplary_students_short')),
        excel_package.TextCellValue(AppHelper.translate('coaching_and_sp_short')),
      ]);

      final grouped = groupedByClass;
      for (final entry in grouped.entries) {
        final summary = computeClassSummary(entry.key, entry.value);
        classSheet.appendRow([
          excel_package.TextCellValue(summary.className),
          excel_package.IntCellValue(summary.studentCount),
          excel_package.DoubleCellValue(summary.totalPositivePoints),
          excel_package.DoubleCellValue(summary.totalNegativePoints),
          excel_package.DoubleCellValue(summary.avgNetScore),
          excel_package.IntCellValue(summary.skippingActivityCount),
          excel_package.IntCellValue(summary.absentSchoolDaysCount),
          excel_package.IntCellValue(summary.exemplaryCount),
          excel_package.IntCellValue(summary.coachingAndSpCount),
        ]);
      }

      // 2. Sheet Rekap Poin Siswa
      exportStatusMessage.value = AppHelper.translate('preparing_sheet_2_student_recap');
      await Future.delayed(const Duration(milliseconds: 40));

      studentSheet.appendRow([
        excel_package.TextCellValue('No'),
        excel_package.TextCellValue(AppHelper.translate('student_name')),
        excel_package.TextCellValue('NISN'),
        excel_package.TextCellValue(AppHelper.translate('class_label')),
        excel_package.TextCellValue('Poin Positif (+)'),
        excel_package.TextCellValue('Poin Negatif (-)'),
        excel_package.TextCellValue('Skor Akhir'),
        excel_package.TextCellValue(AppHelper.translate('status_label')),
        excel_package.TextCellValue(AppHelper.translate('filter_skipping_activity')),
        excel_package.TextCellValue(AppHelper.translate('filter_absent_from_school')),
        excel_package.TextCellValue(AppHelper.translate('slot_absent_label')),
        excel_package.TextCellValue(AppHelper.translate('records_label')),
      ]);

      int no = 1;
      for (final s in filteredStudentSummaries) {
        studentSheet.appendRow([
          excel_package.IntCellValue(no++),
          excel_package.TextCellValue(s.studentName),
          excel_package.TextCellValue(s.nisn ?? '-'),
          excel_package.TextCellValue(s.className),
          excel_package.DoubleCellValue(s.totalPositivePoints),
          excel_package.DoubleCellValue(s.totalNegativePoints),
          excel_package.DoubleCellValue(s.netScore),
          excel_package.TextCellValue(s.statusLabel),
          excel_package.IntCellValue(s.skippingActivityCount),
          excel_package.IntCellValue(s.absentFromSchoolDaysCount),
          excel_package.IntCellValue(s.totalAbsentSlotsCount),
          excel_package.IntCellValue(s.records.length),
        ]);
      }

      // 3. Sheet Analitik Teladan & Pembinaan
      exportStatusMessage.value = AppHelper.translate('preparing_sheet_4_insights');
      await Future.delayed(const Duration(milliseconds: 40));

      insightSheet.appendRow([
        excel_package.TextCellValue('Kategori Analitik'),
        excel_package.TextCellValue(AppHelper.translate('student_name')),
        excel_package.TextCellValue(AppHelper.translate('class_label')),
        excel_package.TextCellValue('Poin Positif (+)'),
        excel_package.TextCellValue('Poin Negatif (-)'),
        excel_package.TextCellValue('Skor Akhir'),
        excel_package.TextCellValue(AppHelper.translate('status_label')),
        excel_package.TextCellValue(AppHelper.translate('filter_skipping_activity')),
        excel_package.TextCellValue(AppHelper.translate('filter_absent_from_school')),
      ]);

      for (final s in exemplaryStudentsList) {
        insightSheet.appendRow([
          excel_package.TextCellValue(AppHelper.translate('exemplary_students_section_title')),
          excel_package.TextCellValue(s.studentName),
          excel_package.TextCellValue(s.className),
          excel_package.DoubleCellValue(s.totalPositivePoints),
          excel_package.DoubleCellValue(s.totalNegativePoints),
          excel_package.DoubleCellValue(s.netScore),
          excel_package.TextCellValue(s.statusLabel),
          excel_package.IntCellValue(s.skippingActivityCount),
          excel_package.IntCellValue(s.absentFromSchoolDaysCount),
        ]);
      }

      for (final s in coachingNeededStudentsList) {
        insightSheet.appendRow([
          excel_package.TextCellValue('Perlu Pembinaan / Sanksi'),
          excel_package.TextCellValue(s.studentName),
          excel_package.TextCellValue(s.className),
          excel_package.DoubleCellValue(s.totalPositivePoints),
          excel_package.DoubleCellValue(s.totalNegativePoints),
          excel_package.DoubleCellValue(s.netScore),
          excel_package.TextCellValue(s.statusLabel),
          excel_package.IntCellValue(s.skippingActivityCount),
          excel_package.IntCellValue(s.absentFromSchoolDaysCount),
        ]);
      }

      // 4. Sheet Log Rincian Poin
      exportStatusMessage.value = 'Menyusun Sheet 4: Log Rincian Poin...';
      await Future.delayed(const Duration(milliseconds: 40));

      logSheet.appendRow([
        excel_package.TextCellValue('Tanggal'),
        excel_package.TextCellValue(AppHelper.translate('student_name')),
        excel_package.TextCellValue(AppHelper.translate('class_label')),
        excel_package.TextCellValue('Arah Poin'),
        excel_package.TextCellValue('Kategori'),
        excel_package.TextCellValue('Sub-Tipe'),
        excel_package.TextCellValue('Judul'),
        excel_package.TextCellValue('Keterangan / Alasan'),
        excel_package.TextCellValue('Nominal Poin'),
        excel_package.TextCellValue('Petugas Pencatat'),
      ]);

      for (final s in filteredStudentSummaries) {
        for (final r in s.records) {
          logSheet.appendRow([
            excel_package.TextCellValue(r.formattedDate),
            excel_package.TextCellValue(r.studentName),
            excel_package.TextCellValue(r.className),
            excel_package.TextCellValue(r.isPositive ? 'Positif (+)' : 'Negatif (-)'),
            excel_package.TextCellValue(r.typeLabel),
            excel_package.TextCellValue(r.subTypeLabel),
            excel_package.TextCellValue(r.title),
            excel_package.TextCellValue(r.reason),
            excel_package.DoubleCellValue(r.signedPoints),
            excel_package.TextCellValue(r.recordedByName ?? '-'),
          ]);
        }
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        final fileName = 'Laporan_Poin_Siswa_${DateFormat("yyyyMMdd_HHmm").format(DateTime.now())}';
        final excelBytes = Uint8List.fromList(fileBytes);
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: fileName,
            bytes: excelBytes,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        } else {
          await FileSaver.instance.saveAs(
            name: fileName,
            bytes: excelBytes,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        }
        if (context.mounted) {
          AppSnackbar.success(
            context,
            AppHelper.translate('excel_exported_successfully'),
          );
        }
      }
    } catch (e) {
      debugPrint('Error exporting student point report to Excel: $e');
      if (context.mounted) {
        AppSnackbar.error(context, '${AppHelper.translate("failed_to_export")}: $e');
      }
    } finally {
      isExporting.value = false;
      exportStatusMessage.value = '';
    }
  }

  // ===========================================================================
  // EXPORT PDF VEKTOR 1.4 LAPORAN POIN & KEDISIPLINAN SISWA
  // (CEPAT, RINGAN, TANPA BATAS HALAMAN — SELARAS DENGAN INSTITUTION ATTENDANCE REPORT)
  // ===========================================================================
  Future<void> exportToPdf() async {
    if (isExporting.value || isExportingPdf.value) return;
    if (filteredStudentSummaries.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      }
      return;
    }

    isExportingPdf.value = true;
    exportStatusMessage.value = AppHelper.translate('compiling_vector_graphics_and_layout');
    await Future.delayed(const Duration(milliseconds: 60));

    try {
      final range = selectedDateRange.value;
      final String dateRangeStr = range != null ? "${DateFormat('dd MMM yyyy').format(range.start)} - ${DateFormat('dd MMM yyyy').format(range.end)}" : AppHelper.translate('all_time');
      final String printedAtStr = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

      final grouped = groupedByClass;
      final classSummaries = grouped.entries.map((e) => computeClassSummary(e.key, e.value)).toList();

      int totalLateOrEarly = 0;
      for (final s in filteredStudentSummaries) {
        totalLateOrEarly += s.lateOrEarlyCount;
      }

      final Uint8List pdfBytes = _PureDartPointReportPdfBuilder.buildReportPdf(
        schoolName: settingController.schoolSetting.value?.name ?? AppHelper.translate('student_point_report_title'),
        periodLabel: dateRangeStr,
        classFilterLabel: selectedClassroom.value,
        printedAtLabel: printedAtStr,
        overallHealthRate: overallDisciplineHealthRate,
        totalPositivePts: totalPositivePoints.value,
        totalNegativePts: totalNegativePoints.value,
        totalSkippingCount: totalSkippingIncidents.value,
        totalAbsentSchoolDays: totalAbsentSchoolDays.value,
        totalLateOrEarlyCount: totalLateOrEarly,
        exemplaryCount: totalExemplaryStudents.value,
        safeCount: totalSafeStudents.value,
        coachingSpCount: totalCoachingSpStudents.value,
        groupedByClass: grouped,
        classSummaries: classSummaries,
        exemplaryStudents: exemplaryStudentsList,
        coachingStudents: coachingNeededStudentsList,
      );

      exportStatusMessage.value = AppHelper.translate('saving_pdf_document');
      await Future.delayed(const Duration(milliseconds: 40));

      final String safeClassName = selectedClassroom.value.replaceAll(' ', '_');
      final String safeDate = DateFormat('dd-MM-yyyy').format(DateTime.now());
      final String fileName = 'Laporan_Poin_Siswa_PDF_${safeClassName}_$safeDate';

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
          AppHelper.translate('pdf_report_printed_successfully'),
        );
      }
    } catch (e) {
      debugPrint('Error exporting student point report to PDF: $e');
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate("failed_to_export")}: $e',
        );
      }
    } finally {
      isExportingPdf.value = false;
      exportStatusMessage.value = '';
    }
  }
}

// =============================================================================
// PURE DART VECTOR PDF 1.4 BUILDER (INFINITE RESOLUTION - 100% VECTOR CHARTS):
// - Menggambar Donut Chart & Bar Chart menggunakan Cubic Bezier Vector PDF (`c`).
// - Sangat ringan (~30-60 KB) dan instan tanpa pernah mengalami error "file too big"
//   atau TooManyPagesException pada ribuan baris siswa.
// - Mencakup:
//   1. Dashboard Statistik & Grafik Vektor Poin Per Kelas (Auto-Paginated)
//   2. Laporan Analitik Siswa Teladan vs Siswa Prioritas Pembinaan BK / SP
//   3. Tabel Rekapitulasi Poin & Kedisiplinan Dikelompokkan Per Kelas + Rata-rata
// =============================================================================
class _PureDartPointReportPdfBuilder {
  static const double pageW = 841.89; // A4 Landscape width (pt)
  static const double pageH = 595.28; // A4 Landscape height (pt)
  static const double margin = 32.0;

  static String _esc(String input) {
    final sanitized = input.replaceAll('–', '-').replaceAll('—', '-').replaceAll('•', '|').replaceAll(RegExp(r'[^\x20-\x7E]'), '');
    return sanitized.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
  }

  static String _clip(String text, int maxChars) {
    if (text.length <= maxChars) return text;
    return '${text.substring(0, maxChars - 2)}..';
  }

  static String _fmtPts(double v) {
    return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  }

  static void _drawTopReportBanner(
    StringBuffer sb, {
    required String schoolName,
    required String subtitle,
    required String periodLabel,
    required String classFilterLabel,
    required String printedAtLabel,
    required double overallHealthRate,
    required double totalPositivePts,
    required double totalNegativePts,
  }) {
    final double curY = pageH - margin;
    sb.writeln('0.96 0.97 0.99 rg');
    sb.writeln('$margin ${curY - 46} ${pageW - margin * 2} 46 re f');
    sb.writeln('0.31 0.27 0.90 rg');
    sb.writeln('$margin ${curY - 46} 4 46 re f');

    sb.writeln('0.12 0.16 0.23 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 11.5,
      x: margin + 14,
      y: curY - 15,
      text: '$schoolName - $subtitle',
    );
    sb.writeln('0.39 0.45 0.55 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 8.0,
      x: margin + 14,
      y: curY - 28,
      text: '${AppHelper.translate('period_label')}: $periodLabel   |   ${AppHelper.translate('class_label')}: $classFilterLabel   |   ${AppHelper.translate('printed_label')}: $printedAtLabel',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 8.0,
      x: margin + 14,
      y: curY - 40,
      text: 'Indeks Disiplin Baik: ${overallHealthRate.toStringAsFixed(1)}%   |   Total Poin (+): +${_fmtPts(totalPositivePts)}   |   Total Poin (-): -${_fmtPts(totalNegativePts)}',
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
    final double xStart = cx + r * math.cos(a1);
    final double yStart = cy + r * math.sin(a1);
    sb.write('${xStart.toStringAsFixed(2)} ${yStart.toStringAsFixed(2)} m ');

    for (int i = 0; i < segments; i++) {
      final double a2 = a1 + segAngle;
      final double cos1 = math.cos(a1);
      final double sin1 = math.sin(a1);
      final double cos2 = math.cos(a2);
      final double sin2 = math.sin(a2);

      final double x0 = cx + r * cos1;
      final double y0 = cy + r * sin1;
      final double x3 = cx + r * cos2;
      final double y3 = cy + r * sin2;

      final double x1 = x0 - k * r * sin1;
      final double y1 = y0 + k * r * cos1;
      final double x2 = x3 + k * r * sin2;
      final double y2 = y3 - k * r * cos2;

      sb.write(
        '${x1.toStringAsFixed(2)} ${y1.toStringAsFixed(2)} '
        '${x2.toStringAsFixed(2)} ${y2.toStringAsFixed(2)} '
        '${x3.toStringAsFixed(2)} ${y3.toStringAsFixed(2)} c ',
      );
      a1 = a2;
    }
    sb.writeln('S');
  }

  static void _drawVectorDonutCard(
    StringBuffer sb, {
    required double x,
    required double y,
    required double w,
    required double h,
    required String title,
    required String centerMain,
    required String centerSub,
    required List<({String label, double value, String displayVal, String rgb})> segments,
  }) {
    sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.8 w');
    sb.writeln(
      '${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${w.toStringAsFixed(1)} ${h.toStringAsFixed(1)} re B',
    );

    sb.writeln('0.15 0.20 0.28 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 8.5,
      x: x + 12,
      y: y + h - 16,
      text: title,
    );

    final double ringCx = x + 56;
    final double ringCy = y + (h - 14) / 2;
    const double ringR = 32.0;
    const double strokeW = 9.5;

    _drawVectorArc(
      sb,
      cx: ringCx,
      cy: ringCy,
      r: ringR,
      startAngle: 0,
      sweepAngle: math.pi * 2,
      strokeWidth: strokeW,
      rgbStroke: '0.90 0.92 0.95',
    );

    final double total = segments.fold(0.0, (a, b) => a + b.value);
    if (total > 0) {
      double angle = math.pi / 2;
      for (final seg in segments) {
        if (seg.value <= 0) continue;
        final double sweep = -(seg.value / total) * math.pi * 2;
        _drawVectorArc(
          sb,
          cx: ringCx,
          cy: ringCy,
          r: ringR,
          startAngle: angle,
          sweepAngle: sweep,
          strokeWidth: strokeW,
          rgbStroke: seg.rgb,
        );
        angle += sweep;
      }
    }

    sb.writeln('0.08 0.12 0.20 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 10.5,
      x: ringCx - 15,
      y: ringCy + 1,
      text: centerMain,
    );
    sb.writeln('0.45 0.50 0.58 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 6.8,
      x: ringCx - 15,
      y: ringCy - 9,
      text: centerSub,
    );

    double legY = y + h - 36;
    for (final seg in segments) {
      final double pct = total > 0 ? (seg.value / total) * 100 : 0.0;
      sb.writeln('${seg.rgb} rg');
      sb.writeln(
        '${(x + 106).toStringAsFixed(1)} ${(legY + 1).toStringAsFixed(1)} 6 6 re f',
      );
      sb.writeln('0.18 0.23 0.31 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 7.4,
        x: x + 116,
        y: legY + 1,
        text: '${seg.label}: ${seg.displayVal} (${pct.toStringAsFixed(0)}%)',
      );
      legY -= 16;
    }
  }

  static void _drawInlineVectorBar(
    StringBuffer sb, {
    required double x,
    required double y,
    required double width,
    required double height,
    required double percent,
    String? customRgb,
  }) {
    final double clamped = percent.clamp(0.0, 100.0);
    sb.writeln('0.90 0.92 0.95 rg');
    sb.writeln(
      '${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${width.toStringAsFixed(1)} ${height.toStringAsFixed(1)} re f',
    );

    if (customRgb != null) {
      sb.writeln('$customRgb rg');
    } else if (clamped >= 80) {
      sb.writeln('0.06 0.73 0.51 rg');
    } else if (clamped >= 60) {
      sb.writeln('0.96 0.62 0.04 rg');
    } else {
      sb.writeln('0.96 0.25 0.37 rg');
    }

    final double fillW = (width * (clamped / 100.0)).clamp(0.0, width);
    if (fillW > 0.5) {
      sb.writeln(
        '${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${fillW.toStringAsFixed(1)} ${height.toStringAsFixed(1)} re f',
      );
    }
  }

  static Uint8List buildReportPdf({
    required String schoolName,
    required String periodLabel,
    required String classFilterLabel,
    required String printedAtLabel,
    required double overallHealthRate,
    required double totalPositivePts,
    required double totalNegativePts,
    required int totalSkippingCount,
    required int totalAbsentSchoolDays,
    required int totalLateOrEarlyCount,
    required int exemplaryCount,
    required int safeCount,
    required int coachingSpCount,
    required Map<String, List<StudentPointSummaryItem>> groupedByClass,
    required List<PointClassGroupSummary> classSummaries,
    required List<StudentPointSummaryItem> exemplaryStudents,
    required List<StudentPointSummaryItem> coachingStudents,
  }) {
    final List<String> pageStreams = [];

    // =========================================================================
    // BAGIAN 1: HALAMAN STATISTIK & GRAFIK VEKTOR SELURUH KELAS (AUTO-PAGINATED)
    // =========================================================================
    final List<({String title, double width})> classCols = [
      (title: 'No', width: 24),
      (title: AppHelper.translate('class_label'), width: 96),
      (title: AppHelper.translate('students'), width: 42),
      (title: 'Poin (+)', width: 58),
      (title: 'Poin (-)', width: 58),
      (title: 'Rata Skor', width: 56),
      (title: 'Bolos Keg.', width: 54),
      (title: 'Alpa Sek.', width: 54),
      (title: 'Teladan', width: 48),
      (title: 'Bina/SP', width: 52),
      (title: '% Sehat', width: 52),
      (title: 'Grafik Positif & Disiplin Kelas', width: 183),
    ];

    int classIdx = 0;
    bool isFirstStatPage = true;

    while (classIdx < classSummaries.length || isFirstStatPage) {
      final sb = StringBuffer();
      _drawTopReportBanner(
        sb,
        schoolName: schoolName,
        subtitle: 'DASHBOARD STATISTIK & GRAFIK POIN KEDISIPLINAN PER KELAS (${classSummaries.length} KELAS)',
        periodLabel: periodLabel,
        classFilterLabel: classFilterLabel,
        printedAtLabel: printedAtLabel,
        overallHealthRate: overallHealthRate,
        totalPositivePts: totalPositivePts,
        totalNegativePts: totalNegativePts,
      );

      double curY = pageH - margin - 56;

      if (isFirstStatPage) {
        const double cardH = 112.0;
        const double gap = 12.0;
        final double cardW = (pageW - margin * 2 - gap * 2) / 3;

        final double totalPointsVolume = totalPositivePts + totalNegativePts;
        final double posSharePct = totalPointsVolume > 0 ? (totalPositivePts / totalPointsVolume) * 100.0 : 100.0;

        _drawVectorDonutCard(
          sb,
          x: margin,
          y: curY - cardH,
          w: cardW,
          h: cardH,
          title: '1. PROPORSI POIN POSITIF VS NEGATIF',
          centerMain: '${posSharePct.toStringAsFixed(0)}%',
          centerSub: 'Rasio (+)',
          segments: [
            (
              label: 'Poin Positif (+)',
              value: totalPositivePts,
              displayVal: '+${_fmtPts(totalPositivePts)}',
              rgb: '0.06 0.73 0.51',
            ),
            (
              label: 'Poin Negatif (-)',
              value: totalNegativePts,
              displayVal: '-${_fmtPts(totalNegativePts)}',
              rgb: '0.96 0.25 0.37',
            ),
          ],
        );

        final int totalIncidents = totalSkippingCount + totalAbsentSchoolDays + totalLateOrEarlyCount;

        _drawVectorDonutCard(
          sb,
          x: margin + cardW + gap,
          y: curY - cardH,
          w: cardW,
          h: cardH,
          title: '2. RINCIAN INSIDEN PELANGGARAN ABSENSI',
          centerMain: '$totalIncidents',
          centerSub: 'Insiden',
          segments: [
            (
              label: 'Bolos Kegiatan',
              value: totalSkippingCount.toDouble(),
              displayVal: '${totalSkippingCount}x',
              rgb: '0.96 0.62 0.04',
            ),
            (
              label: 'Alpa Sekolah',
              value: totalAbsentSchoolDays.toDouble(),
              displayVal: '$totalAbsentSchoolDays hr',
              rgb: '0.96 0.25 0.37',
            ),
            (
              label: 'Terlambat/Cepat',
              value: totalLateOrEarlyCount.toDouble(),
              displayVal: '${totalLateOrEarlyCount}x',
              rgb: '0.31 0.27 0.90',
            ),
          ],
        );

        final double c3X = margin + (cardW + gap) * 2;
        final double c3Y = curY - cardH;
        sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.8 w');
        sb.writeln(
          '${c3X.toStringAsFixed(1)} ${c3Y.toStringAsFixed(1)} ${cardW.toStringAsFixed(1)} ${cardH.toStringAsFixed(1)} re B',
        );
        sb.writeln('0.15 0.20 0.28 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 8.5,
          x: c3X + 12,
          y: c3Y + cardH - 16,
          text: '3. DISTRIBUSI STATUS DISIPLIN SISWA',
        );

        final int totalStAll = exemplaryCount + safeCount + coachingSpCount;
        final double pctEx = totalStAll > 0 ? (exemplaryCount / totalStAll) * 100.0 : 0.0;
        final double pctSafe = totalStAll > 0 ? (safeCount / totalStAll) * 100.0 : 0.0;
        final double pctSp = totalStAll > 0 ? (coachingSpCount / totalStAll) * 100.0 : 0.0;

        double barY = c3Y + cardH - 36;
        final catItems = [
          ('Teladan / Bintang Disiplin', exemplaryCount, pctEx, '0.06 0.73 0.51'),
          ('Status Aman / Baik', safeCount, pctSafe, '0.23 0.51 0.96'),
          ('Pembinaan BK / SP1-SP3', coachingSpCount, pctSp, '0.96 0.25 0.37'),
        ];

        for (final item in catItems) {
          sb.writeln('0.18 0.23 0.31 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 7.3,
            x: c3X + 12,
            y: barY + 7,
            text: '${item.$1}: ${item.$2} ${AppHelper.translate('students')} (${item.$3.toStringAsFixed(0)}%)',
          );
          _drawInlineVectorBar(
            sb,
            x: c3X + 12,
            y: barY - 1,
            width: cardW - 24,
            height: 5.5,
            percent: item.$3,
            customRgb: item.$4,
          );
          barY -= 25;
        }

        curY -= (cardH + 14);
      }

      sb.writeln('0.12 0.16 0.23 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 9.2,
        x: margin,
        y: curY,
        text: isFirstStatPage ? 'TABEL STATISTIK & GRAFIK PERBANDINGAN SELURUH KELAS (MENCAKUP SEMUA ${classSummaries.length} KELAS)' : 'LANJUTAN TABEL STATISTIK & GRAFIK PERBANDINGAN KELAS',
      );
      curY -= 7;

      const double headerH = 18.0;
      sb.writeln('0.31 0.27 0.90 rg');
      sb.writeln(
        '$margin ${curY - headerH} ${pageW - margin * 2} $headerH re f',
      );
      sb.writeln('1 1 1 rg');

      double colX = margin;
      for (final col in classCols) {
        _drawText(
          sb,
          font: 'F2',
          size: 7.1,
          x: colX + 3,
          y: curY - 12,
          text: col.title,
        );
        colX += col.width;
      }
      curY -= headerH;

      const double rowH = 17.5;
      while (classIdx < classSummaries.length && (curY - rowH) >= (margin + 32)) {
        final cs = classSummaries[classIdx];
        if (classIdx.isOdd) {
          sb.writeln('0.97 0.98 0.99 rg');
          sb.writeln(
            '$margin ${curY - rowH} ${pageW - margin * 2} $rowH re f',
          );
        }
        sb.writeln('0.89 0.91 0.94 RG 0.5 w');
        sb.writeln(
          '$margin ${curY - rowH} m ${pageW - margin} ${curY - rowH} l S',
        );

        final double healthyRate = cs.studentCount > 0 ? ((cs.studentCount - cs.coachingAndSpCount) / cs.studentCount) * 100.0 : 100.0;
        final double posVsNegRate = (cs.totalPositivePoints + cs.totalNegativePoints) > 0 ? (cs.totalPositivePoints / (cs.totalPositivePoints + cs.totalNegativePoints)) * 100.0 : 100.0;

        final vals = [
          '${classIdx + 1}',
          _clip(cs.className, 16),
          '${cs.studentCount}',
          '+${_fmtPts(cs.totalPositivePoints)}',
          '-${_fmtPts(cs.totalNegativePoints)}',
          _fmtPts(cs.avgNetScore),
          '${cs.skippingActivityCount}x',
          '${cs.absentSchoolDaysCount} hr',
          '${cs.exemplaryCount}',
          '${cs.coachingAndSpCount}',
          '${healthyRate.toStringAsFixed(0)}%',
        ];

        double cx = margin;
        for (int c = 0; c < vals.length; c++) {
          if (c == 3) {
            sb.writeln('0.05 0.55 0.38 rg');
          } else if (c == 4 && cs.totalNegativePoints > 0) {
            sb.writeln('0.85 0.18 0.30 rg');
          } else {
            sb.writeln('0.15 0.20 0.28 rg');
          }
          _drawText(
            sb,
            font: (c == 1 || c == 3 || c == 4 || c == 10) ? 'F2' : 'F1',
            size: 7.2,
            x: cx + 3,
            y: curY - 11.5,
            text: vals[c],
          );
          cx += classCols[c].width;
        }

        final double barMaxW = classCols.last.width - 10;
        _drawInlineVectorBar(
          sb,
          x: cx + 4,
          y: curY - 7.5,
          width: barMaxW,
          height: 4.2,
          percent: healthyRate,
          customRgb: '0.06 0.73 0.51',
        );
        _drawInlineVectorBar(
          sb,
          x: cx + 4,
          y: curY - 13.5,
          width: barMaxW,
          height: 4.2,
          percent: posVsNegRate,
          customRgb: '0.31 0.27 0.90',
        );

        curY -= rowH;
        classIdx++;
      }

      if (classIdx >= classSummaries.length) {
        sb.writeln('0.92 0.94 0.97 rg');
        sb.writeln(
          '$margin ${curY - rowH} ${pageW - margin * 2} $rowH re f',
        );
        final int totSt = classSummaries.fold(0, (a, b) => a + b.studentCount);
        final int totEx = classSummaries.fold(0, (a, b) => a + b.exemplaryCount);
        final int totSp = classSummaries.fold(0, (a, b) => a + b.coachingAndSpCount);
        final double avgNetAll = classSummaries.isNotEmpty ? classSummaries.fold(0.0, (a, b) => a + b.avgNetScore) / classSummaries.length : 0.0;

        final totVals = [
          '',
          'TOTAL / RATA-RATA',
          '$totSt',
          '+${_fmtPts(totalPositivePts)}',
          '-${_fmtPts(totalNegativePts)}',
          _fmtPts(avgNetAll),
          '${totalSkippingCount}x',
          '$totalAbsentSchoolDays hr',
          '$totEx',
          '$totSp',
          '${overallHealthRate.toStringAsFixed(1)}%',
        ];

        sb.writeln('0.08 0.12 0.20 rg');
        double cx = margin;
        for (int c = 0; c < totVals.length; c++) {
          _drawText(
            sb,
            font: 'F2',
            size: 7.1,
            x: cx + 3,
            y: curY - 11.5,
            text: totVals[c],
          );
          cx += classCols[c].width;
        }
        final double barMaxW = classCols.last.width - 10;
        _drawInlineVectorBar(
          sb,
          x: cx + 4,
          y: curY - 10.5,
          width: barMaxW,
          height: 5.5,
          percent: overallHealthRate,
          customRgb: '0.06 0.73 0.51',
        );
      }

      isFirstStatPage = false;
      pageStreams.add(sb.toString());
    }

    // =========================================================================
    // BAGIAN 2: LAPORAN ANALITIK SISWA TELADAN VS PRIORITAS PEMBINAAN BK / SP
    // =========================================================================
    {
      final sb = StringBuffer();
      _drawTopReportBanner(
        sb,
        schoolName: schoolName,
        subtitle: 'LAPORAN ANALITIK KEDISIPLINAN: SISWA TELADAN & PRIORITAS PEMBINAAN BK',
        periodLabel: periodLabel,
        classFilterLabel: classFilterLabel,
        printedAtLabel: printedAtLabel,
        overallHealthRate: overallHealthRate,
        totalPositivePts: totalPositivePts,
        totalNegativePts: totalNegativePts,
      );

      double curY = pageH - margin - 60;
      final double halfW = (pageW - margin * 2 - 18) / 2;
      final double leftX = margin;
      final double rightX = margin + halfW + 18;

      sb.writeln('0.05 0.55 0.38 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 9.5,
        x: leftX,
        y: curY,
        text: 'I. TOP SISWA TELADAN / POIN POSITIF TERTINGGI (0 POIN NEGATIF)',
      );

      sb.writeln('0.85 0.18 0.30 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 9.5,
        x: rightX,
        y: curY,
        text: 'II. DAFTAR SISWA PERLU PEMBINAAN BK / SP1-SP3 / SERING BOLOS',
      );
      curY -= 7;

      const double subHeaderH = 18.0;
      sb.writeln('0.06 0.65 0.46 rg');
      sb.writeln('$leftX ${curY - subHeaderH} $halfW $subHeaderH re f');
      sb.writeln('1 1 1 rg');
      _drawText(sb, font: 'F2', size: 7.2, x: leftX + 4, y: curY - 12, text: '#');
      _drawText(
        sb,
        font: 'F2',
        size: 7.2,
        x: leftX + 22,
        y: curY - 12,
        text: AppHelper.translate('student_name'),
      );
      _drawText(
        sb,
        font: 'F2',
        size: 7.2,
        x: leftX + 150,
        y: curY - 12,
        text: AppHelper.translate('class_label'),
      );
      _drawText(
        sb,
        font: 'F2',
        size: 7.2,
        x: leftX + 205,
        y: curY - 12,
        text: 'Poin (+)',
      );
      _drawText(
        sb,
        font: 'F2',
        size: 7.2,
        x: leftX + 258,
        y: curY - 12,
        text: 'Skor Akhir',
      );
      _drawText(
        sb,
        font: 'F2',
        size: 7.2,
        x: leftX + 312,
        y: curY - 12,
        text: 'Predikat',
      );

      sb.writeln('0.88 0.20 0.34 rg');
      sb.writeln('$rightX ${curY - subHeaderH} $halfW $subHeaderH re f');
      sb.writeln('1 1 1 rg');
      _drawText(sb, font: 'F2', size: 7.2, x: rightX + 4, y: curY - 12, text: '#');
      _drawText(
        sb,
        font: 'F2',
        size: 7.2,
        x: rightX + 22,
        y: curY - 12,
        text: AppHelper.translate('student_name'),
      );
      _drawText(
        sb,
        font: 'F2',
        size: 7.2,
        x: rightX + 142,
        y: curY - 12,
        text: AppHelper.translate('class_label'),
      );
      _drawText(
        sb,
        font: 'F2',
        size: 7.2,
        x: rightX + 190,
        y: curY - 12,
        text: 'Poin (-)',
      );
      _drawText(
        sb,
        font: 'F2',
        size: 7.2,
        x: rightX + 238,
        y: curY - 12,
        text: 'Bolos/Alpa',
      );
      _drawText(
        sb,
        font: 'F2',
        size: 7.2,
        x: rightX + 294,
        y: curY - 12,
        text: 'Status & Tindak Lanjut',
      );

      curY -= subHeaderH;

      final topEx = exemplaryStudents.take(24).toList();
      final topCoach = coachingStudents.take(24).toList();
      final int maxRows = math.max(math.max(topEx.length, topCoach.length), 1);

      const double rH = 16.0;
      for (int i = 0; i < maxRows && (curY - rH) >= (margin + 20); i++) {
        if (i.isOdd) {
          sb.writeln('0.97 0.98 0.99 rg');
          sb.writeln('$leftX ${curY - rH} $halfW $rH re f');
          sb.writeln('$rightX ${curY - rH} $halfW $rH re f');
        }

        sb.writeln('0.89 0.91 0.94 RG 0.5 w');
        sb.writeln('$leftX ${curY - rH} m ${leftX + halfW} ${curY - rH} l S');
        sb.writeln('$rightX ${curY - rH} m ${rightX + halfW} ${curY - rH} l S');

        if (i < topEx.length) {
          final s = topEx[i];
          sb.writeln('0.15 0.20 0.28 rg');
          _drawText(
            sb,
            font: 'F1',
            size: 7.2,
            x: leftX + 4,
            y: curY - 11,
            text: '${i + 1}',
          );
          _drawText(
            sb,
            font: 'F2',
            size: 7.2,
            x: leftX + 22,
            y: curY - 11,
            text: _clip(s.studentName, 24),
          );
          _drawText(
            sb,
            font: 'F1',
            size: 7.2,
            x: leftX + 150,
            y: curY - 11,
            text: _clip(s.className, 9),
          );
          sb.writeln('0.05 0.55 0.38 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 7.2,
            x: leftX + 205,
            y: curY - 11,
            text: '+${_fmtPts(s.totalPositivePoints)}',
          );
          sb.writeln('0.15 0.20 0.28 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 7.2,
            x: leftX + 258,
            y: curY - 11,
            text: _fmtPts(s.netScore),
          );
          _drawText(
            sb,
            font: 'F1',
            size: 7.0,
            x: leftX + 312,
            y: curY - 11,
            text: _clip(s.statusLabel, 13),
          );
        }

        if (i < topCoach.length) {
          final s = topCoach[i];
          sb.writeln('0.15 0.20 0.28 rg');
          _drawText(
            sb,
            font: 'F1',
            size: 7.2,
            x: rightX + 4,
            y: curY - 11,
            text: '${i + 1}',
          );
          _drawText(
            sb,
            font: 'F2',
            size: 7.2,
            x: rightX + 22,
            y: curY - 11,
            text: _clip(s.studentName, 22),
          );
          _drawText(
            sb,
            font: 'F1',
            size: 7.2,
            x: rightX + 142,
            y: curY - 11,
            text: _clip(s.className, 8),
          );
          sb.writeln('0.85 0.18 0.30 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 7.2,
            x: rightX + 190,
            y: curY - 11,
            text: '-${_fmtPts(s.totalNegativePoints)}',
          );
          sb.writeln('0.15 0.20 0.28 rg');
          _drawText(
            sb,
            font: 'F1',
            size: 7.1,
            x: rightX + 238,
            y: curY - 11,
            text: '${s.skippingActivityCount}x / ${s.absentFromSchoolDaysCount}hr',
          );
          _drawText(
            sb,
            font: 'F2',
            size: 7.0,
            x: rightX + 294,
            y: curY - 11,
            text: _clip(s.statusLabel, 16),
          );
        }

        curY -= rH;
      }

      pageStreams.add(sb.toString());
    }

    // =========================================================================
    // BAGIAN 3: TABEL REKAPITULASI POIN PER KELAS (AUTO-PAGINATED + RATA-RATA)
    // =========================================================================
    final List<({String title, double width})> summaryCols = [
      (title: 'No', width: 24),
      (title: AppHelper.translate('student_name'), width: 158),
      (title: AppHelper.translate('class_label'), width: 52),
      (title: 'Poin (+)', width: 46),
      (title: 'Poin (-)', width: 46),
      (title: 'Skor Akhir', width: 50),
      (title: 'Abs.Harian', width: 48),
      (title: 'Abs.Keg', width: 46),
      (title: 'Prestasi', width: 46),
      (title: 'Sanksi', width: 44),
      (title: 'Bolos Keg.', width: 48),
      (title: 'Alpa Sek.', width: 46),
      (title: 'Status Disiplin', width: 68),
      (title: 'Grafik', width: 55),
    ];

    for (final cs in classSummaries) {
      final entries = groupedByClass[cs.className] ?? const [];
      if (entries.isEmpty) continue;
      int idxInClass = 0;

      final double classHealthPct = cs.studentCount > 0 ? ((cs.studentCount - cs.coachingAndSpCount) / cs.studentCount) * 100.0 : 100.0;

      while (idxInClass < entries.length) {
        final sb = StringBuffer();
        _drawTopReportBanner(
          sb,
          schoolName: schoolName,
          subtitle: 'REKAPITULASI POIN & KEDISIPLINAN KELAS: ${cs.className}',
          periodLabel: periodLabel,
          classFilterLabel: cs.className,
          printedAtLabel: printedAtLabel,
          overallHealthRate: classHealthPct,
          totalPositivePts: cs.totalPositivePoints,
          totalNegativePts: cs.totalNegativePoints,
        );

        double curY = pageH - margin - 58;

        sb.writeln('0.93 0.95 1.00 rg');
        sb.writeln('$margin ${curY - 20} ${pageW - margin * 2} 20 re f');
        sb.writeln('0.19 0.18 0.51 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 8.6,
          x: margin + 8,
          y: curY - 13,
          text: '${AppHelper.translate('class_label').toUpperCase()}: ${cs.className} (${cs.studentCount} ${AppHelper.translate('students')})   |   Total (+): +${_fmtPts(cs.totalPositivePoints)}   |   Total (-): -${_fmtPts(cs.totalNegativePoints)}   |   Rata Skor: ${_fmtPts(cs.avgNetScore)}',
        );
        _drawInlineVectorBar(
          sb,
          x: pageW - margin - 110,
          y: curY - 13,
          width: 100,
          height: 6,
          percent: classHealthPct,
        );
        curY -= 24;

        const double headerH = 19.0;
        sb.writeln('0.31 0.27 0.90 rg');
        sb.writeln(
          '$margin ${curY - headerH} ${pageW - margin * 2} $headerH re f',
        );
        sb.writeln('1 1 1 rg');

        double colX = margin;
        for (final col in summaryCols) {
          _drawText(
            sb,
            font: 'F2',
            size: 7.0,
            x: colX + 2.5,
            y: curY - 12.5,
            text: col.title,
          );
          colX += col.width;
        }
        curY -= headerH;

        const double rowH = 16.0;
        while (idxInClass < entries.length && (curY - rowH) >= (margin + 38)) {
          final s = entries[idxInClass];

          if (idxInClass.isOdd) {
            sb.writeln('0.97 0.98 0.99 rg');
            sb.writeln(
              '$margin ${curY - rowH} ${pageW - margin * 2} $rowH re f',
            );
          }

          sb.writeln('0.89 0.91 0.94 RG 0.5 w');
          sb.writeln(
            '$margin ${curY - rowH} m ${pageW - margin} ${curY - rowH} l S',
          );

          final List<String> vals = [
            '${idxInClass + 1}',
            _clip(s.studentName, 28),
            _clip(s.className, 9),
            '+${_fmtPts(s.totalPositivePoints)}',
            '-${_fmtPts(s.totalNegativePoints)}',
            _fmtPts(s.netScore),
            s.dailyPoints > 0 ? '-${_fmtPts(s.dailyPoints)}' : '0',
            s.customPoints > 0 ? '-${_fmtPts(s.customPoints)}' : '0',
            s.streakAndAchievementPoints > 0 ? '+${_fmtPts(s.streakAndAchievementPoints)}' : '0',
            s.manualSanctionPoints > 0 ? '-${_fmtPts(s.manualSanctionPoints)}' : '0',
            '${s.skippingActivityCount}x',
            '${s.absentFromSchoolDaysCount} hr',
            _clip(s.statusLabel, 13),
          ];

          double cx = margin;
          for (int c = 0; c < vals.length; c++) {
            if (c == 3 && s.totalPositivePoints > 0) {
              sb.writeln('0.05 0.55 0.38 rg');
            } else if ((c == 4 || c == 6 || c == 7 || c == 9) && s.totalNegativePoints > 0) {
              sb.writeln('0.85 0.18 0.30 rg');
            } else {
              sb.writeln('0.15 0.20 0.28 rg');
            }
            _drawText(
              sb,
              font: (c == 1 || c == 3 || c == 4 || c == 5 || c == 12) ? 'F2' : 'F1',
              size: 7.1,
              x: cx + 2.5,
              y: curY - 11,
              text: vals[c],
            );
            cx += summaryCols[c].width;
          }

          final double healthScoreBar = (100.0 - s.totalNegativePoints + (s.totalPositivePoints * 0.5)).clamp(5.0, 100.0);
          _drawInlineVectorBar(
            sb,
            x: cx + 3,
            y: curY - 10.5,
            width: summaryCols.last.width - 8,
            height: 5.5,
            percent: healthScoreBar,
            customRgb: s.totalNegativePoints >= 50 ? '0.96 0.25 0.37' : (s.totalNegativePoints >= 25 ? '0.96 0.62 0.04' : '0.06 0.73 0.51'),
          );

          curY -= rowH;
          idxInClass++;
        }

        if (idxInClass >= entries.length) {
          sb.writeln('0.92 0.94 0.97 rg');
          sb.writeln(
            '$margin ${curY - rowH} ${pageW - margin * 2} $rowH re f',
          );
          final double sumDaily = entries.fold(0.0, (a, b) => a + b.dailyPoints);
          final double sumCustom = entries.fold(0.0, (a, b) => a + b.customPoints);
          final double sumAch = entries.fold(0.0, (a, b) => a + b.streakAndAchievementPoints);
          final double sumSanc = entries.fold(0.0, (a, b) => a + b.manualSanctionPoints);

          final List<String> avgVals = [
            '',
            'TOTAL & RATA-RATA KELAS ${cs.className}',
            '${cs.studentCount} Siswa',
            '+${_fmtPts(cs.totalPositivePoints)}',
            '-${_fmtPts(cs.totalNegativePoints)}',
            _fmtPts(cs.avgNetScore),
            '-${_fmtPts(sumDaily)}',
            '-${_fmtPts(sumCustom)}',
            '+${_fmtPts(sumAch)}',
            '-${_fmtPts(sumSanc)}',
            '${cs.skippingActivityCount}x',
            '${cs.absentSchoolDaysCount} hr',
            '${classHealthPct.toStringAsFixed(0)}% Baik',
          ];

          sb.writeln('0.08 0.12 0.20 rg');
          double cx = margin;
          for (int c = 0; c < avgVals.length; c++) {
            _drawText(
              sb,
              font: 'F2',
              size: 7.1,
              x: cx + 2.5,
              y: curY - 11,
              text: avgVals[c],
            );
            cx += summaryCols[c].width;
          }
          _drawInlineVectorBar(
            sb,
            x: cx + 3,
            y: curY - 10.5,
            width: summaryCols.last.width - 8,
            height: 5.5,
            percent: classHealthPct,
          );
        }

        pageStreams.add(sb.toString());
      }
    }

    // Add footer page numbers to all pages
    final int totalPages = pageStreams.length;
    for (int i = 0; i < totalPages; i++) {
      final footerSb = StringBuffer(pageStreams[i]);
      footerSb.writeln('0.45 0.50 0.58 rg');
      _drawText(
        footerSb,
        font: 'F1',
        size: 8,
        x: pageW - margin - 85,
        y: margin - 12,
        text: 'Halaman ${i + 1} dari $totalPages',
      );
      pageStreams[i] = footerSb.toString();
    }

    return _compilePdfDocument(pageStreams);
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

    writeObj(
      3,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    );
    writeObj(
      4,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    );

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
    out.write(
      'trailer\n<< /Size $totalObjs /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF',
    );

    return Uint8List.fromList(latin1.encode(out.toString()));
  }
}
