import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Controller Terpadu untuk Halaman Daftar & Rekap Poin Siswa (`StudentPointRecapController`).
///
/// Dirancang khusus untuk menangani **Data Besar (Big Data)** secara ringan & bebas lag:
/// - **Smart Lazy Load / Infinite Scroll** untuk daftar siswa maupun grup per kelas
/// - **Smart View Modes**: `'compact'` (Daftar Ringkas Akumulasi Siswa) dan `'by_class'` (Smart Group Per Kelas)
/// - **Manajemen Hapus Poin Lengkap**: Hapus 1 Catatan Poin, Pilih Sebagian Siswa untuk Dihapus,
///   Hapus Semua sesuai Filter Aktif (`deleteFilteredPoints`), maupun Hapus Seluruh Data Poin pada Periode (`deleteAllPeriodPoints`)
/// - **Evaluasi Otomatis Streak Reward** untuk Absensi Harian & Kegiatan Kustom secara idempoten.
class StudentPointRecapController extends GetxController {
  final BuildContext context;
  final String? initialClassId;
  final DateTime? initialDate;

  StudentPointRecapController({
    required this.context,
    this.initialClassId,
    this.initialDate,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isLoadingMore = false.obs;
  final isEvaluatingStreaks = false.obs;
  final isSavingManualPoint = false.obs;
  final isDeleting = false.obs;

  // --- BIG DATA SMART LAZY LOAD & SMART VIEW STATE ---
  static const int _lazyBatchSize = 35;
  final visibleSummariesLimit = 35.obs;

  /// `'compact'` = Daftar Ringkas (Infinite Scroll), `'by_class'` = Smart Group Per Kelas
  final smartViewMode = 'compact'.obs;

  /// Menyimpan kelas mana saja yang sedang dibuka (expanded) pada mode `'by_class'`
  final expandedClassGroups = RxSet<String>();

  // --- MULTI-SELECT & BULK DELETE STATE ---
  final isSelectionMode = false.obs;
  final selectedStudentIdsForDelete = <String>{}.obs;

  /// Rentang tanggal filter: `'today'` | `'7_days'` | `'30_days'` | `'custom_range'`
  final dateRangePreset = '30_days'.obs;
  final startDate = DateTime.now().subtract(const Duration(days: 29)).obs;
  final endDate = DateTime.now().obs;

  /// Filter Kelas (`null` = Semua Kelas)
  final availableClasses = RxList<ClassroomModel>([]);
  final selectedClassId = RxnString(null);

  /// Filter Arah Poin: `null` (Semua) | `StudentPointDirection.positive` | `StudentPointDirection.negative`
  final selectedDirectionFilter = Rxn<StudentPointDirection>(null);

  /// Filter Tipe Poin: `null` (Semua) | `StudentPointType.attendance` | `achievement` | `sanction` | `academic` | `extracurricular` | `competition` | `custom`
  final selectedTypeFilter = Rxn<StudentPointType>(null);

  /// Filter Sub-Tipe Kejadian: `'all'` | `'activity_skipped'` | `'absent_from_school'` | `'daily_skipped_slot'` | `'streak_reward'`
  final selectedSubTypeFilter = 'all'.obs;

  final searchQuery = ''.obs;

  /// Kebijakan global poin sekolah
  final globalPolicy = const GlobalPointPolicyConfig().obs;

  /// Seluruh siswa aktif
  final allActiveStudents = RxList<StudentAdmissionModel>([]);

  /// Seluruh catatan poin mentah pada rentang tanggal terpilih
  final allPointRecords = RxList<StudentPointModel>([]);

  /// Catatan poin yang lolos filter aktif saat ini (untuk perhitungan hapus filter)
  final filteredPointRecords = RxList<StudentPointModel>([]);

  /// Ringkasan akumulasi poin per siswa setelah difilter (seluruhnya di memori)
  final studentSummaries = RxList<StudentPointSummaryItem>([]);

  /// Potongan daftar `studentSummaries` yang di-render ke layar secara bertahap (Smart Lazy Load)
  List<StudentPointSummaryItem> get visibleStudentSummaries {
    final total = studentSummaries.length;
    final limit = visibleSummariesLimit.value;
    if (total <= limit) return studentSummaries;
    return studentSummaries.sublist(0, limit);
  }

  bool get hasMoreSummariesToShow => studentSummaries.length > visibleSummariesLimit.value;

  void loadMoreSummaries() {
    if (!hasMoreSummariesToShow || isLoadingMore.value) return;
    isLoadingMore.value = true;
    Future.delayed(const Duration(milliseconds: 90), () {
      visibleSummariesLimit.value = (visibleSummariesLimit.value + _lazyBatchSize).clamp(0, studentSummaries.length + _lazyBatchSize);
      isLoadingMore.value = false;
    });
  }

  /// Mengelompokkan `studentSummaries` berdasarkan kelas untuk mode Smart View (`'by_class'`)
  Map<String, List<StudentPointSummaryItem>> get groupedByClass {
    final map = <String, List<StudentPointSummaryItem>>{};
    for (final item in studentSummaries) {
      final key = item.className.isNotEmpty && item.className != '-' ? item.className : AppHelper.translate('others_label');
      map.putIfAbsent(key, () => []).add(item);
    }
    final sortedKeys = map.keys.toList()..sort();
    return {for (final k in sortedKeys) k: map[k]!};
  }

  void toggleClassGroup(String className) {
    if (expandedClassGroups.contains(className)) {
      expandedClassGroups.remove(className);
    } else {
      expandedClassGroups.add(className);
    }
    expandedClassGroups.refresh();
  }

  bool get canManagePoints {
    final user = userController.userData.value;
    if (user == null) return false;
    final role = (user.role ?? '').trim().toLowerCase();
    final isCounselor = user.isCounselor == true;
    return role == 'admin' || role == 'principal' || role == 'admindepartment' || ((role == 'teacher' || role == 'staff') && isCounselor);
  }

  bool get canDeletePoints {
    final user = userController.userData.value;
    if (user == null) return false;
    final role = (user.role ?? '').trim().toLowerCase();
    return CustomAttendanceSessionModel.isAdminOrPrincipalRole(role) || user.isCounselor == true;
  }

  bool get hasActiveFilter => (selectedClassId.value != null && selectedClassId.value!.isNotEmpty) || selectedDirectionFilter.value != null || selectedTypeFilter.value != null || selectedSubTypeFilter.value != 'all' || searchQuery.value.trim().isNotEmpty;

  int get totalPeriodRecordsCount => allPointRecords.length;
  int get filteredRecordsCount => filteredPointRecords.length;

  int get selectedStudentsRecordsCount {
    if (selectedStudentIdsForDelete.isEmpty) return 0;
    return filteredPointRecords.where((r) => selectedStudentIdsForDelete.contains(r.studentId)).length;
  }

  bool get isAllFilteredStudentsSelected {
    if (studentSummaries.isEmpty) return false;
    return studentSummaries.every(
      (s) => selectedStudentIdsForDelete.contains(s.studentId),
    );
  }

  /// Tren 7 hari terakhir (Poin Positif vs Poin Negatif) untuk grafik spline analitik
  List<({String label, DateTime date, double posPoints, double negPoints})> get last7DaysPointTrend {
    final anchor = endDate.value;
    final endOnly = DateTime(anchor.year, anchor.month, anchor.day);
    final List<({String label, DateTime date, double posPoints, double negPoints})> points = [];

    for (int i = 6; i >= 0; i--) {
      final d = endOnly.subtract(Duration(days: i));
      double posOnDay = 0.0;
      double negOnDay = 0.0;
      for (final r in filteredPointRecords) {
        final rd = r.date.toDate();
        if (rd.year == d.year && rd.month == d.month && rd.day == d.day) {
          if (r.isPositive) {
            posOnDay += r.points;
          } else {
            negOnDay += r.points;
          }
        }
      }
      points.add((
        label: DateFormat('E').format(d),
        date: d,
        posPoints: posOnDay,
        negPoints: negOnDay,
      ));
    }
    return points;
  }

  /// Preset Cepat untuk Pemberian Poin Positif (`+`) & Negatif (`-`)
  static const List<Map<String, dynamic>> positivePresets = [
    {
      'labelKey': 'preset_achievement_contest_winner',
      'points': 50.0,
      'type': StudentPointType.competition,
      'subType': StudentPointSubType.competitionWinner,
    },
    {
      'labelKey': 'preset_achievement_active_officer',
      'points': 15.0,
      'type': StudentPointType.extracurricular,
      'subType': StudentPointSubType.extracurricularActive,
    },
    {
      'labelKey': 'preset_achievement_tahfidz_progress',
      'points': 20.0,
      'type': StudentPointType.academic,
      'subType': StudentPointSubType.academicExcellence,
    },
    {
      'labelKey': 'preset_achievement_good_conduct',
      'points': 10.0,
      'type': StudentPointType.achievement,
      'subType': StudentPointSubType.manualAchievement,
    },
  ];

  static const List<Map<String, dynamic>> negativePresets = [
    {
      'labelKey': 'preset_sanction_incomplete_uniform',
      'points': 5.0,
      'type': StudentPointType.sanction,
      'subType': StudentPointSubType.manualSanction,
    },
    {
      'labelKey': 'preset_sanction_leaving_school_area',
      'points': 15.0,
      'type': StudentPointType.sanction,
      'subType': StudentPointSubType.manualSanction,
    },
    {
      'labelKey': 'preset_sanction_disrupting_class',
      'points': 10.0,
      'type': StudentPointType.sanction,
      'subType': StudentPointSubType.manualSanction,
    },
    {
      'labelKey': 'preset_sanction_heavy_violation',
      'points': 25.0,
      'type': StudentPointType.sanction,
      'subType': StudentPointSubType.manualSanction,
    },
  ];

  @override
  void onInit() {
    super.onInit();
    if (initialClassId != null && initialClassId!.trim().isNotEmpty) {
      selectedClassId.value = initialClassId;
    }
    if (initialDate != null) {
      final d = DateTime(
        initialDate!.year,
        initialDate!.month,
        initialDate!.day,
      );
      startDate.value = d.subtract(const Duration(days: 29));
      endDate.value = d;
    }

    debounce(
      searchQuery,
      (_) => _recomputeSummaries(),
      time: const Duration(milliseconds: 220),
    );
    fetchInitialData();
  }

  // --- STATISTIK GLOBAL ---
  double get grandTotalPositivePoints => studentSummaries.fold(
    0.0,
    (sum, item) => sum + item.totalPositivePoints,
  );

  double get grandTotalNegativePoints => studentSummaries.fold(
    0.0,
    (sum, item) => sum + item.totalNegativePoints,
  );

  int get totalSkippingActivityIncidents => studentSummaries.fold(
    0,
    (sum, item) => sum + item.skippingActivityCount,
  );

  int get totalAbsentFromSchoolDays => studentSummaries.fold(
    0,
    (sum, item) => sum + item.absentFromSchoolDaysCount,
  );

  int get totalRewardsGrantedCount => studentSummaries.fold(
    0,
    (sum, item) => sum + item.rewardCount,
  );

  String? get selectedClassNameLabel {
    final cid = selectedClassId.value;
    if (cid == null || cid.isEmpty) return null;
    return availableClasses.firstWhereOrNull((c) => c.id == cid)?.name;
  }

  Future<void> fetchInitialData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchGlobalPolicyAndStudents(),
        _fetchClasses(),
        fetchPointRecords(),
      ]);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchGlobalPolicyAndStudents() async {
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
      final Map<String, StudentAdmissionModel> uniqueStudents = {};
      for (final doc in studentSnap.docs) {
        final st = StudentAdmissionModel.fromFirestore(doc);
        final uid = (st.userId ?? '').trim();
        if (uid.isNotEmpty) {
          uniqueStudents[uid] = st;
        }
      }
      final sorted = uniqueStudents.values.toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      allActiveStudents.assignAll(sorted);
    } catch (e) {
      debugPrint("Error fetching global policy & students: $e");
    }
  }

  Future<void> _fetchClasses() async {
    try {
      final list = await AcademyService.getClassroom();
      list.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      availableClasses.assignAll(list);
    } catch (e) {
      debugPrint("Error fetching classes: $e");
    }
  }

  void setDateRangePreset(String preset) {
    dateRangePreset.value = preset;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (preset == 'today') {
      startDate.value = today;
      endDate.value = today;
      fetchPointRecords();
    } else if (preset == '7_days') {
      startDate.value = today.subtract(const Duration(days: 6));
      endDate.value = today;
      fetchPointRecords();
    } else if (preset == '30_days') {
      startDate.value = today.subtract(const Duration(days: 29));
      endDate.value = today;
      fetchPointRecords();
    }
  }

  Future<void> setCustomDateRange(DateTime start, DateTime end) async {
    dateRangePreset.value = 'custom_range';
    startDate.value = DateTime(start.year, start.month, start.day);
    endDate.value = DateTime(end.year, end.month, end.day);
    await fetchPointRecords();
  }

  void setClassFilter(String? classId) {
    selectedClassId.value = classId;
    _recomputeSummaries();
  }

  void setDirectionFilter(StudentPointDirection? direction) {
    selectedDirectionFilter.value = direction;
    _recomputeSummaries();
  }

  void setTypeFilter(StudentPointType? type) {
    selectedTypeFilter.value = type;
    _recomputeSummaries();
  }

  void setSubTypeFilter(String subTypeFilter) {
    selectedSubTypeFilter.value = subTypeFilter;
    _recomputeSummaries();
  }

  void resetAllFilters() {
    selectedClassId.value = null;
    selectedDirectionFilter.value = null;
    selectedTypeFilter.value = null;
    selectedSubTypeFilter.value = 'all';
    searchQuery.value = '';
    _recomputeSummaries();
  }

  // ===========================================================================
  // MANAJEMEN PILIH & HAPUS POIN (INDIVIDU, FILTER, MAUPUN SELURUH PERIODE)
  // ===========================================================================

  void toggleSelectionMode({bool? force}) {
    if (!canDeletePoints) return;
    final next = force ?? !isSelectionMode.value;
    isSelectionMode.value = next;
    if (!next) {
      selectedStudentIdsForDelete.clear();
    }
  }

  void toggleSelectStudentForDelete(String studentId) {
    if (!canDeletePoints) return;
    if (selectedStudentIdsForDelete.contains(studentId)) {
      selectedStudentIdsForDelete.remove(studentId);
    } else {
      selectedStudentIdsForDelete.add(studentId);
    }
  }

  void selectAllFilteredStudentsForDelete() {
    if (!canDeletePoints) return;
    final ids = studentSummaries.map((s) => s.studentId).toList();
    if (ids.every((id) => selectedStudentIdsForDelete.contains(id))) {
      selectedStudentIdsForDelete.removeAll(ids);
    } else {
      selectedStudentIdsForDelete.addAll(ids);
    }
  }

  Future<int> _batchDeletePointDocIds(List<String> docIds) async {
    final cleanIds = docIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList();
    if (cleanIds.isEmpty) return 0;

    const int chunkSize = 400;
    for (int i = 0; i < cleanIds.length; i += chunkSize) {
      final chunk = cleanIds.sublist(
        i,
        (i + chunkSize > cleanIds.length) ? cleanIds.length : i + chunkSize,
      );
      final batch = FirebaseFirestore.instance.batch();
      for (final id in chunk) {
        batch.delete(dbRefs.studentPointsRef.doc(id));
      }
      await batch.commit();
    }
    return cleanIds.length;
  }

  /// Hapus seluruh catatan poin milik siswa yang dipilih pada mode multi-select
  Future<void> deleteSelectedStudentsPoints() async {
    if (!canDeletePoints || selectedStudentIdsForDelete.isEmpty || isDeleting.value) {
      return;
    }

    isDeleting.value = true;
    try {
      final targetDocIds = filteredPointRecords.where((r) => selectedStudentIdsForDelete.contains(r.studentId)).map((r) => r.id).toList();
      final deletedCount = await _batchDeletePointDocIds(targetDocIds);

      final deletedSet = targetDocIds.toSet();
      allPointRecords.removeWhere((r) => deletedSet.contains(r.id));
      selectedStudentIdsForDelete.clear();
      isSelectionMode.value = false;
      _recomputeSummaries();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate(
            'selected_point_records_deleted_msg',
            args: [deletedCount.toString()],
          ),
        );
      }
    } catch (e, st) {
      _logPointError("deleteSelectedStudentsPoints", e, st);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_delete_data')}: $e",
        );
      }
    } finally {
      isDeleting.value = false;
    }
  }

  /// Hapus seluruh catatan poin yang sesuai Filter aktif (`onlyFiltered: true`)
  /// atau Hapus Seluruh Poin pada Periode Tanggal aktif (`onlyFiltered: false`)
  Future<void> deleteAllOrFilteredPoints({required bool onlyFiltered}) async {
    if (!canDeletePoints || isDeleting.value) return;

    isDeleting.value = true;
    try {
      final List<String> targetDocIds = onlyFiltered ? filteredPointRecords.map((r) => r.id).toList() : allPointRecords.map((r) => r.id).toList();

      final deletedCount = await _batchDeletePointDocIds(targetDocIds);
      final deletedSet = targetDocIds.toSet();
      allPointRecords.removeWhere((r) => deletedSet.contains(r.id));
      selectedStudentIdsForDelete.clear();
      isSelectionMode.value = false;
      _recomputeSummaries();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          onlyFiltered
              ? AppHelper.translate(
                  'filtered_point_records_deleted_msg',
                  args: [deletedCount.toString()],
                )
              : AppHelper.translate(
                  'all_period_point_records_deleted_msg',
                  args: [deletedCount.toString()],
                ),
        );
      }
    } catch (e, st) {
      _logPointError("deleteAllOrFilteredPoints", e, st);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_delete_data')}: $e",
        );
      }
    } finally {
      isDeleting.value = false;
    }
  }

  void _logPointError(String label, Object error, [StackTrace? st]) {
    final errStr = error.toString();
    final urlMatch = RegExp(r'https://console\.firebase\.google\.com[^\s\]]+').firstMatch(errStr);
    debugPrint(
      "================================================================================\n"
      "🔥 [STUDENT POINT RECAP ERROR] -> $label\n"
      "Pesan Error: $errStr\n"
      "${urlMatch != null ? '👉 KLIK LINK INDEX FIRESTORE: ${urlMatch.group(0)}\n' : ''}"
      "================================================================================",
      wrapWidth: 2048,
    );
    if (st != null) {
      debugPrintStack(label: label, stackTrace: st, maxFrames: 10);
    }
  }

  Future<void> fetchPointRecords() async {
    isLoading.value = true;
    try {
      final sDate = DateTime(
        startDate.value.year,
        startDate.value.month,
        startDate.value.day,
      );
      final eDate = DateTime(
        endDate.value.year,
        endDate.value.month,
        endDate.value.day,
        23,
        59,
        59,
      );
      final startTs = Timestamp.fromDate(sDate);
      final endTs = Timestamp.fromDate(eDate);

      final snap = await dbRefs.studentPointsRef.where('date', isGreaterThanOrEqualTo: startTs).where('date', isLessThanOrEqualTo: endTs).get();

      final List<StudentPointModel> loaded = [];
      for (final doc in snap.docs) {
        final item = StudentPointModel.fromFirestore(doc);
        if (item.points > 0 || item.isSkippingActivity || item.isAbsentFromSchool || item.isSkippedSlot) {
          loaded.add(item);
        }
      }

      loaded.sort((a, b) => b.date.compareTo(a.date));
      allPointRecords.assignAll(loaded);
      _recomputeSummaries();
    } catch (e, st) {
      _logPointError("fetchPointRecords", e, st);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_load_data')}: $e",
        );
      }
    } finally {
      isLoading.value = false;
    }
  }

  void _recomputeSummaries() {
    visibleSummariesLimit.value = _lazyBatchSize;

    final clsFilter = selectedClassId.value;
    final dirFilter = selectedDirectionFilter.value;
    final typeFilter = selectedTypeFilter.value;
    final subFilter = selectedSubTypeFilter.value;
    final q = searchQuery.value.trim().toLowerCase();
    final policy = globalPolicy.value;

    final Map<String, List<StudentPointModel>> groupedByStudent = {};
    final List<StudentPointModel> matchedRawRecords = [];

    for (final rec in allPointRecords) {
      if (clsFilter != null && clsFilter.isNotEmpty && rec.classroomId != clsFilter) {
        continue;
      }
      if (dirFilter != null && rec.direction != dirFilter) {
        continue;
      }
      if (typeFilter != null && rec.type != typeFilter) {
        continue;
      }
      if (subFilter != 'all') {
        if (subFilter == 'activity_skipped' && !rec.isSkippingActivity) {
          continue;
        }
        if (subFilter == 'absent_from_school' && !rec.isAbsentFromSchool) {
          continue;
        }
        if (subFilter == 'daily_skipped_slot' && !rec.isSkippedSlot) {
          continue;
        }
        if (subFilter == 'streak_reward' && !rec.isStreakReward) {
          continue;
        }
      }
      if (q.isNotEmpty) {
        final matchName = rec.studentName.toLowerCase().contains(q);
        final matchClass = rec.className.toLowerCase().contains(q);
        final matchNisn = (rec.nisn ?? '').toLowerCase().contains(q);
        final matchTitle = rec.title.toLowerCase().contains(q);
        final matchReason = rec.reason.toLowerCase().contains(q);
        if (!matchName && !matchClass && !matchNisn && !matchTitle && !matchReason) {
          continue;
        }
      }

      matchedRawRecords.add(rec);
      groupedByStudent.putIfAbsent(rec.studentId, () => []).add(rec);
    }

    filteredPointRecords.assignAll(matchedRawRecords);

    final List<StudentPointSummaryItem> summaries = [];
    groupedByStudent.forEach((studentId, records) {
      if (records.isEmpty) return;
      final first = records.first;

      double posPts = 0.0;
      double negPts = 0.0;
      double dailyNegPts = 0.0;
      double customNegPts = 0.0;
      double streakAndAchPts = 0.0;
      double manualSancPts = 0.0;
      int skippingCount = 0;
      final Set<String> absentSchoolDateKeys = {};
      int absentSlots = 0;
      int lateEarly = 0;
      int rewardsCount = 0;

      for (final r in records) {
        if (r.isPositive) {
          posPts += r.points;
          streakAndAchPts += r.points;
          if (r.points > 0) rewardsCount++;
        } else {
          negPts += r.points;
          if (r.isDailyAttendance) {
            dailyNegPts += r.points;
            absentSlots += r.metadataAbsentSlotsCount;
            if (r.isAbsentFromSchool) {
              absentSchoolDateKeys.add(r.dateKey);
            }
          } else if (r.isCustomActivityAttendance) {
            customNegPts += r.points;
            if (r.isSkippingActivity) {
              skippingCount++;
            } else if (r.isAbsentFromSchool) {
              absentSchoolDateKeys.add(r.dateKey);
            }
          } else if (r.isSanctionType) {
            manualSancPts += r.points;
          }
        }

        if (r.isLateOrEarly) {
          lateEarly++;
        }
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

      summaries.add(
        StudentPointSummaryItem(
          studentId: studentId,
          studentName: first.studentName,
          nisn: first.nisn,
          classroomId: first.classroomId,
          className: first.className,
          totalPositivePoints: double.parse(posPts.toStringAsFixed(2)),
          totalNegativePoints: double.parse(negPts.toStringAsFixed(2)),
          netScore: double.parse(net.toStringAsFixed(2)),
          dailyPoints: double.parse(dailyNegPts.toStringAsFixed(2)),
          customPoints: double.parse(customNegPts.toStringAsFixed(2)),
          streakAndAchievementPoints: double.parse(streakAndAchPts.toStringAsFixed(2)),
          manualSanctionPoints: double.parse(manualSancPts.toStringAsFixed(2)),
          skippingActivityCount: skippingCount,
          absentFromSchoolDaysCount: absentSchoolDateKeys.length,
          totalAbsentSlotsCount: absentSlots,
          lateOrEarlyCount: lateEarly,
          rewardCount: rewardsCount,
          statusCode: evalStatus.code,
          statusLabel: evalStatus.label,
          records: records,
        ),
      );
    });

    summaries.sort((a, b) {
      if (dirFilter == StudentPointDirection.positive) {
        final cmpPos = b.totalPositivePoints.compareTo(a.totalPositivePoints);
        if (cmpPos != 0) return cmpPos;
      }
      final cmpNeg = b.totalNegativePoints.compareTo(a.totalNegativePoints);
      if (cmpNeg != 0) return cmpNeg;
      final cmpPos = b.totalPositivePoints.compareTo(a.totalPositivePoints);
      if (cmpPos != 0) return cmpPos;
      return a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase());
    });

    studentSummaries.assignAll(summaries);

    if (expandedClassGroups.isEmpty && summaries.isNotEmpty) {
      final keys = groupedByClass.keys.take(3);
      expandedClassGroups.addAll(keys);
    }
  }

  /// Menambahkan Catatan Pemberian Poin Siswa (`+` atau `-`) dengan tipe enum `StudentPointType` yang dinamis.
  Future<bool> addManualPointRecord({
    required List<StudentAdmissionModel> students,
    required StudentPointDirection direction,
    required StudentPointType type,
    StudentPointSubType? subType,
    required double points,
    required String title,
    required String reason,
    required DateTime date,
  }) async {
    if (students.isEmpty || points <= 0) return false;
    isSavingManualPoint.value = true;
    try {
      final officerId = userController.userData.value?.id ?? 'sys';
      final officerName = userController.userData.value?.name ?? AppHelper.translate('officer');
      final dateOnly = DateTime(date.year, date.month, date.day, 12, 0);
      final dateKey = DateFormat('dd-MM-yyyy').format(dateOnly);
      final resolvedSubType = subType ?? (direction == StudentPointDirection.positive ? StudentPointSubType.manualAchievement : StudentPointSubType.manualSanction);
      final nowTs = Timestamp.now();
      final batch = FirebaseFirestore.instance.batch();

      for (final st in students) {
        final uid = (st.userId ?? '').trim();
        if (uid.isEmpty) continue;
        final docRef = dbRefs.studentPointsRef.doc();
        final model = StudentPointModel(
          id: docRef.id,
          studentId: uid,
          studentName: st.name ?? AppHelper.translate('student'),
          nisn: null,
          classroomId: st.classroomId ?? '',
          className: st.className ?? '-',
          direction: direction,
          type: type,
          subType: resolvedSubType,
          referenceId: null,
          title: title.trim(),
          reason: reason.trim().isNotEmpty ? reason.trim() : title.trim(),
          points: points,
          date: Timestamp.fromDate(dateOnly),
          dateKey: dateKey,
          recordedById: officerId,
          recordedByName: officerName,
          createdAt: nowTs,
          updatedAt: nowTs,
        );
        batch.set(docRef, model.toFirestore(exceptNull: true));
      }

      await batch.commit();
      await fetchPointRecords();
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('manual_point_saved_success'),
        );
      }
      return true;
    } catch (e, st) {
      _logPointError("addManualPointRecord", e, st);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_save_changes')}: $e",
        );
      }
      return false;
    } finally {
      isSavingManualPoint.value = false;
    }
  }

  /// Mengevaluasi & Membagikan **Reward Streak Poin Positif (`+`)** secara otomatis
  /// untuk **Daily Attendance** maupun **Custom Attendance (Sholat/Kegiatan Rutin)**
  /// pada rentang tanggal / bulan yang dipilih secara idempoten (menggunakan deterministic key).
  Future<void> evaluateAndGrantStreakRewards() async {
    isEvaluatingStreaks.value = true;
    try {
      final sDate = DateTime(
        startDate.value.year,
        startDate.value.month,
        startDate.value.day,
      );
      final eDate = DateTime(
        endDate.value.year,
        endDate.value.month,
        endDate.value.day,
        23,
        59,
        59,
      );
      final startTs = Timestamp.fromDate(sDate);
      final endTs = Timestamp.fromDate(eDate);
      final periodKey = '${DateFormat('yyyyMMdd').format(sDate)}_${DateFormat('yyyyMMdd').format(eDate)}';
      final periodLabel = formattedDateRangeLabel;

      final officerId = userController.userData.value?.id ?? 'sys';
      final officerName = userController.userData.value?.name ?? AppHelper.translate('officer');

      final results = await Future.wait([
        dbRefs.attendanceRuleRef.get(),
        dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startTs).where('date', isLessThanOrEqualTo: endTs).get(),
        dbRefs.customAttendancesRef.get(),
      ]);

      final ruleDoc = results[0] as DocumentSnapshot;
      final dailyRecapsSnap = results[1] as QuerySnapshot;
      final customSessionsSnap = results[2] as QuerySnapshot;

      final InstitutionAttendanceModel? instRules = ruleDoc.exists ? InstitutionAttendanceModel.fromFirestore(ruleDoc) : null;

      WriteBatch batch = FirebaseFirestore.instance.batch();
      int batchOps = 0;
      int grantedCount = 0;

      Future<void> commitIfNeeded() async {
        if (batchOps >= 400) {
          await batch.commit();
          batch = FirebaseFirestore.instance.batch();
          batchOps = 0;
        }
      }

      // 1. EVALUASI STREAK REWARD ABSENSI HARIAN (DAILY ATTENDANCE)
      final Map<String, List<InstitutionAttendanceRecapModel>> dailyRecapsByClass = {};
      for (final doc in dailyRecapsSnap.docs) {
        final r = InstitutionAttendanceRecapModel.fromFirestore(doc);
        if (r.attendanceType == 'daily') {
          if (selectedClassId.value != null && selectedClassId.value!.isNotEmpty && r.classroomId != selectedClassId.value) {
            continue;
          }
          dailyRecapsByClass.putIfAbsent(r.classroomId, () => []).add(r);
        }
      }

      for (final entry in dailyRecapsByClass.entries) {
        final classId = entry.key;
        final classRecaps = entry.value;
        final ptConfig = instRules?.getPointConfigForClass(classId) ?? const AttendancePointConfig();
        if (!ptConfig.enableRewardPoints || !ptConfig.enableStreakReward || ptConfig.streakRewardPoint <= 0) {
          continue;
        }

        classRecaps.sort((a, b) => a.date.compareTo(b.date));
        final int totalActiveDays = classRecaps.length;
        if (totalActiveDays == 0) continue;

        final int requiredDays = ptConfig.streakPeriodMode == 'monthly' ? (totalActiveDays < ptConfig.streakTargetDays ? totalActiveDays : ptConfig.streakTargetDays) : ptConfig.streakTargetDays;

        if (totalActiveDays < requiredDays) continue;

        final Map<
          String,
          ({
            String name,
            String? nisn,
            String className,
            int validDays,
            bool broken,
          })
        >
        studentTrack = {};

        for (final recap in classRecaps) {
          recap.attendanceData.forEach((studentId, detail) {
            final prev =
                studentTrack[studentId] ??
                (
                  name: detail.name,
                  nisn: detail.nisn,
                  className: detail.className,
                  validDays: 0,
                  broken: false,
                );
            if (prev.broken) return;

            final bool hasAbsentSlot = detail.slots.values.any(
              (s) => s.status == 'absent' || s.status == 'late',
            );
            final st = detail.finalStatus;

            if (st == 'present' && !hasAbsentSlot) {
              studentTrack[studentId] = (
                name: prev.name,
                nisn: prev.nisn,
                className: prev.className,
                validDays: prev.validDays + 1,
                broken: false,
              );
            } else if ((st == 'permission' || st == 'sick') && ptConfig.allowExcusedInStreak) {
              studentTrack[studentId] = prev;
            } else {
              studentTrack[studentId] = (
                name: prev.name,
                nisn: prev.nisn,
                className: prev.className,
                validDays: prev.validDays,
                broken: true,
              );
            }
          });
        }

        for (final stEntry in studentTrack.entries) {
          final studentId = stEntry.key;
          final track = stEntry.value;
          if (!track.broken && track.validDays >= requiredDays) {
            final docId = StudentPointModel.buildDailyStreakDocId(
              periodKey,
              studentId,
            );
            final docRef = dbRefs.studentPointsRef.doc(docId);
            final model = StudentPointModel(
              id: docId,
              studentId: studentId,
              studentName: track.name,
              nisn: track.nisn,
              classroomId: classId,
              className: track.className,
              direction: StudentPointDirection.positive,
              type: StudentPointType.attendance,
              subType: StudentPointSubType.dailyStreakReward,
              referenceId: 'daily',
              title: AppHelper.translate('daily_streak_reward_title'),
              reason: '${AppHelper.translate("daily_streak_reward_reason")} (${track.validDays} ${AppHelper.translate("days_label")} • $periodLabel)',
              points: ptConfig.streakRewardPoint,
              date: endTs,
              dateKey: periodKey,
              recordedById: officerId,
              recordedByName: officerName,
              updatedAt: Timestamp.now(),
            );
            batch.set(
              docRef,
              model.toFirestore(exceptNull: true),
              SetOptions(merge: true),
            );
            batchOps++;
            grantedCount++;
            await commitIfNeeded();
          }
        }
      }

      // 2. EVALUASI STREAK REWARD CUSTOM ATTENDANCE (SHOLAT / KEGIATAN RUTIN)
      final List<CustomAttendanceSessionModel> eligibleSessions = [];
      for (final doc in customSessionsSnap.docs) {
        final s = CustomAttendanceSessionModel.fromFirestore(doc);
        if (!s.isClosed && s.pointConfig.enableRewardPoints && s.pointConfig.enableStreakReward && s.pointConfig.streakRewardPoint > 0) {
          eligibleSessions.add(s);
        }
      }

      for (final session in eligibleSessions) {
        final ptConfig = session.pointConfig;
        final List<DateTime> sessionDates = [];
        DateTime cursor = sDate;
        while (!cursor.isAfter(eDate)) {
          if (session.isActiveOnDate(cursor)) {
            sessionDates.add(cursor);
          }
          cursor = cursor.add(const Duration(days: 1));
        }
        if (sessionDates.isEmpty) continue;

        final recapsPerDate = await Future.wait(
          sessionDates.map((d) {
            final dStr = DateFormat('dd-MM-yyyy').format(d);
            return session.getRecapsCollection(dbRefs, dStr).get();
          }),
        );

        final Map<String, List<CustomAttendanceRecapModel>> customRecapsByClass = {};
        for (final snap in recapsPerDate) {
          for (final doc in snap.docs) {
            final r = CustomAttendanceRecapModel.fromFirestore(doc);
            if (selectedClassId.value != null && selectedClassId.value!.isNotEmpty && r.classroomId != selectedClassId.value) {
              continue;
            }
            customRecapsByClass.putIfAbsent(r.classroomId, () => []).add(r);
          }
        }

        for (final entry in customRecapsByClass.entries) {
          final classId = entry.key;
          final classRecaps = entry.value;
          classRecaps.sort((a, b) => a.date.compareTo(b.date));
          final int totalRecordedSessions = classRecaps.length;
          if (totalRecordedSessions == 0) continue;

          final int requiredSessions = ptConfig.streakPeriodMode == 'monthly' ? (totalRecordedSessions < ptConfig.streakTargetSessions ? totalRecordedSessions : ptConfig.streakTargetSessions) : ptConfig.streakTargetSessions;

          final Map<
            String,
            ({
              String name,
              String? nisn,
              String className,
              int presentCount,
              int frozenExcusedCount,
              bool broken,
            })
          >
          studentTrack = {};

          for (final recap in classRecaps) {
            recap.attendanceData.forEach((studentId, detail) {
              final prev =
                  studentTrack[studentId] ??
                  (
                    name: detail.name,
                    nisn: detail.nisn,
                    className: detail.className,
                    presentCount: 0,
                    frozenExcusedCount: 0,
                    broken: false,
                  );
              if (prev.broken) return;

              final st = detail.finalStatus;
              final isFrozenExcuse = ptConfig.freezeStreakOnMenstruationAndDispensation && (detail.isMenstruation || detail.isDispensation || st == 'permission' || st == 'sick');

              if (st == 'present') {
                studentTrack[studentId] = (
                  name: prev.name,
                  nisn: prev.nisn,
                  className: prev.className,
                  presentCount: prev.presentCount + 1,
                  frozenExcusedCount: prev.frozenExcusedCount,
                  broken: false,
                );
              } else if (isFrozenExcuse) {
                studentTrack[studentId] = (
                  name: prev.name,
                  nisn: prev.nisn,
                  className: prev.className,
                  presentCount: prev.presentCount,
                  frozenExcusedCount: prev.frozenExcusedCount + 1,
                  broken: false,
                );
              } else {
                studentTrack[studentId] = (
                  name: prev.name,
                  nisn: prev.nisn,
                  className: prev.className,
                  presentCount: prev.presentCount,
                  frozenExcusedCount: prev.frozenExcusedCount,
                  broken: true,
                );
              }
            });
          }

          for (final stEntry in studentTrack.entries) {
            final studentId = stEntry.key;
            final track = stEntry.value;
            final int effectiveCompleted = track.presentCount + track.frozenExcusedCount;
            if (!track.broken && track.presentCount > 0 && effectiveCompleted >= requiredSessions) {
              final docId = StudentPointModel.buildCustomStreakDocId(
                session.id,
                periodKey,
                studentId,
              );
              final docRef = dbRefs.studentPointsRef.doc(docId);
              final model = StudentPointModel(
                id: docId,
                studentId: studentId,
                studentName: track.name,
                nisn: track.nisn,
                classroomId: classId,
                className: track.className,
                direction: StudentPointDirection.positive,
                type: StudentPointType.attendance,
                subType: StudentPointSubType.activityStreakReward,
                referenceId: session.id,
                title: session.title,
                reason: '${AppHelper.translate("custom_streak_reward_reason")} ${session.title} (${track.presentCount}x ${AppHelper.translate("present")}${track.frozenExcusedCount > 0 ? ", ${track.frozenExcusedCount}x ${AppHelper.translate("permission")}" : ""} • $periodLabel)',
                points: ptConfig.streakRewardPoint,
                date: endTs,
                dateKey: periodKey,
                recordedById: officerId,
                recordedByName: officerName,
                updatedAt: Timestamp.now(),
              );
              batch.set(
                docRef,
                model.toFirestore(exceptNull: true),
                SetOptions(merge: true),
              );
              batchOps++;
              grantedCount++;
              await commitIfNeeded();
            }
          }
        }
      }

      if (batchOps > 0) {
        await batch.commit();
      }
      await fetchPointRecords();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          "${AppHelper.translate('streak_evaluation_completed')}: $grantedCount ${AppHelper.translate('students')}",
        );
      }
    } catch (e, st) {
      _logPointError("evaluateAndGrantStreakRewards", e, st);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_sync')}: $e",
        );
      }
    } finally {
      isEvaluatingStreaks.value = false;
    }
  }

  Future<void> deletePointRecord(StudentPointModel record) async {
    isDeleting.value = true;
    try {
      await dbRefs.studentPointsRef.doc(record.id).delete();
      allPointRecords.removeWhere((r) => r.id == record.id);
      _recomputeSummaries();
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('point_record_deleted_success'),
        );
      }
    } catch (e, st) {
      _logPointError("deletePointRecord", e, st);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_delete_data')}: $e",
        );
      }
    } finally {
      isDeleting.value = false;
    }
  }

  String get formattedDateRangeLabel {
    final fmt = DateFormat('dd MMM yyyy');
    final s = startDate.value;
    final e = endDate.value;
    if (s.year == e.year && s.month == e.month && s.day == e.day) {
      return fmt.format(s);
    }
    return '${DateFormat('dd MMM').format(s)} - ${fmt.format(e)}';
  }
}
