import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Controller khusus untuk Rekapitulasi Kehadiran Kegiatan (Custom Attendance Recap),
/// terpisah sepenuhnya dari `InstitutionAttendanceRecapController` (Absensi Harian).
///
/// Mendukung:
/// - Pengelompokan & filter tipe jadwal:
///   1. `recurring` (Jadwal Rutin Mingguan)
///   2. `single` (Satu Tanggal / Single Date)
///   3. `date_range` (Rentang Tanggal / Date Range)
/// - Penyimpanan data rekap terpisah per tanggal & kelas menggunakan `CustomAttendanceRecapModel`
/// - Sinkronisasi otomatis perubahan manual ke koleksi record sesi (`getRecordsCollection`)
/// - Pembatasan hak akses berdasarkan `assignedOfficerIds` (jika kosong -> semua Guru/Staff,
///   jika terisi -> hanya Petugas yang ditugaskan, Admin, dan Principal).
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

  /// Apakah user saat ini diizinkan mengelola/mengubah rekap pada sesi yang dipilih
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
        // Filter berdasarkan hak akses petugas:
        // Jika assignedOfficerIds kosong -> semua guru/staff/admin/principal bisa akses.
        // Jika assignedOfficerIds ada -> hanya petugas yang ditugaskan, admin, dan principal.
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

  Future<void> _fetchRecapDataOnly() async {
    final s = selectedSession.value;
    final c = selectedClass.value;
    if (s == null || c == null || c.id == null) {
      currentRecap.value = null;
      filteredStudentDetails.clear();
      return;
    }

    if (!s.isActiveOnDate(selectedDate.value)) {
      currentRecap.value = null;
      filteredStudentDetails.clear();
      return;
    }

    final docRef = _currentRecapDocRef();
    if (docRef == null) return;

    final docSnap = await docRef.get();
    if (docSnap.exists) {
      currentRecap.value = CustomAttendanceRecapModel.fromFirestore(docSnap);
    } else {
      currentRecap.value = null;
    }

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
      if (activeFilters.isNotEmpty && !activeFilters.contains(detail.finalStatus)) {
        return false;
      }
      return true;
    }).toList();

    results.sort((a, b) => a.value.name.compareTo(b.value.name));
    filteredStudentDetails.assignAll(results);
  }

  Future<void> updateStudentStatus(
    String studentId,
    String newStatus,
    String? notes, {
    required bool isChanged,
    bool isManualOverride = true,
  }) async {
    if (currentRecap.value == null || !isChanged) return;
    if (!canManageCurrentSession) {
      AppSnackbar.error(
        context,
        AppHelper.translate('not_authorized_officer_modify_recap'),
      );
      return;
    }

    try {
      final officerId = _currentUserId ?? 'sys';
      final officerName = userController.userData.value?.name ?? AppHelper.translate('officer');

      final currentData = Map<String, CustomAttendanceStudentDetail>.from(
        currentRecap.value!.attendanceData,
      );
      if (currentData.containsKey(studentId)) {
        final oldDetail = currentData[studentId]!;
        currentData[studentId] = CustomAttendanceStudentDetail(
          name: oldDetail.name,
          nisn: oldDetail.nisn,
          className: oldDetail.className,
          classroomId: oldDetail.classroomId,
          checkIn: oldDetail.checkIn,
          checkOut: oldDetail.checkOut,
          finalStatus: newStatus,
          notes: notes?.trim().isEmpty == true ? null : notes?.trim(),
          isManualOverride: isManualOverride,
          editedById: isManualOverride ? officerId : null,
          editedByName: isManualOverride ? officerName : null,
        );
      }

      int present = 0, late = 0, sick = 0, permit = 0, absent = 0, early = 0;
      currentData.forEach((_, detail) {
        if (detail.finalStatus == 'present') {
          present++;
        } else if (detail.finalStatus == 'late') {
          late++;
        } else if (detail.finalStatus == 'sick') {
          sick++;
        } else if (detail.finalStatus == 'permission') {
          permit++;
        } else if (detail.finalStatus == 'absent') {
          absent++;
        } else if (detail.finalStatus == 'early') {
          early++;
        } else if (detail.finalStatus == 'late_and_early') {
          late++;
          early++;
        }
      });

      final newLog = CustomRecapLog(
        action: 'manual_edit_${currentData[studentId]?.name ?? studentId}',
        userId: officerId,
        userName: officerName,
        timestamp: Timestamp.now(),
      );
      final List<CustomRecapLog> currentLogs = List.from(currentRecap.value!.recapLogs)..add(newLog);

      final int lateAndEarly = currentData.values.where((d) => d.finalStatus == 'late_and_early').length;

      currentRecap.value = currentRecap.value!.copyWith(
        attendanceData: currentData,
        presentCount: present,
        lateCount: late,
        sickCount: sick,
        permitCount: permit,
        absentCount: absent,
        earlyCount: early,
        lateAndEarlyCount: lateAndEarly,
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

  /// Mengambil status asli dari record scan kegiatan atau perizinan siswa
  Future<Map<String, dynamic>> fetchRawStudentStatus(String studentId) async {
    final s = selectedSession.value;
    if (s == null) return {'status': 'absent', 'note': null};

    final dateStr = _dateKeyDdMmYyyy();
    final attendanceDateOnly = DateTime(
      selectedDate.value.year,
      selectedDate.value.month,
      selectedDate.value.day,
    );
    String rawStatus = 'absent';
    String? rawNote;

    final permSnap = await dbRefs.studentPermissionRef
        .where('student_id', isEqualTo: studentId)
        .where(
          'end_date',
          isGreaterThanOrEqualTo: Timestamp.fromDate(attendanceDateOnly),
        )
        .get();

    final List<StudentPermissionModel> activePerms = [];
    for (var doc in permSnap.docs) {
      final perm = StudentPermissionModel.fromFirestore(doc);
      if (perm.appliesToDate(attendanceDateOnly)) {
        activePerms.add(perm);
      }
    }

    final StudentPermissionModel? globalPerm = activePerms.firstWhereOrNull(
      (p) => p.isFullDay || p.affectDailyStatus,
    );

    if (globalPerm != null) {
      rawStatus = globalPerm.attendanceStatus;
      rawNote = globalPerm.reason;
    } else {
      final recSnap = await s.getRecordsCollection(dbRefs, dateStr).doc(studentId).get();
      if (recSnap.exists) {
        final rec = recSnap.data() as Map<String, dynamic>;
        rawStatus = rec['status'] ?? rec['check_in_status'] ?? 'present';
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
        rawStatus = 'absent';
      }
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

    // Sinkronkan status manual override ke koleksi records agar laporan & tab records selaras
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
            'scanned_by': detail.editedByName ?? 'Manual Recap Officer',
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

      final parallelQueries = await Future.wait([
        // [0] Siswa aktif di kelas
        dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: targetClass.id).where('admission_status', isEqualTo: 'active').get(),
        // [1] Perizinan Siswa
        dbRefs.studentPermissionRef.where('classroom_id', isEqualTo: targetClass.id).where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
        // [2] Record Scan Kegiatan (mendukung single, date_range, dan recurring melalui getRecordsCollection)
        targetSession.getRecordsCollection(dbRefs, dateStr).get(),
      ]);

      final admissionSnap = parallelQueries[0] as QuerySnapshot;
      final permissionSnap = parallelQueries[1] as QuerySnapshot;
      final recordsSnap = parallelQueries[2] as QuerySnapshot;

      final classStudents = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((s) => s.userId != null && s.userId!.isNotEmpty).toList();

      final Map<String, List<StudentPermissionModel>> activePermissionsByStudent = {};
      for (var doc in permissionSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.appliesToDate(attendanceDateOnly)) {
          activePermissionsByStudent.putIfAbsent(perm.studentId, () => []).add(perm);
        }
      }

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

        String computedFinalStatus = rec != null ? ((rec['status'] ?? rec['check_in_status'] ?? 'present').toString().toLowerCase()) : 'absent';
        if (computedFinalStatus == 'excused') {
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

        final List<StudentPermissionModel> studentPerms = activePermissionsByStudent[studentUid] ?? const [];
        final StudentPermissionModel? activePerm = studentPerms.firstWhereOrNull((p) => p.isFullDay || p.affectDailyStatus);

        String finalStatusToSave = computedFinalStatus;
        String? finalNotesToSave = computedNotes;
        bool isManual = false;
        String? editedById;
        String? editedByName;

        if (activePerm != null) {
          finalStatusToSave = activePerm.attendanceStatus;
          finalNotesToSave = activePerm.reason;
          isManual = true;
          editedById = activePerm.issuerId;
          editedByName = activePerm.issuerName;
        }

        if (!isManual && !isHardSync && existingDetail != null && existingDetail.isManualOverride) {
          finalStatusToSave = existingDetail.finalStatus;
          finalNotesToSave = existingDetail.notes;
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
          isManualOverride: isManual,
          editedById: isManual ? editedById : null,
          editedByName: isManual ? editedByName : null,
        );
      }

      int present = 0, late = 0, sick = 0, permit = 0, absent = 0, early = 0;
      compiledData.forEach((_, detail) {
        if (detail.finalStatus == 'present') {
          present++;
        } else if (detail.finalStatus == 'late') {
          late++;
        } else if (detail.finalStatus == 'sick') {
          sick++;
        } else if (detail.finalStatus == 'permission') {
          permit++;
        } else if (detail.finalStatus == 'absent') {
          absent++;
        } else if (detail.finalStatus == 'early') {
          early++;
        } else if (detail.finalStatus == 'late_and_early') {
          late++;
          early++;
        }
      });

      final officerId = _currentUserId ?? 'sys';
      final officerName = userController.userData.value?.name ?? AppHelper.translate('officer');

      final int lateAndEarlyCount = compiledData.values.where((d) => d.finalStatus == 'late_and_early').length;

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
        presentCount: present,
        lateCount: late,
        sickCount: sick,
        permitCount: permit,
        absentCount: absent,
        earlyCount: early,
        lateAndEarlyCount: lateAndEarlyCount,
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
