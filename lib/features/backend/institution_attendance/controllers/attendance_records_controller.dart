import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AttendanceSessionItem {
  final String? id;
  final String title;
  final String type; // 'daily' | 'event'
  final String scheduleCategory; // 'daily' | 'recurring' | 'date_range' | 'single'
  final CustomAttendanceSessionModel? sessionModel;

  AttendanceSessionItem({
    this.id,
    required this.title,
    required this.type,
    this.scheduleCategory = 'daily',
    this.sessionModel,
  });

  String? get scheduleBadgeLabel {
    if (type == 'daily') return null;
    switch (scheduleCategory) {
      case 'recurring':
        return AppHelper.translate('recurring_short');
      case 'date_range':
        return AppHelper.translate('date_range');
      default:
        return AppHelper.translate('one_time_date');
    }
  }
}

class AttendanceRecordsController extends GetxController {
  final BuildContext context;
  AttendanceRecordsController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isFetchingRecords = false.obs;
  final isDeletingRecords = false.obs;

  final selectedDate = DateTime.now().obs;

  final availableSessions = RxList<AttendanceSessionItem>([]);
  final selectedSessionId = RxnString();

  /// Filter kategori jadwal sesi: 'all' | 'daily' | 'recurring' | 'single' | 'date_range'
  final selectedScheduleCategory = 'all'.obs;

  final studentRecords = RxList<Map<String, dynamic>>([]);

  // --- STATE HAPUS RECORDS (SEBAGIAN / SELURUH SISWA KHUSUS ADMIN) ---
  final isSelectionMode = false.obs;
  final selectedStudentIdsForDelete = <String>{}.obs;

  /// Mengecek apakah user saat ini adalah Admin / Principal yang berhak menghapus records
  bool get canDeleteRecords {
    final role = (userController.userData.value?.role ?? '').trim().toLowerCase();
    return role == 'admin' || role == 'superadmin' || role == 'super_admin' || role == 'principal' || role == 'kepala_sekolah' || role == 'headmaster';
  }

  // --- STATE KHUSUS HARI LIBUR ---
  final isHolidayState = false.obs;
  final holidayMessageState = ''.obs;

  // --- FITUR FILTER, SEARCH & SMART VIEW (BIG DATA) ---
  String get allClassesLabel => AppHelper.translate("all_classes");

  final activeFilters = <String>{}.obs;
  final searchQuery = ''.obs;
  final selectedClassFilter = ''.obs;
  final availableClasses = RxList<String>([]);

  /// Mode tampilan Smart View: 'compact' (Daftar Ringkas) atau 'by_class' (Grup Per Kelas)
  final smartViewMode = 'compact'.obs;
  final expandedClassGroups = <String>{}.obs;

  final totalStudents = 0.obs;

  // -- STATISTIK CHECK IN --
  final inPresentCount = 0.obs;
  final inLateCount = 0.obs;
  final inAbsentCount = 0.obs;

  // -- STATISTIK CHECK OUT --
  final outPresentCount = 0.obs;
  final outEarlyCount = 0.obs;
  final outAbsentCount = 0.obs;

  // ===========================================================================
  // IN-MEMORY CACHE UNTUK MENGHEMAT BIAYA READ FIRESTORE (FAST & CHEAP)
  // ===========================================================================
  List<StudentAdmissionModel>? _cachedActiveStudents;
  String? _cachedRunningYear;
  InstitutionAttendanceModel? _cachedAttendanceRule;
  bool _ruleLoaded = false;
  bool _classesLoaded = false;

  /// Mengembalikan model `CustomAttendanceSessionModel` jika saat ini berada di tab kegiatan (Custom Attendance)
  CustomAttendanceSessionModel? get selectedCustomSession {
    final id = selectedSessionId.value;
    if (id == null) return null;
    return availableSessions.firstWhereOrNull((s) => s.id == id)?.sessionModel;
  }

  /// Daftar sesi yang sudah difilter berdasarkan kategori jadwal (`all`, `daily`, `recurring`, `single`, `date_range`)
  List<AttendanceSessionItem> get filteredAvailableSessions {
    final cat = selectedScheduleCategory.value;
    if (cat == 'all') return availableSessions;
    return availableSessions.where((s) => s.type == 'daily' || s.scheduleCategory == cat).toList();
  }

  /// Seluruh siswa yang memiliki dokumen record kehadiran pada sesi & tanggal aktif
  List<Map<String, dynamic>> get recordedStudentsInAll => studentRecords.where((r) => r['has_record'] == true).toList();

  /// Siswa yang memiliki dokumen record kehadiran pada hasil filter/pencarian saat ini
  List<Map<String, dynamic>> get recordedStudentsInFiltered => filteredStudentRecords.where((r) => r['has_record'] == true).toList();

  int get totalRecordedCount => recordedStudentsInAll.length;
  int get filteredRecordedCount => recordedStudentsInFiltered.length;

  bool get isAllFilteredRecordedSelected {
    final recorded = recordedStudentsInFiltered;
    if (recorded.isEmpty) return false;
    return recorded.every(
      (r) => selectedStudentIdsForDelete.contains(r['student_id']),
    );
  }

  @override
  void onInit() {
    super.onInit();
    selectedClassFilter.value = allClassesLabel;
    availableClasses.assignAll([allClassesLabel]);

    _initLoadAll();
  }

  Future<void> _initLoadAll() async {
    isLoading.value = true;
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      await Future.wait([
        _ensureClassesLoaded(),
        _ensureAttendanceRuleLoaded(),
        _ensureActiveStudentsLoaded(runningYear),
      ]);

      await _fetchSessionsAndRecords(showFullLoader: false);
    } catch (e) {
      debugPrint("Error initializing attendance records: $e");
    } finally {
      isLoading.value = false;
    }
  }

  /// Paksa muat ulang seluruh cache jika admin menekan tombol Refresh manual
  Future<void> refreshAllData({bool forceRefreshStaticCache = false}) async {
    if (forceRefreshStaticCache) {
      _cachedActiveStudents = null;
      _ruleLoaded = false;
      _classesLoaded = false;
    }
    final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
    await Future.wait([
      _ensureClassesLoaded(),
      _ensureAttendanceRuleLoaded(),
      _ensureActiveStudentsLoaded(runningYear),
    ]);
    await _fetchSessionsAndRecords(
      showFullLoader: false,
      preserveSelectedSession: true,
    );
  }

  Future<void> _ensureClassesLoaded() async {
    if (_classesLoaded && availableClasses.length > 1) return;
    try {
      final classModels = await AcademyService.getClassroom();
      final List<String> classNames = classModels.map((c) => c.name ?? '-').toSet().toList()..sort();

      availableClasses.assignAll([allClassesLabel, ...classNames]);
      _classesLoaded = true;
    } catch (e) {
      debugPrint("Error fetching classes: $e");
    }
  }

  Future<void> _ensureAttendanceRuleLoaded() async {
    if (_ruleLoaded) return;
    try {
      final rulesSnap = await dbRefs.attendanceRuleRef.get();
      if (rulesSnap.exists) {
        _cachedAttendanceRule = InstitutionAttendanceModel.fromFirestore(rulesSnap);
      }
      _ruleLoaded = true;
    } catch (e) {
      debugPrint("Error fetching attendance rule: $e");
    }
  }

  Future<List<StudentAdmissionModel>> _ensureActiveStudentsLoaded(
    String runningYear,
  ) async {
    if (_cachedActiveStudents != null && _cachedRunningYear == runningYear) {
      return _cachedActiveStudents!;
    }
    final QuerySnapshot admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();

    final students = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((student) => student.userId != null && student.userId!.isNotEmpty).toList();

    _cachedActiveStudents = students;
    _cachedRunningYear = runningYear;
    return students;
  }

  void changeDate(DateTime newDate) {
    final oldDate = selectedDate.value;
    if (oldDate.year == newDate.year && oldDate.month == newDate.month && oldDate.day == newDate.day) {
      return;
    }
    isSelectionMode.value = false;
    selectedStudentIdsForDelete.clear();
    selectedDate.value = newDate;
    _fetchSessionsAndRecords(
      showFullLoader: false,
      preserveSelectedSession: true,
    );
  }

  void changeSession(String? sessionId) {
    if (selectedSessionId.value == sessionId) return;
    isSelectionMode.value = false;
    selectedStudentIdsForDelete.clear();
    selectedSessionId.value = sessionId;
    activeFilters.clear();
    searchQuery.value = '';
    selectedClassFilter.value = allClassesLabel;
    _fetchRecordsOnly();
  }

  void setScheduleCategoryFilter(String category) {
    selectedScheduleCategory.value = category;
    final currentFiltered = filteredAvailableSessions;
    if (selectedSessionId.value != null && !currentFiltered.any((s) => s.id == selectedSessionId.value)) {
      final firstEvent = currentFiltered.firstWhereOrNull((s) => s.type == 'event');
      changeSession(firstEvent?.id);
    }
  }

  void toggleFilter(String mode) {
    if (mode == 'all') {
      activeFilters.clear();
    } else {
      if (activeFilters.contains(mode)) {
        activeFilters.remove(mode);
      } else {
        activeFilters.add(mode);
      }
    }
  }

  void toggleClassGroup(String className) {
    if (expandedClassGroups.contains(className)) {
      expandedClassGroups.remove(className);
    } else {
      expandedClassGroups.add(className);
    }
  }

  // ===========================================================================
  // MANAJEMEN PILIH & HAPUS RECORDS (SEBAGIAN MAUPUN SELURUH SISWA - ADMIN)
  // ===========================================================================

  void toggleSelectionMode({bool? force}) {
    if (!canDeleteRecords) return;
    final next = force ?? !isSelectionMode.value;
    isSelectionMode.value = next;
    if (!next) {
      selectedStudentIdsForDelete.clear();
    }
  }

  void toggleSelectStudentForDelete(String studentId) {
    if (!canDeleteRecords) return;
    final rec = studentRecords.firstWhereOrNull((r) => r['student_id'] == studentId);
    if (rec == null || rec['has_record'] != true) return;

    if (selectedStudentIdsForDelete.contains(studentId)) {
      selectedStudentIdsForDelete.remove(studentId);
    } else {
      selectedStudentIdsForDelete.add(studentId);
    }
  }

  void selectAllFilteredRecordedStudents() {
    if (!canDeleteRecords) return;
    final ids = recordedStudentsInFiltered.map((r) => (r['student_id'] ?? '').toString()).where((id) => id.isNotEmpty).toList();
    if (ids.every((id) => selectedStudentIdsForDelete.contains(id))) {
      selectedStudentIdsForDelete.removeAll(ids);
    } else {
      selectedStudentIdsForDelete.addAll(ids);
    }
  }

  void clearSelectedStudentsForDelete() {
    selectedStudentIdsForDelete.clear();
  }

  bool isClassAllRecordedSelected(List<Map<String, dynamic>> classRecords) {
    final recordedIds = classRecords.where((r) => r['has_record'] == true).map((r) => (r['student_id'] ?? '').toString()).where((id) => id.isNotEmpty).toList();
    if (recordedIds.isEmpty) return false;
    return recordedIds.every((id) => selectedStudentIdsForDelete.contains(id));
  }

  void toggleSelectClassRecordedStudents(
    List<Map<String, dynamic>> classRecords,
  ) {
    if (!canDeleteRecords) return;
    final recordedIds = classRecords.where((r) => r['has_record'] == true).map((r) => (r['student_id'] ?? '').toString()).where((id) => id.isNotEmpty).toList();
    if (recordedIds.isEmpty) return;

    if (!isSelectionMode.value) {
      isSelectionMode.value = true;
    }

    if (recordedIds.every((id) => selectedStudentIdsForDelete.contains(id))) {
      selectedStudentIdsForDelete.removeAll(recordedIds);
    } else {
      selectedStudentIdsForDelete.addAll(recordedIds);
    }
  }

  CollectionReference _currentTargetRecordsCollection() {
    final dateId = DateFormat('dd-MM-yyyy').format(selectedDate.value);
    final customSession = selectedCustomSession;
    if (selectedSessionId.value == null) {
      return dbRefs.dailyAttendanceRecordsRef(dateId: dateId);
    }
    if (customSession != null) {
      return customSession.getRecordsCollection(dbRefs, dateId);
    }
    return dbRefs.customAttendanceRecordsRef(
      sessionId: selectedSessionId.value!,
    );
  }

  /// Menghapus daftar dokumen record berdasarkan [studentIds] secara batch (aman untuk ratusan dokumen)
  Future<int> _batchDeleteStudentRecordDocs(List<String> studentIds) async {
    final cleanIds = studentIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList();
    if (cleanIds.isEmpty) return 0;

    final colRef = _currentTargetRecordsCollection();
    const int chunkSize = 400;

    for (int i = 0; i < cleanIds.length; i += chunkSize) {
      final chunk = cleanIds.sublist(
        i,
        (i + chunkSize > cleanIds.length) ? cleanIds.length : i + chunkSize,
      );
      final batch = FirebaseFirestore.instance.batch();
      for (final id in chunk) {
        batch.delete(colRef.doc(id));
      }
      await batch.commit();
    }

    // Jika sesi kegiatan adalah Single Date (!usesDateSubcollection), sinkronkan ulang present_count
    final customSession = selectedCustomSession;
    if (customSession != null && !customSession.usesDateSubcollection) {
      try {
        final remainingSnap = await colRef.get();
        await dbRefs.customAttendancesRef.doc(customSession.id).update({
          'present_count': remainingSnap.docs.length,
        });
      } catch (_) {}
    }

    return cleanIds.length;
  }

  /// Hapus record kehadiran 1 siswa tertentu
  Future<void> deleteSingleStudentRecord(
    String studentId,
    String studentName,
  ) async {
    if (!canDeleteRecords) {
      AppSnackbar.error(context, AppHelper.translate('permission_denied'));
      return;
    }
    if (isDeletingRecords.value) return;

    isDeletingRecords.value = true;
    try {
      await _batchDeleteStudentRecordDocs([studentId]);
      selectedStudentIdsForDelete.remove(studentId);
      await _fetchRecordsOnly();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate(
            'student_attendance_record_deleted',
            args: [studentName],
          ),
        );
      }
    } catch (e) {
      debugPrint("Error deleting single student record: $e");
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('error_deleting_attendance')}: $e",
        );
      }
    } finally {
      isDeletingRecords.value = false;
    }
  }

  /// Hapus record kehadiran sebagian siswa yang dipilih pada mode multi-select
  Future<void> deleteSelectedStudentRecords() async {
    if (!canDeleteRecords) {
      AppSnackbar.error(context, AppHelper.translate('permission_denied'));
      return;
    }
    if (selectedStudentIdsForDelete.isEmpty || isDeletingRecords.value) return;

    isDeletingRecords.value = true;
    try {
      final idsToDelete = selectedStudentIdsForDelete.toList();
      final deletedCount = await _batchDeleteStudentRecordDocs(idsToDelete);

      selectedStudentIdsForDelete.clear();
      isSelectionMode.value = false;
      await _fetchRecordsOnly();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate(
            'selected_attendance_records_deleted',
            args: [deletedCount.toString()],
          ),
        );
      }
    } catch (e) {
      debugPrint("Error deleting selected student records: $e");
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('error_deleting_attendance')}: $e",
        );
      }
    } finally {
      isDeletingRecords.value = false;
    }
  }

  /// Hapus seluruh record kehadiran:
  /// - Jika [onlyFiltered] == true: hanya menghapus seluruh record pada filter/kelas yang sedang tampil.
  /// - Jika [onlyFiltered] == false: menghapus seluruh dokumen record pada sesi & tanggal aktif (termasuk dokumen orphan jika ada).
  Future<void> deleteAllRecords({bool onlyFiltered = false}) async {
    if (!canDeleteRecords) {
      AppSnackbar.error(context, AppHelper.translate('permission_denied'));
      return;
    }
    if (isDeletingRecords.value) return;

    isDeletingRecords.value = true;
    try {
      int deletedCount = 0;
      if (onlyFiltered) {
        final ids = recordedStudentsInFiltered.map((r) => (r['student_id'] ?? '').toString()).where((id) => id.isNotEmpty).toList();
        deletedCount = await _batchDeleteStudentRecordDocs(ids);
      } else {
        final colRef = _currentTargetRecordsCollection();
        final snap = await colRef.get();
        final allDocIds = snap.docs.map((d) => d.id).toList();
        deletedCount = await _batchDeleteStudentRecordDocs(allDocIds);
      }

      selectedStudentIdsForDelete.clear();
      isSelectionMode.value = false;
      await _fetchRecordsOnly();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate(
            'all_attendance_records_deleted',
            args: [deletedCount.toString()],
          ),
        );
      }
    } catch (e) {
      debugPrint("Error deleting all attendance records: $e");
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('error_deleting_attendance')}: $e",
        );
      }
    } finally {
      isDeletingRecords.value = false;
    }
  }

  // --- GETTER UNTUK LIST YANG SUDAH DI-FILTER & DI-SEARCH ---
  List<Map<String, dynamic>> get filteredStudentRecords {
    var list = studentRecords.toList();

    if (activeFilters.isNotEmpty) {
      final inFilters = activeFilters.where((f) => f.startsWith('in_')).toList();
      final outFilters = activeFilters.where((f) => f.startsWith('out_')).toList();

      list = list.where((r) {
        bool matchIn = inFilters.isEmpty;
        if (!matchIn) {
          for (var f in inFilters) {
            if (f == 'in_present' && r['check_in_time'] != null && r['check_in_status'] != 'late' && r['check_in_status'] != 'late_and_early') {
              matchIn = true;
            }
            if (f == 'in_late' && r['check_in_time'] != null && (r['check_in_status'] == 'late' || r['check_in_status'] == 'late_and_early')) {
              matchIn = true;
            }
            if (f == 'in_absent' && r['check_in_time'] == null) {
              matchIn = true;
            }
          }
        }

        bool matchOut = outFilters.isEmpty;
        if (!matchOut) {
          for (var f in outFilters) {
            if (f == 'out_present' && r['check_out_time'] != null && r['check_out_status'] != 'early' && r['check_out_status'] != 'late_and_early') {
              matchOut = true;
            }
            if (f == 'out_early' && r['check_out_time'] != null && (r['check_out_status'] == 'early' || r['check_out_status'] == 'late_and_early')) {
              matchOut = true;
            }
            if (f == 'out_absent' && r['check_out_time'] == null) {
              matchOut = true;
            }
          }
        }

        return matchIn && matchOut;
      }).toList();
    }

    if (selectedClassFilter.value.isNotEmpty && selectedClassFilter.value != allClassesLabel) {
      list = list.where((r) => r['class_name'] == selectedClassFilter.value).toList();
    }

    if (searchQuery.value.isNotEmpty) {
      final q = searchQuery.value.toLowerCase();
      list = list.where((r) {
        final name = (r['name'] ?? '').toString().toLowerCase();
        final cls = (r['class_name'] ?? '').toString().toLowerCase();
        return name.contains(q) || cls.contains(q);
      }).toList();
    }

    return list;
  }

  Map<String, List<Map<String, dynamic>>> get groupedByClass {
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (final rec in filteredStudentRecords) {
      final String cls = (rec['class_name'] ?? '-').toString();
      grouped.putIfAbsent(cls, () => []).add(rec);
    }
    final sortedKeys = grouped.keys.toList()..sort();
    return {for (final k in sortedKeys) k: grouped[k]!};
  }

  ({int total, int inPresent, int inLate, int inAbsent, int outDone}) getClassSummary(List<Map<String, dynamic>> records) {
    int p = 0, l = 0, a = 0, out = 0;
    for (final r in records) {
      if (r['check_in_time'] != null) {
        if (r['check_in_status'] == 'late' || r['check_in_status'] == 'late_and_early') {
          l++;
        } else {
          p++;
        }
      } else {
        a++;
      }
      if (r['check_out_time'] != null) {
        out++;
      }
    }
    return (
      total: records.length,
      inPresent: p,
      inLate: l,
      inAbsent: a,
      outDone: out,
    );
  }

  List<({String label, int onTime, int late})> get arrivalDistributionBuckets {
    final List<String> labels = [
      '<06:30',
      '06:30',
      '07:00',
      '07:30',
      '08:00',
      '>08:30',
    ];
    final List<int> onTimeCounts = List.filled(6, 0);
    final List<int> lateCounts = List.filled(6, 0);

    for (final r in studentRecords) {
      final Timestamp? ts = r['check_in_time'] as Timestamp?;
      if (ts == null) continue;
      final dt = ts.toDate();
      final int minutes = dt.hour * 60 + dt.minute;
      int bucketIdx;
      if (minutes < 390) {
        bucketIdx = 0;
      } else if (minutes < 420) {
        bucketIdx = 1;
      } else if (minutes < 450) {
        bucketIdx = 2;
      } else if (minutes < 480) {
        bucketIdx = 3;
      } else if (minutes <= 510) {
        bucketIdx = 4;
      } else {
        bucketIdx = 5;
      }

      final bool isLate = r['check_in_status'] == 'late' || r['check_in_status'] == 'late_and_early';
      if (isLate) {
        lateCounts[bucketIdx]++;
      } else {
        onTimeCounts[bucketIdx]++;
      }
    }

    return List.generate(
      labels.length,
      (i) => (
        label: labels[i],
        onTime: onTimeCounts[i],
        late: lateCounts[i],
      ),
    );
  }

  Future<void> _fetchSessionsAndRecords({
    bool showFullLoader = true,
    bool preserveSelectedSession = false,
  }) async {
    if (showFullLoader) {
      isLoading.value = true;
    } else {
      isFetchingRecords.value = true;
    }

    try {
      isHolidayState.value = false;
      holidayMessageState.value = '';

      final d = selectedDate.value;
      final startOfDay = Timestamp.fromDate(DateTime(d.year, d.month, d.day));
      final endOfDay = Timestamp.fromDate(DateTime(d.year, d.month, d.day, 23, 59, 59));

      String dailyTitle = AppHelper.translate("routine_daily_attendance");

      // Ambil Special Cases dan seluruh Custom Attendance aktif (agar mendukung Single Date, Date Range, dan isRecurring == true)
      final results = await Future.wait([
        dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get(),
        dbRefs.customAttendancesRef.where('is_closed', isEqualTo: false).get(),
        _ensureAttendanceRuleLoaded(),
      ]);

      final specialSnap = results[0] as QuerySnapshot;
      final eventSnap = results[1] as QuerySnapshot;

      AttendanceSpecialCaseModel? validSpecialCase;
      for (var doc in specialSnap.docs) {
        final sc = AttendanceSpecialCaseModel.fromFirestore(doc);
        if (sc.appliesGlobally || sc.isForAllStudents || sc.participantType == 'classroom') {
          validSpecialCase = sc;
          break;
        }
      }

      if (validSpecialCase != null) {
        if (!validSpecialCase.allowDailyAttendance) {
          isHolidayState.value = true;
          dailyTitle = validSpecialCase.title ?? AppHelper.translate("holiday_title");
          holidayMessageState.value = validSpecialCase.note ?? validSpecialCase.description ?? AppHelper.translate("today_is_free");
        } else {
          dailyTitle = '${AppHelper.translate("daily_prefix")}: ${validSpecialCase.title ?? AppHelper.translate("special_rules")}';
        }
      } else if (_cachedAttendanceRule != null) {
        final dayName = DateFormat('EEEE', 'en_US').format(selectedDate.value).toLowerCase();
        final ruleForToday = _cachedAttendanceRule!.studentRule.dailyRules[dayName];

        if (ruleForToday == null || !ruleForToday.isActive) {
          isHolidayState.value = true;
          dailyTitle = AppHelper.translate("weekend_holiday");
          holidayMessageState.value = AppHelper.translate("regular_schedule_closed_on_holidays");
        }
      }

      final List<AttendanceSessionItem> sessions = [
        AttendanceSessionItem(
          id: null,
          title: dailyTitle,
          type: 'daily',
          scheduleCategory: 'daily',
        ),
      ];

      // Evaluasi semua Custom Attendance yang aktif pada `selectedDate.value`
      // (mendukung `single`, `date_range`, dan `isRecurring == true`)
      for (var doc in eventSnap.docs) {
        final event = CustomAttendanceSessionModel.fromFirestore(doc);
        if (event.isClosed) continue;
        if (event.targetParticipants == 'teacher') continue;
        if (!event.isActiveOnDate(selectedDate.value)) continue;

        final String schedCategory = event.isRecurring ? 'recurring' : (event.isDateRange ? 'date_range' : 'single');

        sessions.add(
          AttendanceSessionItem(
            id: event.id,
            title: event.title,
            type: 'event',
            scheduleCategory: schedCategory,
            sessionModel: event,
          ),
        );
      }

      final prevSessionId = selectedSessionId.value;
      availableSessions.assignAll(sessions);

      if (preserveSelectedSession && prevSessionId != null && sessions.any((s) => s.id == prevSessionId)) {
        selectedSessionId.value = prevSessionId;
      } else {
        selectedSessionId.value = null;
      }
      activeFilters.clear();

      await _fetchRecordsOnly();
    } catch (e) {
      debugPrint("Error fetching sessions: $e");
    } finally {
      isLoading.value = false;
      isFetchingRecords.value = false;
    }
  }

  Future<void> _fetchRecordsOnly() async {
    isFetchingRecords.value = true;
    try {
      final currentSession = availableSessions.firstWhereOrNull((s) => s.id == selectedSessionId.value);
      if (isHolidayState.value && currentSession?.type == 'daily') {
        studentRecords.clear();
        selectedStudentIdsForDelete.clear();
        totalStudents.value = 0;
        inPresentCount.value = 0;
        inLateCount.value = 0;
        inAbsentCount.value = 0;
        outPresentCount.value = 0;
        outEarlyCount.value = 0;
        outAbsentCount.value = 0;
        return;
      }

      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final dateId = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final customSession = currentSession?.sessionModel;

      final CollectionReference targetRecordsRef = selectedSessionId.value == null
          ? dbRefs.dailyAttendanceRecordsRef(dateId: dateId)
          : (customSession != null
                ? customSession.getRecordsCollection(dbRefs, dateId)
                : dbRefs.customAttendanceRecordsRef(
                    sessionId: selectedSessionId.value!,
                  ));

      final results = await Future.wait([
        _ensureActiveStudentsLoaded(runningYear),
        targetRecordsRef.get(),
      ]);

      final List<StudentAdmissionModel> allActiveStudents = results[0] as List<StudentAdmissionModel>;
      final QuerySnapshot recordsSnap = results[1] as QuerySnapshot;

      final List<StudentAdmissionModel> activeStudents = (customSession != null && customSession.targetParticipants == 'selected_groups' && customSession.targetGroupIds != null && customSession.targetGroupIds!.isNotEmpty)
          ? allActiveStudents.where((s) => customSession.targetGroupIds!.contains(s.classroomId)).toList()
          : allActiveStudents;

      final Map<String, AttendanceRecordModel> recordsMap = {};
      for (var doc in recordsSnap.docs) {
        final record = AttendanceRecordModel.fromFirestore(doc);
        recordsMap[record.id] = record;
      }

      final List<Map<String, dynamic>> combinedList = [];
      int tempInPresent = 0, tempInLate = 0, tempInAbsent = 0;
      int tempOutPresent = 0, tempOutEarly = 0, tempOutAbsent = 0;

      for (var student in activeStudents) {
        final record = recordsMap[student.userId];
        String status = 'absent';
        Timestamp? checkInTime;
        Timestamp? checkOutTime;
        String? checkInStatus;
        String? checkOutStatus;
        String? scannedBy;
        final bool hasRecord = record != null;

        if (record != null) {
          status = record.status ?? 'absent';
          checkInTime = record.checkInTime;
          checkOutTime = record.checkOutTime;
          checkInStatus = record.checkInStatus;
          checkOutStatus = record.checkOutStatus;
          scannedBy = record.scannedBy;

          if (checkInTime != null) {
            if (checkInStatus == 'late' || checkInStatus == 'late_and_early') {
              tempInLate++;
            } else {
              tempInPresent++;
            }
          } else {
            tempInAbsent++;
          }

          if (checkOutTime != null) {
            if (checkOutStatus == 'early' || checkOutStatus == 'late_and_early') {
              tempOutEarly++;
            } else {
              tempOutPresent++;
            }
          } else {
            tempOutAbsent++;
          }
        } else {
          tempInAbsent++;
          tempOutAbsent++;
        }

        combinedList.add({
          'student_id': student.userId,
          'name': student.name ?? AppHelper.translate("unknown_label"),
          'class_name': student.className ?? '-',
          'status': status,
          'has_record': hasRecord,
          'check_in_time': checkInTime,
          'check_out_time': checkOutTime,
          'check_in_status': checkInStatus,
          'check_out_status': checkOutStatus,
          'scanned_by': scannedBy,
        });
      }

      combinedList.sort(
        (a, b) => (a['name'] as String).compareTo(b['name'] as String),
      );

      studentRecords.assignAll(combinedList);
      // Bersihkan ID yang sudah tidak memiliki record
      final validRecordedIds = combinedList.where((r) => r['has_record'] == true).map((r) => (r['student_id'] ?? '').toString()).toSet();
      selectedStudentIdsForDelete.removeWhere(
        (id) => !validRecordedIds.contains(id),
      );

      totalStudents.value = activeStudents.length;

      inPresentCount.value = tempInPresent;
      inLateCount.value = tempInLate;
      inAbsentCount.value = tempInAbsent;
      outPresentCount.value = tempOutPresent;
      outEarlyCount.value = tempOutEarly;
      outAbsentCount.value = tempOutAbsent;

      if (expandedClassGroups.isEmpty && combinedList.isNotEmpty) {
        final distinctClasses = combinedList.map((e) => (e['class_name'] ?? '-').toString()).toSet().toList()..sort();
        expandedClassGroups.addAll(distinctClasses.take(2));
      }
    } catch (e) {
      debugPrint("Error fetching records: $e");
    } finally {
      isFetchingRecords.value = false;
    }
  }
}
