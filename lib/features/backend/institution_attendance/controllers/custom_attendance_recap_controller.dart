import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class CustomAttendanceRecapController extends GetxController {
  final BuildContext context;
  final CustomAttendanceSessionModel? initialSession;
  final DateTime? initialDate;

  CustomAttendanceRecapController({
    required this.context,
    this.initialSession,
    this.initialDate,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isProcessingRecap = false.obs;
  final isFetchingData = false.obs;
  final isSavingPermission = false.obs;

  final selectedDate = DateTime.now().obs;

  /// Filter tipe jadwal: 'all' | 'recurring' | 'single' | 'date_range'
  final selectedScheduleType = 'all'.obs;

  /// Filter kategori kegiatan: 'all' | 'prayer' | 'routine' | 'extracurricular' | 'event'
  final selectedCategoryFilter = 'all'.obs;

  final allSessions = RxList<CustomAttendanceSessionModel>([]);
  final selectedSession = Rxn<CustomAttendanceSessionModel>();

  final allClasses = <ClassroomModel>[];
  final availableClasses = RxList<ClassroomModel>([]);

  /// Jika `selectedClass.value == null` dan `isAllClassesMode.value == true`,
  /// maka halaman menampilkan & merekap **Semua Kelas Sekaligus** (tetap disimpan per dokumen kelas di Firestore).
  final selectedClass = Rxn<ClassroomModel>();
  final isAllClassesMode = false.obs;

  /// Peta rekap per kelas ketika berada di mode Semua Kelas (`classId -> CustomAttendanceRecapModel`)
  final allClassRecapsMap = <String, CustomAttendanceRecapModel>{}.obs;

  /// Menyimpan daftar `classId` yang memiliki perubahan lokal (belum disimpan) saat di mode Semua Kelas
  final dirtyClassIds = <String>{}.obs;

  final currentRecap = Rxn<CustomAttendanceRecapModel>();
  final filteredStudentDetails = RxList<MapEntry<String, CustomAttendanceStudentDetail>>([]);

  final classStudentsList = RxList<StudentAdmissionModel>([]);
  final activeCustomPermissions = RxList<CustomAttendancePermissionModel>([]);
  final activeInstitutionPermissions = RxList<StudentPermissionModel>([]);

  // --- IN-MEMORY CACHE SISWA AKTIF UNTUK MENGHEMAT READ FIRESTORE ---
  String? _cachedRunningYear;
  List<StudentAdmissionModel>? _cachedAllActiveStudents;

  Future<List<StudentAdmissionModel>> _getOrFetchAllActiveStudents(
    String runningYear, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cachedAllActiveStudents != null && _cachedRunningYear == runningYear) {
      return _cachedAllActiveStudents!;
    }
    final snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
    final list = snap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((s) => s.userId != null && s.userId!.isNotEmpty).toList();
    _cachedRunningYear = runningYear;
    _cachedAllActiveStudents = list;
    return list;
  }

  final hasUnsavedChanges = false.obs;
  final activeFilters = <String>{}.obs;
  final searchQuery = ''.obs;

  static String scheduleTypeOf(CustomAttendanceSessionModel s) {
    if (s.isRecurring || s.scheduleType == 'recurring') return 'recurring';
    if (s.isDateRange) return 'date_range';
    return 'single';
  }

  static bool isSingleDateSession(CustomAttendanceSessionModel s) => scheduleTypeOf(s) == 'single';

  CollectionReference _getRecapsCollection(
    CustomAttendanceSessionModel s,
    String dateStrDdMmYyyy,
  ) {
    return dbRefs.customAttendancesRef.doc(s.id).collection('daily_records').doc(dateStrDdMmYyyy).collection('recaps');
  }

  String? get _currentUserId => userController.userData.value?.id;
  String? get _currentUserRole => userController.userData.value?.role;
  String get _currentUserName => userController.userData.value?.name ?? AppHelper.translate('officer');

  bool get canManageCurrentSession {
    final s = selectedSession.value;
    if (s == null) return false;
    return s.canUserOverrideOrRecap(_currentUserId, _currentUserRole);
  }

  bool get isSessionActiveOnSelectedDate {
    final s = selectedSession.value;
    if (s == null) return false;
    return s.isActiveOnDate(selectedDate.value);
  }

  bool get isMenstruationPermitEnabledForCurrentSession {
    final s = selectedSession.value;
    if (s == null) return false;
    return s.enableMenstruationPermit || s.category == 'prayer';
  }

  /// Apakah saat ini siap menampilkan rekap (baik mode Semua Kelas maupun mode 1 Kelas)
  bool get hasClassOrAllSelected => isAllClassesMode.value || selectedClass.value != null;

  bool get areAllClassesFinalized => currentRecap.value?.isFinalized == true;

  Map<String, CustomAttendanceStudentDetail> get studentDetailsMap => currentRecap.value?.attendanceData ?? const {};

  bool get canAccessStudentPointRecap {
    final user = userController.userData.value;
    if (user == null) return false;
    final role = (user.role ?? '').trim().toLowerCase();
    final isCounselor = user.isCounselor == true;
    return role == 'admin' || role == 'principal' || role == 'admindepartment' || ((role == 'teacher' || role == 'staff') && isCounselor);
  }

  int get totalActivePermissionsCount {
    final Set<String> uniqueStudentIds = {};
    for (final cp in activeCustomPermissions) {
      uniqueStudentIds.add(cp.studentId);
    }
    for (final ip in activeInstitutionPermissions) {
      if (ip.isFullDay) uniqueStudentIds.add(ip.studentId);
    }
    final r = currentRecap.value;
    if (r != null && r.totalAllPermissionsCount > uniqueStudentIds.length) {
      return r.totalAllPermissionsCount;
    }
    return uniqueStudentIds.length;
  }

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

  List<({String label, int onTime, int late})> get arrivalDistributionBuckets {
    final s = selectedSession.value;
    final int startMinutes = _parseHhMmToMinutes(s?.startTime, fallback: 420);
    final int endMinutes = _parseHhMmToMinutes(s?.endTime, fallback: startMinutes + 45);
    final int duration = endMinutes > startMinutes ? (endMinutes - startMinutes) : 45;

    int stepMinutes = duration <= 40 ? 10 : (duration <= 90 ? 15 : 30);

    int t1 = (startMinutes - stepMinutes).clamp(0, 23 * 60);
    int t2 = startMinutes.clamp(0, 23 * 60 + 10);
    int t3 = (startMinutes + stepMinutes).clamp(0, 23 * 60 + 20);
    int t4 = (startMinutes + stepMinutes * 2).clamp(0, 23 * 60 + 30);
    int t5 = (startMinutes + stepMinutes * 3).clamp(0, 23 * 60 + 45);

    final details = currentRecap.value?.attendanceData.values.toList() ?? const [];
    final List<int> actualCheckInMinutes = [];
    for (final d in details) {
      final ts = d.checkIn.time;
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

    for (final d in details) {
      final ts = d.checkIn.time;
      if (ts == null) continue;
      if (d.isPermittedOrExcused) continue;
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

      final bool isLate = d.finalStatus == 'late' || d.finalStatus == 'late_and_early' || d.checkIn.status == 'late';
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

  List<CustomAttendanceSessionModel> get _categoryFilteredSessions {
    final cat = selectedCategoryFilter.value;
    if (cat == 'all') return allSessions;
    return allSessions.where((s) => s.category == cat).toList();
  }

  List<CustomAttendanceSessionModel> get recurringSessions => _categoryFilteredSessions.where((s) => scheduleTypeOf(s) == 'recurring').toList();

  List<CustomAttendanceSessionModel> get singleDateSessions => _categoryFilteredSessions.where((s) => scheduleTypeOf(s) == 'single').toList();

  List<CustomAttendanceSessionModel> get dateRangeSessions => _categoryFilteredSessions.where((s) => scheduleTypeOf(s) == 'date_range').toList();

  List<CustomAttendanceSessionModel> get filteredSessions {
    final type = selectedScheduleType.value;
    final base = _categoryFilteredSessions;
    if (type == 'all') return base;
    return base.where((s) => scheduleTypeOf(s) == type).toList();
  }

  @override
  void onInit() {
    super.onInit();
    if (initialDate != null) {
      selectedDate.value = initialDate!;
    }
    if (initialSession != null) {
      selectedSession.value = initialSession;
      selectedScheduleType.value = scheduleTypeOf(initialSession!);
      _alignDateWithSession(initialSession!);
    }

    debounce(
      searchQuery,
      (_) => applyFilters(),
      time: const Duration(milliseconds: 200),
    );
    fetchInitialData();
  }

  void _alignDateWithSession(CustomAttendanceSessionModel session) {
    final cur = DateTime(
      selectedDate.value.year,
      selectedDate.value.month,
      selectedDate.value.day,
    );
    if (isSingleDateSession(session)) {
      final d = session.date.toDate();
      selectedDate.value = DateTime(d.year, d.month, d.day);
    } else if (session.isDateRange && session.endDate != null) {
      final start = session.date.toDate();
      final end = session.endDate!.toDate();
      final startOnly = DateTime(start.year, start.month, start.day);
      final endOnly = DateTime(end.year, end.month, end.day);
      if (cur.isBefore(startOnly) || cur.isAfter(endOnly)) {
        final now = DateTime.now();
        final todayOnly = DateTime(now.year, now.month, now.day);
        if (!todayOnly.isBefore(startOnly) && !todayOnly.isAfter(endOnly)) {
          selectedDate.value = todayOnly;
        } else {
          selectedDate.value = startOnly;
        }
      }
    }
  }

  Future<void> fetchInitialData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchClasses(),
        fetchSessions(),
      ]);
      _refreshAvailableClassesForSession();
      if (selectedSession.value != null && hasClassOrAllSelected) {
        await _fetchRecapDataOnly();
      }
      hasUnsavedChanges.value = false;
    } catch (e, st) {
      _logRecapError("fetchInitialData", e, st);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshAfterPermissionForm() async {
    isFetchingData.value = true;
    try {
      await _fetchRecapDataOnly();
    } finally {
      isFetchingData.value = false;
    }
  }

  Future<void> _fetchClasses() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      classrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      allClasses
        ..clear()
        ..addAll(classrooms);
      availableClasses.assignAll(classrooms);
      if (selectedClass.value == null && !isAllClassesMode.value && classrooms.isNotEmpty) {
        selectedClass.value = classrooms.first;
      }
    } catch (e, st) {
      _logRecapError("_fetchClasses", e, st);
    }
  }

  void _refreshAvailableClassesForSession() {
    final session = selectedSession.value;
    if (session == null) {
      availableClasses.assignAll(allClasses);
      return;
    }

    if (session.targetParticipants == 'selected_groups' && session.targetGroupIds != null && session.targetGroupIds!.isNotEmpty) {
      final targeted = allClasses.where((c) => session.targetGroupIds!.contains(c.id)).toList();
      availableClasses.assignAll(targeted.isNotEmpty ? targeted : allClasses);
    } else {
      availableClasses.assignAll(allClasses);
    }

    if (!isAllClassesMode.value) {
      if (selectedClass.value != null && !availableClasses.any((c) => c.id == selectedClass.value?.id)) {
        selectedClass.value = availableClasses.isNotEmpty ? availableClasses.first : null;
      } else if (selectedClass.value == null && availableClasses.isNotEmpty) {
        selectedClass.value = availableClasses.first;
      }
    }
  }

  Future<void> fetchSessions() async {
    try {
      final snap = await dbRefs.customAttendancesRef.get();
      final List<CustomAttendanceSessionModel> list = [];

      for (final doc in snap.docs) {
        final session = CustomAttendanceSessionModel.fromFirestore(doc);
        if (session.isClosed) continue;
        if (session.targetParticipants == 'teacher') continue;
        if (session.canUserOverrideOrRecap(_currentUserId, _currentUserRole)) {
          list.add(session);
        }
      }

      list.sort((a, b) {
        final order = {'recurring': 0, 'date_range': 1, 'single': 2};
        final cmpType = (order[scheduleTypeOf(a)] ?? 3).compareTo(order[scheduleTypeOf(b)] ?? 3);
        if (cmpType != 0) return cmpType;
        return b.date.compareTo(a.date);
      });

      allSessions.assignAll(list);

      if (selectedSession.value == null && filteredSessions.isNotEmpty) {
        selectedSession.value = filteredSessions.first;
        _alignDateWithSession(selectedSession.value!);
      } else if (selectedSession.value != null) {
        final updated = list.firstWhereOrNull(
          (s) => s.id == selectedSession.value!.id,
        );
        if (updated != null) {
          selectedSession.value = updated;
        } else if (filteredSessions.isNotEmpty) {
          selectedSession.value = filteredSessions.first;
          _alignDateWithSession(selectedSession.value!);
        } else {
          selectedSession.value = null;
        }
      }
    } catch (e, st) {
      _logRecapError("fetchSessions", e, st);
    }
  }

  Future<void> setScheduleTypeFilter(String scheduleType) async {
    if (hasUnsavedChanges.value) {
      AppSnackbar.warning(context, AppHelper.translate('save_changes_first'));
      return;
    }
    selectedScheduleType.value = scheduleType;
    final list = filteredSessions;
    if (list.isNotEmpty && (selectedSession.value == null || !list.any((s) => s.id == selectedSession.value?.id))) {
      await changeSession(list.first);
    } else if (list.isEmpty) {
      selectedSession.value = null;
      currentRecap.value = null;
      filteredStudentDetails.clear();
    }
  }

  Future<void> setCategoryFilter(String category) async {
    if (hasUnsavedChanges.value) {
      AppSnackbar.warning(context, AppHelper.translate('save_changes_first'));
      return;
    }
    selectedCategoryFilter.value = category;
    final list = filteredSessions;
    if (list.isNotEmpty && (selectedSession.value == null || !list.any((s) => s.id == selectedSession.value?.id))) {
      await changeSession(list.first);
    } else if (list.isEmpty) {
      selectedSession.value = null;
      currentRecap.value = null;
      filteredStudentDetails.clear();
    }
  }

  Future<void> changeSession(CustomAttendanceSessionModel session) async {
    if (hasUnsavedChanges.value) {
      AppSnackbar.warning(context, AppHelper.translate('save_changes_first'));
      return;
    }
    selectedSession.value = session;
    _alignDateWithSession(session);
    _refreshAvailableClassesForSession();
    activeFilters.clear();
    if (hasClassOrAllSelected) {
      isFetchingData.value = true;
      await _fetchRecapDataOnly();
      isFetchingData.value = false;
    }
  }

  /// Memilih 1 kelas tertentu atau `null` untuk mode **Semua Kelas**
  Future<void> changeClass(ClassroomModel? newClass) async {
    if (hasUnsavedChanges.value) {
      AppSnackbar.warning(context, AppHelper.translate('save_changes_first'));
      return;
    }
    if (newClass == null) {
      isAllClassesMode.value = true;
      selectedClass.value = null;
    } else {
      isAllClassesMode.value = false;
      selectedClass.value = newClass;
    }
    activeFilters.clear();
    isFetchingData.value = true;
    await _fetchRecapDataOnly();
    isFetchingData.value = false;
  }

  Future<void> changeDate(DateTime date) async {
    if (hasUnsavedChanges.value) {
      AppSnackbar.warning(context, AppHelper.translate('save_changes_first'));
      return;
    }
    final s = selectedSession.value;
    if (s != null && isSingleDateSession(s)) {
      final sd = s.date.toDate();
      selectedDate.value = DateTime(sd.year, sd.month, sd.day);
      AppSnackbar.warning(
        context,
        AppHelper.translate(
          'single_date_event_locked_warning',
          args: [DateFormat('dd MMM yyyy').format(selectedDate.value)],
        ),
      );
      return;
    }
    if (s != null && s.isDateRange && s.endDate != null) {
      final start = s.date.toDate();
      final end = s.endDate!.toDate();
      final startOnly = DateTime(start.year, start.month, start.day);
      final endOnly = DateTime(end.year, end.month, end.day);
      final pickedOnly = DateTime(date.year, date.month, date.day);
      if (pickedOnly.isBefore(startOnly) || pickedOnly.isAfter(endOnly)) {
        AppSnackbar.warning(
          context,
          AppHelper.translate(
            'select_date_within_event_range',
            args: [
              DateFormat('dd MMM').format(startOnly),
              DateFormat('dd MMM yyyy').format(endOnly),
            ],
          ),
        );
        return;
      }
    }

    selectedDate.value = date;
    activeFilters.clear();
    isFetchingData.value = true;
    try {
      if (hasClassOrAllSelected && selectedSession.value != null) {
        await _fetchRecapDataOnly();
      }
      hasUnsavedChanges.value = false;
    } finally {
      isFetchingData.value = false;
    }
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

  String _dateKeyDdMmYyyy() => DateFormat('dd-MM-yyyy').format(selectedDate.value);

  String _generateRecapDocIdForClass(String classId) {
    final dateStr = _dateKeyDdMmYyyy();
    final sessionId = selectedSession.value?.id ?? 'unknown';
    return "${dateStr}_${classId}_$sessionId";
  }

  /// Menyimpan daftar kunci Composite Index yang belum dibuat di Firebase Console pada sesi ini.
  /// Saat pertama kali error index terjadi, link pembuatan index (`https://console.firebase.google.com/...`)
  /// tetap dicetak dengan jelas di console log, lalu panggilan berikutnya otomatis memakai fallback cepat
  /// tanpa mengulang request gagal yang membuat sinkronisasi lemot.
  static final Set<String> _missingCompositeIndexKeys = <String>{};

  void _logRecapError(
    String label,
    Object error, [
    StackTrace? stackTrace,
  ]) {
    final errStr = error.toString();
    final urlMatch = RegExp(r'https://console\.firebase\.google\.com[^\s\]]+').firstMatch(errStr);
    debugPrint(
      "================================================================================\n"
      "🔥 [CUSTOM ATTENDANCE RECAP ERROR] -> $label\n"
      "Pesan Error: $errStr\n"
      "${urlMatch != null ? '👉 KLIK LINK INDEX FIRESTORE: ${urlMatch.group(0)}\n' : ''}"
      "================================================================================",
      wrapWidth: 2048,
    );
    // Hanya cetak stackTrace jika bukan error missing index (agar tidak membekukan DDC Flutter Web)
    if (stackTrace != null && urlMatch == null) {
      debugPrintStack(
        label: "StackTrace [$label]",
        stackTrace: stackTrace,
        maxFrames: 8,
      );
    }
  }

  Future<QuerySnapshot> _queryCustomPermissionsByClassAndDateRange(
    CustomAttendanceSessionModel s,
    String classId,
    Timestamp startOfDay,
  ) async {
    final col = s.getPermissionsCollection(dbRefs);
    const idxKey = 'custom_perm_classroom_end_date';
    if (!_missingCompositeIndexKeys.contains(idxKey)) {
      try {
        return await col.where('classroom_id', isEqualTo: classId).where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
      } catch (e, st) {
        _missingCompositeIndexKeys.add(idxKey);
        _logRecapError(
          'Query Custom Permissions (classroom_id + end_date) butuh Composite Index',
          e,
          st,
        );
      }
    }
    return await col.where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
  }

  Future<QuerySnapshot> _queryInstitutionPermissionsByClassAndDateRange(
    String classId,
    Timestamp startOfDay,
  ) async {
    const idxKey = 'inst_perm_classroom_end_date';
    if (!_missingCompositeIndexKeys.contains(idxKey)) {
      try {
        return await dbRefs.studentPermissionRef.where('classroom_id', isEqualTo: classId).where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
      } catch (e, st) {
        _missingCompositeIndexKeys.add(idxKey);
        _logRecapError(
          'Query Student Permissions (classroom_id + end_date) butuh Composite Index',
          e,
          st,
        );
      }
    }
    return await dbRefs.studentPermissionRef.where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
  }

  Future<QuerySnapshot> _queryCustomPermissionsByStudentAndDateRange(
    CustomAttendanceSessionModel s,
    String studentId,
    Timestamp startOfDay,
  ) async {
    final col = s.getPermissionsCollection(dbRefs);
    const idxKey = 'custom_perm_student_end_date';
    if (!_missingCompositeIndexKeys.contains(idxKey)) {
      try {
        return await col.where('student_id', isEqualTo: studentId).where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
      } catch (e, st) {
        _missingCompositeIndexKeys.add(idxKey);
        _logRecapError(
          'Query Custom Permissions per Student (student_id + end_date) butuh Composite Index',
          e,
          st,
        );
      }
    }
    return await col.where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
  }

  Future<QuerySnapshot> _queryInstitutionPermissionsByStudentAndDateRange(
    String studentId,
    Timestamp startOfDay,
  ) async {
    const idxKey = 'inst_perm_student_end_date';
    if (!_missingCompositeIndexKeys.contains(idxKey)) {
      try {
        return await dbRefs.studentPermissionRef.where('student_id', isEqualTo: studentId).where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
      } catch (e, st) {
        _missingCompositeIndexKeys.add(idxKey);
        _logRecapError(
          'Query Student Permissions per Student (student_id + end_date) butuh Composite Index',
          e,
          st,
        );
      }
    }
    return await dbRefs.studentPermissionRef.where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
  }

  Future<QuerySnapshot> _querySubjectAttendanceByDateRange({
    required String runningYear,
    required Timestamp startOfDay,
    required Timestamp endOfDay,
    String? classId,
  }) async {
    final idxKey = classId != null ? 'subj_att_year_class_date' : 'subj_att_year_date';
    if (!_missingCompositeIndexKeys.contains(idxKey)) {
      try {
        Query q = dbRefs.subjectAttendanceRef.where(
          'running_year',
          isEqualTo: runningYear,
        );
        if (classId != null && classId.isNotEmpty) {
          q = q.where('classroom_id', isEqualTo: classId);
        }
        return await q.where('date_time', isGreaterThanOrEqualTo: startOfDay).where('date_time', isLessThan: endOfDay).get();
      } catch (e, st) {
        _missingCompositeIndexKeys.add(idxKey);
        _logRecapError(
          classId != null ? 'Query Subject Attendance (running_year + classroom_id + date_time) butuh Composite Index' : 'Query Subject Attendance (running_year + date_time) butuh Composite Index',
          e,
          st,
        );
      }
    }
    return await dbRefs.subjectAttendanceRef.where('date_time', isGreaterThanOrEqualTo: startOfDay).where('date_time', isLessThan: endOfDay).get();
  }

  DocumentReference? _currentRecapDocRef() {
    final s = selectedSession.value;
    final c = selectedClass.value;
    if (s == null || c == null || c.id == null) return null;
    return _getRecapsCollection(s, _dateKeyDdMmYyyy()).doc(c.id);
  }

  /// Menggabungkan seluruh dokumen rekap kelas menjadi 1 model rekap agregat saat berada di mode Semua Kelas
  CustomAttendanceRecapModel? _buildCombinedAllClassesRecap() {
    final s = selectedSession.value;
    if (s == null || allClassRecapsMap.isEmpty) return null;

    final Map<String, CustomAttendanceStudentDetail> combinedData = {};
    final List<String> allIds = [];
    bool allFinalized = true;

    for (final cls in availableClasses) {
      final r = allClassRecapsMap[cls.id];
      if (r == null) {
        allFinalized = false;
        continue;
      }
      if (!r.isFinalized) allFinalized = false;
      combinedData.addAll(r.attendanceData);
      allIds.addAll(r.listStudentId);
    }

    if (combinedData.isEmpty) return null;

    final counts = _recalculateCounts(combinedData);
    return CustomAttendanceRecapModel(
      id: '${_dateKeyDdMmYyyy()}_ALL_${s.id}',
      sessionId: s.id,
      sessionTitle: s.title,
      category: s.category,
      scheduleType: scheduleTypeOf(s),
      dateKey: _dateKeyDdMmYyyy(),
      classroomId: 'ALL',
      className: AppHelper.translate('all_classes'),
      title: s.title,
      date: Timestamp.fromDate(selectedDate.value),
      attendanceType: 'custom',
      requireCheckOut: s.requireCheckOut,
      isFinalized: allFinalized,
      totalStudents: combinedData.length,
      presentCount: counts.present,
      lateCount: counts.late,
      sickCount: counts.sick,
      permitCount: counts.permit,
      menstruationCount: counts.menstruation,
      dispensationCount: counts.dispensation,
      customPermissionCount: counts.customPerm,
      institutionPermissionCount: counts.instPerm,
      absentCount: counts.absent,
      skippingActivityCount: counts.skippingActivity,
      absentFromSchoolCount: counts.absentFromSchool,
      totalPointsAwarded: counts.totalPoints,
      earlyCount: counts.early,
      lateAndEarlyCount: counts.lateAndEarly,
      attendanceData: combinedData,
      listStudentId: allIds,
      recapLogs: const [],
    );
  }

  Future<void> fetchClassPermissionsAndStudents() async {
    final s = selectedSession.value;
    final c = selectedClass.value;
    if (s == null || (!isAllClassesMode.value && (c == null || c.id == null))) {
      activeCustomPermissions.clear();
      activeInstitutionPermissions.clear();
      classStudentsList.clear();
      return;
    }

    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final attendanceDateOnly = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      );
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);

      if (isAllClassesMode.value) {
        final allowedClassIds = availableClasses.map((cls) => cls.id).whereType<String>().toSet();
        final results = await Future.wait([
          _getOrFetchAllActiveStudents(runningYear),
          s.getPermissionsCollection(dbRefs).where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
          dbRefs.studentPermissionRef.where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
        ]);

        final allActiveStudents = results[0] as List<StudentAdmissionModel>;
        final customPermSnap = results[1] as QuerySnapshot;
        final instPermSnap = results[2] as QuerySnapshot;

        final students =
            allActiveStudents
                .where(
                  (st) => st.userId != null && st.userId!.isNotEmpty && (allowedClassIds.isEmpty || allowedClassIds.contains(st.classroomId)),
                )
                .toList()
              ..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        classStudentsList.assignAll(students);

        final List<CustomAttendancePermissionModel> customPerms = [];
        for (final doc in customPermSnap.docs) {
          final perm = CustomAttendancePermissionModel.fromFirestore(doc);
          if ((allowedClassIds.isEmpty || allowedClassIds.contains(perm.classroomId)) && perm.appliesToDate(attendanceDateOnly)) {
            customPerms.add(perm);
          }
        }
        customPerms.sort((a, b) => a.studentName.compareTo(b.studentName));
        activeCustomPermissions.assignAll(customPerms);

        final List<StudentPermissionModel> instPerms = [];
        for (final doc in instPermSnap.docs) {
          final perm = StudentPermissionModel.fromFirestore(doc);
          if ((allowedClassIds.isEmpty || allowedClassIds.contains(perm.classroomId)) && perm.isFullDay && perm.appliesToDate(attendanceDateOnly)) {
            instPerms.add(perm);
          }
        }
        activeInstitutionPermissions.assignAll(instPerms);
        return;
      }

      final results = await Future.wait([
        _getOrFetchAllActiveStudents(runningYear),
        _queryCustomPermissionsByClassAndDateRange(s, c!.id!, startOfDay),
        _queryInstitutionPermissionsByClassAndDateRange(c.id!, startOfDay),
      ]);

      final allActiveStudents = results[0] as List<StudentAdmissionModel>;
      final customPermSnap = results[1] as QuerySnapshot;
      final instPermSnap = results[2] as QuerySnapshot;

      final students = allActiveStudents.where((st) => st.classroomId == c.id).toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classStudentsList.assignAll(students);

      final List<CustomAttendancePermissionModel> customPerms = [];
      for (final doc in customPermSnap.docs) {
        final perm = CustomAttendancePermissionModel.fromFirestore(doc);
        if (perm.classroomId == c.id && perm.appliesToDate(attendanceDateOnly)) {
          customPerms.add(perm);
        }
      }
      customPerms.sort((a, b) => a.studentName.compareTo(b.studentName));
      activeCustomPermissions.assignAll(customPerms);

      final List<StudentPermissionModel> instPerms = [];
      for (final doc in instPermSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.classroomId == c.id && perm.isFullDay && perm.appliesToDate(attendanceDateOnly)) {
          instPerms.add(perm);
        }
      }
      activeInstitutionPermissions.assignAll(instPerms);
    } catch (e, st) {
      _logRecapError("fetchClassPermissionsAndStudents", e, st);
    }
  }

  CustomAttendancePermissionModel? getCustomPermissionForStudent(
    String studentId,
  ) {
    return activeCustomPermissions.firstWhereOrNull(
      (p) => p.studentId == studentId,
    );
  }

  List<StudentPermissionModel> getInstitutionPermissionsForStudent(
    String studentId,
  ) {
    return activeInstitutionPermissions.where((p) => p.studentId == studentId && p.isFullDay).toList();
  }

  Future<void> _fetchRecapDataOnly() async {
    final s = selectedSession.value;
    if (s == null || !hasClassOrAllSelected) {
      currentRecap.value = null;
      allClassRecapsMap.clear();
      dirtyClassIds.clear();
      filteredStudentDetails.clear();
      activeCustomPermissions.clear();
      activeInstitutionPermissions.clear();
      return;
    }

    if (!s.isActiveOnDate(selectedDate.value)) {
      currentRecap.value = null;
      allClassRecapsMap.clear();
      dirtyClassIds.clear();
      filteredStudentDetails.clear();
      activeCustomPermissions.clear();
      activeInstitutionPermissions.clear();
      return;
    }

    if (isAllClassesMode.value) {
      final dateStr = _dateKeyDdMmYyyy();
      final allowedIds = availableClasses.map((c) => c.id).whereType<String>().toSet();
      await Future.wait([
        fetchClassPermissionsAndStudents(),
        _getRecapsCollection(s, dateStr).get().then((snap) {
          final Map<String, CustomAttendanceRecapModel> map = {};
          for (final doc in snap.docs) {
            if (allowedIds.isEmpty || allowedIds.contains(doc.id)) {
              map[doc.id] = CustomAttendanceRecapModel.fromFirestore(doc);
            }
          }
          allClassRecapsMap.assignAll(map);
          dirtyClassIds.clear();
          currentRecap.value = _buildCombinedAllClassesRecap();
        }),
      ]);
      hasUnsavedChanges.value = false;
      applyFilters();
      return;
    }

    final docRef = _currentRecapDocRef();
    if (docRef == null) return;

    await Future.wait([
      fetchClassPermissionsAndStudents(),
      docRef.get().then((docSnap) {
        if (docSnap.exists) {
          currentRecap.value = CustomAttendanceRecapModel.fromFirestore(docSnap);
        } else {
          currentRecap.value = null;
        }
      }),
    ]);

    hasUnsavedChanges.value = false;
    applyFilters();
  }

  void applyFilters() {
    if (currentRecap.value == null) {
      filteredStudentDetails.clear();
      return;
    }

    final query = searchQuery.value.toLowerCase().trim();

    final results = currentRecap.value!.attendanceData.entries.where((entry) {
      final detail = entry.value;
      if (query.isNotEmpty) {
        final matchName = detail.name.toLowerCase().contains(query);
        final matchClass = detail.className.toLowerCase().contains(query);
        final matchNote = (detail.notes ?? '').toLowerCase().contains(query);
        if (!matchName && !matchClass && !matchNote) return false;
      }
      if (activeFilters.isNotEmpty) {
        final matchesStatus = activeFilters.contains(detail.finalStatus) || (activeFilters.contains('absent') && detail.isAnyAbsent);
        final matchesSkipping = activeFilters.contains('skipping_activity') && detail.isSkippingActivity;
        final matchesAbsentSchool = activeFilters.contains('absent_from_school') && detail.isAbsentFromSchool;
        final matchesMenstruation = activeFilters.contains('menstruation') && detail.isMenstruation;
        final matchesDispensation = activeFilters.contains('dispensation') && detail.isDispensation;
        if (!matchesStatus && !matchesSkipping && !matchesAbsentSchool && !matchesMenstruation && !matchesDispensation) {
          return false;
        }
      }
      return true;
    }).toList();

    results.sort((a, b) {
      if (isAllClassesMode.value) {
        final cmpCls = a.value.className.compareTo(b.value.className);
        if (cmpCls != 0) return cmpCls;
      }
      return a.value.name.compareTo(b.value.name);
    });
    filteredStudentDetails.assignAll(results);
  }

  ({
    int present,
    int late,
    int sick,
    int permit,
    int menstruation,
    int dispensation,
    int customPerm,
    int instPerm,
    int absent,
    int skippingActivity,
    int absentFromSchool,
    double totalPoints,
    int early,
    int lateAndEarly,
  })
  _recalculateCounts(Map<String, CustomAttendanceStudentDetail> dataMap) {
    int present = 0, late = 0, sick = 0, permit = 0, menstruation = 0, dispensation = 0, customPerm = 0, instPerm = 0, absent = 0, skippingActivity = 0, absentFromSchool = 0, early = 0, lateAndEarly = 0;
    double totalPoints = 0.0;

    dataMap.forEach((_, detail) {
      totalPoints += detail.earnedPoints;
      if (detail.isMenstruation) {
        menstruation++;
      }
      if (detail.isDispensation) {
        dispensation++;
      }
      if (detail.hasCustomPermission) {
        customPerm++;
      } else if (detail.hasInstitutionPermission) {
        instPerm++;
      }

      switch (detail.finalStatus) {
        case 'present':
          present++;
          break;
        case 'late':
          late++;
          break;
        case 'sick':
          sick++;
          break;
        case 'permission':
        case 'menstruation':
        case 'dispensation':
          permit++;
          break;
        case 'skipping_activity':
          absent++;
          skippingActivity++;
          break;
        case 'absent_from_school':
          absent++;
          absentFromSchool++;
          break;
        case 'absent':
          absent++;
          if (detail.isAbsentFromSchool) {
            absentFromSchool++;
          } else {
            skippingActivity++;
          }
          break;
        case 'early':
          early++;
          break;
        case 'late_and_early':
          late++;
          early++;
          lateAndEarly++;
          break;
      }
    });
    return (
      present: present,
      late: late,
      sick: sick,
      permit: permit,
      menstruation: menstruation,
      dispensation: dispensation,
      customPerm: customPerm,
      instPerm: instPerm,
      absent: absent,
      skippingActivity: skippingActivity,
      absentFromSchool: absentFromSchool,
      totalPoints: double.parse(totalPoints.toStringAsFixed(2)),
      early: early,
      lateAndEarly: lateAndEarly,
    );
  }

  Future<bool> saveCustomAttendancePermission({
    required String studentId,
    required String studentName,
    String? nisn,
    required String permissionType,
    String? attendanceStatus,
    required String reason,
    required DateTime startDate,
    required DateTime endDate,
    String? existingPermissionId,
    String? classroomIdOverride,
    String? classNameOverride,
  }) async {
    final s = selectedSession.value;
    final resolvedClassId = classroomIdOverride ?? selectedClass.value?.id ?? '';
    final resolvedClassName = classNameOverride ?? selectedClass.value?.name ?? '-';
    if (s == null || resolvedClassId.isEmpty) return false;

    if (!canManageCurrentSession) {
      AppSnackbar.error(
        context,
        AppHelper.translate('not_authorized_officer_modify_recap'),
      );
      return false;
    }

    isSavingPermission.value = true;
    try {
      final startOnly = DateTime(startDate.year, startDate.month, startDate.day);
      final endOnly = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
      );
      if (endOnly.isBefore(startOnly)) {
        AppSnackbar.error(
          context,
          AppHelper.translate('end_date_cannot_be_before_start_date'),
        );
        return false;
      }

      final officerId = _currentUserId ?? 'sys';
      final officerName = _currentUserName;

      final existingPerm = existingPermissionId != null
          ? activeCustomPermissions.firstWhereOrNull(
              (p) => p.id == existingPermissionId,
            )
          : getCustomPermissionForStudent(studentId);

      final permCol = s.getPermissionsCollection(dbRefs);
      final docRef = existingPerm != null ? permCol.doc(existingPerm.id) : permCol.doc();

      final defaultReason = reason.trim().isNotEmpty ? reason.trim() : CustomAttendancePermissionModel.defaultReasonForType(permissionType);

      final normalizedStatus = CustomAttendancePermissionModel.normalizeAttendanceStatus(
        attendanceStatus,
        fallbackReasonCategory: permissionType,
      );

      final permModel = CustomAttendancePermissionModel(
        id: docRef.id,
        sessionId: s.id,
        sessionTitle: s.title,
        category: s.category,
        studentId: studentId,
        studentName: studentName,
        nisn: nisn,
        classroomId: resolvedClassId,
        className: resolvedClassName,
        permissionType: permissionType,
        attendanceStatus: normalizedStatus,
        reason: defaultReason,
        startDate: Timestamp.fromDate(startOnly),
        endDate: Timestamp.fromDate(endOnly),
        issuerId: officerId,
        issuerName: officerName,
        isActive: true,
        createdAt: existingPerm?.createdAt ?? Timestamp.now(),
        updatedAt: Timestamp.now(),
      );

      await docRef.set(permModel.toFirestore(), SetOptions(merge: true));

      await fetchClassPermissionsAndStudents();

      AppSnackbar.success(
        context,
        AppHelper.translate(
          'permission_saved_for_student_name',
          args: [permModel.permissionTypeLabel, studentName],
        ),
      );
      return true;
    } catch (e, st) {
      _logRecapError("saveCustomAttendancePermission", e, st);
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_save_permission')}: $e",
      );
      return false;
    } finally {
      isSavingPermission.value = false;
    }
  }

  Future<void> updateStudentStatus(
    String studentId,
    String newStatus,
    String? notes, {
    required bool isChanged,
    bool isManualOverride = true,
    String? permissionTypeOverride,
    bool saveToCustomPermissionCollection = false,
    int permissionDurationDays = 1,
  }) async {
    if (currentRecap.value == null || (!isChanged && !saveToCustomPermissionCollection)) {
      return;
    }
    if (!canManageCurrentSession) {
      AppSnackbar.error(
        context,
        AppHelper.translate('not_authorized_officer_modify_recap'),
      );
      return;
    }

    try {
      final officerId = _currentUserId ?? 'sys';
      final officerName = _currentUserName;

      // Dukung status eksplisit 'skipping_activity' dan 'absent_from_school'
      final String effectiveFinalStatus = (newStatus == 'menstruation' || newStatus == 'dispensation') ? 'permission' : newStatus;

      final String? effectivePermType = permissionTypeOverride ?? (newStatus == 'menstruation' ? 'menstruation' : (newStatus == 'dispensation' ? 'dispensation' : (effectiveFinalStatus == 'sick' ? 'sick' : (effectiveFinalStatus == 'permission' ? 'permission' : null))));

      final oldDetailInView = currentRecap.value!.attendanceData[studentId];
      if (oldDetailInView == null) return;

      final targetClassId = isAllClassesMode.value ? oldDetailInView.classroomId : (selectedClass.value?.id ?? oldDetailInView.classroomId);
      final targetRecap = isAllClassesMode.value ? allClassRecapsMap[targetClassId] : currentRecap.value;
      if (targetRecap == null) return;

      final currentData = Map<String, CustomAttendanceStudentDetail>.from(
        targetRecap.attendanceData,
      );

      String? savedPermId;
      String? savedPermSource;
      String? savedPermType = effectivePermType;
      Timestamp? savedStartTs;
      Timestamp? savedEndTs;

      if (saveToCustomPermissionCollection && currentData.containsKey(studentId)) {
        final stDetail = currentData[studentId]!;
        final startD = DateTime(
          selectedDate.value.year,
          selectedDate.value.month,
          selectedDate.value.day,
        );
        final endD = startD.add(
          Duration(days: (permissionDurationDays - 1).clamp(0, 30)),
        );
        final permTypeToSave = effectivePermType ?? (effectiveFinalStatus == 'sick' ? 'sick' : 'permission');

        await saveCustomAttendancePermission(
          studentId: studentId,
          studentName: stDetail.name,
          nisn: stDetail.nisn,
          permissionType: permTypeToSave,
          attendanceStatus: effectiveFinalStatus == 'skipping_activity' || effectiveFinalStatus == 'absent_from_school' ? 'absent' : effectiveFinalStatus,
          reason: notes?.trim() ?? '',
          startDate: startD,
          endDate: endD,
          classroomIdOverride: stDetail.classroomId,
          classNameOverride: stDetail.className,
        );
        final createdPerm = getCustomPermissionForStudent(studentId);
        if (createdPerm != null) {
          savedPermId = createdPerm.id;
          savedPermSource = 'custom';
          savedPermType = createdPerm.permissionType;
          savedStartTs = createdPerm.startDate;
          savedEndTs = createdPerm.endDate;
        }
      }

      if (currentData.containsKey(studentId)) {
        final oldDetail = currentData[studentId]!;
        final bool finalOverrideStatus = isChanged ? isManualOverride : oldDetail.isManualOverride;
        final bool hasReasonOrPerm = effectivePermType != null || effectiveFinalStatus == 'permission' || effectiveFinalStatus == 'sick';

        final String? resolvedNotes = (notes != null && notes.trim().isNotEmpty)
            ? notes.trim()
            : (effectivePermType != null
                  ? CustomAttendancePermissionModel.defaultReasonForType(
                      effectivePermType,
                    )
                  : null);

        // Jika petugas memilih 'skipping_activity' atau 'absent_from_school' secara eksplisit,
        // sesuaikan dailyPresenceState agar perhitungan poin & badge konsisten
        String resolvedDailyPresence = oldDetail.dailyPresenceState;
        if (effectiveFinalStatus == 'skipping_activity') {
          resolvedDailyPresence = 'present_in_school';
        } else if (effectiveFinalStatus == 'absent_from_school') {
          resolvedDailyPresence = 'absent_full_day';
        }

        final activeSession = selectedSession.value;
        final ptCalc = (activeSession?.pointConfig ?? const CustomAttendancePointConfig()).calculateCustomPoints(
          finalStatus: effectiveFinalStatus,
          dailyPresenceState: resolvedDailyPresence,
          sessionTitle: activeSession?.title ?? '',
        );

        currentData[studentId] = CustomAttendanceStudentDetail(
          name: oldDetail.name,
          nisn: oldDetail.nisn,
          className: oldDetail.className,
          classroomId: oldDetail.classroomId,
          checkIn: oldDetail.checkIn,
          checkOut: oldDetail.checkOut,
          finalStatus: effectiveFinalStatus,
          dailyPresenceState: resolvedDailyPresence,
          behaviorType: ptCalc.behaviorType,
          earnedPoints: ptCalc.points,
          pointReason: ptCalc.reasonSummary.isEmpty ? null : ptCalc.reasonSummary,
          notes: resolvedNotes,
          permissionId: hasReasonOrPerm ? (savedPermId ?? (isManualOverride ? oldDetail.permissionId : null)) : null,
          permissionSource: hasReasonOrPerm ? (savedPermSource ?? (effectivePermType == 'menstruation' || effectivePermType == 'dispensation' ? 'custom' : (isManualOverride ? (oldDetail.permissionSource ?? 'custom') : null))) : null,
          permissionType: hasReasonOrPerm ? (savedPermType ?? (isManualOverride ? oldDetail.permissionType : null)) : null,
          permissionStartDate: hasReasonOrPerm ? (savedStartTs ?? oldDetail.permissionStartDate) : null,
          permissionEndDate: hasReasonOrPerm ? (savedEndTs ?? oldDetail.permissionEndDate) : null,
          isManualOverride: finalOverrideStatus,
          editedById: finalOverrideStatus ? (isChanged ? officerId : oldDetail.editedById) : null,
          editedByName: finalOverrideStatus ? (isChanged ? officerName : oldDetail.editedByName) : null,
        );
      }

      final counts = _recalculateCounts(currentData);

      final newLog = CustomRecapLog(
        action: 'manual_edit_${currentData[studentId]?.name ?? studentId}',
        userId: officerId,
        userName: officerName,
        timestamp: Timestamp.now(),
      );
      final List<CustomRecapLog> currentLogs = List.from(
        targetRecap.recapLogs,
      )..add(newLog);

      final updatedClassRecap = targetRecap.copyWith(
        attendanceData: currentData,
        presentCount: counts.present,
        lateCount: counts.late,
        sickCount: counts.sick,
        permitCount: counts.permit,
        menstruationCount: counts.menstruation,
        dispensationCount: counts.dispensation,
        customPermissionCount: counts.customPerm,
        institutionPermissionCount: counts.instPerm,
        absentCount: counts.absent,
        skippingActivityCount: counts.skippingActivity,
        absentFromSchoolCount: counts.absentFromSchool,
        totalPointsAwarded: counts.totalPoints,
        earlyCount: counts.early,
        lateAndEarlyCount: counts.lateAndEarly,
        recapLogs: currentLogs,
      );

      if (isAllClassesMode.value) {
        allClassRecapsMap[targetClassId] = updatedClassRecap;
        dirtyClassIds.add(targetClassId);
        currentRecap.value = _buildCombinedAllClassesRecap();
      } else {
        currentRecap.value = updatedClassRecap;
      }

      hasUnsavedChanges.value = true;
      applyFilters();
    } catch (e, st) {
      _logRecapError("updateStudentStatus", e, st);
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_update_status')}: $e",
      );
    }
  }

  Future<Map<String, dynamic>> fetchRawStudentStatus(String studentId) async {
    final s = selectedSession.value;
    if (s == null) return {'status': 'absent', 'note': null};

    final dateStr = _dateKeyDdMmYyyy();
    final attendanceDateOnly = DateTime(
      selectedDate.value.year,
      selectedDate.value.month,
      selectedDate.value.day,
    );

    final startOfDayTs = Timestamp.fromDate(attendanceDateOnly);
    final results = await Future.wait([
      _queryCustomPermissionsByStudentAndDateRange(s, studentId, startOfDayTs),
      _queryInstitutionPermissionsByStudentAndDateRange(
        studentId,
        startOfDayTs,
      ),
    ]);

    final customPermSnap = results[0];
    final instPermSnap = results[1];

    final List<CustomAttendancePermissionModel> activeCustomPerms = [];
    for (var doc in customPermSnap.docs) {
      final cp = CustomAttendancePermissionModel.fromFirestore(doc);
      if (cp.studentId == studentId && cp.appliesToDate(attendanceDateOnly)) {
        activeCustomPerms.add(cp);
      }
    }

    final List<StudentPermissionModel> activeInstFullDayPerms = [];
    for (var doc in instPermSnap.docs) {
      final perm = StudentPermissionModel.fromFirestore(doc);
      if (perm.studentId == studentId && perm.isFullDay && perm.appliesToDate(attendanceDateOnly)) {
        activeInstFullDayPerms.add(perm);
      }
    }

    if (s.enableCustomPermission && activeCustomPerms.isNotEmpty) {
      final customPerm = activeCustomPerms.first;
      return {
        'status': customPerm.attendanceStatus,
        'note': customPerm.reason,
        'permission_id': customPerm.id,
        'permission_source': 'custom',
        'permission_type': customPerm.permissionType,
      };
    }

    if (s.syncInstitutionPermission && activeInstFullDayPerms.isNotEmpty) {
      final globalPerm = activeInstFullDayPerms.first;
      return {
        'status': globalPerm.attendanceStatus,
        'note': globalPerm.reason,
        'permission_id': globalPerm.id,
        'permission_source': 'institution_full_day',
        'permission_type': globalPerm.attendanceStatus,
      };
    }

    String rawStatus = 'absent';
    String? rawNote;
    final recSnap = await s.getRecordsCollection(dbRefs, dateStr).doc(studentId).get();
    if (recSnap.exists) {
      final rec = recSnap.data() as Map<String, dynamic>;
      rawStatus = (rec['status'] ?? rec['check_in_status'] ?? 'present').toString().toLowerCase();
      if (rawStatus == 'excused' || rawStatus == 'menstruation' || rawStatus == 'dispensation') {
        rawStatus = 'permission';
      }
      rawNote = rec['notes']?.toString();
    }
    final oldDetail = currentRecap.value?.attendanceData[studentId];
    if (s.requireCheckOut && oldDetail != null && oldDetail.checkIn.time != null && oldDetail.checkOut.time == null) {
      if (rawStatus != 'sick' && rawStatus != 'permission') {
        if (oldDetail.checkIn.status == 'late' || rawStatus == 'late') {
          rawStatus = 'late_and_early';
        } else {
          rawStatus = 'early';
        }
      }
    }
    if (oldDetail != null && oldDetail.checkIn.time == null && !recSnap.exists && rawStatus != 'sick' && rawStatus != 'permission') {
      rawStatus = oldDetail.dailyPresenceState == 'absent_full_day' ? 'absent_from_school' : 'skipping_activity';
    }

    return {'status': rawStatus, 'note': rawNote};
  }

  /// Menyimpan dokumen rekap per kelas (`classId`) dan:
  /// - menyinkronkan perubahan manual ke `records`
  /// - HANYA menulis/memperbarui poin ke koleksi `student_points` ketika **Finalize** (`syncPointsOnFinalize: true`)
  ///   menggunakan key deterministik `custom_{sessionId}_{dd-MM-yyyy}_{studentId}` dengan `SetOptions(merge: true)`
  ///   sehingga jika petugas melakukan rekap/finalize berulang kali karena perbaikan data, poin **tidak pernah ganda**.
  /// - Jika **Unfinalize** (`removePointsOnUnfinalize: true`), dokumen poin terkait pada tanggal itu dibersihkan.
  /// Menyimpan satu atau banyak dokumen rekap kelas sekaligus dalam gelombang `WriteBatch` terpadu:
  /// - Dokumen induk `daily_records/{dateStr}` hanya ditulis **1 kali** (bukan berulang 30 kali per kelas)
  /// - Seluruh `recaps/{classId}` digabung dalam batch yang sama
  /// - Sinkronisasi `student_points` menggunakan **Delta-Only** (hanya menulis dokumen poin yang berubah
  ///   dan hanya menghapus dokumen poin yang benar-benar ada di Firestore), menghemat >90% biaya write!
  Future<void> _persistMultipleClassRecapsAndSync(
    List<CustomAttendanceRecapModel> recaps, {
    required bool syncPointsOnFinalize,
    bool removePointsOnUnfinalize = false,
    bool deleteRecapDocs = false,
  }) async {
    final s = selectedSession.value;
    if (s == null) return;
    final validRecaps = recaps.where((r) => r.classroomId.isNotEmpty && r.classroomId != 'ALL').toList();
    if (validRecaps.isEmpty) return;

    final dateStr = _dateKeyDdMmYyyy();
    final nowTs = Timestamp.now();
    final recapsCol = _getRecapsCollection(s, dateStr);
    final recordsCol = s.getRecordsCollection(dbRefs, dateStr);

    // Ambil dokumen student_points kegiatan ini pada tanggal ini dalam 1 query ringan
    // agar kita TIDAK melakukan ribuan batch.delete() buta pada siswa yang memiliki 0 poin!
    final Map<String, Map<String, dynamic>> existingPointDocsMap = {};
    if (syncPointsOnFinalize || removePointsOnUnfinalize) {
      try {
        final prefix = 'custom_${s.id}_${dateStr}_';
        final existingPtSnap = await dbRefs.studentPointsRef.where('date_key', isEqualTo: dateStr).get();
        for (final doc in existingPtSnap.docs) {
          if (doc.id.startsWith(prefix)) {
            existingPointDocsMap[doc.id] = doc.data() as Map<String, dynamic>? ?? {};
          }
        }
      } catch (e) {
        debugPrint('Warning fetching existing custom points for delta sync: $e');
      }
    }

    final List<WriteBatch> batches = [FirebaseFirestore.instance.batch()];
    int opsInCurrentBatch = 0;

    WriteBatch activeBatch() {
      if (opsInCurrentBatch >= 400) {
        batches.add(FirebaseFirestore.instance.batch());
        opsInCurrentBatch = 0;
      }
      opsInCurrentBatch++;
      return batches.last;
    }

    // 1. Tulis dokumen metadata daily_records/{dateStr} HANYA 1 KALI untuk seluruh kelas
    if (!deleteRecapDocs) {
      final dateMetaRef = dbRefs.customAttendancesRef.doc(s.id).collection('daily_records').doc(dateStr);
      activeBatch().set(
        dateMetaRef,
        {
          'date_id': dateStr,
          'session_id': s.id,
          'schedule_type': scheduleTypeOf(s),
          'updated_at': nowTs,
        },
        SetOptions(merge: true),
      );
    }

    // 2. Gabungkan seluruh dokumen rekap kelas, manual override, dan delta poin ke dalam batch
    for (final recapModel in validRecaps) {
      final docRef = recapsCol.doc(recapModel.classroomId);
      if (deleteRecapDocs) {
        activeBatch().delete(docRef);
      } else {
        activeBatch().set(
          docRef,
          recapModel.toFirestore(exceptNull: true),
          SetOptions(merge: true),
        );
      }

      for (final entry in recapModel.attendanceData.entries) {
        final studentId = entry.key;
        final detail = entry.value;

        if (!deleteRecapDocs && detail.isManualOverride && detail.permissionSource == null) {
          final recDoc = recordsCol.doc(studentId);
          if (detail.isAnyAbsent) {
            activeBatch().delete(recDoc);
          } else {
            activeBatch().set(
              recDoc,
              {
                'student_name': detail.name,
                'barcode': studentId,
                'check_in_time': detail.checkIn.time ?? nowTs,
                'check_in_status': detail.finalStatus,
                'status': detail.finalStatus,
                if (detail.notes != null) 'notes': detail.notes,
                if (detail.permissionSource != null) 'permission_source': detail.permissionSource,
                if (detail.permissionType != null) 'permission_type': detail.permissionType,
                'scanned_by': detail.editedByName ?? AppHelper.translate('officer'),
              },
              SetOptions(merge: true),
            );
          }
        }

        if (!syncPointsOnFinalize && !removePointsOnUnfinalize) continue;

        final pointDocId = StudentPointModel.buildCustomDocId(
          s.id,
          dateStr,
          studentId,
        );
        final pointDocRef = dbRefs.studentPointsRef.doc(pointDocId);
        final existingPt = existingPointDocsMap[pointDocId];

        if (removePointsOnUnfinalize) {
          if (existingPt != null) {
            activeBatch().delete(pointDocRef);
          }
          continue;
        }

        if (syncPointsOnFinalize && recapModel.isFinalized) {
          final bool shouldSavePoint = detail.earnedPoints > 0 && (detail.isSkippingActivity || detail.isAbsentFromSchool || detail.earnedPoints > 0);

          if (shouldSavePoint) {
            final resolvedDir = detail.behaviorType == 'reward_on_time' ? StudentPointDirection.positive : StudentPointDirection.negative;
            final resolvedSubType = StudentPointSubType.fromString(
              detail.behaviorType,
              legacySourceType: 'custom',
            );

            // Skip write jika dokumen poin sudah ada dengan nilai & status yang persis sama
            if (existingPt != null) {
              final oldPts = (existingPt['points'] as num?)?.toDouble() ?? -1.0;
              final oldSub = existingPt['sub_type']?.toString() ?? '';
              final oldMeta = existingPt['metadata'] as Map?;
              final oldAttSt = oldMeta?['attendance_status']?.toString() ?? '';
              final oldDailySt = oldMeta?['daily_presence_state']?.toString() ?? '';
              if ((oldPts - detail.earnedPoints).abs() < 0.001 && oldSub == resolvedSubType.name && oldAttSt == detail.finalStatus && oldDailySt == detail.dailyPresenceState) {
                continue;
              }
            }

            final ptModel = StudentPointModel(
              id: pointDocId,
              studentId: studentId,
              studentName: detail.name,
              nisn: detail.nisn,
              classroomId: detail.classroomId,
              className: detail.className,
              direction: resolvedDir,
              type: StudentPointType.attendance,
              subType: resolvedSubType,
              referenceId: s.id,
              title: s.title,
              reason: detail.pointReason ?? detail.notes ?? '',
              points: detail.earnedPoints,
              date: recapModel.date,
              dateKey: dateStr,
              metadata: {
                'category': s.category,
                'attendance_status': detail.finalStatus,
                'daily_presence_state': detail.dailyPresenceState,
                'locked_by_key': pointDocId,
              },
              recordedById: _currentUserId,
              recordedByName: _currentUserName,
              updatedAt: nowTs,
            );
            activeBatch().set(
              pointDocRef,
              ptModel.toFirestore(exceptNull: true),
              SetOptions(merge: true),
            );
          } else if (existingPt != null) {
            // HANYA hapus jika dokumen poin memang sebelumnya ada di Firestore!
            activeBatch().delete(pointDocRef);
          }
        }
      }
    }

    if (batches.length > 1 || opsInCurrentBatch > 0) {
      await Future.wait(batches.map((b) => b.commit()));
    }
  }

  Future<void> _persistSingleClassRecapAndSync(
    CustomAttendanceRecapModel recapModel, {
    required bool syncPointsOnFinalize,
    bool removePointsOnUnfinalize = false,
  }) async {
    await _persistMultipleClassRecapsAndSync(
      [recapModel],
      syncPointsOnFinalize: syncPointsOnFinalize,
      removePointsOnUnfinalize: removePointsOnUnfinalize,
    );
  }

  Future<void> saveLocalChanges() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      if (isAllClassesMode.value) {
        final targetIds = dirtyClassIds.isNotEmpty ? dirtyClassIds.toList() : allClassRecapsMap.keys.toList();
        final recapsToSave = targetIds.map((id) => allClassRecapsMap[id]).whereType<CustomAttendanceRecapModel>().toList();
        final anyFinalized = recapsToSave.any((r) => r.isFinalized);
        await _persistMultipleClassRecapsAndSync(
          recapsToSave,
          syncPointsOnFinalize: anyFinalized,
        );
        dirtyClassIds.clear();
      } else {
        await _persistMultipleClassRecapsAndSync(
          [currentRecap.value!],
          syncPointsOnFinalize: currentRecap.value!.isFinalized,
        );
      }
      hasUnsavedChanges.value = false;
      AppSnackbar.success(
        context,
        AppHelper.translate('changes_saved_successfully'),
      );
    } catch (e, st) {
      _logRecapError("saveLocalChanges", e, st);
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_save_changes')}: $e",
      );
    } finally {
      isProcessingRecap.value = false;
    }
  }

  Future<void> unfinalizeRecap() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      if (isAllClassesMode.value) {
        final keys = allClassRecapsMap.keys.toList();
        final List<CustomAttendanceRecapModel> updatedList = [];
        for (final clsId in keys) {
          final updated = allClassRecapsMap[clsId]!.copyWith(isFinalized: false);
          allClassRecapsMap[clsId] = updated;
          updatedList.add(updated);
        }
        await _persistMultipleClassRecapsAndSync(
          updatedList,
          syncPointsOnFinalize: false,
          removePointsOnUnfinalize: true,
        );
        currentRecap.value = _buildCombinedAllClassesRecap();
      } else {
        final updatedRecap = currentRecap.value!.copyWith(isFinalized: false);
        await _persistMultipleClassRecapsAndSync(
          [updatedRecap],
          syncPointsOnFinalize: false,
          removePointsOnUnfinalize: true,
        );
        currentRecap.value = updatedRecap;
      }
      AppSnackbar.success(
        context,
        AppHelper.translate('finalization_canceled'),
      );
    } catch (e, st) {
      _logRecapError("unfinalizeRecap", e, st);
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_cancel_finalization')}: $e",
      );
    } finally {
      isProcessingRecap.value = false;
    }
  }

  Future<void> finalizeRecap() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      if (isAllClassesMode.value) {
        final keys = allClassRecapsMap.keys.toList();
        final List<CustomAttendanceRecapModel> updatedList = [];
        for (final clsId in keys) {
          final updated = allClassRecapsMap[clsId]!.copyWith(isFinalized: true);
          allClassRecapsMap[clsId] = updated;
          updatedList.add(updated);
        }
        await _persistMultipleClassRecapsAndSync(
          updatedList,
          syncPointsOnFinalize: true,
        );
        dirtyClassIds.clear();
        currentRecap.value = _buildCombinedAllClassesRecap();
      } else {
        final updatedRecap = currentRecap.value!.copyWith(isFinalized: true);
        await _persistMultipleClassRecapsAndSync(
          [updatedRecap],
          syncPointsOnFinalize: true,
        );
        currentRecap.value = updatedRecap;
      }
      hasUnsavedChanges.value = false;
      AppSnackbar.success(
        context,
        AppHelper.translate('attendance_data_finalized_and_points_synced'),
      );
    } catch (e, st) {
      _logRecapError("finalizeRecap", e, st);
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_finalize_recap')}: $e",
      );
    } finally {
      isProcessingRecap.value = false;
    }
  }

  /// Merekap & memfinalisasi **Semua Kelas Sekaligus** (atau menarik draft semua kelas)
  /// secara super cepat & hemat biaya Firestore:
  /// - Memakai cache memori `_getOrFetchAllActiveStudents` (0 read berulang untuk 1.000+ siswa)
  /// - Menyimpan seluruh dokumen rekap kelas & poin perubahan dalam **1 gelombang `WriteBatch` terpadu**
  /// - Langsung memperbarui `classStudentsList`, `activeCustomPermissions`, dan `activeInstitutionPermissions`
  ///   dari snapshot yang sudah diambil (tanpa memanggil ulang `fetchClassPermissionsAndStudents()`)
  Future<void> compileAndSaveAllClassesRecap({
    required bool isFinal,
    required bool isHardSync,
  }) async {
    final targetSession = selectedSession.value;
    if (targetSession == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('select_event_session_first'),
      );
      return;
    }
    if (!canManageCurrentSession) {
      AppSnackbar.error(
        context,
        AppHelper.translate('not_authorized_officer_sync_recap'),
      );
      return;
    }

    isProcessingRecap.value = true;
    try {
      final dateStr = _dateKeyDdMmYyyy();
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

      // Ambil seluruh data sekolah untuk tanggal ini dalam 1 gelombang paralel (hemat read & cepat)
      final parallelQueries = await Future.wait([
        _getOrFetchAllActiveStudents(runningYear, forceRefresh: isHardSync),
        dbRefs.studentPermissionRef.where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
        targetSession.getRecordsCollection(dbRefs, dateStr).get(),
        targetSession.getPermissionsCollection(dbRefs).where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
        dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).get(),
        _querySubjectAttendanceByDateRange(
          runningYear: runningYear,
          startOfDay: startOfDay,
          endOfDay: endOfDay,
        ),
        _getRecapsCollection(targetSession, dateStr).get(),
      ]);

      final allActiveStudents = parallelQueries[0] as List<StudentAdmissionModel>;
      final permissionSnap = parallelQueries[1] as QuerySnapshot;
      final recordsSnap = parallelQueries[2] as QuerySnapshot;
      final customPermSnap = parallelQueries[3] as QuerySnapshot;
      final dailyGateSnap = parallelQueries[4] as QuerySnapshot;
      final subjectAttSnap = parallelQueries[5] as QuerySnapshot;
      final existingRecapsSnap = parallelQueries[6] as QuerySnapshot;

      final Set<String> studentsPresentInSchool = {};
      final Set<String> studentsExcusedFullDayInSchool = {};

      for (final doc in dailyGateSnap.docs) {
        final d = doc.data() as Map<String, dynamic>? ?? {};
        final st = (d['status'] ?? d['check_in_status'] ?? '').toString().toLowerCase();
        if (d['check_in_time'] != null || st == 'present' || st == 'late' || st == 'early' || st == 'late_and_early') {
          studentsPresentInSchool.add(doc.id);
        } else if (st == 'permission' || st == 'sick') {
          studentsExcusedFullDayInSchool.add(doc.id);
        }
      }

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

      final bool hasAnyDailySchoolData = dailyGateSnap.docs.isNotEmpty || subjectAttSnap.docs.isNotEmpty;

      final Map<String, CustomAttendanceRecapModel> existingRecapsByClass = {
        for (final doc in existingRecapsSnap.docs) doc.id: CustomAttendanceRecapModel.fromFirestore(doc),
      };

      final allowedClassIds = availableClasses.map((cls) => cls.id).whereType<String>().toSet();

      final Map<String, List<StudentPermissionModel>> activeInstPermsByStudent = {};
      final List<StudentPermissionModel> allFilteredInstPerms = [];
      for (final doc in permissionSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.isFullDay && perm.appliesToDate(attendanceDateOnly)) {
          activeInstPermsByStudent.putIfAbsent(perm.studentId, () => []).add(perm);
          if (allowedClassIds.isEmpty || allowedClassIds.contains(perm.classroomId)) {
            allFilteredInstPerms.add(perm);
          }
        }
      }

      final Map<String, List<CustomAttendancePermissionModel>> activeCustomPermsByStudent = {};
      final List<CustomAttendancePermissionModel> allFilteredCustomPerms = [];
      for (final doc in customPermSnap.docs) {
        final cPerm = CustomAttendancePermissionModel.fromFirestore(doc);
        if (cPerm.isActive && cPerm.appliesToDate(attendanceDateOnly)) {
          activeCustomPermsByStudent.putIfAbsent(cPerm.studentId, () => []).add(cPerm);
          if (allowedClassIds.isEmpty || allowedClassIds.contains(cPerm.classroomId)) {
            allFilteredCustomPerms.add(cPerm);
          }
        }
      }
      allFilteredCustomPerms.sort(
        (a, b) => a.studentName.compareTo(b.studentName),
      );

      final recordsMap = {
        for (final d in recordsSnap.docs) d.id: d.data() as Map<String, dynamic>,
      };

      // Grupkan siswa per kelas terlebih dahulu dalam O(N)
      final Map<String, List<StudentAdmissionModel>> studentsByClassId = {};
      final List<StudentAdmissionModel> allFilteredStudents = [];
      for (final st in allActiveStudents) {
        final cid = st.classroomId ?? '';
        if (cid.isNotEmpty) {
          studentsByClassId.putIfAbsent(cid, () => []).add(st);
          if (allowedClassIds.isEmpty || allowedClassIds.contains(cid)) {
            allFilteredStudents.add(st);
          }
        }
      }
      allFilteredStudents.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

      final Map<String, CustomAttendanceRecapModel> compiledRecapsByClass = {};

      for (final targetClass in availableClasses) {
        final clsId = targetClass.id;
        if (clsId == null || clsId.isEmpty) continue;

        final classStudents = List<StudentAdmissionModel>.from(
          studentsByClassId[clsId] ?? const [],
        )..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        if (classStudents.isEmpty) continue;

        final existingClassRecap = allClassRecapsMap[clsId] ?? existingRecapsByClass[clsId];
        final compiledModel = _buildCompiledClassRecapModel(
          targetSession: targetSession,
          targetClass: targetClass,
          classStudents: classStudents,
          recordsMap: recordsMap,
          activeCustomPermsByStudent: activeCustomPermsByStudent,
          activeInstPermsByStudent: activeInstPermsByStudent,
          studentsPresentInSchool: studentsPresentInSchool,
          studentsExcusedFullDayInSchool: studentsExcusedFullDayInSchool,
          hasAnyDailySchoolData: hasAnyDailySchoolData,
          existingRecap: existingClassRecap,
          isFinal: isFinal,
          isHardSync: isHardSync,
        );

        compiledRecapsByClass[clsId] = compiledModel;
      }

      allClassRecapsMap.assignAll(compiledRecapsByClass);

      if (isAllClassesMode.value) {
        currentRecap.value = _buildCombinedAllClassesRecap();
        classStudentsList.assignAll(allFilteredStudents);
        activeCustomPermissions.assignAll(allFilteredCustomPerms);
        activeInstitutionPermissions.assignAll(allFilteredInstPerms);
      } else if (selectedClass.value?.id != null) {
        final selCid = selectedClass.value!.id!;
        currentRecap.value = compiledRecapsByClass[selCid];
        classStudentsList.assignAll(studentsByClassId[selCid] ?? const []);
        activeCustomPermissions.assignAll(
          allFilteredCustomPerms.where((p) => p.classroomId == selCid).toList(),
        );
        activeInstitutionPermissions.assignAll(
          allFilteredInstPerms.where((p) => p.classroomId == selCid).toList(),
        );
      }

      if (isFinal) {
        dirtyClassIds.clear();
        final recapsList = compiledRecapsByClass.values.toList();
        await _persistMultipleClassRecapsAndSync(
          recapsList,
          syncPointsOnFinalize: true,
        );
        hasUnsavedChanges.value = false;
      } else {
        // Soft Sync / Hard Sync (Draft): langsung terapkan ke memori secara instan
        // tanpa menunggu upload batch 30 kelas ke Firestore!
        dirtyClassIds.assignAll(compiledRecapsByClass.keys);
        hasUnsavedChanges.value = true;
      }
      applyFilters();

      AppSnackbar.success(
        context,
        isFinal
            ? AppHelper.translate(
                'all_classes_finalized_and_points_synced',
                args: [compiledRecapsByClass.length.toString()],
              )
            : AppHelper.translate(
                'all_classes_synced_successfully',
                args: [compiledRecapsByClass.length.toString()],
              ),
      );
    } catch (e, st) {
      _logRecapError("compileAndSaveAllClassesRecap", e, st);
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_sync')}: $e",
      );
    } finally {
      isProcessingRecap.value = false;
    }
  }

  CustomAttendanceRecapModel _buildCompiledClassRecapModel({
    required CustomAttendanceSessionModel targetSession,
    required ClassroomModel targetClass,
    required List<StudentAdmissionModel> classStudents,
    required Map<String, Map<String, dynamic>> recordsMap,
    required Map<String, List<CustomAttendancePermissionModel>> activeCustomPermsByStudent,
    required Map<String, List<StudentPermissionModel>> activeInstPermsByStudent,
    required Set<String> studentsPresentInSchool,
    required Set<String> studentsExcusedFullDayInSchool,
    required bool hasAnyDailySchoolData,
    required CustomAttendanceRecapModel? existingRecap,
    required bool isFinal,
    required bool isHardSync,
  }) {
    final clsId = targetClass.id ?? '';
    final docId = _generateRecapDocIdForClass(clsId);
    final dateStr = _dateKeyDdMmYyyy();

    final Map<String, CustomAttendanceStudentDetail> compiledData = {};
    if (existingRecap != null) {
      compiledData.addAll(existingRecap.attendanceData);
    }

    for (final student in classStudents) {
      final studentUid = student.userId!;
      final rec = recordsMap[studentUid];
      final existingDetail = compiledData[studentUid];

      Timestamp? inTime, outTime;
      String inStatus = 'none', outStatus = 'none';

      if (rec != null) {
        inTime = rec['check_in_time'];
        outTime = rec['check_out_time'];
        inStatus = rec['check_in_status'] ?? 'none';
        outStatus = rec['check_out_status'] ?? 'none';
      }

      String computedFinalStatus = rec != null ? ((rec['status'] ?? rec['check_in_status'] ?? 'present').toString().toLowerCase()) : 'absent';
      if (computedFinalStatus == 'excused' || computedFinalStatus == 'menstruation' || computedFinalStatus == 'dispensation') {
        computedFinalStatus = 'permission';
      }
      String? computedNotes = rec != null ? (rec['notes'] as String? ?? existingDetail?.notes) : existingDetail?.notes;

      if (targetSession.requireCheckOut) {
        if (inTime != null && outTime == null) {
          if (computedFinalStatus != 'sick' && computedFinalStatus != 'permission') {
            if (inStatus == 'late' || computedFinalStatus == 'late') {
              computedFinalStatus = 'late_and_early';
            } else {
              computedFinalStatus = 'early';
            }
          }
        }
      }
      if (inTime == null && rec == null && computedFinalStatus != 'sick' && computedFinalStatus != 'permission') {
        computedFinalStatus = 'absent';
      }

      String finalStatusToSave = computedFinalStatus;
      String? finalNotesToSave = computedNotes;
      String? permIdToSave;
      String? permSourceToSave;
      String? permTypeToSave;
      Timestamp? permStartToSave;
      Timestamp? permEndToSave;
      bool isManual = false;
      String? editedById;
      String? editedByName;

      final List<CustomAttendancePermissionModel> studentCustomPerms = activeCustomPermsByStudent[studentUid] ?? const [];
      final CustomAttendancePermissionModel? activeCustomPerm = targetSession.enableCustomPermission ? studentCustomPerms.firstOrNull : null;

      final List<StudentPermissionModel> studentInstFullDayPerms = activeInstPermsByStudent[studentUid] ?? const [];
      final StudentPermissionModel? activeFullDayPerm = targetSession.syncInstitutionPermission ? studentInstFullDayPerms.firstOrNull : null;

      if (activeCustomPerm != null) {
        finalStatusToSave = activeCustomPerm.attendanceStatus;
        finalNotesToSave = activeCustomPerm.reason;
        permIdToSave = activeCustomPerm.id;
        permSourceToSave = 'custom';
        permTypeToSave = activeCustomPerm.permissionType;
        permStartToSave = activeCustomPerm.startDate;
        permEndToSave = activeCustomPerm.endDate;
        isManual = true;
        editedById = activeCustomPerm.issuerId;
        editedByName = activeCustomPerm.issuerName;
      } else if (activeFullDayPerm != null) {
        finalStatusToSave = activeFullDayPerm.attendanceStatus;
        finalNotesToSave = activeFullDayPerm.reason;
        permIdToSave = activeFullDayPerm.id;
        permSourceToSave = 'institution_full_day';
        permTypeToSave = activeFullDayPerm.attendanceStatus;
        permStartToSave = activeFullDayPerm.startDate;
        permEndToSave = activeFullDayPerm.endDate;
        isManual = true;
        editedById = activeFullDayPerm.issuerId;
        editedByName = activeFullDayPerm.issuerName;
      }

      if (!isManual && !isHardSync && existingDetail != null && existingDetail.isManualOverride) {
        finalStatusToSave = existingDetail.finalStatus;
        finalNotesToSave = existingDetail.notes;
        permIdToSave = existingDetail.permissionId;
        permSourceToSave = existingDetail.permissionSource;
        permTypeToSave = existingDetail.permissionType;
        permStartToSave = existingDetail.permissionStartDate;
        permEndToSave = existingDetail.permissionEndDate;
        isManual = true;
        editedById = existingDetail.editedById;
        editedByName = existingDetail.editedByName;
      }

      String resolvedDailyPresenceState = 'present_in_school';
      if (finalStatusToSave == 'skipping_activity') {
        resolvedDailyPresenceState = 'present_in_school';
      } else if (finalStatusToSave == 'absent_from_school') {
        resolvedDailyPresenceState = 'absent_full_day';
      } else if (activeFullDayPerm != null || studentsExcusedFullDayInSchool.contains(studentUid)) {
        resolvedDailyPresenceState = 'excused_full_day';
      } else if (inTime != null || studentsPresentInSchool.contains(studentUid)) {
        resolvedDailyPresenceState = 'present_in_school';
      } else if (hasAnyDailySchoolData) {
        resolvedDailyPresenceState = 'absent_full_day';
      }

      // Berikan status spesifik 'skipping_activity' atau 'absent_from_school' ketika siswa tidak hadir di acara
      if (finalStatusToSave == 'absent') {
        finalStatusToSave = resolvedDailyPresenceState == 'absent_full_day' ? 'absent_from_school' : 'skipping_activity';
      }

      final ptCalc = targetSession.pointConfig.calculateCustomPoints(
        finalStatus: finalStatusToSave,
        dailyPresenceState: resolvedDailyPresenceState,
        sessionTitle: targetSession.title,
      );

      compiledData[studentUid] = CustomAttendanceStudentDetail(
        name: student.name ?? existingDetail?.name ?? AppHelper.translate('unknown'),
        nisn: existingDetail?.nisn,
        className: targetClass.name ?? existingDetail?.className ?? '-',
        classroomId: clsId,
        checkIn: CustomCheckProcessDetail(
          time: inTime ?? existingDetail?.checkIn.time,
          status: inStatus != 'none' ? inStatus : (existingDetail?.checkIn.status ?? 'none'),
        ),
        checkOut: CustomCheckProcessDetail(
          time: outTime ?? existingDetail?.checkOut.time,
          status: outStatus != 'none' ? outStatus : (existingDetail?.checkOut.status ?? 'none'),
        ),
        finalStatus: finalStatusToSave,
        dailyPresenceState: resolvedDailyPresenceState,
        behaviorType: ptCalc.behaviorType,
        earnedPoints: ptCalc.points,
        pointReason: ptCalc.reasonSummary.isEmpty ? null : ptCalc.reasonSummary,
        notes: finalNotesToSave,
        permissionId: permIdToSave,
        permissionSource: permSourceToSave,
        permissionType: permTypeToSave,
        permissionStartDate: permStartToSave,
        permissionEndDate: permEndToSave,
        isManualOverride: isManual,
        editedById: isManual ? editedById : null,
        editedByName: isManual ? editedByName : null,
      );
    }

    final counts = _recalculateCounts(compiledData);
    final officerId = _currentUserId ?? 'sys';
    final officerName = _currentUserName;

    return CustomAttendanceRecapModel(
      id: docId,
      sessionId: targetSession.id,
      sessionTitle: targetSession.title,
      category: targetSession.category,
      scheduleType: scheduleTypeOf(targetSession),
      dateKey: dateStr,
      classroomId: clsId,
      className: targetClass.name ?? AppHelper.translate('unknown'),
      title: targetSession.title,
      date: Timestamp.fromDate(selectedDate.value),
      attendanceType: 'custom',
      requireCheckOut: targetSession.requireCheckOut,
      isFinalized: isFinal || (existingRecap?.isFinalized ?? false),
      totalStudents: classStudents.length,
      presentCount: counts.present,
      lateCount: counts.late,
      sickCount: counts.sick,
      permitCount: counts.permit,
      menstruationCount: counts.menstruation,
      dispensationCount: counts.dispensation,
      customPermissionCount: counts.customPerm,
      institutionPermissionCount: counts.instPerm,
      absentCount: counts.absent,
      skippingActivityCount: counts.skippingActivity,
      absentFromSchoolCount: counts.absentFromSchool,
      totalPointsAwarded: counts.totalPoints,
      earlyCount: counts.early,
      lateAndEarlyCount: counts.lateAndEarly,
      attendanceData: compiledData,
      listStudentId: classStudents.map((s) => s.userId!).toList(),
      recapLogs: [
        CustomRecapLog(
          action: isFinal ? 'final_recap' : 'sync_${isHardSync ? 'hard' : 'soft'}',
          userId: officerId,
          userName: officerName,
          timestamp: Timestamp.now(),
        ),
        if (existingRecap?.recapLogs != null) ...existingRecap!.recapLogs,
      ],
    );
  }

  Future<void> compileAndSaveRecap({
    required bool isFinal,
    required bool isHardSync,
  }) async {
    if (isAllClassesMode.value) {
      await compileAndSaveAllClassesRecap(
        isFinal: isFinal,
        isHardSync: isHardSync,
      );
      return;
    }

    final targetSession = selectedSession.value;
    final targetClass = selectedClass.value;

    if (targetSession == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('select_event_session_first'),
      );
      return;
    }
    if (targetClass == null) {
      AppSnackbar.error(context, AppHelper.translate('select_class_first'));
      return;
    }
    if (!canManageCurrentSession) {
      AppSnackbar.error(
        context,
        AppHelper.translate('not_authorized_officer_sync_recap'),
      );
      return;
    }

    isProcessingRecap.value = true;
    try {
      final dateStr = _dateKeyDdMmYyyy();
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
      final dailyRecapDocId = "${dateStr}_${targetClass.id}";

      final parallelQueries = await Future.wait([
        _getOrFetchAllActiveStudents(runningYear, forceRefresh: isHardSync),
        _queryInstitutionPermissionsByClassAndDateRange(
          targetClass.id!,
          startOfDay,
        ),
        targetSession.getRecordsCollection(dbRefs, dateStr).get(),
        _queryCustomPermissionsByClassAndDateRange(
          targetSession,
          targetClass.id!,
          startOfDay,
        ),
        dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).get(),
        dbRefs.institutionAttendanceRecapRef.doc(dailyRecapDocId).get(),
        _querySubjectAttendanceByDateRange(
          runningYear: runningYear,
          startOfDay: startOfDay,
          endOfDay: endOfDay,
          classId: targetClass.id,
        ),
      ]);

      final allActiveStudents = parallelQueries[0] as List<StudentAdmissionModel>;
      final permissionSnap = parallelQueries[1] as QuerySnapshot;
      final recordsSnap = parallelQueries[2] as QuerySnapshot;
      final customPermSnap = parallelQueries[3] as QuerySnapshot;
      final dailyGateSnap = parallelQueries[4] as QuerySnapshot;
      final dailyRecapSnap = parallelQueries[5] as DocumentSnapshot;
      final subjectAttSnap = parallelQueries[6] as QuerySnapshot;

      final Set<String> studentsPresentInSchool = {};
      final Set<String> studentsExcusedFullDayInSchool = {};

      for (final doc in dailyGateSnap.docs) {
        final d = doc.data() as Map<String, dynamic>? ?? {};
        final st = (d['status'] ?? d['check_in_status'] ?? '').toString().toLowerCase();
        if (d['check_in_time'] != null || st == 'present' || st == 'late' || st == 'early' || st == 'late_and_early') {
          studentsPresentInSchool.add(doc.id);
        } else if (st == 'permission' || st == 'sick') {
          studentsExcusedFullDayInSchool.add(doc.id);
        }
      }

      if (dailyRecapSnap.exists) {
        final rData = dailyRecapSnap.data() as Map<String, dynamic>? ?? {};
        if (rData['attendance_data'] is Map) {
          (rData['attendance_data'] as Map).forEach((k, v) {
            final uid = k.toString();
            if (v is Map) {
              final fSt = (v['final_status'] ?? '').toString().toLowerCase();
              if (fSt == 'present' || fSt == 'late' || fSt == 'early' || fSt == 'late_and_early') {
                studentsPresentInSchool.add(uid);
              } else if (fSt == 'permission' || fSt == 'sick') {
                studentsExcusedFullDayInSchool.add(uid);
              }
              if (v['slots'] is Map) {
                (v['slots'] as Map).forEach((_, sv) {
                  if (sv is Map) {
                    final slSt = (sv['status'] ?? '').toString().toLowerCase();
                    if (slSt == 'present' || slSt == 'late') {
                      studentsPresentInSchool.add(uid);
                    }
                  }
                });
              }
            }
          });
        }
      }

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

      final bool hasAnyDailySchoolData = dailyGateSnap.docs.isNotEmpty || dailyRecapSnap.exists || subjectAttSnap.docs.isNotEmpty;

      final classStudents = allActiveStudents.where((s) => s.classroomId == targetClass.id).toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classStudentsList.assignAll(classStudents);

      final Map<String, List<StudentPermissionModel>> activeInstPermsByStudent = {};
      final List<StudentPermissionModel> allActiveInstPerms = [];
      for (var doc in permissionSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.classroomId == targetClass.id && perm.isFullDay && perm.appliesToDate(attendanceDateOnly)) {
          activeInstPermsByStudent.putIfAbsent(perm.studentId, () => []).add(perm);
          allActiveInstPerms.add(perm);
        }
      }
      activeInstitutionPermissions.assignAll(allActiveInstPerms);

      final Map<String, List<CustomAttendancePermissionModel>> activeCustomPermsByStudent = {};
      final List<CustomAttendancePermissionModel> allActiveCustomPerms = [];
      for (var doc in customPermSnap.docs) {
        final cPerm = CustomAttendancePermissionModel.fromFirestore(doc);
        if (cPerm.classroomId == targetClass.id && cPerm.appliesToDate(attendanceDateOnly)) {
          activeCustomPermsByStudent.putIfAbsent(cPerm.studentId, () => []).add(cPerm);
          allActiveCustomPerms.add(cPerm);
        }
      }
      allActiveCustomPerms.sort(
        (a, b) => a.studentName.compareTo(b.studentName),
      );
      activeCustomPermissions.assignAll(allActiveCustomPerms);

      final recordsMap = {
        for (var d in recordsSnap.docs) d.id: d.data() as Map<String, dynamic>,
      };

      final recapModel = _buildCompiledClassRecapModel(
        targetSession: targetSession,
        targetClass: targetClass,
        classStudents: classStudents,
        recordsMap: recordsMap,
        activeCustomPermsByStudent: activeCustomPermsByStudent,
        activeInstPermsByStudent: activeInstPermsByStudent,
        studentsPresentInSchool: studentsPresentInSchool,
        studentsExcusedFullDayInSchool: studentsExcusedFullDayInSchool,
        hasAnyDailySchoolData: hasAnyDailySchoolData,
        existingRecap: currentRecap.value,
        isFinal: isFinal,
        isHardSync: isHardSync,
      );

      currentRecap.value = recapModel;
      if (isFinal) {
        await _persistSingleClassRecapAndSync(
          recapModel,
          syncPointsOnFinalize: true,
        );
        hasUnsavedChanges.value = false;
      } else {
        hasUnsavedChanges.value = true;
      }
      applyFilters();

      final String message = isFinal
          ? AppHelper.translate('attendance_data_finalized_and_points_synced')
          : (isHardSync
                ? AppHelper.translate(
                    'hard_sync_applied_to_draft',
                    args: [targetSession.title, targetClass.name ?? '-'],
                  )
                : AppHelper.translate(
                    'soft_sync_applied_to_draft',
                    args: [targetSession.title, targetClass.name ?? '-'],
                  ));
      AppSnackbar.success(context, message);
    } catch (e, st) {
      _logRecapError("compileAndSaveRecap", e, st);
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_sync')}: $e",
      );
    } finally {
      isProcessingRecap.value = false;
    }
  }

  Future<void> deleteRecap() async {
    if (currentRecap.value == null) return;
    final s = selectedSession.value;
    if (s == null) return;

    isProcessingRecap.value = true;
    try {
      final dateStr = _dateKeyDdMmYyyy();
      if (isAllClassesMode.value) {
        await _persistMultipleClassRecapsAndSync(
          allClassRecapsMap.values.toList(),
          syncPointsOnFinalize: false,
          removePointsOnUnfinalize: true,
          deleteRecapDocs: true,
        );
        allClassRecapsMap.clear();
        dirtyClassIds.clear();
      } else {
        await _persistMultipleClassRecapsAndSync(
          [currentRecap.value!],
          syncPointsOnFinalize: false,
          removePointsOnUnfinalize: true,
          deleteRecapDocs: true,
        );
      }
      currentRecap.value = null;
      filteredStudentDetails.clear();
      hasUnsavedChanges.value = false;
      AppSnackbar.success(context, AppHelper.translate('recap_data_deleted'));
    } catch (e, st) {
      _logRecapError("deleteRecap", e, st);
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_delete_data')}: $e",
      );
    } finally {
      isProcessingRecap.value = false;
    }
  }
}
