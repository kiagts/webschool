import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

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

  /// Potongan daftar `filteredStudentSummaries` yang di-render ke UI secara bertahap (Smart Lazy Load)
  List<StudentPointSummaryItem> get visibleStudentSummaries {
    final total = filteredStudentSummaries.length;
    final lim = visibleLimit.value;
    if (total <= lim) return filteredStudentSummaries;
    return filteredStudentSummaries.sublist(0, lim);
  }

  bool get hasMoreToLoad => filteredStudentSummaries.length > visibleLimit.value;

  void loadMoreStudents() {
    if (!hasMoreToLoad || isLoadingMore.value) return;
    isLoadingMore.value = true;
    Future.delayed(const Duration(milliseconds: 80), () {
      visibleLimit.value = (visibleLimit.value + _pageStep).clamp(
        0,
        filteredStudentSummaries.length + _pageStep,
      );
      isLoadingMore.value = false;
    });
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
        await FileSaver.instance.saveFile(
          name: fileName,
          bytes: Uint8List.fromList(fileBytes),
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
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
  // EXPORT PDF VEKTOR LAPORAN POIN & KEDISIPLINAN SISWA
  // ===========================================================================
  Future<void> exportToPdf() async {
    if (isExportingPdf.value) return;
    if (filteredStudentSummaries.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('no_data_to_export'));
      }
      return;
    }

    isExportingPdf.value = true;
    exportStatusMessage.value = AppHelper.translate('preparing_pdf_document');
    await Future.delayed(const Duration(milliseconds: 50));

    try {
      final doc = pw.Document();
      final schoolName = settingController.schoolSetting.value?.name ?? 'SKULHUB';
      final range = selectedDateRange.value;
      final periodLabel = range == null ? '-' : '${DateFormat("dd MMM yyyy").format(range.start)} - ${DateFormat("dd MMM yyyy").format(range.end)}';

      final grouped = groupedByClass;
      final classSummaries = grouped.entries.map((e) => computeClassSummary(e.key, e.value)).toList();

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(24),
          build: (pw.Context ctx) => [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      schoolName.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'LAPORAN REKAPITULASI POIN & KEDISIPLINAN SISWA',
                      style: const pw.TextStyle(fontSize: 11),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      '${AppHelper.translate('period_label')}: $periodLabel',
                      style: const pw.TextStyle(fontSize: 9.5),
                    ),
                    pw.Text(
                      '${AppHelper.translate('class_label')}: ${selectedClassroom.value}',
                      style: const pw.TextStyle(fontSize: 9.5),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 10),
            pw.Divider(thickness: 0.8),
            pw.SizedBox(height: 8),

            // Tabel 1: Ringkasan Per Kelas
            pw.Text(
              AppHelper.translate('point_summary_statistics_title'),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headers: [
                AppHelper.translate('class_label'),
                AppHelper.translate('students'),
                'Poin (+)',
                'Poin (-)',
                'Rata Skor',
                AppHelper.translate('filter_skipping_activity'),
                AppHelper.translate('filter_absent_from_school'),
                AppHelper.translate('exemplary_short'),
                'Pembinaan/SP',
              ],
              data: classSummaries
                  .map(
                    (c) => [
                      c.className,
                      '${c.studentCount}',
                      '+${c.totalPositivePoints.toStringAsFixed(1)}',
                      '-${c.totalNegativePoints.toStringAsFixed(1)}',
                      c.avgNetScore.toStringAsFixed(1),
                      '${c.skippingActivityCount}',
                      '${c.absentSchoolDaysCount}',
                      '${c.exemplaryCount}',
                      '${c.coachingAndSpCount}',
                    ],
                  )
                  .toList(),
            ),
            pw.SizedBox(height: 14),

            // Tabel 2: Daftar Poin Siswa
            pw.Text(
              AppHelper.translate('student_point_report_title'),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
              headers: [
                'No',
                AppHelper.translate('student_name'),
                AppHelper.translate('class_label'),
                'Poin (+)',
                'Poin (-)',
                'Skor Akhir',
                AppHelper.translate('status_label'),
                AppHelper.translate('filter_skipping_activity'),
                AppHelper.translate('filter_absent_from_school'),
                AppHelper.translate('records_label'),
              ],
              data: List.generate(filteredStudentSummaries.length, (i) {
                final s = filteredStudentSummaries[i];
                return [
                  '${i + 1}',
                  s.studentName,
                  s.className,
                  '+${s.totalPositivePoints.toStringAsFixed(1)}',
                  '-${s.totalNegativePoints.toStringAsFixed(1)}',
                  s.netScore.toStringAsFixed(1),
                  s.statusLabel,
                  '${s.skippingActivityCount}x',
                  '${s.absentFromSchoolDaysCount} hr',
                  '${s.records.length}',
                ];
              }),
            ),
          ],
        ),
      );

      final bytes = await doc.save();
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'Laporan_Poin_Siswa_${DateFormat("yyyyMMdd_HHmm").format(DateTime.now())}.pdf',
      );
    } catch (e) {
      debugPrint('Error exporting student point report to PDF: $e');
      if (context.mounted) {
        AppSnackbar.error(context, '${AppHelper.translate("failed_to_export")}: $e');
      }
    } finally {
      isExportingPdf.value = false;
      exportStatusMessage.value = '';
    }
  }
}
