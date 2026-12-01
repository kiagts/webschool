import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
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

/// Model sumber kehadiran yang dapat dipilih saat Evaluasi Streak
/// (`Daily Attendance` maupun `Custom Attendance` yang aktif).
class StreakSourceOption {
  final String id; // 'daily' atau session.id
  final bool isDaily;
  final String title;
  final String subtitle;
  final String settingOriginLabel;
  final String periodMode; // 'monthly' | 'custom_days' | 'custom_sessions'
  final int targetCount;
  final double rewardPoints;
  final bool isStreakEnabledInSetting;
  final bool allowExcusedFreeze;
  final CustomAttendanceSessionModel? customSession;

  const StreakSourceOption({
    required this.id,
    required this.isDaily,
    required this.title,
    required this.subtitle,
    required this.settingOriginLabel,
    required this.periodMode,
    required this.targetCount,
    required this.rewardPoints,
    required this.isStreakEnabledInSetting,
    required this.allowExcusedFreeze,
    this.customSession,
  });
}

/// Model kandidat siswa yang memenuhi syarat menerima Reward Streak
/// untuk ditampilkan pada Confirmation Dialog sebelum disimpan ke Firestore.
class StreakCandidateItem {
  final String deterministicDocId;
  final String periodKey;
  final String studentId;
  final String studentName;
  final String? nisn;
  final String classroomId;
  final String className;
  final String sourceId;
  final bool isDaily;
  final String sourceTitle;
  final String settingOriginLabel;
  final StudentPointSubType subType;
  final double rewardPoints;
  final int presentStreakCount;
  final int targetCount;
  final int frozenExcusedCount;
  final DateTime streakStartDate;
  final DateTime streakEndDate;
  final DateTime? lastClaimedStreakEndDate;
  final String evaluationMode; // 'rolling' | 'strict_range'
  final String titleText;
  final String reasonText;

  const StreakCandidateItem({
    required this.deterministicDocId,
    required this.periodKey,
    required this.studentId,
    required this.studentName,
    this.nisn,
    required this.classroomId,
    required this.className,
    required this.sourceId,
    required this.isDaily,
    required this.sourceTitle,
    required this.settingOriginLabel,
    required this.subType,
    required this.rewardPoints,
    required this.presentStreakCount,
    required this.targetCount,
    required this.frozenExcusedCount,
    required this.streakStartDate,
    required this.streakEndDate,
    this.lastClaimedStreakEndDate,
    required this.evaluationMode,
    required this.titleText,
    required this.reasonText,
  });

  String get formattedWindowLabel {
    final fmt = DateFormat('dd MMM yyyy');
    final s = fmt.format(streakStartDate);
    final e = fmt.format(streakEndDate);
    return s == e ? s : '$s - $e';
  }

  String? get formattedLastClaimedLabel {
    if (lastClaimedStreakEndDate == null) return null;
    return DateFormat('dd MMM yyyy').format(lastClaimedStreakEndDate!);
  }
}

/// Controller Terpadu untuk Halaman Daftar & Rekap Poin Siswa (`StudentPointRecapController`).
///
/// Dirancang khusus untuk menangani **Data Besar (Big Data)** secara ringan & bebas lag:
/// - **Smart Lazy Load Reaktif (`displayedStudentSummaries`)** untuk daftar siswa maupun grup per kelas
/// - **Smart View Modes**: `'compact'` (Daftar Ringkas Akumulasi Siswa) dan `'by_class'` (Smart Group Per Kelas)
/// - **Manajemen Hapus Poin Lengkap**: Hapus 1 Catatan Poin, Pilih Sebagian Siswa untuk Dihapus,
///   Hapus Semua sesuai Filter Aktif, maupun Hapus Seluruh Data Poin pada Periode
/// - **Evaluasi Streak Interaktif 2-Tahap** dengan pelacakan `streakStartDate`, `streakEndDate`, dan `previousStreakEndDate`
///   di `StudentPointModel` agar batas tanggal terakhir siswa di-streak terkunci akurat (anti tumpang-tindih).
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

  /// Bila `true`, daftar juga menampilkan siswa aktif yang masih memiliki 0 poin
  final showAllActiveStudents = true.obs;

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

  /// Potongan daftar `studentSummaries` yang di-render ke layar secara reaktif (Smart Lazy Load)
  final displayedStudentSummaries = RxList<StudentPointSummaryItem>([]);

  // --- STATE DIALOG EVALUASI STREAK INTERAKTIF ---
  final isLoadingStreakSources = false.obs;
  final availableStreakSources = <StreakSourceOption>[].obs;
  final selectedStreakSourceIds = <String>{}.obs;

  /// `'rolling'` = Berkelanjutan Lintas Tanggal (Menarik riwayat mundur & mengunci tanggal <= lastStreakEndDate)
  /// `'strict_range'` = Akhir Bulan / Hanya Rentang Filter Saat Ini
  final streakEvaluationMode = 'rolling'.obs;

  final previewStreakCandidates = <StreakCandidateItem>[].obs;
  final selectedCandidateDocIds = <String>{}.obs;
  final alreadyClaimedStreakCount = 0.obs;

  List<StudentPointSummaryItem> get visibleStudentSummaries => displayedStudentSummaries;

  bool get hasMoreSummariesToShow => studentSummaries.length > displayedStudentSummaries.length;

  void _syncDisplayedSummaries() {
    final total = studentSummaries.length;
    final limit = visibleSummariesLimit.value;
    if (total <= limit) {
      displayedStudentSummaries.assignAll(studentSummaries);
    } else {
      displayedStudentSummaries.assignAll(studentSummaries.sublist(0, limit));
    }
  }

  void loadMoreSummaries() {
    if (!hasMoreSummariesToShow || isLoadingMore.value) return;
    isLoadingMore.value = true;
    visibleSummariesLimit.value = (visibleSummariesLimit.value + _lazyBatchSize).clamp(0, studentSummaries.length + _lazyBatchSize);
    _syncDisplayedSummaries();
    isLoadingMore.value = false;
  }

  void toggleShowAllActiveStudents() {
    showAllActiveStudents.value = !showAllActiveStudents.value;
    _recomputeSummaries();
  }

  /// Mengelompokkan `displayedStudentSummaries` berdasarkan nama kelas untuk tampilan `by_class`
  Map<String, List<StudentPointSummaryItem>> get groupedByClass {
    final map = <String, List<StudentPointSummaryItem>>{};
    for (final item in displayedStudentSummaries) {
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

  int get filteredRecordsCount => filteredPointRecords.length;
  int get totalPeriodRecordsCount => allPointRecords.length;

  int get selectedStudentsRecordsCount {
    if (selectedStudentIdsForDelete.isEmpty) return 0;
    return filteredPointRecords.where((r) => selectedStudentIdsForDelete.contains(r.studentId)).length;
  }

  bool get isAllFilteredStudentsSelected =>
      studentSummaries.isNotEmpty &&
      studentSummaries.every(
        (s) => selectedStudentIdsForDelete.contains(s.studentId),
      );

  String get formattedDateRangeLabel {
    final fmt = DateFormat('dd MMM yyyy');
    final s = fmt.format(startDate.value);
    final e = fmt.format(endDate.value);
    return s == e ? s : '$s - $e';
  }

  List<({String label, DateTime date, double posPoints, double negPoints})> get last7DaysPointTrend {
    final anchor = endDate.value;
    final endOnly = DateTime(anchor.year, anchor.month, anchor.day);
    final List<
      ({
        String label,
        DateTime date,
        double posPoints,
        double negPoints,
      })
    >
    points = [];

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

  String _resolveStudentClassName(StudentAdmissionModel st) {
    final direct = (st.className ?? '').trim();
    if (direct.isNotEmpty && direct != '-') return direct;
    final cid = (st.classroomId ?? '').trim();
    if (cid.isNotEmpty) {
      final found = availableClasses.firstWhereOrNull((c) => c.id == cid);
      if (found?.name != null && found!.name!.trim().isNotEmpty) {
        return found.name!.trim();
      }
    }
    return '-';
  }

  Future<void> fetchInitialData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchClasses(),
        _fetchGlobalPolicyAndStudents(),
        fetchPointRecords(),
      ]);
      _recomputeSummaries();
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
    final urlMatch = RegExp(r'https://console\.firebase\.google\.com[^\s\]]+').firstMatch(
      errStr,
    );
    final indexLine = urlMatch != null ? "👉 KLIK LINK INDEX FIRESTORE: ${urlMatch.group(0)}\n" : "";
    debugPrint(
      "================================================================================\n"
      "🔥 [STUDENT POINT RECAP ERROR] -> $label\n"
      "Pesan Error: $errStr\n"
      "$indexLine"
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

    final Map<String, StudentAdmissionModel> activeStudentMap = {
      for (final st in allActiveStudents)
        if ((st.userId ?? '').trim().isNotEmpty) st.userId!.trim(): st,
    };

    final Set<String> candidateStudentIds = {...groupedByStudent.keys};
    final bool hasSpecificPointFilter = dirFilter != null || typeFilter != null || subFilter != 'all';
    if (showAllActiveStudents.value && !hasSpecificPointFilter) {
      for (final st in allActiveStudents) {
        final uid = (st.userId ?? '').trim();
        if (uid.isEmpty) continue;
        final stClsId = (st.classroomId ?? '').trim();
        if (clsFilter != null && clsFilter.isNotEmpty && stClsId != clsFilter) {
          continue;
        }
        if (q.isNotEmpty) {
          final stName = (st.name ?? '').toLowerCase();
          final stCls = _resolveStudentClassName(st).toLowerCase();
          if (!stName.contains(q) && !stCls.contains(q) && !uid.toLowerCase().contains(q)) {
            continue;
          }
        }
        candidateStudentIds.add(uid);
      }
    }

    final List<StudentPointSummaryItem> summaries = [];
    for (final studentId in candidateStudentIds) {
      final records = groupedByStudent[studentId] ?? const <StudentPointModel>[];
      final admission = activeStudentMap[studentId];
      if (records.isEmpty && admission == null) continue;

      final first = records.isNotEmpty ? records.first : null;
      final resolvedName = first?.studentName ?? admission?.name ?? AppHelper.translate('students');
      final resolvedClassroomId = first?.classroomId ?? (admission?.classroomId ?? '').trim();
      final resolvedClassName = first != null && first.className.trim().isNotEmpty && first.className.trim() != '-' ? first.className : (admission != null ? _resolveStudentClassName(admission) : '-');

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
      int streakCount = 0;
      DateTime? latestStreakStart;
      DateTime? latestStreakEnd;

      for (final r in records) {
        if (r.isPositive) {
          posPts += r.points;
          streakAndAchPts += r.points;
          if (r.points > 0) rewardsCount++;
          if (r.isStreakReward) {
            streakCount++;
            final endD = r.effectiveStreakEndDate;
            final startD = r.effectiveStreakStartDate;
            if (endD != null && (latestStreakEnd == null || endD.isAfter(latestStreakEnd))) {
              latestStreakEnd = endD;
              latestStreakStart = startD;
            }
          }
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
          studentName: resolvedName,
          nisn: first?.nisn,
          classroomId: resolvedClassroomId,
          className: resolvedClassName,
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
          streakRewardCount: streakCount,
          lastStreakStartDate: latestStreakStart,
          lastStreakEndDate: latestStreakEnd,
          statusCode: evalStatus.code,
          statusLabel: evalStatus.label,
          records: records,
        ),
      );
    }

    summaries.sort((a, b) {
      final aHasRecords = a.records.isNotEmpty ? 1 : 0;
      final bHasRecords = b.records.isNotEmpty ? 1 : 0;
      if (aHasRecords != bHasRecords) return bHasRecords.compareTo(aHasRecords);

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
    _syncDisplayedSummaries();

    if (expandedClassGroups.isEmpty && summaries.isNotEmpty) {
      final keys = groupedByClass.keys.take(3);
      expandedClassGroups.addAll(keys);
    }
  }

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

      WriteBatch batch = FirebaseFirestore.instance.batch();
      int ops = 0;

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
          className: _resolveStudentClassName(st),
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
        ops++;
        if (ops >= 400) {
          await batch.commit();
          batch = FirebaseFirestore.instance.batch();
          ops = 0;
        }
      }

      if (ops > 0) {
        await batch.commit();
      }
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

  // ===========================================================================
  // SISTEM EVALUASI STREAK 2-TAHAP:
  // 1. PILIH SUMBER (DAILY ATTENDANCE & CUSTOM ATTENDANCE AKTIF) + MODE EVALUASI
  // 2. PREVIEW & KONFIRMASI DAFTAR SISWA PENERIMA STREAK SEBELUM COMMIT
  // ===========================================================================

  Future<void> loadAvailableStreakSources() async {
    isLoadingStreakSources.value = true;
    previewStreakCandidates.clear();
    selectedCandidateDocIds.clear();
    alreadyClaimedStreakCount.value = 0;

    try {
      final results = await Future.wait([
        dbRefs.attendanceRuleRef.get(),
        dbRefs.customAttendancesRef.get(),
      ]);

      final List<StreakSourceOption> options = [];
      final Set<String> defaultSelectedIds = {};

      // 1. Sumber Kehadiran Harian Sekolah (Daily Attendance)
      final ruleDoc = results[0] as DocumentSnapshot;
      final InstitutionAttendanceModel? instModel = ruleDoc.exists ? InstitutionAttendanceModel.fromFirestore(ruleDoc) : null;
      final AttendancePointConfig dailyPtConfig = instModel?.studentRule.pointConfig ?? const AttendancePointConfig();
      final bool hasClassOverrides = instModel?.hasCustomClassSchedules ?? false;

      final int dailyTarget = dailyPtConfig.streakTargetDays > 0 ? dailyPtConfig.streakTargetDays : 20;
      final double dailyReward = dailyPtConfig.streakRewardPoint > 0 ? dailyPtConfig.streakRewardPoint : 20.0;

      options.add(
        StreakSourceOption(
          id: 'daily',
          isDaily: true,
          title: AppHelper.translate('daily_school_attendance_source_title'),
          subtitle:
              "${dailyPtConfig.streakPeriodMode == 'monthly' ? AppHelper.translate('streak_mode_monthly_badge') : AppHelper.translate('streak_mode_target_days_badge')} • Target $dailyTarget ${AppHelper.translate('days_label')} • +${dailyReward.toStringAsFixed(0)} ${AppHelper.translate('points_short')}",
          settingOriginLabel: hasClassOverrides ? AppHelper.translate('setting_origin_daily_with_class_override') : AppHelper.translate('setting_origin_daily_institution'),
          periodMode: dailyPtConfig.streakPeriodMode,
          targetCount: dailyTarget,
          rewardPoints: dailyReward,
          isStreakEnabledInSetting: dailyPtConfig.enableStreakReward,
          allowExcusedFreeze: dailyPtConfig.allowExcusedInStreak,
        ),
      );
      if (dailyPtConfig.enableStreakReward) {
        defaultSelectedIds.add('daily');
      }

      // 2. Sumber Kegiatan (Custom Attendance) yang Aktif (!isClosed)
      final customSessionsSnap = results[1] as QuerySnapshot;
      for (final sDoc in customSessionsSnap.docs) {
        final session = CustomAttendanceSessionModel.fromFirestore(sDoc);
        if (session.isClosed) continue;

        final ptConfig = session.pointConfig;
        final int targetSess = ptConfig.streakTargetSessions > 0 ? ptConfig.streakTargetSessions : 15;
        final double rewardPts = ptConfig.streakRewardPoint > 0 ? ptConfig.streakRewardPoint : 15.0;

        options.add(
          StreakSourceOption(
            id: session.id,
            isDaily: false,
            title: session.title,
            subtitle: "${session.scheduleTypeBadgeLabel} • Target $targetSess ${AppHelper.translate('sessions_short_label')} • +${rewardPts.toStringAsFixed(0)} ${AppHelper.translate('points_short')}",
            settingOriginLabel: "${AppHelper.translate('setting_origin_custom_activity')}: ${session.title}",
            periodMode: ptConfig.streakPeriodMode,
            targetCount: targetSess,
            rewardPoints: rewardPts,
            isStreakEnabledInSetting: ptConfig.enableStreakReward,
            allowExcusedFreeze: ptConfig.freezeStreakOnMenstruationAndDispensation,
            customSession: session,
          ),
        );

        if (ptConfig.enableStreakReward) {
          defaultSelectedIds.add(session.id);
        }
      }

      if (defaultSelectedIds.isEmpty && options.isNotEmpty) {
        defaultSelectedIds.add(options.first.id);
      }

      availableStreakSources.assignAll(options);
      selectedStreakSourceIds.assignAll(defaultSelectedIds);
    } catch (e, st) {
      _logPointError("loadAvailableStreakSources", e, st);
    } finally {
      isLoadingStreakSources.value = false;
    }
  }

  void toggleStreakSourceSelection(String sourceId) {
    if (selectedStreakSourceIds.contains(sourceId)) {
      selectedStreakSourceIds.remove(sourceId);
    } else {
      selectedStreakSourceIds.add(sourceId);
    }
    selectedStreakSourceIds.refresh();
  }

  void selectAllStreakSources(bool selectAll) {
    if (selectAll) {
      selectedStreakSourceIds.assignAll(
        availableStreakSources.map((s) => s.id),
      );
    } else {
      selectedStreakSourceIds.clear();
    }
    selectedStreakSourceIds.refresh();
  }

  void toggleStreakCandidateSelection(String docId) {
    if (selectedCandidateDocIds.contains(docId)) {
      selectedCandidateDocIds.remove(docId);
    } else {
      selectedCandidateDocIds.add(docId);
    }
    selectedCandidateDocIds.refresh();
  }

  void toggleSelectAllStreakCandidates(bool selectAll) {
    if (selectAll) {
      selectedCandidateDocIds.assignAll(
        previewStreakCandidates.map((c) => c.deterministicDocId),
      );
    } else {
      selectedCandidateDocIds.clear();
    }
    selectedCandidateDocIds.refresh();
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Menghitung daftar calon siswa penerima Streak dengan mengacu pada:
  /// - `StudentPointModel.effectiveStreakEndDate` & `locksDateForNextStreak` untuk mengunci tanggal
  ///   yang sudah pernah di-streak sebelumnya (misal jika sudah di-streak `05–11 Nov`, maka tanggal `<= 11 Nov`
  ///   terkunci dan perhitungan streak baru dimulai dari `12 Nov`, tidak pernah menghitung `09–15 Nov`).
  /// - Setting poin masing-masing sumber (`instModel.getPointConfigForClass(classId)` untuk Harian,
  ///   serta `session.pointConfig` untuk setiap Kegiatan Custom Attendance).
  Future<List<StreakCandidateItem>> computeStreakEvaluationPreview() async {
    if (selectedStreakSourceIds.isEmpty) {
      if (context.mounted) {
        AppSnackbar.warning(
          context,
          AppHelper.translate('select_at_least_one_streak_source_msg'),
        );
      }
      return const [];
    }

    isEvaluatingStreaks.value = true;
    previewStreakCandidates.clear();
    selectedCandidateDocIds.clear();
    alreadyClaimedStreakCount.value = 0;

    try {
      final filterStart = _dateOnly(startDate.value);
      final filterEnd = _dateOnly(endDate.value);
      final bool isRollingMode = streakEvaluationMode.value == 'rolling';

      final DateTime queryStartDate = isRollingMode
          ? (filterStart
                    .subtract(const Duration(days: 45))
                    .isBefore(
                      filterEnd.subtract(const Duration(days: 60)),
                    )
                ? filterStart.subtract(const Duration(days: 45))
                : filterEnd.subtract(const Duration(days: 60)))
          : filterStart;

      final Timestamp queryStartTs = Timestamp.fromDate(queryStartDate);
      final Timestamp queryEndTs = Timestamp.fromDate(
        DateTime(filterEnd.year, filterEnd.month, filterEnd.day, 23, 59, 59),
      );

      final clsFilter = selectedClassId.value;

      // Ambil catatan streak_reward yang sudah pernah diklaim sebelumnya dari koleksi student_points
      final existingPointsSnap = await dbRefs.studentPointsRef.where('date', isGreaterThanOrEqualTo: queryStartTs).where('date', isLessThanOrEqualTo: queryEndTs).get();

      final Set<String> existingDocIds = {};
      final Map<String, List<StudentPointModel>> claimedStreaksBySourceStudent = {};
      final Map<String, DateTime> lastClaimedEndDateBySourceStudent = {};

      for (final doc in existingPointsSnap.docs) {
        existingDocIds.add(doc.id);
        final pt = StudentPointModel.fromFirestore(doc);
        if (!pt.isStreakReward) continue;

        final srcId = pt.normalizedStreakSourceId;
        final key = '${srcId}_${pt.studentId}';
        claimedStreaksBySourceStudent.putIfAbsent(key, () => []).add(pt);

        final endCutoff = pt.effectiveStreakEndDate;
        if (endCutoff != null) {
          final prev = lastClaimedEndDateBySourceStudent[key];
          if (prev == null || endCutoff.isAfter(prev)) {
            lastClaimedEndDateBySourceStudent[key] = endCutoff;
          }
        }
      }

      /// Mengecek apakah tanggal `d` sudah dikunci oleh streak sebelumnya (`d <= lastClaimedEndDate`).
      bool isDateLockedByPreviousStreak(
        String sourceId,
        String studentId,
        DateTime d,
      ) {
        final key = '${sourceId}_$studentId';
        final day = _dateOnly(d);
        final lastCutoff = lastClaimedEndDateBySourceStudent[key];
        if (lastCutoff != null && !day.isAfter(lastCutoff)) {
          return true;
        }
        final list = claimedStreaksBySourceStudent[key];
        if (list == null || list.isEmpty) return false;
        for (final pt in list) {
          if (pt.locksDateForNextStreak(day)) return true;
        }
        return false;
      }

      final List<StreakCandidateItem> candidates = [];
      int skippedAlreadyClaimed = 0;

      // =========================================================================
      // A. EVALUASI STREAK REWARD ABSENSI HARIAN (DAILY ATTENDANCE)
      // =========================================================================
      if (selectedStreakSourceIds.contains('daily')) {
        final results = await Future.wait([
          dbRefs.attendanceRuleRef.get(),
          dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: queryStartTs).where('date', isLessThanOrEqualTo: queryEndTs).get(),
        ]);

        final ruleDoc = results[0] as DocumentSnapshot;
        final dailyRecapsSnap = results[1] as QuerySnapshot;
        final InstitutionAttendanceModel? instRules = ruleDoc.exists ? InstitutionAttendanceModel.fromFirestore(ruleDoc) : null;

        final Map<String, List<InstitutionAttendanceRecapModel>> dailyRecapsByClass = {};
        for (final doc in dailyRecapsSnap.docs) {
          final r = InstitutionAttendanceRecapModel.fromFirestore(doc);
          if (r.attendanceType == 'daily') {
            if (clsFilter != null && clsFilter.isNotEmpty && r.classroomId != clsFilter) {
              continue;
            }
            dailyRecapsByClass.putIfAbsent(r.classroomId, () => []).add(r);
          }
        }

        for (final entry in dailyRecapsByClass.entries) {
          final classId = entry.key;
          final classRecaps = entry.value;
          classRecaps.sort((a, b) => a.date.compareTo(b.date));

          final ptConfig = instRules?.getPointConfigForClass(classId) ?? const AttendancePointConfig();
          final int targetDays = ptConfig.streakTargetDays > 0 ? ptConfig.streakTargetDays : 20;
          final double rewardPts = ptConfig.streakRewardPoint > 0 ? ptConfig.streakRewardPoint : 20.0;

          if (classRecaps.length < targetDays) continue;

          final classOverride = instRules?.getClassOverride(classId);
          final String settingOrigin = classOverride != null ? "${AppHelper.translate('setting_origin_class_override')}: ${classOverride.name}" : AppHelper.translate('setting_origin_daily_institution');

          // Kumpulkan seluruh siswa yang terdaftar pada rekap kelas ini maupun siswa aktif di kelas ini
          final Set<String> classStudentIds = {
            for (final st in allActiveStudents)
              if ((st.classroomId ?? '').trim() == classId && (st.userId ?? '').trim().isNotEmpty) st.userId!.trim(),
          };
          for (final recap in classRecaps) {
            classStudentIds.addAll(recap.attendanceData.keys);
          }

          for (final studentId in classStudentIds) {
            int currentPresent = 0;
            int frozenCount = 0;
            DateTime? winStart;
            DateTime? winEnd;
            String? latestName;
            String? latestNisn;
            String? latestClassName;

            for (final recap in classRecaps) {
              final dayDate = _dateOnly(recap.date.toDate());

              // Jika tanggal ini <= tanggal terakhir siswa di-streak (contoh: sudah di-streak 05-11 Nov),
              // maka tanggal <= 11 Nov terkunci dan perhitungan baru wajib dimulai dari 12 Nov ke atas.
              if (isDateLockedByPreviousStreak('daily', studentId, dayDate)) {
                currentPresent = 0;
                frozenCount = 0;
                winStart = null;
                winEnd = null;
                continue;
              }

              final detail = recap.attendanceData[studentId];
              if (detail != null) {
                latestName = detail.name;
                latestNisn = detail.nisn;
                latestClassName = detail.className;
              }

              bool isPresentFull = false;
              bool isFrozenExcused = false;

              if (detail != null) {
                final bool hasAbsentOrLateSlot = detail.slots.values.any(
                  (s) => s.status == 'absent' || s.status == 'late',
                );
                final st = detail.finalStatus.trim().toLowerCase();

                if (st == 'present' && !hasAbsentOrLateSlot) {
                  isPresentFull = true;
                } else if ((st == 'permission' || st == 'sick' || st == 'menstruation' || st == 'dispensation') && ptConfig.allowExcusedInStreak) {
                  // FREEZE: Izin/sakit sah membekukan streak tanpa menambah currentPresent
                  isFrozenExcused = true;
                }
              }

              if (isPresentFull) {
                currentPresent++;
                winStart ??= dayDate;
                winEnd = dayDate;

                if (currentPresent >= targetDays && winStart != null && winEnd != null) {
                  if (!winEnd.isBefore(filterStart) && !winEnd.isAfter(filterEnd)) {
                    final periodKey = '${DateFormat('yyyyMMdd').format(winStart)}_${DateFormat('yyyyMMdd').format(winEnd)}';
                    final docId = StudentPointModel.buildDailyStreakDocId(
                      periodKey,
                      studentId,
                    );

                    if (existingDocIds.contains(docId)) {
                      skippedAlreadyClaimed++;
                    } else {
                      final stAdmission = allActiveStudents.firstWhereOrNull(
                        (s) => (s.userId ?? '').trim() == studentId,
                      );
                      final prevEnd = lastClaimedEndDateBySourceStudent['daily_$studentId'];

                      candidates.add(
                        StreakCandidateItem(
                          deterministicDocId: docId,
                          periodKey: periodKey,
                          studentId: studentId,
                          studentName: latestName ?? stAdmission?.name ?? AppHelper.translate('students'),
                          nisn: latestNisn,
                          classroomId: classId,
                          className: latestClassName ?? (stAdmission != null ? _resolveStudentClassName(stAdmission) : '-'),
                          sourceId: 'daily',
                          isDaily: true,
                          sourceTitle: AppHelper.translate(
                            'daily_school_attendance_source_title',
                          ),
                          settingOriginLabel: settingOrigin,
                          subType: StudentPointSubType.dailyStreakReward,
                          rewardPoints: rewardPts,
                          presentStreakCount: currentPresent,
                          targetCount: targetDays,
                          frozenExcusedCount: frozenCount,
                          streakStartDate: winStart,
                          streakEndDate: winEnd,
                          lastClaimedStreakEndDate: prevEnd,
                          evaluationMode: streakEvaluationMode.value,
                          titleText: AppHelper.translate(
                            'daily_streak_reward_title',
                          ),
                          reasonText:
                              '${AppHelper.translate("streak_present_days_reason", args: [currentPresent.toString()])} (${DateFormat("dd MMM").format(winStart)} - ${DateFormat("dd MMM yyyy").format(winEnd)})${frozenCount > 0 ? " • $frozenCount ${AppHelper.translate("days_frozen_excused_note")}" : ""}',
                        ),
                      );
                      lastClaimedEndDateBySourceStudent['daily_$studentId'] = winEnd;
                    }
                  }

                  currentPresent = 0;
                  frozenCount = 0;
                  winStart = null;
                  winEnd = null;
                }
              } else if (isFrozenExcused) {
                // FREEZE: Tidak menambah currentPresent dan tidak memutus currentPresent
                if (currentPresent > 0) {
                  frozenCount++;
                }
              } else {
                // ABSENT / BOLOS / TANPA CATATAN DI HARI AKTIF: Reset streak berjalan ke 0
                currentPresent = 0;
                frozenCount = 0;
                winStart = null;
                winEnd = null;
              }
            }
          }
        }
      }

      // =========================================================================
      // B. EVALUASI STREAK REWARD CUSTOM ATTENDANCE (SHOLAT / KEGIATAN AKTIF)
      // =========================================================================
      final selectedCustomSources = availableStreakSources.where((s) => !s.isDaily && selectedStreakSourceIds.contains(s.id)).toList();

      for (final source in selectedCustomSources) {
        final session = source.customSession;
        if (session == null || session.isClosed) continue;

        final ptConfig = session.pointConfig;
        final int targetSessions = source.targetCount > 0 ? source.targetCount : 15;
        final double rewardPts = source.rewardPoints > 0 ? source.rewardPoints : 15.0;

        final List<DateTime> sessionDates = [];
        DateTime cursor = queryStartDate;
        while (!cursor.isAfter(filterEnd)) {
          if (session.isActiveOnDate(cursor)) {
            sessionDates.add(cursor);
          }
          cursor = cursor.add(const Duration(days: 1));
        }
        if (sessionDates.length < targetSessions) continue;

        final List<QuerySnapshot> recapsPerDate = [];
        const int chunkSize = 15;
        for (int i = 0; i < sessionDates.length; i += chunkSize) {
          final slice = sessionDates.sublist(
            i,
            (i + chunkSize > sessionDates.length) ? sessionDates.length : i + chunkSize,
          );
          final chunkSnaps = await Future.wait(
            slice.map((d) {
              final dStr = DateFormat('dd-MM-yyyy').format(d);
              return session.getRecapsCollection(dbRefs, dStr).get();
            }),
          );
          recapsPerDate.addAll(chunkSnaps);
        }

        final Map<String, List<CustomAttendanceRecapModel>> customRecapsByClass = {};
        for (final snap in recapsPerDate) {
          for (final doc in snap.docs) {
            final r = CustomAttendanceRecapModel.fromFirestore(doc);
            if (clsFilter != null && clsFilter.isNotEmpty && r.classroomId != clsFilter) {
              continue;
            }
            customRecapsByClass.putIfAbsent(r.classroomId, () => []).add(r);
          }
        }

        for (final entry in customRecapsByClass.entries) {
          final classId = entry.key;
          final classRecaps = entry.value;
          classRecaps.sort((a, b) => a.date.compareTo(b.date));

          if (classRecaps.length < targetSessions) continue;

          final Set<String> classStudentIds = {
            for (final st in allActiveStudents)
              if ((st.classroomId ?? '').trim() == classId && (st.userId ?? '').trim().isNotEmpty) st.userId!.trim(),
          };
          for (final recap in classRecaps) {
            classStudentIds.addAll(recap.attendanceData.keys);
          }

          for (final studentId in classStudentIds) {
            int currentPresent = 0;
            int frozenCount = 0;
            DateTime? winStart;
            DateTime? winEnd;
            String? latestName;
            String? latestNisn;
            String? latestClassName;

            for (final recap in classRecaps) {
              final dayDate = _dateOnly(recap.date.toDate());

              // Kunci tanggal <= lastClaimedEndDate untuk kegiatan ini
              if (isDateLockedByPreviousStreak(
                session.id,
                studentId,
                dayDate,
              )) {
                currentPresent = 0;
                frozenCount = 0;
                winStart = null;
                winEnd = null;
                continue;
              }

              final detail = recap.attendanceData[studentId];
              if (detail != null) {
                latestName = detail.name;
                latestNisn = detail.nisn;
                latestClassName = detail.className;
              }

              bool isPresent = false;
              bool isFrozenExcuse = false;

              if (detail != null) {
                final st = detail.finalStatus.trim().toLowerCase();
                if (st == 'present') {
                  isPresent = true;
                } else if (ptConfig.freezeStreakOnMenstruationAndDispensation && (detail.isMenstruation || detail.isDispensation || st == 'permission' || st == 'sick')) {
                  // FREEZE: Hanya membekukan streak, TIDAK menambah currentPresent!
                  isFrozenExcuse = true;
                }
              }

              if (isPresent) {
                currentPresent++;
                winStart ??= dayDate;
                winEnd = dayDate;

                if (currentPresent >= targetSessions && winStart != null && winEnd != null) {
                  if (!winEnd.isBefore(filterStart) && !winEnd.isAfter(filterEnd)) {
                    final periodKey = '${DateFormat('yyyyMMdd').format(winStart)}_${DateFormat('yyyyMMdd').format(winEnd)}';
                    final docId = StudentPointModel.buildCustomStreakDocId(
                      session.id,
                      periodKey,
                      studentId,
                    );

                    if (existingDocIds.contains(docId)) {
                      skippedAlreadyClaimed++;
                    } else {
                      final stAdmission = allActiveStudents.firstWhereOrNull(
                        (s) => (s.userId ?? '').trim() == studentId,
                      );
                      final prevEnd = lastClaimedEndDateBySourceStudent['${session.id}_$studentId'];

                      candidates.add(
                        StreakCandidateItem(
                          deterministicDocId: docId,
                          periodKey: periodKey,
                          studentId: studentId,
                          studentName: latestName ?? stAdmission?.name ?? AppHelper.translate('students'),
                          nisn: latestNisn,
                          classroomId: classId,
                          className: latestClassName ?? (stAdmission != null ? _resolveStudentClassName(stAdmission) : '-'),
                          sourceId: session.id,
                          isDaily: false,
                          sourceTitle: session.title,
                          settingOriginLabel: "${AppHelper.translate('setting_origin_custom_activity')}: ${session.title}",
                          subType: StudentPointSubType.activityStreakReward,
                          rewardPoints: rewardPts,
                          presentStreakCount: currentPresent,
                          targetCount: targetSessions,
                          frozenExcusedCount: frozenCount,
                          streakStartDate: winStart,
                          streakEndDate: winEnd,
                          lastClaimedStreakEndDate: prevEnd,
                          evaluationMode: streakEvaluationMode.value,
                          titleText: session.title,
                          reasonText:
                              '${AppHelper.translate("streak_present_sessions_reason", args: [currentPresent.toString(), session.title])} (${DateFormat("dd MMM").format(winStart)} - ${DateFormat("dd MMM yyyy").format(winEnd)})${frozenCount > 0 ? " • $frozenCount ${AppHelper.translate("sessions_frozen_excused_note")}" : ""}',
                        ),
                      );
                      lastClaimedEndDateBySourceStudent['${session.id}_$studentId'] = winEnd;
                    }
                  }

                  currentPresent = 0;
                  frozenCount = 0;
                  winStart = null;
                  winEnd = null;
                }
              } else if (isFrozenExcuse) {
                if (currentPresent > 0) {
                  frozenCount++;
                }
              } else {
                currentPresent = 0;
                frozenCount = 0;
                winStart = null;
                winEnd = null;
              }
            }
          }
        }
      }

      candidates.sort((a, b) {
        final cmpCls = a.className.compareTo(b.className);
        if (cmpCls != 0) return cmpCls;
        return a.studentName.compareTo(b.studentName);
      });

      previewStreakCandidates.assignAll(candidates);
      selectedCandidateDocIds.assignAll(
        candidates.map((c) => c.deterministicDocId),
      );
      alreadyClaimedStreakCount.value = skippedAlreadyClaimed;
      return candidates;
    } catch (e, st) {
      _logPointError("computeStreakEvaluationPreview", e, st);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_evaluate_streaks')}: $e",
        );
      }
      return const [];
    } finally {
      isEvaluatingStreaks.value = false;
    }
  }

  /// Menyimpan daftar kandidat penerima Streak yang telah dikonfirmasi ke koleksi `student_points`
  /// menggunakan field `streakStartDate`, `streakEndDate`, `previousStreakEndDate`, `streakPresentCount`,
  /// `streakTargetCount`, `streakFrozenCount`, dan `settingOrigin` pada `StudentPointModel`.
  Future<int> confirmAndGrantStreakRewards() async {
    final chosen = previewStreakCandidates.where((c) => selectedCandidateDocIds.contains(c.deterministicDocId)).toList();
    if (chosen.isEmpty) return 0;

    isEvaluatingStreaks.value = true;
    try {
      final officerId = userController.userData.value?.id ?? 'sys';
      final officerName = userController.userData.value?.name ?? AppHelper.translate('officer');
      final nowTs = Timestamp.now();

      WriteBatch batch = FirebaseFirestore.instance.batch();
      int ops = 0;
      int grantedCount = 0;

      for (final item in chosen) {
        final docRef = dbRefs.studentPointsRef.doc(item.deterministicDocId);
        final awardDate = DateTime(
          item.streakEndDate.year,
          item.streakEndDate.month,
          item.streakEndDate.day,
          12,
          0,
        );

        final pointModel = StudentPointModel(
          id: docRef.id,
          studentId: item.studentId,
          studentName: item.studentName,
          nisn: item.nisn,
          classroomId: item.classroomId,
          className: item.className,
          direction: StudentPointDirection.positive,
          type: StudentPointType.attendance,
          subType: item.subType,
          referenceId: item.sourceId,
          title: item.titleText,
          reason: item.reasonText,
          points: item.rewardPoints,
          date: Timestamp.fromDate(awardDate),
          dateKey: item.periodKey,
          streakStartDate: Timestamp.fromDate(item.streakStartDate),
          streakEndDate: Timestamp.fromDate(item.streakEndDate),
          previousStreakEndDate: item.lastClaimedStreakEndDate != null ? Timestamp.fromDate(item.lastClaimedStreakEndDate!) : null,
          streakPresentCount: item.presentStreakCount,
          streakTargetCount: item.targetCount,
          streakFrozenCount: item.frozenExcusedCount,
          settingOrigin: item.settingOriginLabel,
          metadata: {
            'period_key': item.periodKey,
            'source_id': item.sourceId,
            'source_title': item.sourceTitle,
            'setting_origin': item.settingOriginLabel,
            'is_daily': item.isDaily,
            'present_streak_count': item.presentStreakCount,
            'target_count': item.targetCount,
            'frozen_excused_count': item.frozenExcusedCount,
            'streak_start_date': DateFormat('yyyy-MM-dd').format(item.streakStartDate),
            'streak_end_date': DateFormat('yyyy-MM-dd').format(item.streakEndDate),
            if (item.lastClaimedStreakEndDate != null) 'previous_streak_end_date': DateFormat('yyyy-MM-dd').format(item.lastClaimedStreakEndDate!),
            'evaluation_mode': item.evaluationMode,
          },
          recordedById: officerId,
          recordedByName: officerName,
          createdAt: nowTs,
          updatedAt: nowTs,
        );

        batch.set(
          docRef,
          pointModel.toFirestore(exceptNull: true),
          SetOptions(merge: true),
        );
        ops++;
        grantedCount++;

        if (ops >= 400) {
          await batch.commit();
          batch = FirebaseFirestore.instance.batch();
          ops = 0;
        }
      }

      if (ops > 0) {
        await batch.commit();
      }

      await fetchPointRecords();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate(
            'streak_rewards_granted_count_msg',
            args: [grantedCount.toString()],
          ),
        );
      }
      return grantedCount;
    } catch (e, st) {
      _logPointError("confirmAndGrantStreakRewards", e, st);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_evaluate_streaks')}: $e",
        );
      }
      return 0;
    } finally {
      isEvaluatingStreaks.value = false;
    }
  }

  Future<void> evaluateAndGrantStreakRewards() async {
    await loadAvailableStreakSources();
    final candidates = await computeStreakEvaluationPreview();
    if (candidates.isEmpty) {
      if (context.mounted) {
        AppSnackbar.info(
          context,
          AppHelper.translate('no_new_streak_rewards_found_msg'),
        );
      }
      return;
    }
    await confirmAndGrantStreakRewards();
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
}
