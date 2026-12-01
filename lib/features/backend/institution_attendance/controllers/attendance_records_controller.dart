import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_permission_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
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
  final bool isEventMode;
  final CustomAttendanceSessionModel? initialSession;
  final String? initialSessionId;
  final DateTime? initialDate;

  AttendanceRecordsController({
    required this.context,
    this.isEventMode = false,
    this.initialSession,
    this.initialSessionId,
    this.initialDate,
  });

  /// Jika dibuka dalam mode Event / Custom Attendance, hanya tampilkan sesi kegiatan (tanpa tab Daily).
  /// Jika dibuka dalam mode Daily Attendance, hanya tampilkan absensi harian (tanpa tab Event).
  bool get effectiveIsEventMode => isEventMode || initialSession != null || (initialSessionId != null && initialSessionId!.trim().isNotEmpty);

  bool _initialSessionApplied = false;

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
    return CustomAttendanceSessionModel.isAdminOrPrincipalRole(role);
  }

  /// Mengecek apakah user saat ini berhak melakukan scan pada sesi aktif:
  /// - Untuk Custom Attendance: Admin, Kepala Sekolah, atau Petugas (Guru, Siswa, Staff)
  ///   baik level `scan_only` maupun `scan_and_recap`.
  /// - Untuk Absensi Harian: Admin, Kepala Sekolah, atau Petugas Absensi Institusi.
  bool get canScanCurrentSession {
    final user = userController.userData.value;
    final userId = user?.id;
    final role = (user?.role ?? '').trim().toLowerCase();
    final customSession = selectedCustomSession;

    if (effectiveIsEventMode) {
      if (customSession == null) return false;
      return customSession.canUserActAsOfficer(userId, role);
    }

    final isAdminOrPrincipal = CustomAttendanceSessionModel.isAdminOrPrincipalRole(role);
    return isAdminOrPrincipal || userController.isAttendanceOfficer;
  }

  /// Mengecek apakah user saat ini berhak membuka halaman Rekap / mengelola rekap pada sesi aktif:
  /// - Untuk Custom Attendance: HANYA Admin, Kepala Sekolah, atau Petugas (Guru, Siswa, Staff)
  ///   yang memiliki akses level `scan_and_recap` (`canUserOverrideOrRecap`).
  /// - Untuk Absensi Harian: Admin, Kepala Sekolah, atau Petugas Absensi Institusi dengan `canRecapAttendance`.
  bool get canRecapCurrentSession {
    final user = userController.userData.value;
    final userId = user?.id;
    final role = (user?.role ?? '').trim().toLowerCase();
    final customSession = selectedCustomSession;

    if (effectiveIsEventMode) {
      if (customSession == null) return false;
      return customSession.canUserOverrideOrRecap(userId, role);
    }

    final isAdminOrPrincipal = CustomAttendanceSessionModel.isAdminOrPrincipalRole(role);
    final isOfficer = userController.isAttendanceOfficer;
    final canRecapDaily = userController.officerData.value?.canRecapAttendance == true;
    return isAdminOrPrincipal || (isOfficer && canRecapDaily);
  }

  /// Apakah sesi yang sedang aktif mewajibkan Tap Pulang (Check-Out)
  bool get currentSessionRequiresCheckOut {
    if (effectiveIsEventMode) {
      return selectedCustomSession?.requireCheckOut ?? false;
    }
    return true;
  }

  // --- STATE KHUSUS HARI LIBUR & SPECIAL CASE ---
  final isHolidayState = false.obs;
  final holidayMessageState = ''.obs;
  AttendanceSpecialCaseModel? _activeSpecialCase;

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

  // -- STATISTIK CROSS-CHECK KHUSUS CUSTOM / EVENT ATTENDANCE --
  /// Siswa yang **Hadir di Absensi Harian Sekolah** tetapi **Tidak Ikut / Bolos Acara** (`skipping_activity`)
  final skippingActivityCount = 0.obs;

  /// Siswa yang **Memang Tidak Masuk Sekolah di Hari Itu** (`absent_from_school`)
  final absentFromSchoolCount = 0.obs;

  /// Siswa yang **Izin / Sakit Resmi** pada acara atau izin sekolah seharian penuh (`excused_in_event`)
  final excusedInEventCount = 0.obs;

  /// Apakah pada tanggal terpilih sudah ada data kehadiran harian sekolah sebagai pembanding cross-check
  final hasDailyAttendanceReference = false.obs;

  // ===========================================================================
  // IN-MEMORY CACHE UNTUK MENGHEMAT BIAYA READ FIRESTORE (FAST & CHEAP)
  // ===========================================================================
  List<StudentAdmissionModel>? _cachedActiveStudents;
  String? _cachedRunningYear;
  InstitutionAttendanceModel? _cachedAttendanceRule;
  bool _ruleLoaded = false;
  bool _classesLoaded = false;

  /// Mengembalikan model `CustomAttendanceSessionModel` jika saat ini berada di mode Event (Custom Attendance)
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
    if (initialDate != null) {
      selectedDate.value = initialDate!;
    } else if (initialSession != null && !initialSession!.isRecurring) {
      final sd = initialSession!.date.toDate();
      final now = DateTime.now();
      final todayOnly = DateTime(now.year, now.month, now.day);
      if (!initialSession!.isActiveOnDate(todayOnly)) {
        selectedDate.value = DateTime(sd.year, sd.month, sd.day);
      }
    }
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
    if (!effectiveIsEventMode || selectedSessionId.value == null) {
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

  /// Hapus seluruh record kehadiran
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
      final inFilters = activeFilters
          .where(
            (f) => f.startsWith('in_') || f == 'skipping_activity' || f == 'absent_from_school' || f == 'excused_in_event',
          )
          .toList();
      final outFilters = activeFilters.where((f) => f.startsWith('out_')).toList();

      list = list.where((r) {
        bool matchIn = inFilters.isEmpty;
        if (!matchIn) {
          for (var f in inFilters) {
            if (f == 'in_present' && r['check_in_time'] != null && r['check_in_status'] != 'late' && r['check_in_status'] != 'late_and_early' && r['is_excused_event'] != true) {
              matchIn = true;
            }
            if (f == 'in_late' && r['check_in_time'] != null && (r['check_in_status'] == 'late' || r['check_in_status'] == 'late_and_early')) {
              matchIn = true;
            }
            if (f == 'in_absent' && r['check_in_time'] == null && r['is_excused_event'] != true) {
              matchIn = true;
            }
            if (f == 'skipping_activity' && r['is_skipping_activity'] == true) {
              matchIn = true;
            }
            if (f == 'absent_from_school' && r['is_absent_from_school'] == true) {
              matchIn = true;
            }
            if (f == 'excused_in_event' && r['is_excused_event'] == true) {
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

  ({
    int total,
    int inPresent,
    int inLate,
    int inAbsent,
    int skippingActivity,
    int absentFromSchool,
    int excusedCount,
    int outDone,
  })
  getClassSummary(List<Map<String, dynamic>> records) {
    int p = 0, l = 0, a = 0, skip = 0, absSchool = 0, exc = 0, out = 0;
    for (final r in records) {
      if (r['is_excused_event'] == true) {
        exc++;
      } else if (r['check_in_time'] != null) {
        if (r['check_in_status'] == 'late' || r['check_in_status'] == 'late_and_early') {
          l++;
        } else {
          p++;
        }
      } else {
        a++;
        if (r['is_skipping_activity'] == true) {
          skip++;
        } else if (r['is_absent_from_school'] == true) {
          absSchool++;
        }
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
      skippingActivity: skip,
      absentFromSchool: absSchool,
      excusedCount: exc,
      outDone: out,
    );
  }

  // ===========================================================================
  // DYNAMIC ARRIVAL TIME DISTRIBUTION BUCKETS (MENYESUAIKAN JAM DAILY / EVENT)
  // ===========================================================================

  static int _parseHhMmToMinutes(String? timeStr, {int fallback = 420}) {
    if (timeStr == null || timeStr.trim().isEmpty) return fallback;
    final parts = timeStr.trim().split(':');
    if (parts.isEmpty) return fallback;
    final h = int.tryParse(parts[0].replaceAll(RegExp(r'[^0-9]'), '')) ?? 7;
    final m = parts.length > 1 ? (int.tryParse(parts[1].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0) : 0;
    return (h.clamp(0, 23) * 60) + m.clamp(0, 59);
  }

  static String _formatMinutesToHhMm(int totalMinutes) {
    final clamped = totalMinutes.clamp(0, 24 * 60 - 1);
    final h = (clamped ~/ 60).toString().padLeft(2, '0');
    final m = (clamped % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Ringkasan jadwal jam sesi aktif untuk ditampilkan pada kartu statistik
  String get activeSessionTimeWindowLabel {
    final customSession = selectedCustomSession;
    if (customSession != null) {
      return '${customSession.startTime} - ${customSession.endTime}';
    }
    if (_activeSpecialCase != null && _activeSpecialCase!.startAt != null) {
      final st = DateFormat('HH:mm').format(_activeSpecialCase!.startAt!.toDate());
      final et = _activeSpecialCase!.endAt != null ? DateFormat('HH:mm').format(_activeSpecialCase!.endAt!.toDate()) : '';
      return et.isNotEmpty ? '$st - $et' : st;
    }
    if (_cachedAttendanceRule != null) {
      final dayName = DateFormat('EEEE', 'en_US').format(selectedDate.value).toLowerCase();
      final dayRule = _cachedAttendanceRule!.studentRule.dailyRules[dayName];
      if (dayRule != null) {
        return '${dayRule.startTime} - ${dayRule.endTime}';
      }
    }
    return '07:00';
  }

  /// Menghitung 6 bucket distribusi jam kedatangan secara dinamis menyesuaikan:
  /// - Jam mulai & durasi Custom Attendance (`startTime` - `endTime`) jika di mode Event
  /// - Jam mulai Absensi Harian / Special Case pada hari tersebut jika di mode Daily
  List<({String label, int onTime, int late})> get arrivalDistributionBuckets {
    int startMinutes = 420; // default 07:00
    int stepMinutes = 30;

    final customSession = selectedCustomSession;
    if (customSession != null) {
      startMinutes = _parseHhMmToMinutes(customSession.startTime, fallback: 420);
      final endMinutes = _parseHhMmToMinutes(
        customSession.endTime,
        fallback: startMinutes + 45,
      );
      final duration = endMinutes > startMinutes ? (endMinutes - startMinutes) : 45;
      if (duration <= 40) {
        stepMinutes = 10;
      } else if (duration <= 90) {
        stepMinutes = 15;
      } else {
        stepMinutes = 30;
      }
    } else {
      if (_activeSpecialCase != null && _activeSpecialCase!.startAt != null) {
        final dt = _activeSpecialCase!.startAt!.toDate();
        startMinutes = dt.hour * 60 + dt.minute;
      } else if (_cachedAttendanceRule != null) {
        final dayName = DateFormat('EEEE', 'en_US').format(selectedDate.value).toLowerCase();
        final dayRule = _cachedAttendanceRule!.studentRule.dailyRules[dayName];
        if (dayRule != null && dayRule.startTime.isNotEmpty) {
          startMinutes = _parseHhMmToMinutes(dayRule.startTime, fallback: 420);
        }
      }
      stepMinutes = 30;
    }

    int t1 = (startMinutes - stepMinutes).clamp(0, 23 * 60);
    int t2 = startMinutes.clamp(0, 23 * 60 + 10);
    int t3 = (startMinutes + stepMinutes).clamp(0, 23 * 60 + 20);
    int t4 = (startMinutes + stepMinutes * 2).clamp(0, 23 * 60 + 30);
    int t5 = (startMinutes + stepMinutes * 3).clamp(0, 23 * 60 + 45);

    final List<int> actualCheckInMinutes = [];
    for (final r in studentRecords) {
      if (r['is_excused_event'] == true) continue;
      final Timestamp? ts = r['check_in_time'] as Timestamp?;
      if (ts != null) {
        final dt = ts.toDate();
        actualCheckInMinutes.add(dt.hour * 60 + dt.minute);
      }
    }

    if (actualCheckInMinutes.isNotEmpty) {
      final bool anyInsideNominal = actualCheckInMinutes.any((m) => m >= t1 && m <= t5);
      if (!anyInsideNominal) {
        actualCheckInMinutes.sort();
        final int minM = actualCheckInMinutes.first;
        final int maxM = actualCheckInMinutes.last;
        final int span = (maxM - minM).clamp(20, 180);
        stepMinutes = span <= 40 ? 10 : (span <= 90 ? 15 : 30);
        final int anchor = (minM ~/ stepMinutes) * stepMinutes;
        t1 = (anchor - stepMinutes).clamp(0, 23 * 60);
        t2 = anchor.clamp(0, 23 * 60 + 10);
        t3 = (anchor + stepMinutes).clamp(0, 23 * 60 + 20);
        t4 = (anchor + stepMinutes * 2).clamp(0, 23 * 60 + 30);
        t5 = (anchor + stepMinutes * 3).clamp(0, 23 * 60 + 45);
      }
    }

    final List<String> labels = [
      '<${_formatMinutesToHhMm(t1)}',
      _formatMinutesToHhMm(t1),
      _formatMinutesToHhMm(t2),
      _formatMinutesToHhMm(t3),
      _formatMinutesToHhMm(t4),
      '>${_formatMinutesToHhMm(t5)}',
    ];

    final List<int> onTimeCounts = List.filled(6, 0);
    final List<int> lateCounts = List.filled(6, 0);

    for (final r in studentRecords) {
      if (r['is_excused_event'] == true) continue;
      final Timestamp? ts = r['check_in_time'] as Timestamp?;
      if (ts == null) continue;
      final dt = ts.toDate();
      final int minutes = dt.hour * 60 + dt.minute;
      int bucketIdx;
      if (minutes < t1) {
        bucketIdx = 0;
      } else if (minutes < t2) {
        bucketIdx = 1;
      } else if (minutes < t3) {
        bucketIdx = 2;
      } else if (minutes < t4) {
        bucketIdx = 3;
      } else if (minutes <= t5) {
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
      _activeSpecialCase = null;

      final d = selectedDate.value;
      final startOfDay = Timestamp.fromDate(DateTime(d.year, d.month, d.day));
      final endOfDay = Timestamp.fromDate(DateTime(d.year, d.month, d.day, 23, 59, 59));

      // =======================================================================
      // MODE 1: KHUSUS CUSTOM / EVENT ATTENDANCE (TANPA TAB DAILY ATTENDANCE)
      // =======================================================================
      if (effectiveIsEventMode) {
        final eventSnap = await dbRefs.customAttendancesRef.where('is_closed', isEqualTo: false).get();

        final List<CustomAttendanceSessionModel> events = [];
        for (var doc in eventSnap.docs) {
          final event = CustomAttendanceSessionModel.fromFirestore(doc);
          if (event.isClosed) continue;
          if (event.targetParticipants == 'teacher') continue;
          if (!event.isActiveOnDate(selectedDate.value)) continue;
          events.add(event);
        }

        events.sort((a, b) {
          final cmpStart = a.startTime.compareTo(b.startTime);
          if (cmpStart != 0) return cmpStart;
          return b.date.compareTo(a.date);
        });

        final List<AttendanceSessionItem> sessions = events.map((event) {
          final String schedCategory = event.isRecurring ? 'recurring' : (event.isDateRange ? 'date_range' : 'single');
          return AttendanceSessionItem(
            id: event.id,
            title: event.title,
            type: 'event',
            scheduleCategory: schedCategory,
            sessionModel: event,
          );
        }).toList();

        final prevSessionId = selectedSessionId.value;
        availableSessions.assignAll(sessions);

        final targetInitId = initialSession?.id ?? initialSessionId;
        if (!_initialSessionApplied && targetInitId != null && sessions.any((s) => s.id == targetInitId)) {
          selectedSessionId.value = targetInitId;
          _initialSessionApplied = true;
        } else if (preserveSelectedSession && prevSessionId != null && sessions.any((s) => s.id == prevSessionId)) {
          selectedSessionId.value = prevSessionId;
        } else {
          selectedSessionId.value = sessions.firstOrNull?.id;
          _initialSessionApplied = true;
        }

        activeFilters.clear();
        await _fetchRecordsOnly();
        return;
      }

      // =======================================================================
      // MODE 2: KHUSUS DAILY ATTENDANCE (TANPA TAB CUSTOM / EVENT ATTENDANCE)
      // =======================================================================
      String dailyTitle = AppHelper.translate("routine_daily_attendance");

      final results = await Future.wait([
        dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get(),
        _ensureAttendanceRuleLoaded(),
      ]);

      final specialSnap = results[0] as QuerySnapshot;

      AttendanceSpecialCaseModel? validSpecialCase;
      for (var doc in specialSnap.docs) {
        final sc = AttendanceSpecialCaseModel.fromFirestore(doc);
        if (sc.appliesGlobally || sc.isForAllStudents || sc.participantType == 'classroom') {
          validSpecialCase = sc;
          break;
        }
      }
      _activeSpecialCase = validSpecialCase;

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

      availableSessions.assignAll([
        AttendanceSessionItem(
          id: null,
          title: dailyTitle,
          type: 'daily',
          scheduleCategory: 'daily',
        ),
      ]);
      selectedSessionId.value = null;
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
      if (effectiveIsEventMode && selectedSessionId.value == null) {
        studentRecords.clear();
        selectedStudentIdsForDelete.clear();
        totalStudents.value = 0;
        inPresentCount.value = 0;
        inLateCount.value = 0;
        inAbsentCount.value = 0;
        outPresentCount.value = 0;
        outEarlyCount.value = 0;
        outAbsentCount.value = 0;
        skippingActivityCount.value = 0;
        absentFromSchoolCount.value = 0;
        excusedInEventCount.value = 0;
        hasDailyAttendanceReference.value = false;
        return;
      }

      final currentSession = availableSessions.firstWhereOrNull((s) => s.id == selectedSessionId.value);
      if (!effectiveIsEventMode && isHolidayState.value && (currentSession == null || currentSession.type == 'daily')) {
        studentRecords.clear();
        selectedStudentIdsForDelete.clear();
        totalStudents.value = 0;
        inPresentCount.value = 0;
        inLateCount.value = 0;
        inAbsentCount.value = 0;
        outPresentCount.value = 0;
        outEarlyCount.value = 0;
        outAbsentCount.value = 0;
        skippingActivityCount.value = 0;
        absentFromSchoolCount.value = 0;
        excusedInEventCount.value = 0;
        hasDailyAttendanceReference.value = false;
        return;
      }

      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final attendanceDateOnly = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      );
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);
      final endOfDay = Timestamp.fromDate(
        attendanceDateOnly.add(const Duration(days: 1)),
      );
      final dateId = DateFormat('dd-MM-yyyy').format(attendanceDateOnly);
      final customSession = currentSession?.sessionModel;

      final CollectionReference targetRecordsRef = (!effectiveIsEventMode || selectedSessionId.value == null)
          ? dbRefs.dailyAttendanceRecordsRef(dateId: dateId)
          : (customSession != null
                ? customSession.getRecordsCollection(dbRefs, dateId)
                : dbRefs.customAttendanceRecordsRef(
                    sessionId: selectedSessionId.value!,
                  ));

      // Jika di mode Event (Custom Attendance), ambil juga data kehadiran harian sekolah & perizinan
      // agar kita dapat menampilkan statistik:
      // 1) Siswa yang Hadir di Absensi Harian tapi Bolos Acara (`skipping_activity`)
      // 2) Siswa yang Memang Tidak Masuk Sekolah di Hari Itu (`absent_from_school`)
      final results = await Future.wait([
        _ensureActiveStudentsLoaded(runningYear),
        targetRecordsRef.get(),
        if (effectiveIsEventMode && customSession != null) dbRefs.dailyAttendanceRecordsRef(dateId: dateId).get() else Future.value(null),
        if (effectiveIsEventMode && customSession != null) dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('date_time', isGreaterThanOrEqualTo: startOfDay).where('date_time', isLessThan: endOfDay).get() else Future.value(null),
        if (effectiveIsEventMode && customSession != null) customSession.getPermissionsCollection(dbRefs).where('end_date', isGreaterThanOrEqualTo: startOfDay).get() else Future.value(null),
        if (effectiveIsEventMode && customSession != null) dbRefs.studentPermissionRef.where('end_date', isGreaterThanOrEqualTo: startOfDay).get() else Future.value(null),
      ]);

      final List<StudentAdmissionModel> allActiveStudents = results[0] as List<StudentAdmissionModel>;
      final QuerySnapshot recordsSnap = results[1] as QuerySnapshot;
      final QuerySnapshot? dailyGateSnap = results[2] as QuerySnapshot?;
      final QuerySnapshot? subjectAttSnap = results[3] as QuerySnapshot?;
      final QuerySnapshot? customPermSnap = results[4] as QuerySnapshot?;
      final QuerySnapshot? schoolPermSnap = results[5] as QuerySnapshot?;

      final List<StudentAdmissionModel> activeStudents = (customSession != null && customSession.targetParticipants == 'selected_groups' && customSession.targetGroupIds != null && customSession.targetGroupIds!.isNotEmpty)
          ? allActiveStudents.where((s) => customSession.targetGroupIds!.contains(s.classroomId)).toList()
          : allActiveStudents;

      // Kumpulkan himpunan siswa yang hadir di sekolah hari ini & yang izin/sakit
      final Set<String> studentsPresentInSchool = {};
      final Set<String> studentsExcusedFullDayInSchool = {};
      final Map<String, String> excusedReasonByStudent = {};

      if (dailyGateSnap != null) {
        for (final doc in dailyGateSnap.docs) {
          final d = doc.data() as Map<String, dynamic>? ?? {};
          final st = (d['status'] ?? d['check_in_status'] ?? '').toString().toLowerCase();
          if (d['check_in_time'] != null || st == 'present' || st == 'late' || st == 'early' || st == 'late_and_early') {
            studentsPresentInSchool.add(doc.id);
          } else if (st == 'permission' || st == 'sick') {
            studentsExcusedFullDayInSchool.add(doc.id);
          }
        }
      }

      if (subjectAttSnap != null) {
        for (final doc in subjectAttSnap.docs) {
          final sData = doc.data() as Map<String, dynamic>? ?? {};
          if (sData['attendance_data'] is Map) {
            (sData['attendance_data'] as Map).forEach((k, v) {
              final uid = k.toString();
              if (v is Map) {
                final st = (v['status'] ?? '').toString().toLowerCase();
                if (st == 'present' || st == 'late') {
                  studentsPresentInSchool.add(uid);
                }
              }
            });
          }
        }
      }

      if (schoolPermSnap != null && (customSession?.syncInstitutionPermission ?? true)) {
        for (final doc in schoolPermSnap.docs) {
          final perm = StudentPermissionModel.fromFirestore(doc);
          if (perm.isFullDay && perm.appliesToDate(attendanceDateOnly)) {
            studentsExcusedFullDayInSchool.add(perm.studentId);
            excusedReasonByStudent[perm.studentId] = perm.reason;
          }
        }
      }

      final Set<String> studentsExcusedInCustomEvent = {};
      if (customPermSnap != null && (customSession?.enableCustomPermission ?? true)) {
        for (final doc in customPermSnap.docs) {
          final cPerm = CustomAttendancePermissionModel.fromFirestore(doc);
          if (cPerm.isActive && cPerm.appliesToDate(attendanceDateOnly)) {
            if (cPerm.attendanceStatus == 'permission' || cPerm.attendanceStatus == 'sick') {
              studentsExcusedInCustomEvent.add(cPerm.studentId);
              excusedReasonByStudent[cPerm.studentId] = '${cPerm.permissionTypeLabel}: ${cPerm.reason}';
            } else if (cPerm.attendanceStatus == 'present') {
              studentsPresentInSchool.add(cPerm.studentId);
            }
          }
        }
      }

      final bool hasDailySchoolData = (dailyGateSnap != null && dailyGateSnap.docs.isNotEmpty) || (subjectAttSnap != null && subjectAttSnap.docs.isNotEmpty);
      hasDailyAttendanceReference.value = hasDailySchoolData;

      final Map<String, AttendanceRecordModel> recordsMap = {};
      for (var doc in recordsSnap.docs) {
        final record = AttendanceRecordModel.fromFirestore(doc);
        recordsMap[record.id] = record;
      }

      final List<Map<String, dynamic>> combinedList = [];
      int tempInPresent = 0, tempInLate = 0, tempInAbsent = 0;
      int tempOutPresent = 0, tempOutEarly = 0, tempOutAbsent = 0;
      int tempSkippingActivity = 0, tempAbsentFromSchool = 0, tempExcusedEvent = 0;

      for (var student in activeStudents) {
        final uid = student.userId!;
        final record = recordsMap[uid];
        String status = 'absent';
        Timestamp? checkInTime;
        Timestamp? checkOutTime;
        String? checkInStatus;
        String? checkOutStatus;
        String? scannedBy;
        final bool hasRecord = record != null;

        bool isExcusedEvent = false;
        bool isSkippingActivity = false;
        bool isAbsentFromSchool = false;
        String dailyPresenceState = 'present_in_school';

        if (record != null) {
          status = record.status;
          checkInTime = record.checkInTime;
          checkOutTime = record.checkOutTime;
          checkInStatus = record.checkInStatus;
          checkOutStatus = record.checkOutStatus;
          scannedBy = record.scannedBy;

          final cleanSt = status.toLowerCase();
          if (cleanSt == 'permission' || cleanSt == 'sick' || cleanSt == 'menstruation' || cleanSt == 'dispensation') {
            isExcusedEvent = true;
            tempExcusedEvent++;
          } else if (checkInTime != null) {
            if (checkInStatus == 'late' || checkInStatus == 'late_and_early' || cleanSt == 'late' || cleanSt == 'late_and_early') {
              tempInLate++;
            } else {
              tempInPresent++;
            }
          } else {
            tempInAbsent++;
            if (effectiveIsEventMode) {
              if (cleanSt == 'absent_from_school' || (!studentsPresentInSchool.contains(uid) && hasDailySchoolData)) {
                isAbsentFromSchool = true;
                dailyPresenceState = 'absent_full_day';
                tempAbsentFromSchool++;
              } else {
                isSkippingActivity = true;
                dailyPresenceState = 'present_in_school';
                tempSkippingActivity++;
              }
            }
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
          // Tidak memiliki record tap di acara ini
          if (effectiveIsEventMode && (studentsExcusedInCustomEvent.contains(uid) || studentsExcusedFullDayInSchool.contains(uid))) {
            isExcusedEvent = true;
            status = 'permission';
            dailyPresenceState = 'excused_full_day';
            tempExcusedEvent++;
            tempOutAbsent++;
          } else {
            tempInAbsent++;
            tempOutAbsent++;
            if (effectiveIsEventMode) {
              if (studentsPresentInSchool.contains(uid)) {
                // Siswa tercatat HADIR di absensi harian sekolah, tetapi TIDAK IKUT / BOLOS acara
                isSkippingActivity = true;
                status = 'skipping_activity';
                dailyPresenceState = 'present_in_school';
                tempSkippingActivity++;
              } else if (hasDailySchoolData) {
                // Siswa memang TIDAK MASUK SEKOLAH di hari itu
                isAbsentFromSchool = true;
                status = 'absent_from_school';
                dailyPresenceState = 'absent_full_day';
                tempAbsentFromSchool++;
              } else {
                // Jika absensi harian belum dimulai sama sekali, tampilkan sebagai belum tap / bolos acara
                isSkippingActivity = true;
                status = 'skipping_activity';
                dailyPresenceState = 'present_in_school';
                tempSkippingActivity++;
              }
            }
          }
        }

        combinedList.add({
          'student_id': uid,
          'name': student.name ?? AppHelper.translate("unknown_label"),
          'class_name': student.className ?? '-',
          'status': status,
          'has_record': hasRecord,
          'check_in_time': checkInTime,
          'check_out_time': checkOutTime,
          'check_in_status': checkInStatus,
          'check_out_status': checkOutStatus,
          'scanned_by': scannedBy,
          'record_model': record,
          'daily_presence_state': dailyPresenceState,
          'is_skipping_activity': isSkippingActivity,
          'is_absent_from_school': isAbsentFromSchool,
          'is_excused_event': isExcusedEvent,
          'excused_reason': excusedReasonByStudent[uid],
        });
      }

      combinedList.sort(
        (a, b) => (a['name'] as String).compareTo(b['name'] as String),
      );

      studentRecords.assignAll(combinedList);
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
      skippingActivityCount.value = tempSkippingActivity;
      absentFromSchoolCount.value = tempAbsentFromSchool;
      excusedInEventCount.value = tempExcusedEvent;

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
