import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_permission_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Controller khusus untuk Rekapitulasi Kehadiran Kegiatan (Custom Attendance Recap),
/// mendukung:
/// - Pengelompokan & filter tipe jadwal:
///   1. `recurring` (Jadwal Rutin Mingguan, misal Sholat Dzuhur setiap hari)
///   2. `single` (Satu Tanggal / Single Date)
///   3. `date_range` (Rentang Tanggal / Date Range)
/// - **Perizinan Khusus Kegiatan (`CustomAttendancePermissionModel`)** di subcollection
///   `school/{schoolId}/custom_attendances/{sessionId}/permissions`:
///   Mendukung pencatatan oleh Petugas Absen (`assignedOfficerIds`), Admin, maupun Principal untuk
///   **Izin Haid / Halangan Ibadah (`menstruation`)**, **Izin Kegiatan (`permission`)**,
///   **Dispensasi (`dispensation`)**, dan **Sakit (`sick`)** baik untuk 1 hari maupun rentang tanggal.
/// - **Statistik Perizinan & Statistik Bentuk Izin** (`permissionStatsSummary`):
///   Menghitung total perizinan, persentase perizinan, rincian bentuk izin (Izin Haid, Dispensasi, Izin, Sakit),
///   serta rincian sumber izin (Izin Khusus Kegiatan vs Izin Sekolah).
/// - **Integrasi Penuh Perizinan Sekolah & Jam Pelajaran (`student_permissions` & `slots`)**:
///   Menampilkan dan menyinkronkan perizinan siswa (Izin Seharian maupun Izin Per Jam Pelajaran beserta detail slot mapel)
///   layaknya di `InstitutionAttendanceRecapController`.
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
  final selectedClass = Rxn<ClassroomModel>();

  final currentRecap = Rxn<CustomAttendanceRecapModel>();
  final filteredStudentDetails = RxList<MapEntry<String, CustomAttendanceStudentDetail>>([]);

  /// Daftar siswa aktif di kelas terpilih (digunakan untuk form tambah izin khusus kegiatan / izin haid)
  final classStudentsList = RxList<StudentAdmissionModel>([]);

  /// Daftar perizinan khusus kegiatan dari subcollection `custom_attendances/{sessionId}/permissions`
  /// (misal: Izin Haid, Dispensasi Kegiatan) yang aktif pada tanggal & kelas terpilih
  final activeCustomPermissions = RxList<CustomAttendancePermissionModel>([]);

  /// Daftar perizinan sekolah (`student_permissions`: Izin Seharian & Izin Jam Pelajaran) yang aktif pada tanggal & kelas terpilih
  final activeInstitutionPermissions = RxList<StudentPermissionModel>([]);

  // --- IN-MEMORY CACHES UNTUK JADWAL & SLOT MAPEL (LAYAKNYA INSTITUTION RECAP) ---
  Map<String, String>? _cachedSubjectMap;
  Map<String, String>? _cachedTeacherMap;
  List<DayConfig>? _cachedDayConfigs;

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

  /// Apakah user saat ini (Petugas Absen / Admin / Principal) diizinkan mengelola/mengubah rekap & menambahkan izin
  bool get canManageCurrentSession {
    final s = selectedSession.value;
    if (s == null) return false;
    return s.canUserOverrideOrRecap(_currentUserId, _currentUserRole) || s.canUserActAsOfficer(_currentUserId, _currentUserRole);
  }

  /// Apakah sesi yang dipilih terjadwal aktif pada `selectedDate`
  bool get isSessionActiveOnSelectedDate {
    final s = selectedSession.value;
    if (s == null) return false;
    return s.isActiveOnDate(selectedDate.value);
  }

  /// Apakah fitur Izin Haid aktif untuk sesi saat ini
  bool get isMenstruationPermitEnabledForCurrentSession {
    final s = selectedSession.value;
    if (s == null) return false;
    return s.enableMenstruationPermit || s.category == 'prayer';
  }

  int get totalActivePermissionsCount => activeCustomPermissions.length + activeInstitutionPermissions.length;

  /// Ringkasan Statistik Perizinan & Statistik Bentuk Izin (menggabungkan data rekap + dokumen izin aktif)
  ({
    int totalStudents,
    int totalPermissions,
    double permissionRatePct,
    int menstruationCount,
    int dispensationCount,
    int regularPermitCount,
    int sickCount,
    int customSourceCount,
    int institutionSourceCount,
  })
  get permissionStatsSummary {
    final r = currentRecap.value;
    if (r != null) {
      final breakdown = r.permissionTypeBreakdown;
      final totalSt = r.totalStudents > 0 ? r.totalStudents : classStudentsList.length;
      final totalPerm = r.totalAllPermissionsCount;
      final pct = totalSt > 0 ? ((totalPerm / totalSt) * 100).clamp(0.0, 100.0) : 0.0;
      return (
        totalStudents: totalSt,
        totalPermissions: totalPerm,
        permissionRatePct: pct,
        menstruationCount: breakdown['menstruation'] ?? 0,
        dispensationCount: breakdown['dispensation'] ?? 0,
        regularPermitCount: breakdown['permission'] ?? 0,
        sickCount: breakdown['sick'] ?? 0,
        customSourceCount: breakdown['custom_source'] ?? 0,
        institutionSourceCount: breakdown['institution_source'] ?? 0,
      );
    }

    // Fallback sebelum rekap di-sync: hitung dari activeCustomPermissions & activeInstitutionPermissions
    final int totalSt = classStudentsList.length;
    final Set<String> handledStudents = {};
    int menstruation = 0;
    int dispensation = 0;
    int regularPermit = 0;
    int sick = 0;
    int customSrc = 0;
    int instSrc = 0;

    for (final cp in activeCustomPermissions) {
      if (handledStudents.add(cp.studentId)) {
        customSrc++;
        if (cp.permissionType == 'menstruation') {
          menstruation++;
        } else if (cp.permissionType == 'dispensation') {
          dispensation++;
        } else if (cp.permissionType == 'sick') {
          sick++;
        } else {
          regularPermit++;
        }
      }
    }

    for (final ip in activeInstitutionPermissions) {
      if (handledStudents.add(ip.studentId)) {
        instSrc++;
        if (ip.attendanceStatus == 'sick') {
          sick++;
        } else {
          regularPermit++;
        }
      }
    }

    final int totalPerm = menstruation + dispensation + regularPermit + sick;
    final double pct = totalSt > 0 ? ((totalPerm / totalSt) * 100).clamp(0.0, 100.0) : 0.0;
    return (
      totalStudents: totalSt,
      totalPermissions: totalPerm,
      permissionRatePct: pct,
      menstruationCount: menstruation,
      dispensationCount: dispensation,
      regularPermitCount: regularPermit,
      sickCount: sick,
      customSourceCount: customSrc,
      institutionSourceCount: instSrc,
    );
  }

  // --- GETTER PENGELOMPOKAN TIPE JADWAL (RECURRING, SINGLE DATE, DATE RANGE) ---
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
      if (selectedSession.value != null && selectedClass.value != null) {
        await _fetchRecapDataOnly();
      }
      hasUnsavedChanges.value = false;
    } catch (e) {
      debugPrint("Error fetching initial custom attendance recap data: $e");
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
      if (selectedClass.value == null && classrooms.isNotEmpty) {
        selectedClass.value = classrooms.first;
      }
    } catch (e) {
      debugPrint("Error loading classes for custom recap: $e");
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

    if (selectedClass.value != null && !availableClasses.any((c) => c.id == selectedClass.value?.id)) {
      selectedClass.value = availableClasses.isNotEmpty ? availableClasses.first : null;
    } else if (selectedClass.value == null && availableClasses.isNotEmpty) {
      selectedClass.value = availableClasses.first;
    }
  }

  Future<void> fetchSessions() async {
    try {
      final snap = await dbRefs.customAttendancesRef.orderBy('date', descending: true).get();
      final List<CustomAttendanceSessionModel> list = [];

      for (final doc in snap.docs) {
        final session = CustomAttendanceSessionModel.fromFirestore(doc);
        if (session.isClosed) continue;
        if (session.targetParticipants == 'teacher') continue;
        if (session.canUserActAsOfficer(_currentUserId, _currentUserRole) || session.canUserOverrideOrRecap(_currentUserId, _currentUserRole)) {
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
        final updated = list.firstWhereOrNull((s) => s.id == selectedSession.value!.id);
        if (updated != null) {
          selectedSession.value = updated;
        } else if (filteredSessions.isNotEmpty) {
          selectedSession.value = filteredSessions.first;
          _alignDateWithSession(selectedSession.value!);
        } else {
          selectedSession.value = null;
        }
      }
    } catch (e) {
      debugPrint("Error fetching custom sessions for recap: $e");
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
    if (selectedClass.value != null) {
      isFetchingData.value = true;
      await _fetchRecapDataOnly();
      isFetchingData.value = false;
    }
  }

  Future<void> changeClass(ClassroomModel newClass) async {
    if (hasUnsavedChanges.value) {
      AppSnackbar.warning(context, AppHelper.translate('save_changes_first'));
      return;
    }
    selectedClass.value = newClass;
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
      if (selectedClass.value != null && selectedSession.value != null) {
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

  String _generateRecapDocId() {
    final dateStr = _dateKeyDdMmYyyy();
    final classId = selectedClass.value?.id ?? 'unknown';
    final sessionId = selectedSession.value?.id ?? 'unknown';
    return "${dateStr}_${classId}_$sessionId";
  }

  DocumentReference? _currentRecapDocRef() {
    final s = selectedSession.value;
    final c = selectedClass.value;
    if (s == null || c == null || c.id == null) return null;
    return _getRecapsCollection(s, _dateKeyDdMmYyyy()).doc(c.id);
  }

  /// Mengambil daftar siswa kelas serta perizinan aktif:
  /// 1. Subcollection `custom_attendances/{sessionId}/permissions` (Izin Haid, Dispensasi Kegiatan, dll)
  /// 2. Koleksi `student_permissions` (Izin Harian & Jam Pelajaran Sekolah)
  Future<void> fetchClassPermissionsAndStudents() async {
    final s = selectedSession.value;
    final c = selectedClass.value;
    if (s == null || c == null || c.id == null) {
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

      final results = await Future.wait([
        dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: c.id).where('admission_status', isEqualTo: 'active').get(),
        s.getPermissionsCollection(dbRefs).where('classroom_id', isEqualTo: c.id).where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
        dbRefs.studentPermissionRef.where('classroom_id', isEqualTo: c.id).where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
      ]);

      final admissionSnap = results[0];
      final customPermSnap = results[1];
      final instPermSnap = results[2];

      final students = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((st) => st.userId != null && st.userId!.isNotEmpty).toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classStudentsList.assignAll(students);

      final List<CustomAttendancePermissionModel> customPerms = [];
      for (final doc in customPermSnap.docs) {
        final perm = CustomAttendancePermissionModel.fromFirestore(doc);
        if (perm.appliesToDate(attendanceDateOnly)) {
          customPerms.add(perm);
        }
      }
      customPerms.sort((a, b) => a.studentName.compareTo(b.studentName));
      activeCustomPermissions.assignAll(customPerms);

      final List<StudentPermissionModel> instPerms = [];
      for (final doc in instPermSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.appliesToDate(attendanceDateOnly)) {
          instPerms.add(perm);
        }
      }
      activeInstitutionPermissions.assignAll(instPerms);
    } catch (e) {
      debugPrint("Error fetching class permissions and students: $e");
    }
  }

  CustomAttendancePermissionModel? getCustomPermissionForStudent(String studentId) {
    return activeCustomPermissions.firstWhereOrNull(
      (p) => p.studentId == studentId,
    );
  }

  List<StudentPermissionModel> getInstitutionPermissionsForStudent(String studentId) {
    return activeInstitutionPermissions.where((p) => p.studentId == studentId).toList();
  }

  Future<void> _fetchRecapDataOnly() async {
    final s = selectedSession.value;
    final c = selectedClass.value;
    if (s == null || c == null || c.id == null) {
      currentRecap.value = null;
      filteredStudentDetails.clear();
      activeCustomPermissions.clear();
      activeInstitutionPermissions.clear();
      return;
    }

    if (!s.isActiveOnDate(selectedDate.value)) {
      currentRecap.value = null;
      filteredStudentDetails.clear();
      activeCustomPermissions.clear();
      activeInstitutionPermissions.clear();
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
      if (query.isNotEmpty && !detail.name.toLowerCase().contains(query)) {
        return false;
      }
      if (activeFilters.isNotEmpty) {
        final matchesStatus = activeFilters.contains(detail.finalStatus);
        final matchesDispensation = activeFilters.contains('dispensation') && detail.isDispensation;
        if (!matchesStatus && !matchesDispensation) {
          return false;
        }
      }
      return true;
    }).toList();

    results.sort((a, b) => a.value.name.compareTo(b.value.name));
    filteredStudentDetails.assignAll(results);
  }

  /// Helper untuk menghitung ulang statistik rekapitulasi termasuk `menstruation`, `dispensation`, `customPerm`, dan `instPerm`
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
    int early,
    int lateAndEarly,
  })
  _recalculateCounts(Map<String, CustomAttendanceStudentDetail> dataMap) {
    int present = 0, late = 0, sick = 0, permit = 0, menstruation = 0, dispensation = 0, customPerm = 0, instPerm = 0, absent = 0, early = 0, lateAndEarly = 0;

    dataMap.forEach((_, detail) {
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
          permit++;
          break;
        case 'menstruation':
          menstruation++;
          break;
        case 'absent':
          absent++;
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
      early: early,
      lateAndEarly: lateAndEarly,
    );
  }

  /// Menyimpan perizinan khusus kegiatan (seperti Izin Haid rentang beberapa hari, Izin Kegiatan, Sakit, Dispensasi)
  /// ke subcollection `school/{schoolId}/custom_attendances/{sessionId}/permissions`,
  /// dan langsung memperbarui rekap saat ini jika sudah ada.
  Future<bool> saveCustomAttendancePermission({
    required String studentId,
    required String studentName,
    String? nisn,
    required String permissionType, // 'menstruation' | 'permission' | 'sick' | 'dispensation'
    required String reason,
    required DateTime startDate,
    required DateTime endDate,
    String? existingPermissionId,
  }) async {
    final s = selectedSession.value;
    final c = selectedClass.value;
    if (s == null || c == null || c.id == null) return false;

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
      final endOnly = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);
      if (endOnly.isBefore(startOnly)) {
        AppSnackbar.error(
          context,
          AppHelper.translate('end_date_cannot_be_before_start_date'),
        );
        return false;
      }

      final officerId = _currentUserId ?? 'sys';
      final officerName = _currentUserName;

      // Cek apakah siswa sudah punya izin aktif di subcollection permissions sesi ini pada tanggal ini
      final existingPerm = existingPermissionId != null ? activeCustomPermissions.firstWhereOrNull((p) => p.id == existingPermissionId) : getCustomPermissionForStudent(studentId);

      final permCol = s.getPermissionsCollection(dbRefs);
      final docRef = existingPerm != null ? permCol.doc(existingPerm.id) : permCol.doc();

      final defaultReason = reason.trim().isNotEmpty ? reason.trim() : CustomAttendancePermissionModel.defaultReasonForType(permissionType);

      final permModel = CustomAttendancePermissionModel(
        id: docRef.id,
        sessionId: s.id,
        sessionTitle: s.title,
        category: s.category,
        studentId: studentId,
        studentName: studentName,
        nisn: nisn,
        classroomId: c.id!,
        className: c.name ?? '-',
        permissionType: permissionType,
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

      // Jika dokumen rekap untuk hari ini sudah ada di memori, langsung terapkan statusnya
      if (currentRecap.value != null && permModel.appliesToDate(selectedDate.value)) {
        final currentData = Map<String, CustomAttendanceStudentDetail>.from(
          currentRecap.value!.attendanceData,
        );
        if (currentData.containsKey(studentId)) {
          final oldDetail = currentData[studentId]!;
          currentData[studentId] = oldDetail.copyWith(
            finalStatus: permModel.attendanceStatus,
            notes: permModel.reason,
            permissionId: permModel.id,
            permissionSource: 'custom',
            permissionType: permModel.permissionType,
            permissionStartDate: permModel.startDate,
            permissionEndDate: permModel.endDate,
            isManualOverride: true,
            editedById: officerId,
            editedByName: officerName,
          );

          final counts = _recalculateCounts(currentData);
          final newLog = CustomRecapLog(
            action: 'custom_permission_${permModel.permissionType}_$studentName',
            userId: officerId,
            userName: officerName,
            timestamp: Timestamp.now(),
          );
          final logs = List<CustomRecapLog>.from(currentRecap.value!.recapLogs)..add(newLog);

          currentRecap.value = currentRecap.value!.copyWith(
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
            earlyCount: counts.early,
            lateAndEarlyCount: counts.lateAndEarly,
            recapLogs: logs,
          );
          hasUnsavedChanges.value = true;
          applyFilters();
        }
      }

      AppSnackbar.success(
        context,
        AppHelper.translate(
          'permission_saved_for_student_name',
          args: [permModel.permissionTypeLabel, studentName],
        ),
      );
      return true;
    } catch (e) {
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_save_permission')}: $e",
      );
      return false;
    } finally {
      isSavingPermission.value = false;
    }
  }

  /// Mengakhiri izin rentang hari lebih awal (misal siswi sudah suci hari ini) atau menghapus izin
  /// dari subcollection `custom_attendances/{sessionId}/permissions`
  Future<void> endOrDeleteCustomPermission(
    CustomAttendancePermissionModel perm, {
    bool endYesterday = false,
  }) async {
    final s = selectedSession.value;
    if (s == null) return;

    if (!canManageCurrentSession) {
      AppSnackbar.error(
        context,
        AppHelper.translate('not_authorized_officer_modify_recap'),
      );
      return;
    }

    isSavingPermission.value = true;
    try {
      final docRef = s.getPermissionsCollection(dbRefs).doc(perm.id);
      final selectedDateOnly = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      );
      final permStartOnly = DateTime(
        perm.startDate.toDate().year,
        perm.startDate.toDate().month,
        perm.startDate.toDate().day,
      );

      if (endYesterday && selectedDateOnly.isAfter(permStartOnly)) {
        final yesterdayEnd = DateTime(
          selectedDateOnly.year,
          selectedDateOnly.month,
          selectedDateOnly.day,
        ).subtract(const Duration(seconds: 1));
        await docRef.update({
          'end_date': Timestamp.fromDate(yesterdayEnd),
          'ended_early_at': Timestamp.now(),
          'updated_at': Timestamp.now(),
        });
      } else {
        await docRef.delete();
      }

      await fetchClassPermissionsAndStudents();

      // Kembalikan status siswa pada rekap hari ini ke status asli mesin/sekolah
      if (currentRecap.value != null && currentRecap.value!.attendanceData.containsKey(perm.studentId)) {
        final raw = await fetchRawStudentStatus(perm.studentId);
        final currentData = Map<String, CustomAttendanceStudentDetail>.from(
          currentRecap.value!.attendanceData,
        );
        final oldDetail = currentData[perm.studentId]!;
        currentData[perm.studentId] = oldDetail.copyWith(
          finalStatus: raw['status']?.toString() ?? 'absent',
          notes: raw['note']?.toString(),
          clearNotes: raw['note'] == null,
          clearPermissionMeta: raw['permission_source'] == null,
          permissionId: raw['permission_id']?.toString(),
          permissionSource: raw['permission_source']?.toString(),
          permissionType: raw['permission_type']?.toString(),
          isManualOverride: raw['permission_source'] != null,
          clearEditor: raw['permission_source'] == null,
        );
        final counts = _recalculateCounts(currentData);
        currentRecap.value = currentRecap.value!.copyWith(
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
          earlyCount: counts.early,
          lateAndEarlyCount: counts.lateAndEarly,
        );
        hasUnsavedChanges.value = true;
        applyFilters();
      }

      AppSnackbar.success(
        context,
        endYesterday ? AppHelper.translate('permission_ended_today_for_student', args: [perm.studentName]) : AppHelper.translate('permission_deleted_for_student', args: [perm.studentName]),
      );
    } catch (e) {
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_update_permission')}: $e",
      );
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
    Map<int, String>? slotStatusUpdates,
    Map<int, String>? slotNoteUpdates,
    Map<int, bool>? slotManualOverrides,
    bool saveToCustomPermissionCollection = false,
    int permissionDurationDays = 1,
  }) async {
    final bool anySlotChanged = (slotStatusUpdates != null && slotStatusUpdates.isNotEmpty) || (slotNoteUpdates != null && slotNoteUpdates.isNotEmpty) || (slotManualOverrides != null && slotManualOverrides.isNotEmpty);

    if (currentRecap.value == null || (!isChanged && !anySlotChanged && !saveToCustomPermissionCollection)) {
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

      // Normalisasi apabila user memilih 'dispensation' sebagai bentuk izin
      final String effectiveFinalStatus = newStatus == 'dispensation' ? 'permission' : newStatus;
      final String? effectivePermType = permissionTypeOverride ?? (newStatus == 'dispensation' ? 'dispensation' : (newStatus == 'menstruation' ? 'menstruation' : (newStatus == 'sick' ? 'sick' : (newStatus == 'permission' ? 'permission' : null))));

      final currentData = Map<String, CustomAttendanceStudentDetail>.from(
        currentRecap.value!.attendanceData,
      );

      String? savedPermId;
      String? savedPermSource;
      String? savedPermType = effectivePermType;
      Timestamp? savedStartTs;
      Timestamp? savedEndTs;

      // Jika petugas memilih menyimpan ke subcollection `custom_attendances/{sessionId}/permissions`
      if (saveToCustomPermissionCollection && (effectiveFinalStatus == 'menstruation' || effectiveFinalStatus == 'permission' || effectiveFinalStatus == 'sick') && currentData.containsKey(studentId)) {
        final stDetail = currentData[studentId]!;
        final startD = DateTime(
          selectedDate.value.year,
          selectedDate.value.month,
          selectedDate.value.day,
        );
        final endD = startD.add(Duration(days: (permissionDurationDays - 1).clamp(0, 30)));
        final permTypeToSave = effectivePermType ?? (effectiveFinalStatus == 'menstruation' ? 'menstruation' : (effectiveFinalStatus == 'sick' ? 'sick' : 'permission'));

        await saveCustomAttendancePermission(
          studentId: studentId,
          studentName: stDetail.name,
          nisn: stDetail.nisn,
          permissionType: permTypeToSave,
          reason: notes?.trim() ?? '',
          startDate: startD,
          endDate: endD,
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
        final updatedSlots = Map<String, CustomSlotAttendanceDetail>.from(oldDetail.slots);

        if (anySlotChanged) {
          updatedSlots.forEach((keyStr, oldSlot) {
            final int sNum = oldSlot.slotNumber;
            final bool slotStatusChanged = slotStatusUpdates?.containsKey(sNum) ?? false;
            final bool slotNoteChanged = slotNoteUpdates?.containsKey(sNum) ?? false;
            final bool overrideChanged = slotManualOverrides?.containsKey(sNum) ?? false;

            if (slotStatusChanged || slotNoteChanged || overrideChanged) {
              final bool newOverrideStatus = overrideChanged ? slotManualOverrides![sNum]! : true;
              updatedSlots[keyStr] = CustomSlotAttendanceDetail(
                slotNumber: oldSlot.slotNumber,
                status: slotStatusChanged ? slotStatusUpdates![sNum]! : oldSlot.status,
                time: oldSlot.time ?? Timestamp.now(),
                subjectId: oldSlot.subjectId,
                teacherId: oldSlot.teacherId,
                notes: slotNoteChanged ? slotNoteUpdates![sNum] : oldSlot.notes,
                isManualOverride: newOverrideStatus,
                editedById: newOverrideStatus ? officerId : null,
                editedByName: newOverrideStatus ? officerName : null,
              );
            }
          });
        }

        final bool finalOverrideStatus = isChanged ? isManualOverride : oldDetail.isManualOverride;
        final bool isPermStatus = effectiveFinalStatus == 'menstruation' || effectiveFinalStatus == 'permission' || effectiveFinalStatus == 'sick';

        currentData[studentId] = CustomAttendanceStudentDetail(
          name: oldDetail.name,
          nisn: oldDetail.nisn,
          className: oldDetail.className,
          classroomId: oldDetail.classroomId,
          checkIn: oldDetail.checkIn,
          checkOut: oldDetail.checkOut,
          finalStatus: effectiveFinalStatus,
          notes: notes?.trim().isEmpty == true ? (effectivePermType != null ? CustomAttendancePermissionModel.defaultReasonForType(effectivePermType) : null) : notes?.trim(),
          slots: updatedSlots,
          permissionId: isPermStatus ? (savedPermId ?? (isManualOverride ? oldDetail.permissionId : null)) : null,
          permissionSource: isPermStatus ? (savedPermSource ?? (effectiveFinalStatus == 'menstruation' || effectivePermType == 'dispensation' ? 'custom' : (isManualOverride ? (oldDetail.permissionSource ?? 'custom') : null))) : null,
          permissionType: isPermStatus ? (savedPermType ?? (isManualOverride ? oldDetail.permissionType : null)) : null,
          permissionStartDate: isPermStatus ? (savedStartTs ?? oldDetail.permissionStartDate) : null,
          permissionEndDate: isPermStatus ? (savedEndTs ?? oldDetail.permissionEndDate) : null,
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
      final List<CustomRecapLog> currentLogs = List.from(currentRecap.value!.recapLogs)..add(newLog);

      currentRecap.value = currentRecap.value!.copyWith(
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
        earlyCount: counts.early,
        lateAndEarlyCount: counts.lateAndEarly,
        recapLogs: currentLogs,
      );

      hasUnsavedChanges.value = true;
      applyFilters();
    } catch (e) {
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_update_status')}: $e",
      );
    }
  }

  /// Mengecek apakah rentang jam slot pelajaran (misal "11:45 - 12:30") beririsan dengan waktu kegiatan ("12:00" - "13:00")
  bool _doesSlotOverlapWithSession(
    String slotTimeRange,
    String sessionStartStr,
    String sessionEndStr,
  ) {
    int? parseMinutes(String hhmm) {
      final clean = hhmm.trim();
      final parts = clean.split(':');
      if (parts.length < 2) return null;
      final h = int.tryParse(parts[0].replaceAll(RegExp(r'[^0-9]'), ''));
      final m = int.tryParse(parts[1].replaceAll(RegExp(r'[^0-9]'), ''));
      if (h == null || m == null) return null;
      return h * 60 + m;
    }

    final rangeParts = slotTimeRange.split('-');
    if (rangeParts.length != 2) return false;
    final slotStart = parseMinutes(rangeParts[0]);
    final slotEnd = parseMinutes(rangeParts[1]);
    final sessStart = parseMinutes(sessionStartStr);
    final sessEnd = parseMinutes(sessionEndStr);

    if (slotStart == null || slotEnd == null || sessStart == null || sessEnd == null) {
      return false;
    }
    return slotStart < sessEnd && slotEnd > sessStart;
  }

  /// Mengambil status asli dari subcollection `custom_attendances/{sessionId}/permissions` (Izin Haid, dll.),
  /// Perizinan Sekolah (Seharian / Jam Pelajaran), atau Record Scan Kegiatan
  Future<Map<String, dynamic>> fetchRawStudentStatus(
    String studentId, {
    int? slotNumber,
  }) async {
    final s = selectedSession.value;
    if (s == null) return {'status': 'absent', 'note': null};

    final dateStr = _dateKeyDdMmYyyy();
    final attendanceDateOnly = DateTime(
      selectedDate.value.year,
      selectedDate.value.month,
      selectedDate.value.day,
    );
    final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

    final results = await Future.wait([
      s.getPermissionsCollection(dbRefs).where('student_id', isEqualTo: studentId).where('end_date', isGreaterThanOrEqualTo: Timestamp.fromDate(attendanceDateOnly)).get(),
      dbRefs.studentPermissionRef.where('student_id', isEqualTo: studentId).where('end_date', isGreaterThanOrEqualTo: Timestamp.fromDate(attendanceDateOnly)).get(),
    ]);

    final customPermSnap = results[0];
    final instPermSnap = results[1];

    final List<CustomAttendancePermissionModel> activeCustomPerms = [];
    for (var doc in customPermSnap.docs) {
      final cp = CustomAttendancePermissionModel.fromFirestore(doc);
      if (cp.appliesToDate(attendanceDateOnly)) {
        activeCustomPerms.add(cp);
      }
    }

    final List<StudentPermissionModel> activeInstPerms = [];
    for (var doc in instPermSnap.docs) {
      final perm = StudentPermissionModel.fromFirestore(doc);
      if (perm.appliesToDate(attendanceDateOnly)) {
        activeInstPerms.add(perm);
      }
    }

    // Jika me-reset slot jam pelajaran tertentu (Tab 2)
    if (slotNumber != null) {
      String rawSlotStatus = 'none';
      String? rawSlotNote;

      PermissionSlotDetail? matchedSlotPerm;
      for (final perm in activeInstPerms) {
        final resolved = perm.resolveForSlot(slotNumber);
        if (resolved != null) {
          matchedSlotPerm = resolved;
          if (!perm.isFullDay) break;
        }
      }

      if (matchedSlotPerm != null) {
        rawSlotStatus = matchedSlotPerm.status;
        rawSlotNote = matchedSlotPerm.note;
      } else if (selectedClass.value?.id != null) {
        final startOfDay = Timestamp.fromDate(attendanceDateOnly);
        final endOfDay = Timestamp.fromDate(attendanceDateOnly.add(const Duration(days: 1)));
        final subjectAttSnap = await dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: selectedClass.value!.id).where('date_time', isGreaterThanOrEqualTo: startOfDay).where('date_time', isLessThan: endOfDay).get();

        for (var doc in subjectAttSnap.docs) {
          final att = SubjectAttendanceModel.fromFirestore(doc);
          if (att.slotNumbers != null && att.slotNumbers!.contains(slotNumber)) {
            if (att.attendanceData != null && att.attendanceData![studentId] != null) {
              final sData = att.attendanceData![studentId];
              if (sData is Map) {
                rawSlotStatus = sData['status'] ?? 'none';
                rawSlotNote = sData['note'];
              }
            }
            break;
          }
        }
      }
      return {'status': rawSlotStatus, 'note': rawSlotNote};
    }

    // 1. Cek Perizinan Khusus Kegiatan pada subcollection `custom_attendances/{sessionId}/permissions`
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

    // 2. Cek Perizinan Sekolah (Full-Day / Affect Daily Status)
    if (s.syncInstitutionPermission) {
      final StudentPermissionModel? globalPerm = activeInstPerms.firstWhereOrNull(
        (p) => p.isFullDay || p.affectDailyStatus,
      );
      if (globalPerm != null) {
        return {
          'status': globalPerm.attendanceStatus,
          'note': globalPerm.reason,
          'permission_id': globalPerm.id,
          'permission_source': 'institution_full_day',
          'permission_type': globalPerm.attendanceStatus,
        };
      }

      // 3. Cek Perizinan Jam Pelajaran Sekolah yang beririsan dengan waktu kegiatan
      final perSlotPerms = activeInstPerms.where((p) => !p.isFullDay).toList();
      if (perSlotPerms.isNotEmpty && currentRecap.value != null) {
        for (final slotPerm in perSlotPerms) {
          for (final entry in currentRecap.value!.slotMetadata.entries) {
            final slotNum = int.tryParse(entry.key);
            if (slotNum == null) continue;
            if (_doesSlotOverlapWithSession(entry.value.timeRange, s.startTime, s.endTime)) {
              final resolved = slotPerm.resolveForSlot(slotNum);
              if (resolved != null) {
                return {
                  'status': resolved.status,
                  'note': resolved.note ?? slotPerm.reason,
                  'permission_id': slotPerm.id,
                  'permission_source': 'institution_slot',
                  'permission_type': resolved.status,
                };
              }
            }
          }
        }
      }
    }

    // 4. Cek Record Scan Mesin / QR Kegiatan
    String rawStatus = 'absent';
    String? rawNote;
    final recSnap = await s.getRecordsCollection(dbRefs, dateStr).doc(studentId).get();
    if (recSnap.exists) {
      final rec = recSnap.data() as Map<String, dynamic>;
      rawStatus = (rec['status'] ?? rec['check_in_status'] ?? 'present').toString().toLowerCase();
      if (rawStatus == 'excused') rawStatus = 'permission';
      rawNote = rec['notes']?.toString();
    }
    final oldDetail = currentRecap.value?.attendanceData[studentId];
    if (s.requireCheckOut && oldDetail != null && oldDetail.checkIn.time != null && oldDetail.checkOut.time == null) {
      if (rawStatus != 'sick' && rawStatus != 'permission' && rawStatus != 'menstruation') {
        if (oldDetail.checkIn.status == 'late' || rawStatus == 'late') {
          rawStatus = 'late_and_early';
        } else {
          rawStatus = 'early';
        }
      }
    }
    if (oldDetail != null && oldDetail.checkIn.time == null && !recSnap.exists && rawStatus != 'sick' && rawStatus != 'permission' && rawStatus != 'menstruation') {
      rawStatus = 'absent';
    }

    return {'status': rawStatus, 'note': rawNote};
  }

  Future<void> _persistRecapAndSyncRecords(
    CustomAttendanceRecapModel recapModel,
  ) async {
    final s = selectedSession.value;
    final docRef = _currentRecapDocRef();
    if (s == null || docRef == null) return;

    final dateStr = _dateKeyDdMmYyyy();
    final nowTs = Timestamp.now();

    // Pastikan dokumen perantara `daily_records/{dd-MM-yyyy}` tercatat
    await dbRefs.customAttendancesRef.doc(s.id).collection('daily_records').doc(dateStr).set({
      'date_id': dateStr,
      'session_id': s.id,
      'schedule_type': scheduleTypeOf(s),
      'updated_at': nowTs,
    }, SetOptions(merge: true));

    // Simpan dokumen rekap kelas menggunakan CustomAttendanceRecapModel
    final payload = recapModel.toFirestore(exceptNull: true);
    await docRef.set(payload);

    // Sinkronkan status manual override & perizinan ke koleksi records agar laporan & tab records selaras
    final recordsCol = s.getRecordsCollection(dbRefs, dateStr);
    final batch = FirebaseFirestore.instance.batch();
    int batchOps = 0;

    recapModel.attendanceData.forEach((studentId, detail) {
      if (!detail.isManualOverride) return;
      final recDoc = recordsCol.doc(studentId);
      if (detail.finalStatus == 'absent') {
        batch.delete(recDoc);
      } else {
        batch.set(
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
      batchOps++;
    });

    if (batchOps > 0) {
      await batch.commit();
    }
  }

  Future<void> saveLocalChanges() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      await _persistRecapAndSyncRecords(currentRecap.value!);
      hasUnsavedChanges.value = false;
      AppSnackbar.success(
        context,
        AppHelper.translate('changes_saved_successfully'),
      );
    } catch (e) {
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
      final updatedRecap = currentRecap.value!.copyWith(isFinalized: false);
      await _persistRecapAndSyncRecords(updatedRecap);
      currentRecap.value = updatedRecap;
      AppSnackbar.success(
        context,
        AppHelper.translate('finalization_canceled'),
      );
    } catch (e) {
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
      final updatedRecap = currentRecap.value!.copyWith(isFinalized: true);
      await _persistRecapAndSyncRecords(updatedRecap);
      currentRecap.value = updatedRecap;
      hasUnsavedChanges.value = false;
      AppSnackbar.success(
        context,
        AppHelper.translate('attendance_data_finalized'),
      );
    } catch (e) {
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_finalize_recap')}: $e",
      );
    } finally {
      isProcessingRecap.value = false;
    }
  }

  Future<void> compileAndSaveRecap({
    required bool isFinal,
    required bool isHardSync,
  }) async {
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
      final docId = _generateRecapDocId();
      final dateStr = _dateKeyDdMmYyyy();
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      final attendanceDateOnly = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      );
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);
      final endOfDay = Timestamp.fromDate(attendanceDateOnly.add(const Duration(days: 1)));
      final currentDay = DateFormat('EEEE', 'en_US').format(attendanceDateOnly);

      final parallelQueries = await Future.wait([
        // [0] Siswa aktif di kelas
        dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: targetClass.id).where('admission_status', isEqualTo: 'active').get(),
        // [1] Perizinan Siswa Institusi (`student_permissions`: Harian & Jam Pelajaran)
        dbRefs.studentPermissionRef.where('classroom_id', isEqualTo: targetClass.id).where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
        // [2] Record Scan Kegiatan (mendukung single, date_range, dan recurring)
        targetSession.getRecordsCollection(dbRefs, dateStr).get(),
        // [3] Perizinan Khusus Kegiatan pada subcollection `custom_attendances/{sessionId}/permissions`
        targetSession.getPermissionsCollection(dbRefs).where('classroom_id', isEqualTo: targetClass.id).where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
        // [4] DayConfigs Jadwal Sekolah
        if (_cachedDayConfigs == null) dbRefs.scheduleRef.doc(runningYear).get() else Future.value(null),
        // [5] Jadwal Jam Pelajaran Kelas Hari Ini
        dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: currentDay).where('classroomId', isEqualTo: targetClass.id).get(),
        // [6] Absensi Mapel Guru Hari Ini
        dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: targetClass.id).where('date_time', isGreaterThanOrEqualTo: startOfDay).where('date_time', isLessThan: endOfDay).get(),
        // [7] Daftar Mapel
        if (_cachedSubjectMap == null) AcademyService.getSubject('') else Future.value(null),
        // [8] Daftar Guru
        if (_cachedTeacherMap == null) UserService.getUserByType('teacher') else Future.value(null),
      ]);

      final admissionSnap = parallelQueries[0] as QuerySnapshot;
      final permissionSnap = parallelQueries[1] as QuerySnapshot;
      final recordsSnap = parallelQueries[2] as QuerySnapshot;
      final customPermSnap = parallelQueries[3] as QuerySnapshot;

      final classStudents = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((s) => s.userId != null && s.userId!.isNotEmpty).toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classStudentsList.assignAll(classStudents);

      // --- SUSUN METADATA JAM PELAJARAN & ABSENSI MAPEL (LAYAKNYA INSTITUTION RECAP) ---
      List<ScheduleSlot> classSlots = [];
      List<SubjectAttendanceModel> todaySubjectAttendances = [];
      final Map<String, CustomClassSlotMetadata> compiledSlotMetadata = {};

      final scheduleDocSnap = parallelQueries[4] as DocumentSnapshot?;
      if (scheduleDocSnap != null) {
        if (scheduleDocSnap.exists && (scheduleDocSnap.data() as Map).containsKey('dayConfigs')) {
          _cachedDayConfigs = ((scheduleDocSnap.data() as Map)['dayConfigs'] as List).map((e) => DayConfig.fromJson(e)).toList();
        } else {
          _cachedDayConfigs = [];
        }
      }

      final DayConfig? todayConfig = _cachedDayConfigs?.firstWhereOrNull(
        (c) => c.day == currentDay && c.isActive,
      );
      todayConfig?.ensureTimeRanges();

      final scheduleSnap = parallelQueries[5] as QuerySnapshot?;
      if (scheduleSnap != null) {
        classSlots = scheduleSnap.docs.map((d) => ScheduleSlot.fromJson(d.data() as Map<String, dynamic>)).toList();
      }

      final subjectAttSnap = parallelQueries[6] as QuerySnapshot?;
      if (subjectAttSnap != null) {
        todaySubjectAttendances = subjectAttSnap.docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();
      }

      final activeSubjects = parallelQueries[7] as List?;
      if (activeSubjects != null) {
        _cachedSubjectMap = {
          for (var subj in activeSubjects) subj.id!: subj.name ?? AppHelper.translate('unknown'),
        };
      }

      final teachersList = parallelQueries[8] as List?;
      if (teachersList != null) {
        _cachedTeacherMap = {
          for (var teacher in teachersList) teacher.id!: teacher.name ?? AppHelper.translate('unknown'),
        };
      }

      final subjectMap = _cachedSubjectMap ?? {};
      final teacherMap = _cachedTeacherMap ?? {};

      for (var slot in classSlots) {
        if (slot.slotNumber == null) continue;
        final sNumStr = slot.slotNumber.toString();

        String timeRangeStr = '';
        if (todayConfig != null && slot.slotNumber! > 0 && slot.slotNumber! <= todayConfig.slots) {
          timeRangeStr = todayConfig.timeRanges[slot.slotNumber! - 1].format(context);
        }

        compiledSlotMetadata[sNumStr] = CustomClassSlotMetadata(
          subjectName: subjectMap[slot.subjectId] ?? '-',
          teacherName: teacherMap[slot.teacherId] ?? '-',
          timeRange: timeRangeStr,
        );
      }

      // --- SUSUN PERIZINAN SEKOLAH (`student_permissions`) ---
      final Map<String, List<StudentPermissionModel>> activeInstPermsByStudent = {};
      final List<StudentPermissionModel> allActiveInstPerms = [];
      for (var doc in permissionSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.appliesToDate(attendanceDateOnly)) {
          activeInstPermsByStudent.putIfAbsent(perm.studentId, () => []).add(perm);
          allActiveInstPerms.add(perm);
        }
      }
      activeInstitutionPermissions.assignAll(allActiveInstPerms);

      // --- SUSUN PERIZINAN KHUSUS KEGIATAN DARI SUBCOLLECTION (`custom_attendances/{sessionId}/permissions`) ---
      final Map<String, List<CustomAttendancePermissionModel>> activeCustomPermsByStudent = {};
      final List<CustomAttendancePermissionModel> allActiveCustomPerms = [];
      for (var doc in customPermSnap.docs) {
        final cPerm = CustomAttendancePermissionModel.fromFirestore(doc);
        if (cPerm.appliesToDate(attendanceDateOnly)) {
          activeCustomPermsByStudent.putIfAbsent(cPerm.studentId, () => []).add(cPerm);
          allActiveCustomPerms.add(cPerm);
        }
      }
      allActiveCustomPerms.sort((a, b) => a.studentName.compareTo(b.studentName));
      activeCustomPermissions.assignAll(allActiveCustomPerms);

      final recordsMap = {
        for (var d in recordsSnap.docs) d.id: d.data() as Map<String, dynamic>,
      };

      Map<String, CustomAttendanceStudentDetail> compiledData = {};
      if (currentRecap.value != null) {
        compiledData = Map<String, CustomAttendanceStudentDetail>.from(
          currentRecap.value!.attendanceData,
        );
      }

      for (var student in classStudents) {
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

        // Susun data per-jam pelajaran (slots) siswa hari ini layaknya InstitutionAttendanceRecap
        Map<String, CustomSlotAttendanceDetail> compiledSlots = {};
        if (!isHardSync && existingDetail != null) {
          compiledSlots = Map<String, CustomSlotAttendanceDetail>.from(existingDetail.slots);
        }

        for (var slot in classSlots) {
          if (slot.slotNumber == null || slot.subjectId == null) continue;
          final sNum = slot.slotNumber!;
          final sNumStr = sNum.toString();

          final matchingAtt = todaySubjectAttendances.firstWhereOrNull(
            (att) => att.subjectId == slot.subjectId && att.slotNumbers != null && att.slotNumbers!.contains(sNum),
          );

          String originalSlotStatus = 'none';
          Timestamp? slotTime;
          String? slotNotes;

          if (matchingAtt != null && matchingAtt.attendanceData != null) {
            final studentAtt = matchingAtt.attendanceData![studentUid];
            if (studentAtt != null && studentAtt is Map) {
              originalSlotStatus = studentAtt['status'] ?? 'none';
              slotTime = matchingAtt.dateTime;
              slotNotes = studentAtt['note'];
            }
          }

          final newSlotDetail = CustomSlotAttendanceDetail(
            slotNumber: sNum,
            status: originalSlotStatus,
            time: slotTime,
            subjectId: slot.subjectId,
            teacherId: slot.teacherId,
            notes: slotNotes,
            isManualOverride: false,
          );

          if (isHardSync) {
            compiledSlots[sNumStr] = newSlotDetail;
          } else {
            final isManualSlot = compiledSlots[sNumStr]?.isManualOverride ?? false;
            if (!isManualSlot) {
              if (matchingAtt != null && originalSlotStatus != 'none' && originalSlotStatus != 'not_set') {
                compiledSlots[sNumStr] = newSlotDetail;
              } else if (compiledSlots[sNumStr] == null || compiledSlots[sNumStr]!.status == 'none' || compiledSlots[sNumStr]!.status == 'not_set') {
                compiledSlots[sNumStr] = newSlotDetail;
              }
            }
          }
        }

        final List<StudentPermissionModel> studentInstPerms = activeInstPermsByStudent[studentUid] ?? const [];
        final StudentPermissionModel? fullDayPerm = studentInstPerms.firstWhereOrNull((p) => p.isFullDay);
        final List<StudentPermissionModel> perSlotPerms = studentInstPerms.where((p) => !p.isFullDay).toList();

        // Terapkan perizinan sekolah ke masing-masing slot jam pelajaran agar tampilan slot identik dengan Institution Recap
        if (fullDayPerm != null) {
          for (var slotKey in compiledSlots.keys) {
            final existingSlot = compiledSlots[slotKey]!;
            if (isHardSync || !existingSlot.isManualOverride) {
              compiledSlots[slotKey] = CustomSlotAttendanceDetail(
                slotNumber: existingSlot.slotNumber,
                status: fullDayPerm.attendanceStatus,
                time: existingSlot.time,
                subjectId: existingSlot.subjectId,
                teacherId: existingSlot.teacherId,
                notes: fullDayPerm.reason,
                isManualOverride: true,
                editedById: fullDayPerm.issuerId,
                editedByName: fullDayPerm.issuerName,
              );
            }
          }
        }

        if (perSlotPerms.isNotEmpty) {
          for (final slotPermDoc in perSlotPerms) {
            for (final slotKey in compiledSlots.keys) {
              final existingSlot = compiledSlots[slotKey]!;
              final resolved = slotPermDoc.resolveForSlot(existingSlot.slotNumber);
              if (resolved != null && (isHardSync || !existingSlot.isManualOverride)) {
                compiledSlots[slotKey] = CustomSlotAttendanceDetail(
                  slotNumber: existingSlot.slotNumber,
                  status: resolved.status,
                  time: existingSlot.time,
                  subjectId: existingSlot.subjectId,
                  teacherId: existingSlot.teacherId,
                  notes: resolved.note ?? slotPermDoc.reason,
                  isManualOverride: true,
                  editedById: slotPermDoc.issuerId,
                  editedByName: slotPermDoc.issuerName,
                );
              }
            }
          }
        }

        // Hitung status dasar dari record scan kegiatan
        String computedFinalStatus = rec != null ? ((rec['status'] ?? rec['check_in_status'] ?? 'present').toString().toLowerCase()) : 'absent';
        if (computedFinalStatus == 'excused') {
          computedFinalStatus = 'permission';
        }
        String? computedNotes = rec != null ? (rec['notes'] as String? ?? existingDetail?.notes) : existingDetail?.notes;

        if (targetSession.requireCheckOut) {
          if (inTime != null && outTime == null) {
            if (computedFinalStatus != 'sick' && computedFinalStatus != 'permission' && computedFinalStatus != 'menstruation') {
              if (inStatus == 'late' || computedFinalStatus == 'late') {
                computedFinalStatus = 'late_and_early';
              } else {
                computedFinalStatus = 'early';
              }
            }
          }
        }
        if (inTime == null && rec == null && computedFinalStatus != 'sick' && computedFinalStatus != 'permission' && computedFinalStatus != 'menstruation') {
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

        // PRIORITAS 1: Perizinan Khusus Kegiatan pada subcollection `custom_attendances/{sessionId}/permissions`
        final List<CustomAttendancePermissionModel> studentCustomPerms = activeCustomPermsByStudent[studentUid] ?? const [];
        final CustomAttendancePermissionModel? activeCustomPerm = targetSession.enableCustomPermission ? studentCustomPerms.firstOrNull : null;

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
        }
        // PRIORITAS 2: Perizinan Sekolah (`student_permissions` Seharian maupun Per Jam Pelajaran)
        else if (targetSession.syncInstitutionPermission) {
          final StudentPermissionModel? activeGlobalPerm = studentInstPerms.firstWhereOrNull(
            (p) => p.isFullDay || p.affectDailyStatus,
          );

          if (activeGlobalPerm != null) {
            finalStatusToSave = activeGlobalPerm.attendanceStatus;
            finalNotesToSave = activeGlobalPerm.reason;
            permIdToSave = activeGlobalPerm.id;
            permSourceToSave = 'institution_full_day';
            permTypeToSave = activeGlobalPerm.attendanceStatus;
            permStartToSave = activeGlobalPerm.startDate;
            permEndToSave = activeGlobalPerm.endDate;
            isManual = true;
            editedById = activeGlobalPerm.issuerId;
            editedByName = activeGlobalPerm.issuerName;
          } else if (perSlotPerms.isNotEmpty) {
            for (final slotPermDoc in perSlotPerms) {
              PermissionSlotDetail? overlappingPerm;
              for (final entry in compiledSlotMetadata.entries) {
                final sNum = int.tryParse(entry.key);
                if (sNum == null) continue;
                if (_doesSlotOverlapWithSession(
                  entry.value.timeRange,
                  targetSession.startTime,
                  targetSession.endTime,
                )) {
                  final resolved = slotPermDoc.resolveForSlot(sNum);
                  if (resolved != null) {
                    overlappingPerm = resolved;
                    break;
                  }
                }
              }

              if (overlappingPerm == null && inTime == null && rec == null) {
                for (final slotKey in compiledSlots.keys) {
                  final sNum = int.tryParse(slotKey);
                  if (sNum == null) continue;
                  final resolved = slotPermDoc.resolveForSlot(sNum);
                  if (resolved != null) {
                    overlappingPerm = resolved;
                    break;
                  }
                }
              }

              if (overlappingPerm != null) {
                finalStatusToSave = overlappingPerm.status;
                finalNotesToSave = overlappingPerm.note ?? slotPermDoc.reason;
                permIdToSave = slotPermDoc.id;
                permSourceToSave = 'institution_slot';
                permTypeToSave = overlappingPerm.status;
                permStartToSave = slotPermDoc.startDate;
                permEndToSave = slotPermDoc.endDate;
                isManual = true;
                editedById = slotPermDoc.issuerId;
                editedByName = slotPermDoc.issuerName;
                break;
              }
            }
          }
        }

        // PRIORITAS 3: Pertahankan manual override pada Soft Sync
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

        compiledData[studentUid] = CustomAttendanceStudentDetail(
          name: student.name ?? existingDetail?.name ?? AppHelper.translate('unknown'),
          nisn: existingDetail?.nisn,
          className: targetClass.name ?? existingDetail?.className ?? '-',
          classroomId: targetClass.id ?? existingDetail?.classroomId ?? '',
          checkIn: CustomCheckProcessDetail(
            time: inTime ?? existingDetail?.checkIn.time,
            status: inStatus != 'none' ? inStatus : (existingDetail?.checkIn.status ?? 'none'),
          ),
          checkOut: CustomCheckProcessDetail(
            time: outTime ?? existingDetail?.checkOut.time,
            status: outStatus != 'none' ? outStatus : (existingDetail?.checkOut.status ?? 'none'),
          ),
          finalStatus: finalStatusToSave,
          notes: finalNotesToSave,
          slots: compiledSlots,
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

      final recapModel = CustomAttendanceRecapModel(
        id: docId,
        sessionId: targetSession.id,
        sessionTitle: targetSession.title,
        category: targetSession.category,
        scheduleType: scheduleTypeOf(targetSession),
        dateKey: dateStr,
        classroomId: targetClass.id ?? '',
        className: targetClass.name ?? AppHelper.translate('unknown'),
        title: targetSession.title,
        date: Timestamp.fromDate(selectedDate.value),
        attendanceType: 'custom',
        requireCheckOut: targetSession.requireCheckOut,
        isFinalized: isFinal || (currentRecap.value?.isFinalized ?? false),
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
        earlyCount: counts.early,
        lateAndEarlyCount: counts.lateAndEarly,
        slotMetadata: compiledSlotMetadata,
        attendanceData: compiledData,
        listStudentId: classStudents.map((s) => s.userId!).toList(),
        recapLogs: [
          CustomRecapLog(
            action: isFinal ? 'final_recap' : 'sync_${isHardSync ? 'hard' : 'soft'}',
            userId: officerId,
            userName: officerName,
            timestamp: Timestamp.now(),
          ),
          if (currentRecap.value?.recapLogs != null) ...currentRecap.value!.recapLogs,
        ],
      );

      currentRecap.value = recapModel;
      hasUnsavedChanges.value = true;
      applyFilters();

      final String message = isHardSync
          ? AppHelper.translate(
              'hard_sync_applied_to_draft',
              args: [targetSession.title, targetClass.name ?? '-'],
            )
          : AppHelper.translate(
              'soft_sync_applied_to_draft',
              args: [targetSession.title, targetClass.name ?? '-'],
            );
      AppSnackbar.success(context, message);
    } catch (e) {
      debugPrint("Custom recap sync error: $e");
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
    final docRef = _currentRecapDocRef();
    if (docRef == null) return;

    isProcessingRecap.value = true;
    try {
      await docRef.delete();
      currentRecap.value = null;
      filteredStudentDetails.clear();
      hasUnsavedChanges.value = false;
      AppSnackbar.success(context, AppHelper.translate('recap_data_deleted'));
    } catch (e) {
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_delete_data')}: $e",
      );
    } finally {
      isProcessingRecap.value = false;
    }
  }
}
