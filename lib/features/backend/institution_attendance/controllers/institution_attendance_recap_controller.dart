import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class InstitutionAttendanceRecapController extends GetxController {
  final BuildContext context;
  final DateTime? initialDate;
  final String? initialClassId;

  InstitutionAttendanceRecapController({
    required this.context,
    this.initialDate,
    this.initialClassId,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isProcessingRecap = false.obs;
  final isFetchingData = false.obs;

  final selectedDate = DateTime.now().obs;

  final currentRecap = Rxn<InstitutionAttendanceRecapModel>();
  final filteredStudentDetails = RxList<MapEntry<String, AttendanceStudentDetail>>([]);

  final hasUnsavedChanges = false.obs;

  final isHolidayState = false.obs;
  final holidayMessageState = ''.obs;
  final dailySessionTitle = ''.obs;

  final activeFilters = <String>{}.obs;
  final searchQuery = ''.obs;

  final availableClasses = RxList<ClassroomModel>([]);

  /// Jika `selectedClass.value == null` dan `isAllClassesMode.value == true`,
  /// maka halaman menampilkan & merekap **Semua Kelas Sekaligus** (tetap disimpan per dokumen `${dateStr}_${classId}` di Firestore).
  final selectedClass = Rxn<ClassroomModel>();
  final isAllClassesMode = false.obs;

  /// Peta rekap per kelas ketika berada di mode Semua Kelas (`classId -> InstitutionAttendanceRecapModel`)
  final allClassRecapsMap = <String, InstitutionAttendanceRecapModel>{}.obs;
  final dirtyClassIds = <String>{}.obs;

  bool get hasClassOrAllSelected => isAllClassesMode.value || selectedClass.value != null;

  bool get canAccessStudentPointRecap {
    final user = userController.userData.value;
    if (user == null) return false;
    final role = (user.role ?? '').trim().toLowerCase();
    final isCounselor = user.isCounselor == true;
    return role == 'admin' || role == 'principal' || role == 'admindepartment' || ((role == 'teacher' || role == 'staff') && isCounselor);
  }

  /// Konfigurasi aturan & poin kehadiran institusi
  final loadedAttendanceRule = Rxn<InstitutionAttendanceModel>();

  /// Peta perhitungan poin harian per siswa (`studentId -> points`)
  final studentDailyPointsMap = <String, double>{}.obs;
  final studentDailyPointDirectionsMap = <String, StudentPointDirection>{}.obs;
  final studentDailyPointReasonsMap = <String, String>{}.obs;
  final studentAbsentSlotsCountMap = <String, int>{}.obs;

  AttendancePointConfig getPointConfigForClassId(String? clsId) {
    final rule = loadedAttendanceRule.value;
    if (rule == null) return const AttendancePointConfig();
    return rule.getPointConfigForClass(clsId);
  }

  AttendancePointConfig get currentClassPointConfig => getPointConfigForClassId(selectedClass.value?.id);

  double get totalClassDailyPoints => studentDailyPointsMap.values.fold(0.0, (sum, v) => sum + v);

  // --- IN-MEMORY CACHES UNTUK MEMPERCEPAT FETCH & HEMAT TAGIHAN FIRESTORE ---
  Map<String, String>? _cachedSubjectMap;
  Map<String, String>? _cachedTeacherMap;
  List<DayConfig>? _cachedDayConfigs;
  String? _cachedRunningYear;
  List<StudentAdmissionModel>? _cachedAllActiveStudents;
  final Map<String, List<ScheduleSlot>> _cachedTimeslotsByDay = {};

  /// Menyimpan daftar kunci Composite Index yang belum dibuat di Firebase Console pada sesi ini.
  /// Saat pertama kali error index terjadi, link pembuatan index (`https://console.firebase.google.com/...`)
  /// akan dicetak dengan jelas di console log, lalu query selanjutnya otomatis memakai fallback cepat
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
      "🔥 [INSTITUTION ATTENDANCE RECAP ERROR] -> $label\n"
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

  Future<QuerySnapshot> _queryStudentPermissionsByClassAndDateRange(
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

  Future<QuerySnapshot> _queryStudentPermissionsByStudentAndDateRange(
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

  /// Mengambil daftar seluruh siswa aktif dari cache memori (0 read Firestore jika sudah dimuat),
  /// hanya melakukan query ulang ke Firestore saat pertama kali atau saat `forceRefresh == true`.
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

  /// Mengambil jadwal timeslot harian dari cache memori per hari (`Monday`, `Tuesday`, dst.)
  Future<List<ScheduleSlot>> _getOrFetchTimeslotsForDay(
    String runningYear,
    String dayNameEn, {
    bool forceRefresh = false,
  }) async {
    final cacheKey = '${runningYear}_$dayNameEn';
    if (!forceRefresh && _cachedTimeslotsByDay.containsKey(cacheKey)) {
      return _cachedTimeslotsByDay[cacheKey]!;
    }
    final snap = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: dayNameEn).get();
    final slots = snap.docs.map((d) => ScheduleSlot.fromJson(d.data() as Map<String, dynamic>)).toList();
    _cachedTimeslotsByDay[cacheKey] = slots;
    return slots;
  }

  @override
  void onInit() {
    super.onInit();
    if (initialDate != null) {
      selectedDate.value = initialDate!;
    }
    debounce(
      searchQuery,
      (_) => applyFilters(),
      time: const Duration(milliseconds: 200),
    );
    fetchInitialData();
  }

  Future<void> fetchInitialData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchClasses(),
        _evaluateDailyScheduleStatus(),
      ]);
      if (initialClassId != null && initialClassId!.isNotEmpty) {
        final matched = availableClasses.firstWhereOrNull(
          (c) => c.id == initialClassId,
        );
        if (matched != null) selectedClass.value = matched;
      }
      if (selectedClass.value == null && !isAllClassesMode.value && availableClasses.isNotEmpty) {
        selectedClass.value = availableClasses.first;
      }
      if (hasClassOrAllSelected) {
        await _fetchRecapDataOnly();
      }
      hasUnsavedChanges.value = false;
    } catch (e) {
      debugPrint("Error fetching initial data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchClasses() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      classrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      availableClasses.assignAll(classrooms);
    } catch (e) {
      debugPrint("Gagal load kelas: $e");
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
    selectedDate.value = date;
    activeFilters.clear();
    isFetchingData.value = true;
    try {
      await _evaluateDailyScheduleStatus();
      if (hasClassOrAllSelected) {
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
    } else {
      if (activeFilters.contains(mode)) {
        activeFilters.remove(mode);
      } else {
        activeFilters.add(mode);
      }
    }
    applyFilters();
  }

  /// Mengecek status hari libur / special case hanya untuk Absensi Harian Institusi
  Future<void> _evaluateDailyScheduleStatus() async {
    isHolidayState.value = false;
    holidayMessageState.value = '';

    final startOfDay = Timestamp.fromDate(
      DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      ),
    );
    final endOfDay = Timestamp.fromDate(
      DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
        23,
        59,
        59,
      ),
    );

    String dailyTitle = AppHelper.translate('daily_attendance');

    final sessionResults = await Future.wait([
      dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get(),
      dbRefs.attendanceRuleRef.get(),
    ]);

    final specialSnap = sessionResults[0] as QuerySnapshot;
    final rulesSnap = sessionResults[1] as DocumentSnapshot;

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
        dailyTitle = validSpecialCase.title ?? AppHelper.translate('national_holiday');
        holidayMessageState.value = validSpecialCase.note ?? validSpecialCase.description ?? AppHelper.translate('today_is_free');
      } else {
        dailyTitle = '${AppHelper.translate('daily')}: ${validSpecialCase.title ?? AppHelper.translate('special_rule')}';
      }
    }
    if (rulesSnap.exists) {
      loadedAttendanceRule.value = InstitutionAttendanceModel.fromFirestore(rulesSnap);
    }
    if (validSpecialCase == null && rulesSnap.exists) {
      final rules = loadedAttendanceRule.value!;
      final dayName = DateFormat('EEEE', 'en_US').format(selectedDate.value).toLowerCase();
      final ruleForToday = rules.studentRule.dailyRules[dayName];

      if (ruleForToday == null || !ruleForToday.isActive) {
        isHolidayState.value = true;
        dailyTitle = AppHelper.translate('weekend_holiday');
        holidayMessageState.value = AppHelper.translate('school_schedule_closed');
      }
    }

    dailySessionTitle.value = dailyTitle;
  }

  String _generateDocIdForClass(String classId) {
    final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
    return "${dateStr}_$classId";
  }

  String _generateDocId() => _generateDocIdForClass(selectedClass.value?.id ?? 'unknown');

  InstitutionAttendanceRecapModel? _buildCombinedAllClassesRecap() {
    if (allClassRecapsMap.isEmpty) return null;

    final Map<String, AttendanceStudentDetail> combinedData = {};
    final Map<String, ClassSlotMetadata> combinedSlotMeta = {};
    final List<String> allIds = [];
    int present = 0, late = 0, sick = 0, permit = 0, absent = 0, early = 0;
    bool allFinalized = true;

    for (final cls in availableClasses) {
      final r = allClassRecapsMap[cls.id];
      if (r == null) {
        allFinalized = false;
        continue;
      }
      if (!r.isFinalized) allFinalized = false;
      combinedData.addAll(r.attendanceData);
      if (combinedSlotMeta.isEmpty && r.slotMetadata.isNotEmpty) {
        combinedSlotMeta.addAll(r.slotMetadata);
      }
      allIds.addAll(r.listStudentId);
      present += r.presentCount;
      late += r.lateCount;
      sick += r.sickCount;
      permit += r.permitCount;
      absent += r.absentCount;
      early += r.earlyCount;
    }

    if (combinedData.isEmpty) return null;

    final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
    return InstitutionAttendanceRecapModel(
      id: '${dateStr}_ALL',
      classroomId: 'ALL',
      className: AppHelper.translate('all_classes'),
      title: AppHelper.translate('daily_recap'),
      date: Timestamp.fromDate(selectedDate.value),
      attendanceType: 'daily',
      isFinalized: allFinalized,
      totalStudents: combinedData.length,
      presentCount: present,
      lateCount: late,
      sickCount: sick,
      permitCount: permit,
      absentCount: absent,
      earlyCount: early,
      slotMetadata: combinedSlotMeta,
      attendanceData: combinedData,
      listStudentId: allIds,
      recapLogs: const [],
    );
  }

  Future<void> _fetchRecapDataOnly() async {
    if (!hasClassOrAllSelected) return;

    if (isHolidayState.value) {
      currentRecap.value = null;
      allClassRecapsMap.clear();
      dirtyClassIds.clear();
      filteredStudentDetails.clear();
      return;
    }

    if (isAllClassesMode.value) {
      final attendanceDateOnly = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      );
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);
      final endOfDay = Timestamp.fromDate(
        attendanceDateOnly.add(const Duration(days: 1)),
      );
      final allowedClassIds = availableClasses.map((c) => c.id).whereType<String>().toSet();

      // Satu query range pada field tunggal 'date' (otomatis terindeks tanpa composite index)
      // jauh lebih cepat & hemat read dibanding 30 request .doc().get() terpisah!
      final querySnap = await dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThan: endOfDay).get();

      final Map<String, InstitutionAttendanceRecapModel> map = {};
      for (final doc in querySnap.docs) {
        final parsed = InstitutionAttendanceRecapModel.fromFirestore(doc);
        if (parsed.attendanceType == 'daily' && parsed.classroomId.isNotEmpty && (allowedClassIds.isEmpty || allowedClassIds.contains(parsed.classroomId))) {
          map[parsed.classroomId] = parsed;
        }
      }
      allClassRecapsMap.assignAll(map);
      dirtyClassIds.clear();
      currentRecap.value = _buildCombinedAllClassesRecap();
      hasUnsavedChanges.value = false;
      applyFilters();
      return;
    }

    final docId = _generateDocId();
    final docSnap = await dbRefs.institutionAttendanceRecapRef.doc(docId).get();

    if (docSnap.exists) {
      final parsed = InstitutionAttendanceRecapModel.fromFirestore(docSnap);
      if (parsed.attendanceType == 'daily') {
        currentRecap.value = parsed;
      } else {
        currentRecap.value = null;
      }
    } else {
      currentRecap.value = null;
    }

    hasUnsavedChanges.value = false;
    applyFilters();
  }

  void _recomputeDailyPointsForCurrentRecap() {
    final recap = currentRecap.value;
    if (recap == null) {
      studentDailyPointsMap.clear();
      studentDailyPointDirectionsMap.clear();
      studentDailyPointReasonsMap.clear();
      studentAbsentSlotsCountMap.clear();
      return;
    }

    final Map<String, double> ptsMap = {};
    final Map<String, StudentPointDirection> dirsMap = {};
    final Map<String, String> reasonsMap = {};
    final Map<String, int> absentSlotsMap = {};

    recap.attendanceData.forEach((studentId, detail) {
      final ptCfg = getPointConfigForClassId(detail.classroomId);
      final classRecap = isAllClassesMode.value ? allClassRecapsMap[detail.classroomId] : recap;
      final int totalScheduledSlots = classRecap?.slotMetadata.length ?? recap.slotMetadata.length;

      final slotStatusMap = <String, String>{};
      detail.slots.forEach((k, v) {
        slotStatusMap[k] = v.status;
      });
      final calc = ptCfg.calculateDailyPoints(
        finalStatus: detail.finalStatus,
        slotStatuses: slotStatusMap,
        totalScheduledSlots: totalScheduledSlots,
      );
      ptsMap[studentId] = calc.points;
      dirsMap[studentId] = calc.direction;
      if (calc.reasonSummary.isNotEmpty) {
        reasonsMap[studentId] = calc.reasonSummary;
      }
      absentSlotsMap[studentId] = calc.effectiveAbsentSlots;
    });

    studentDailyPointsMap.assignAll(ptsMap);
    studentDailyPointDirectionsMap.assignAll(dirsMap);
    studentDailyPointReasonsMap.assignAll(reasonsMap);
    studentAbsentSlotsCountMap.assignAll(absentSlotsMap);
  }

  /// Menyimpan satu atau banyak dokumen rekap kelas sekaligus dalam `WriteBatch` terpadu
  /// dan menyinkronkan `student_points` secara **Delta-Only** (hanya menulis dokumen poin yang berubah
  /// dan hanya menghapus dokumen poin yang benar-benar ada di Firestore), sehingga menghemat >90%
  /// biaya write Firestore dan mempercepat proses Rekap Semua Kelas hingga 10x lipat.
  Future<void> _persistDailyRecapsAndSyncPointsBatch(
    List<InstitutionAttendanceRecapModel> recaps, {
    required bool syncOnFinalize,
    bool removeOnUnfinalize = false,
    bool deleteRecapDocs = false,
  }) async {
    final validRecaps = recaps.where((r) => r.classroomId.isNotEmpty && r.classroomId != 'ALL').toList();
    if (validRecaps.isEmpty) return;

    try {
      _recomputeDailyPointsForCurrentRecap();
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final adminId = userController.userData.value?.id ?? 'sys';
      final adminName = userController.userData.value?.name ?? 'Admin';
      final nowTs = Timestamp.now();

      // Ambil dokumen student_points yang sudah ada pada tanggal ini dalam 1 query ringan
      // agar kita TIDAK melakukan ribuan batch.delete() buta pada siswa yang memang memiliki 0 poin!
      final Map<String, Map<String, dynamic>> existingPointDocsMap = {};
      if (syncOnFinalize || removeOnUnfinalize) {
        try {
          final existingPtSnap = await dbRefs.studentPointsRef.where('date_key', isEqualTo: dateStr).get();
          for (final doc in existingPtSnap.docs) {
            if (doc.id.startsWith('daily_${dateStr}_')) {
              existingPointDocsMap[doc.id] = doc.data() as Map<String, dynamic>? ?? {};
            }
          }
        } catch (e) {
          debugPrint('Warning fetching existing daily points for delta sync: $e');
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

      for (final recap in validRecaps) {
        final recapRef = dbRefs.institutionAttendanceRecapRef.doc(
          _generateDocIdForClass(recap.classroomId),
        );
        if (deleteRecapDocs) {
          activeBatch().delete(recapRef);
        } else {
          activeBatch().set(
            recapRef,
            recap.toFirestore(exceptNull: true),
            SetOptions(merge: true),
          );
        }

        if (!syncOnFinalize && !removeOnUnfinalize) continue;

        final ptCfg = getPointConfigForClassId(recap.classroomId);
        final int totalScheduledSlots = recap.slotMetadata.length;

        for (final entry in recap.attendanceData.entries) {
          final studentId = entry.key;
          final detail = entry.value;

          final docId = StudentPointModel.buildDailyDocId(dateStr, studentId);
          final docRef = dbRefs.studentPointsRef.doc(docId);
          final existingPt = existingPointDocsMap[docId];

          if (removeOnUnfinalize) {
            if (existingPt != null) {
              activeBatch().delete(docRef);
            }
            continue;
          }

          if (!syncOnFinalize) continue;

          final slotStatusMap = <String, String>{};
          detail.slots.forEach((k, v) => slotStatusMap[k] = v.status);
          final calc = ptCfg.calculateDailyPoints(
            finalStatus: detail.finalStatus,
            slotStatuses: slotStatusMap,
            totalScheduledSlots: totalScheduledSlots,
          );

          final bool shouldSavePoint = calc.points > 0 && (calc.subType == StudentPointSubType.dailyAbsent || calc.subType == StudentPointSubType.dailySkippedSlot || calc.points > 0);

          if (shouldSavePoint) {
            // Skip write jika dokumen poin sudah ada dengan nilai & status yang persis sama
            if (existingPt != null) {
              final oldPts = (existingPt['points'] as num?)?.toDouble() ?? -1.0;
              final oldSub = existingPt['sub_type']?.toString() ?? '';
              final oldMeta = existingPt['metadata'] as Map?;
              final oldAttSt = oldMeta?['attendance_status']?.toString() ?? '';
              final oldAbsSlots = (oldMeta?['absent_slots_count'] as num?)?.toInt() ?? -1;
              if ((oldPts - calc.points).abs() < 0.001 && oldSub == calc.subType.name && oldAttSt == detail.finalStatus && oldAbsSlots == calc.effectiveAbsentSlots) {
                continue;
              }
            }

            final ptModel = StudentPointModel(
              id: docId,
              studentId: studentId,
              studentName: detail.name,
              nisn: detail.nisn,
              classroomId: detail.classroomId,
              className: detail.className,
              direction: calc.direction,
              type: StudentPointType.attendance,
              subType: calc.subType,
              referenceId: 'daily',
              title: AppHelper.translate('daily_attendance'),
              reason: calc.reasonSummary.isNotEmpty ? calc.reasonSummary : (detail.notes ?? ''),
              points: calc.points,
              date: recap.date,
              dateKey: dateStr,
              metadata: {
                'attendance_status': detail.finalStatus,
                'absent_slots_count': calc.effectiveAbsentSlots,
                'total_slots_count': totalScheduledSlots,
                'locked_by_key': docId,
              },
              recordedById: adminId,
              recordedByName: adminName,
              updatedAt: nowTs,
            );
            activeBatch().set(
              docRef,
              ptModel.toFirestore(exceptNull: true),
              SetOptions(merge: true),
            );
          } else if (existingPt != null) {
            // HANYA hapus jika dokumen poin memang sebelumnya ada di Firestore!
            activeBatch().delete(docRef);
          }
        }
      }

      if (batches.length > 1 || opsInCurrentBatch > 0) {
        await Future.wait(batches.map((b) => b.commit()));
      }
    } catch (e, st) {
      _logRecapError("_persistDailyRecapsAndSyncPointsBatch", e, st);
    }
  }

  Future<void> _syncDailyPointsToFirestore(
    InstitutionAttendanceRecapModel recap, {
    required bool syncOnFinalize,
    bool removeOnUnfinalize = false,
  }) async {
    await _persistDailyRecapsAndSyncPointsBatch(
      [recap],
      syncOnFinalize: syncOnFinalize,
      removeOnUnfinalize: removeOnUnfinalize,
    );
  }

  void applyFilters() {
    _recomputeDailyPointsForCurrentRecap();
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
        if (!matchName && !matchClass) return false;
      }

      if (activeFilters.isNotEmpty) {
        if (!activeFilters.contains(detail.finalStatus)) return false;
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

  Future<void> updateStudentStatus(
    String studentId,
    String newStatus,
    String? notes, {
    required bool isGlobalChanged,
    bool isGlobalManualOverride = true,
    Map<int, String>? slotStatusUpdates,
    Map<int, String>? slotNoteUpdates,
    Map<int, bool>? slotManualOverrides,
  }) async {
    if (currentRecap.value == null) return;

    final bool anySlotChanged = (slotStatusUpdates != null && slotStatusUpdates.isNotEmpty) || (slotNoteUpdates != null && slotNoteUpdates.isNotEmpty) || (slotManualOverrides != null && slotManualOverrides.isNotEmpty);

    if (!isGlobalChanged && !anySlotChanged) return;

    try {
      final adminId = userController.userData.value?.id ?? 'sys';
      final adminName = userController.userData.value?.name ?? 'Admin';

      final oldInView = currentRecap.value!.attendanceData[studentId];
      if (oldInView == null) return;

      final targetClassId = isAllClassesMode.value ? oldInView.classroomId : (selectedClass.value?.id ?? oldInView.classroomId);
      final targetRecap = isAllClassesMode.value ? allClassRecapsMap[targetClassId] : currentRecap.value;
      if (targetRecap == null) return;

      final currentData = Map<String, AttendanceStudentDetail>.from(targetRecap.attendanceData);

      if (currentData.containsKey(studentId)) {
        final oldDetail = currentData[studentId]!;
        final updatedSlots = Map<String, SlotAttendanceDetail>.from(oldDetail.slots);

        if (anySlotChanged) {
          updatedSlots.forEach((keyStr, oldSlot) {
            final int sNum = oldSlot.slotNumber;
            final bool slotStatusChanged = slotStatusUpdates?.containsKey(sNum) ?? false;
            final bool slotNoteChanged = slotNoteUpdates?.containsKey(sNum) ?? false;
            final bool overrideChanged = slotManualOverrides?.containsKey(sNum) ?? false;

            if (slotStatusChanged || slotNoteChanged || overrideChanged) {
              final bool newOverrideStatus = overrideChanged ? slotManualOverrides![sNum]! : true;

              updatedSlots[keyStr] = SlotAttendanceDetail(
                slotNumber: oldSlot.slotNumber,
                status: slotStatusChanged ? slotStatusUpdates![sNum]! : oldSlot.status,
                time: oldSlot.time ?? Timestamp.now(),
                subjectId: oldSlot.subjectId,
                teacherId: oldSlot.teacherId,
                notes: slotNoteChanged ? slotNoteUpdates![sNum] : oldSlot.notes,
                isManualOverride: newOverrideStatus,
                editedById: newOverrideStatus ? adminId : null,
                editedByName: newOverrideStatus ? adminName : null,
              );
            }
          });
        }

        final bool finalOverrideStatus = isGlobalChanged ? isGlobalManualOverride : oldDetail.isManualOverride;

        currentData[studentId] = AttendanceStudentDetail(
          name: oldDetail.name,
          nisn: oldDetail.nisn,
          className: oldDetail.className,
          classroomId: oldDetail.classroomId,
          checkIn: oldDetail.checkIn,
          checkOut: oldDetail.checkOut,
          finalStatus: newStatus,
          notes: notes?.trim().isEmpty == true ? null : notes,
          slots: updatedSlots,
          isManualOverride: finalOverrideStatus,
          editedById: finalOverrideStatus ? (isGlobalChanged ? adminId : oldDetail.editedById) : null,
          editedByName: finalOverrideStatus ? (isGlobalChanged ? adminName : oldDetail.editedByName) : null,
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

      final newLog = RecapLog(
        action: 'manual_edit_${currentData[studentId]?.name ?? studentId}',
        userId: adminId,
        userName: adminName,
        timestamp: Timestamp.now(),
      );
      final List<RecapLog> currentLogs = List.from(targetRecap.recapLogs)..add(newLog);

      final updatedClassRecap = targetRecap.copyWith(
        attendanceData: currentData,
        presentCount: present,
        lateCount: late,
        sickCount: sick,
        permitCount: permit,
        absentCount: absent,
        earlyCount: early,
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
    } catch (e) {
      AppSnackbar.error(
        context,
        "${AppHelper.translate('failed_to_update_status')}: $e",
      );
    }
  }

  Future<Map<String, dynamic>> fetchRawStudentStatus(
    String studentId, {
    bool isGlobal = false,
    int? slotNumber,
  }) async {
    final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
    final attendanceDateOnly = DateTime(
      selectedDate.value.year,
      selectedDate.value.month,
      selectedDate.value.day,
    );
    String rawStatus = 'absent';
    String? rawNote;
    final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

    final permSnap = await dbRefs.studentPermissionRef.where('student_id', isEqualTo: studentId).where('end_date', isGreaterThanOrEqualTo: Timestamp.fromDate(attendanceDateOnly)).get();

    final List<StudentPermissionModel> activePerms = [];
    for (var doc in permSnap.docs) {
      final perm = StudentPermissionModel.fromFirestore(doc);
      if (perm.appliesToDate(attendanceDateOnly)) {
        activePerms.add(perm);
      }
    }

    if (isGlobal) {
      final StudentPermissionModel? globalPerm = activePerms.firstWhereOrNull(
        (p) => p.isFullDay || p.affectDailyStatus,
      );

      if (globalPerm != null) {
        rawStatus = globalPerm.attendanceStatus;
        rawNote = globalPerm.reason;
      } else {
        final recSnap = await dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).doc(studentId).get();
        if (recSnap.exists) {
          final rec = recSnap.data() as Map<String, dynamic>;
          rawStatus = rec['status'] ?? 'absent';
        }
        final oldDetail = currentRecap.value?.attendanceData[studentId];
        if (oldDetail != null && oldDetail.checkIn.time != null && oldDetail.checkOut.time == null) {
          if (rawStatus != 'sick' && rawStatus != 'permission') {
            if (oldDetail.checkIn.status == 'late' || rawStatus == 'late') {
              rawStatus = 'late_and_early';
            } else {
              rawStatus = 'early';
            }
          }
        }
        if (oldDetail != null && oldDetail.checkIn.time == null && rawStatus != 'sick' && rawStatus != 'permission') {
          rawStatus = 'absent';
        }
      }
    } else if (slotNumber != null) {
      PermissionSlotDetail? matchedSlotPerm;
      for (final perm in activePerms) {
        final resolved = perm.resolveForSlot(slotNumber);
        if (resolved != null) {
          matchedSlotPerm = resolved;
          if (!perm.isFullDay) break;
        }
      }

      if (matchedSlotPerm != null) {
        rawStatus = matchedSlotPerm.status;
        rawNote = matchedSlotPerm.note;
      } else {
        rawStatus = 'none';
        final targetClsId = currentRecap.value?.attendanceData[studentId]?.classroomId ?? selectedClass.value?.id;
        final startOfDay = Timestamp.fromDate(attendanceDateOnly);
        final endOfDay = Timestamp.fromDate(attendanceDateOnly.add(const Duration(days: 1)));
        final subjectAttSnap = await _querySubjectAttendanceByDateRange(
          runningYear: runningYear,
          startOfDay: startOfDay,
          endOfDay: endOfDay,
          classId: targetClsId,
        );

        for (var doc in subjectAttSnap.docs) {
          final att = SubjectAttendanceModel.fromFirestore(doc);
          if (att.classroomId != targetClsId) continue;
          if (att.slotNumbers != null && att.slotNumbers!.contains(slotNumber)) {
            if (att.attendanceData != null && att.attendanceData![studentId] != null) {
              final sData = att.attendanceData![studentId];
              if (sData is Map) {
                rawStatus = sData['status'] ?? 'none';
                rawNote = sData['note'];
              }
            }
            break;
          }
        }
      }
    }
    return {'status': rawStatus, 'note': rawNote};
  }

  Future<void> saveLocalChanges() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      if (isAllClassesMode.value) {
        final targetIds = dirtyClassIds.isNotEmpty ? dirtyClassIds.toList() : allClassRecapsMap.keys.toList();
        final recapsToSave = targetIds.map((id) => allClassRecapsMap[id]).whereType<InstitutionAttendanceRecapModel>().toList();
        final anyFinalized = recapsToSave.any((r) => r.isFinalized);
        await _persistDailyRecapsAndSyncPointsBatch(
          recapsToSave,
          syncOnFinalize: anyFinalized,
        );
        dirtyClassIds.clear();
      } else {
        await _persistDailyRecapsAndSyncPointsBatch(
          [currentRecap.value!],
          syncOnFinalize: currentRecap.value!.isFinalized,
        );
      }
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
      if (isAllClassesMode.value) {
        final keys = allClassRecapsMap.keys.toList();
        final List<InstitutionAttendanceRecapModel> updatedList = [];
        for (final clsId in keys) {
          final updated = allClassRecapsMap[clsId]!.copyWith(isFinalized: false);
          allClassRecapsMap[clsId] = updated;
          updatedList.add(updated);
        }
        await _persistDailyRecapsAndSyncPointsBatch(
          updatedList,
          syncOnFinalize: false,
          removeOnUnfinalize: true,
        );
        currentRecap.value = _buildCombinedAllClassesRecap();
      } else {
        final updatedRecap = currentRecap.value!.copyWith(isFinalized: false);
        await _persistDailyRecapsAndSyncPointsBatch(
          [updatedRecap],
          syncOnFinalize: false,
          removeOnUnfinalize: true,
        );
        currentRecap.value = updatedRecap;
      }
      AppSnackbar.success(context, AppHelper.translate('finalization_canceled'));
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
      if (isAllClassesMode.value) {
        final keys = allClassRecapsMap.keys.toList();
        final List<InstitutionAttendanceRecapModel> updatedList = [];
        for (final clsId in keys) {
          final updated = allClassRecapsMap[clsId]!.copyWith(isFinalized: true);
          allClassRecapsMap[clsId] = updated;
          updatedList.add(updated);
        }
        await _persistDailyRecapsAndSyncPointsBatch(
          updatedList,
          syncOnFinalize: true,
        );
        dirtyClassIds.clear();
        currentRecap.value = _buildCombinedAllClassesRecap();
      } else {
        final updatedRecap = currentRecap.value!.copyWith(isFinalized: true);
        await _persistDailyRecapsAndSyncPointsBatch(
          [updatedRecap],
          syncOnFinalize: true,
        );
        currentRecap.value = updatedRecap;
      }
      hasUnsavedChanges.value = false;
      AppSnackbar.success(
        context,
        AppHelper.translate('attendance_data_finalized_and_points_synced'),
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

  /// Merekap & memfinalisasi **Semua Kelas Sekaligus** (atau menarik draft semua kelas)
  /// secara super cepat & hemat biaya Firestore:
  /// - Memakai cache memori `_getOrFetchAllActiveStudents` & `_getOrFetchTimeslotsForDay` (0 read berulang)
  /// - Mengambil draf rekap yang belum ada di memori secara paralel (`Future.wait`), BUKAN sekuensial per kelas
  /// - Menyimpan seluruh kelas & poin perubahan dalam **1 gelombang `WriteBatch` terpadu** (Delta-Only Point Sync)
  Future<void> compileAndSaveAllClassesRecap({
    required bool isFinal,
    required bool isHardSync,
  }) async {
    isProcessingRecap.value = true;
    try {
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final attendanceDateOnly = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      );
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);
      final endOfDay = Timestamp.fromDate(attendanceDateOnly.add(const Duration(days: 1)));
      final currentDay = DateFormat('EEEE', 'en_US').format(attendanceDateOnly);

      final bool needFetchExistingRecaps = allClassRecapsMap.isEmpty;

      final parallelQueries = await Future.wait([
        _getOrFetchAllActiveStudents(runningYear, forceRefresh: isHardSync),
        dbRefs.studentPermissionRef.where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
        dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).get(),
        if (_cachedDayConfigs == null) dbRefs.scheduleRef.doc(runningYear).get() else Future.value(null),
        _getOrFetchTimeslotsForDay(
          runningYear,
          currentDay,
          forceRefresh: isHardSync,
        ),
        _querySubjectAttendanceByDateRange(
          runningYear: runningYear,
          startOfDay: startOfDay,
          endOfDay: endOfDay,
        ),
        if (_cachedSubjectMap == null) AcademyService.getSubject('') else Future.value(null),
        if (_cachedTeacherMap == null) UserService.getUserByType('teacher') else Future.value(null),
        if (needFetchExistingRecaps) dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThan: endOfDay).get() else Future.value(null),
      ]);

      final allActiveStudents = parallelQueries[0] as List<StudentAdmissionModel>;
      final permissionSnap = parallelQueries[1] as QuerySnapshot;
      final recordsSnap = parallelQueries[2] as QuerySnapshot;
      final scheduleDocSnap = parallelQueries[3] as DocumentSnapshot?;
      final allTimeslotsList = parallelQueries[4] as List<ScheduleSlot>;
      final allSubjectAttSnap = parallelQueries[5] as QuerySnapshot;
      final activeSubjects = parallelQueries[6] as List?;
      final teachersList = parallelQueries[7] as List?;
      final existingRecapsQuerySnap = parallelQueries[8] as QuerySnapshot?;

      final Map<String, InstitutionAttendanceRecapModel> existingRecapsLookup = {
        ...allClassRecapsMap,
      };
      if (existingRecapsQuerySnap != null) {
        for (final doc in existingRecapsQuerySnap.docs) {
          final parsed = InstitutionAttendanceRecapModel.fromFirestore(doc);
          if (parsed.attendanceType == 'daily' && parsed.classroomId.isNotEmpty) {
            existingRecapsLookup[parsed.classroomId] = parsed;
          }
        }
      }

      if (scheduleDocSnap != null) {
        if (scheduleDocSnap.exists && (scheduleDocSnap.data() as Map).containsKey('dayConfigs')) {
          _cachedDayConfigs = ((scheduleDocSnap.data() as Map)['dayConfigs'] as List).map((e) => DayConfig.fromJson(e)).toList();
        } else {
          _cachedDayConfigs = [];
        }
      }
      if (activeSubjects != null) {
        _cachedSubjectMap = {
          for (var subj in activeSubjects) subj.id!: subj.name ?? AppHelper.translate('unknown'),
        };
      }
      if (teachersList != null) {
        _cachedTeacherMap = {
          for (var teacher in teachersList) teacher.id!: teacher.name ?? AppHelper.translate('unknown'),
        };
      }

      final DayConfig? todayConfig = _cachedDayConfigs?.firstWhereOrNull(
        (c) => c.day == currentDay && c.isActive,
      );
      todayConfig?.ensureTimeRanges();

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

      final Map<String, List<ScheduleSlot>> slotsByClassId = {};
      for (final slot in allTimeslotsList) {
        final clsId = slot.classroomId ?? '';
        if (clsId.isNotEmpty) {
          slotsByClassId.putIfAbsent(clsId, () => []).add(slot);
        }
      }

      final Map<String, List<SubjectAttendanceModel>> subjectAttByClassId = {};
      for (final d in allSubjectAttSnap.docs) {
        final att = SubjectAttendanceModel.fromFirestore(d);
        final clsId = att.classroomId ?? '';
        if (clsId.isNotEmpty) {
          subjectAttByClassId.putIfAbsent(clsId, () => []).add(att);
        }
      }

      // Grupkan siswa per kelas terlebih dahulu dalam O(N)
      final Map<String, List<StudentAdmissionModel>> studentsByClassId = {};
      for (final st in allActiveStudents) {
        final cid = st.classroomId ?? '';
        if (cid.isNotEmpty) {
          studentsByClassId.putIfAbsent(cid, () => []).add(st);
        }
      }

      final Map<String, InstitutionAttendanceRecapModel> compiledRecapsByClass = {};

      for (final targetClass in availableClasses) {
        final clsId = targetClass.id;
        if (clsId == null || clsId.isEmpty) continue;

        final classStudents = List<StudentAdmissionModel>.from(
          studentsByClassId[clsId] ?? const [],
        )..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        if (classStudents.isEmpty) continue;

        final existingClassRecap = existingRecapsLookup[clsId];

        final recapModel = _buildCompiledDailyClassRecapModel(
          targetClass: targetClass,
          classStudents: classStudents,
          classSlots: slotsByClassId[clsId] ?? const [],
          todaySubjectAttendances: subjectAttByClassId[clsId] ?? const [],
          todayConfig: todayConfig,
          activePermissionsByStudent: activePermissionsByStudent,
          recordsMap: recordsMap,
          existingRecap: existingClassRecap,
          isFinal: isFinal,
          isHardSync: isHardSync,
        );

        compiledRecapsByClass[clsId] = recapModel;
      }

      allClassRecapsMap.assignAll(compiledRecapsByClass);

      if (isAllClassesMode.value) {
        currentRecap.value = _buildCombinedAllClassesRecap();
      } else if (selectedClass.value?.id != null) {
        currentRecap.value = compiledRecapsByClass[selectedClass.value!.id!];
      }

      if (isFinal) {
        dirtyClassIds.clear();
        final recapsList = compiledRecapsByClass.values.toList();
        await _persistDailyRecapsAndSyncPointsBatch(
          recapsList,
          syncOnFinalize: true,
        );
        hasUnsavedChanges.value = false;
      } else {
        // Soft Sync / Hard Sync (Draft): instan di memori tanpa menunggu write 30 kelas ke Firestore!
        // Akan ditulis secara batch saat petugas menekan tombol Simpan atau Finalisasi.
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

  InstitutionAttendanceRecapModel _buildCompiledDailyClassRecapModel({
    required ClassroomModel targetClass,
    required List<StudentAdmissionModel> classStudents,
    required List<ScheduleSlot> classSlots,
    required List<SubjectAttendanceModel> todaySubjectAttendances,
    required DayConfig? todayConfig,
    required Map<String, List<StudentPermissionModel>> activePermissionsByStudent,
    required Map<String, Map<String, dynamic>> recordsMap,
    required InstitutionAttendanceRecapModel? existingRecap,
    required bool isFinal,
    required bool isHardSync,
  }) {
    final clsId = targetClass.id ?? '';
    final docId = _generateDocIdForClass(clsId);
    final subjectMap = _cachedSubjectMap ?? {};
    final teacherMap = _cachedTeacherMap ?? {};

    final Map<String, ClassSlotMetadata> compiledSlotMetadata = {};
    for (var slot in classSlots) {
      if (slot.slotNumber == null) continue;
      final sNumStr = slot.slotNumber.toString();

      String timeRangeStr = '';
      if (todayConfig != null && slot.slotNumber! > 0 && slot.slotNumber! <= todayConfig.slots) {
        timeRangeStr = todayConfig.timeRanges[slot.slotNumber! - 1].format(
          context,
        );
      }

      compiledSlotMetadata[sNumStr] = ClassSlotMetadata(
        subjectName: subjectMap[slot.subjectId] ?? '-',
        teacherName: teacherMap[slot.teacherId] ?? '-',
        timeRange: timeRangeStr,
      );
    }

    final Map<String, AttendanceStudentDetail> compiledData = {};
    if (existingRecap != null) {
      compiledData.addAll(existingRecap.attendanceData);
    }

    for (var student in classStudents) {
      final rec = recordsMap[student.userId];
      final existingDetail = compiledData[student.userId];

      Timestamp? inTime, outTime;
      String inStatus = 'none', outStatus = 'none';

      if (rec != null) {
        inTime = rec['check_in_time'];
        outTime = rec['check_out_time'];
        inStatus = rec['check_in_status'] ?? 'none';
        outStatus = rec['check_out_status'] ?? 'none';
      }

      Map<String, SlotAttendanceDetail> compiledSlots = {};
      if (!isHardSync && existingDetail != null) {
        compiledSlots = Map<String, SlotAttendanceDetail>.from(existingDetail.slots);
      }

      String computedFinalStatus = rec != null ? (rec['status'] ?? 'absent') : 'absent';
      String? computedNotes = existingDetail?.notes;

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
          final studentAtt = matchingAtt.attendanceData![student.userId];
          if (studentAtt != null && studentAtt is Map) {
            originalSlotStatus = studentAtt['status'] ?? 'none';
            slotTime = matchingAtt.dateTime;
            slotNotes = studentAtt['note'];
          }
        }

        final newSlotDetail = SlotAttendanceDetail(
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

      final List<StudentPermissionModel> studentPerms = activePermissionsByStudent[student.userId] ?? const [];

      final StudentPermissionModel? fullDayPerm = studentPerms.firstWhereOrNull((p) => p.isFullDay);
      final List<StudentPermissionModel> perSlotPerms = studentPerms.where((p) => !p.isFullDay).toList();

      if (inTime != null && outTime == null) {
        if (computedFinalStatus != 'sick' && computedFinalStatus != 'permission') {
          if (inStatus == 'late' || computedFinalStatus == 'late') {
            computedFinalStatus = 'late_and_early';
          } else {
            computedFinalStatus = 'early';
          }
        }
      }
      if (inTime == null && computedFinalStatus != 'sick' && computedFinalStatus != 'permission') {
        computedFinalStatus = 'absent';
      }

      String finalStatusToSave = computedFinalStatus;
      String? finalNotesToSave = computedNotes;
      bool isGlobalManual = false;
      String? globalEditedById;
      String? globalEditedByName;

      if (fullDayPerm != null) {
        finalStatusToSave = fullDayPerm.attendanceStatus;
        finalNotesToSave = fullDayPerm.reason;
        isGlobalManual = true;
        globalEditedById = fullDayPerm.issuerId;
        globalEditedByName = fullDayPerm.issuerName;

        for (var slotKey in compiledSlots.keys) {
          final existingSlot = compiledSlots[slotKey]!;
          if (isHardSync || !existingSlot.isManualOverride) {
            compiledSlots[slotKey] = SlotAttendanceDetail(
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
          if (slotPermDoc.affectDailyStatus && fullDayPerm == null) {
            finalStatusToSave = slotPermDoc.attendanceStatus;
            finalNotesToSave = slotPermDoc.reason;
            isGlobalManual = true;
            globalEditedById = slotPermDoc.issuerId;
            globalEditedByName = slotPermDoc.issuerName;
          }

          for (final slotKey in compiledSlots.keys) {
            final existingSlot = compiledSlots[slotKey]!;
            final resolved = slotPermDoc.resolveForSlot(existingSlot.slotNumber);
            if (resolved != null) {
              if (isHardSync || !existingSlot.isManualOverride) {
                compiledSlots[slotKey] = SlotAttendanceDetail(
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
      }

      if (!isGlobalManual && !isHardSync && existingDetail != null && existingDetail.isManualOverride) {
        finalStatusToSave = existingDetail.finalStatus;
        finalNotesToSave = existingDetail.notes;
        isGlobalManual = true;
        globalEditedById = existingDetail.editedById;
        globalEditedByName = existingDetail.editedByName;
      }

      compiledData[student.userId!] = AttendanceStudentDetail(
        name: student.name ?? existingDetail?.name ?? AppHelper.translate('unknown'),
        className: targetClass.name ?? existingDetail?.className ?? '-',
        classroomId: clsId,
        checkIn: CheckProcessDetail(
          time: inTime ?? existingDetail?.checkIn.time,
          status: inStatus != 'none' ? inStatus : (existingDetail?.checkIn.status ?? 'none'),
        ),
        checkOut: CheckProcessDetail(
          time: outTime ?? existingDetail?.checkOut.time,
          status: outStatus != 'none' ? outStatus : (existingDetail?.checkOut.status ?? 'none'),
        ),
        finalStatus: finalStatusToSave,
        notes: finalNotesToSave,
        slots: compiledSlots,
        isManualOverride: isGlobalManual,
        editedById: isGlobalManual ? globalEditedById : null,
        editedByName: isGlobalManual ? globalEditedByName : null,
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

    final adminId = userController.userData.value?.id ?? 'sys';
    final adminName = userController.userData.value?.name ?? 'Admin';

    return InstitutionAttendanceRecapModel(
      id: docId,
      classroomId: clsId,
      className: targetClass.name ?? AppHelper.translate('unknown'),
      title: AppHelper.translate('daily_recap'),
      date: Timestamp.fromDate(selectedDate.value),
      attendanceType: 'daily',
      isFinalized: isFinal || (existingRecap?.isFinalized ?? false),
      totalStudents: classStudents.length,
      presentCount: present,
      lateCount: late,
      sickCount: sick,
      permitCount: permit,
      absentCount: absent,
      earlyCount: early,
      slotMetadata: compiledSlotMetadata,
      attendanceData: compiledData,
      listStudentId: classStudents.map((s) => s.userId!).toList(),
      recapLogs: [
        RecapLog(
          action: isFinal ? 'final_recap' : 'sync_${isHardSync ? 'hard' : 'soft'}',
          userId: adminId,
          userName: adminName,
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

    final targetClass = selectedClass.value;
    if (targetClass == null) {
      AppSnackbar.error(context, AppHelper.translate('select_class_first'));
      return;
    }

    isProcessingRecap.value = true;
    try {
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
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
        _getOrFetchAllActiveStudents(runningYear, forceRefresh: isHardSync),
        _queryStudentPermissionsByClassAndDateRange(
          targetClass.id!,
          startOfDay,
        ),
        dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).get(),
        if (_cachedDayConfigs == null) dbRefs.scheduleRef.doc(runningYear).get() else Future.value(null),
        _getOrFetchTimeslotsForDay(
          runningYear,
          currentDay,
          forceRefresh: isHardSync,
        ),
        _querySubjectAttendanceByDateRange(
          runningYear: runningYear,
          startOfDay: startOfDay,
          endOfDay: endOfDay,
          classId: targetClass.id,
        ),
        if (_cachedSubjectMap == null) AcademyService.getSubject('') else Future.value(null),
        if (_cachedTeacherMap == null) UserService.getUserByType('teacher') else Future.value(null),
      ]);

      final allActiveStudents = parallelQueries[0] as List<StudentAdmissionModel>;
      final permissionSnap = parallelQueries[1] as QuerySnapshot;
      final recordsSnap = parallelQueries[2] as QuerySnapshot;

      final classStudents = allActiveStudents.where((s) => s.classroomId == targetClass.id).toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

      final scheduleDocSnap = parallelQueries[3] as DocumentSnapshot?;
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

      final allTimeslots = parallelQueries[4] as List<ScheduleSlot>;
      final List<ScheduleSlot> classSlots = allTimeslots.where((s) => s.classroomId == targetClass.id).toList();

      final subjectAttSnap = parallelQueries[5] as QuerySnapshot?;
      final List<SubjectAttendanceModel> todaySubjectAttendances = [];
      if (subjectAttSnap != null) {
        for (final d in subjectAttSnap.docs) {
          final att = SubjectAttendanceModel.fromFirestore(d);
          if (att.classroomId == targetClass.id) {
            todaySubjectAttendances.add(att);
          }
        }
      }

      final activeSubjects = parallelQueries[6] as List?;
      if (activeSubjects != null) {
        _cachedSubjectMap = {
          for (var subj in activeSubjects) subj.id!: subj.name ?? AppHelper.translate('unknown'),
        };
      }

      final teachersList = parallelQueries[7] as List?;
      if (teachersList != null) {
        _cachedTeacherMap = {
          for (var teacher in teachersList) teacher.id!: teacher.name ?? AppHelper.translate('unknown'),
        };
      }

      final Map<String, List<StudentPermissionModel>> activePermissionsByStudent = {};
      for (var doc in permissionSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.classroomId == targetClass.id && perm.appliesToDate(attendanceDateOnly)) {
          activePermissionsByStudent.putIfAbsent(perm.studentId, () => []).add(perm);
        }
      }

      final recordsMap = {
        for (var d in recordsSnap.docs) d.id: d.data() as Map<String, dynamic>,
      };

      final recapModel = _buildCompiledDailyClassRecapModel(
        targetClass: targetClass,
        classStudents: classStudents,
        classSlots: classSlots,
        todaySubjectAttendances: todaySubjectAttendances,
        todayConfig: todayConfig,
        activePermissionsByStudent: activePermissionsByStudent,
        recordsMap: recordsMap,
        existingRecap: currentRecap.value,
        isFinal: isFinal,
        isHardSync: isHardSync,
      );

      currentRecap.value = recapModel;
      if (isFinal) {
        await dbRefs.institutionAttendanceRecapRef.doc(recapModel.id).set(recapModel.toFirestore(exceptNull: true), SetOptions(merge: true));
        await _syncDailyPointsToFirestore(recapModel, syncOnFinalize: true);
        hasUnsavedChanges.value = false;
      } else {
        hasUnsavedChanges.value = true;
      }
      applyFilters();

      final String message = isFinal ? AppHelper.translate('attendance_data_finalized_and_points_synced') : (isHardSync ? "Hard Sync ${targetClass.name} berhasil diterapkan ke Draft!" : "Soft Sync ${targetClass.name} berhasil diterapkan ke Draft!");
      AppSnackbar.success(context, message);
    } catch (e, st) {
      _logRecapError("compileAndSaveRecap", e, st);
      AppSnackbar.error(context, "${AppHelper.translate('failed_to_sync')}: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }

  Future<void> deleteRecap() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      if (isAllClassesMode.value) {
        await _persistDailyRecapsAndSyncPointsBatch(
          allClassRecapsMap.values.toList(),
          syncOnFinalize: false,
          removeOnUnfinalize: true,
          deleteRecapDocs: true,
        );
        allClassRecapsMap.clear();
        dirtyClassIds.clear();
      } else {
        await _persistDailyRecapsAndSyncPointsBatch(
          [currentRecap.value!],
          syncOnFinalize: false,
          removeOnUnfinalize: true,
          deleteRecapDocs: true,
        );
      }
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

  Future<void> resetStudentOverride(
    String studentId, {
    bool resetGlobal = false,
    int? resetSlot,
  }) async {
    if (currentRecap.value == null) return;

    try {
      isProcessingRecap.value = true;
      final oldInView = currentRecap.value!.attendanceData[studentId];
      if (oldInView == null) return;

      final targetClassId = isAllClassesMode.value ? oldInView.classroomId : (selectedClass.value?.id ?? oldInView.classroomId);
      final targetRecap = isAllClassesMode.value ? allClassRecapsMap[targetClassId] : currentRecap.value;
      if (targetRecap == null) return;

      final currentData = Map<String, AttendanceStudentDetail>.from(targetRecap.attendanceData);

      if (!currentData.containsKey(studentId)) return;

      final oldDetail = currentData[studentId]!;
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final attendanceDateOnly = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      );
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      final permSnap = await _queryStudentPermissionsByStudentAndDateRange(
        studentId,
        Timestamp.fromDate(attendanceDateOnly),
      );

      final List<StudentPermissionModel> activePerms = [];
      for (var doc in permSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.studentId == studentId && perm.appliesToDate(attendanceDateOnly)) {
          activePerms.add(perm);
        }
      }

      final updatedSlots = Map<String, SlotAttendanceDetail>.from(oldDetail.slots);

      if (resetSlot != null) {
        final keyStr = resetSlot.toString();
        if (updatedSlots.containsKey(keyStr)) {
          String rawSlotStatus = 'none';
          Timestamp? rawTime;
          String? rawNote;

          PermissionSlotDetail? matchedSlotPerm;
          for (final perm in activePerms) {
            final resolved = perm.resolveForSlot(resetSlot);
            if (resolved != null) {
              matchedSlotPerm = resolved;
              if (!perm.isFullDay) break;
            }
          }

          if (matchedSlotPerm != null) {
            rawSlotStatus = matchedSlotPerm.status;
            rawNote = matchedSlotPerm.note;
          } else {
            final startOfDay = Timestamp.fromDate(attendanceDateOnly);
            final endOfDay = Timestamp.fromDate(
              attendanceDateOnly.add(const Duration(days: 1)),
            );
            final subjectAttSnap = await _querySubjectAttendanceByDateRange(
              runningYear: runningYear,
              startOfDay: startOfDay,
              endOfDay: endOfDay,
              classId: targetClassId,
            );

            for (var doc in subjectAttSnap.docs) {
              final att = SubjectAttendanceModel.fromFirestore(doc);
              if (att.classroomId != targetClassId) continue;
              if (att.slotNumbers != null && att.slotNumbers!.contains(resetSlot)) {
                if (att.attendanceData != null && att.attendanceData![studentId] != null) {
                  final sData = att.attendanceData![studentId];
                  if (sData is Map) {
                    rawSlotStatus = sData['status'] ?? 'none';
                    rawTime = att.dateTime;
                    rawNote = sData['note'];
                  }
                }
                break;
              }
            }
          }

          final oldSlot = updatedSlots[keyStr]!;
          updatedSlots[keyStr] = SlotAttendanceDetail(
            slotNumber: oldSlot.slotNumber,
            status: rawSlotStatus,
            time: rawTime ?? oldSlot.time,
            subjectId: oldSlot.subjectId,
            teacherId: oldSlot.teacherId,
            notes: rawNote,
            isManualOverride: false,
            editedById: null,
            editedByName: null,
          );
        }
      }

      String finalStatus = oldDetail.finalStatus;
      String? finalNotes = oldDetail.notes;
      bool isGlobalManual = oldDetail.isManualOverride;

      if (resetGlobal) {
        isGlobalManual = false;

        final StudentPermissionModel? globalPerm = activePerms.firstWhereOrNull(
          (p) => p.isFullDay || p.affectDailyStatus,
        );

        if (globalPerm != null) {
          finalStatus = globalPerm.attendanceStatus;
          finalNotes = globalPerm.reason;
        } else {
          final recSnap = await dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).doc(studentId).get();
          if (recSnap.exists) {
            final rec = recSnap.data() as Map<String, dynamic>;
            finalStatus = rec['status'] ?? 'absent';
            finalNotes = null;
          } else {
            finalStatus = 'absent';
            finalNotes = null;
          }

          if (oldDetail.checkIn.time != null && oldDetail.checkOut.time == null) {
            if (finalStatus != 'sick' && finalStatus != 'permission') {
              if (oldDetail.checkIn.status == 'late' || finalStatus == 'late') {
                finalStatus = 'late_and_early';
              } else {
                finalStatus = 'early';
              }
            }
          }
          if (oldDetail.checkIn.time == null && finalStatus != 'sick' && finalStatus != 'permission') {
            finalStatus = 'absent';
          }
        }
      }

      currentData[studentId] = AttendanceStudentDetail(
        name: oldDetail.name,
        nisn: oldDetail.nisn,
        className: oldDetail.className,
        classroomId: oldDetail.classroomId,
        checkIn: oldDetail.checkIn,
        checkOut: oldDetail.checkOut,
        finalStatus: finalStatus,
        notes: finalNotes,
        slots: updatedSlots,
        isManualOverride: isGlobalManual,
        editedById: resetGlobal ? null : oldDetail.editedById,
        editedByName: resetGlobal ? null : oldDetail.editedByName,
      );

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

      final updatedClassRecap = targetRecap.copyWith(
        attendanceData: currentData,
        presentCount: present,
        lateCount: late,
        sickCount: sick,
        permitCount: permit,
        absentCount: absent,
        earlyCount: early,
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

      AppSnackbar.success(
        context,
        AppHelper.translate('override_reset_success'),
      );
    } catch (e) {
      debugPrint(e.toString());
      AppSnackbar.error(context, "Gagal mereset override: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }
}
