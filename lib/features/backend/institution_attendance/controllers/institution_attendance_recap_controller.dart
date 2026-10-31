import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AttendanceSessionItem {
  final String? id;
  final String title;
  final String type;
  AttendanceSessionItem({this.id, required this.title, required this.type});
}

class InstitutionAttendanceRecapController extends GetxController {
  final BuildContext context;
  InstitutionAttendanceRecapController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isProcessingRecap = false.obs;
  final isFetchingData = false.obs;

  final selectedDate = DateTime.now().obs;

  final availableSessions = RxList<AttendanceSessionItem>([]);
  final selectedSessionId = RxnString();

  final currentRecap = Rxn<InstitutionAttendanceRecapModel>();
  final filteredStudentDetails = RxList<MapEntry<String, AttendanceStudentDetail>>([]);

  final hasUnsavedChanges = false.obs;

  final isHolidayState = false.obs;
  final holidayMessageState = ''.obs;

  final activeFilters = <String>{}.obs;
  final searchQuery = ''.obs;

  final availableClasses = RxList<ClassroomModel>([]);
  final selectedClass = Rxn<ClassroomModel>();

  // --- IN-MEMORY CACHES UNTUK MEMPERCEPAT FETCH & SYNC ---
  Map<String, String>? _cachedSubjectMap;
  Map<String, String>? _cachedTeacherMap;
  List<DayConfig>? _cachedDayConfigs;

  @override
  void onInit() {
    super.onInit();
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
      // Jalankan pemuatan kelas dan sesi hari ini secara paralel
      await Future.wait([
        _fetchClasses(),
        _fetchSessions(),
      ]);
      if (selectedClass.value != null) {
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
    selectedDate.value = date;
    activeFilters.clear();
    isFetchingData.value = true;
    try {
      await _fetchSessions();
      if (selectedClass.value != null) {
        await _fetchRecapDataOnly();
      }
      hasUnsavedChanges.value = false;
    } finally {
      isFetchingData.value = false;
    }
  }

  Future<void> changeSession(String? sessionId) async {
    if (hasUnsavedChanges.value) {
      AppSnackbar.warning(context, AppHelper.translate('save_changes_first'));
      return;
    }
    selectedSessionId.value = sessionId;
    activeFilters.clear();
    if (selectedClass.value != null) {
      isFetchingData.value = true;
      await _fetchRecapDataOnly();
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

  Future<void> _fetchSessions() async {
    isHolidayState.value = false;
    holidayMessageState.value = '';

    final startOfDay = Timestamp.fromDate(
      DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day),
    );
    final endOfDay = Timestamp.fromDate(
      DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day, 23, 59, 59),
    );

    String dailyTitle = AppHelper.translate('daily_attendance');

    // Tarik special cases, aturan kehadiran, dan custom event secara paralel
    final sessionResults = await Future.wait([
      dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get(),
      dbRefs.attendanceRuleRef.get(),
      dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get(),
    ]);

    final specialSnap = sessionResults[0] as QuerySnapshot;
    final rulesSnap = sessionResults[1] as DocumentSnapshot;
    final eventSnap = sessionResults[2] as QuerySnapshot;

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
    } else if (rulesSnap.exists) {
      final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);
      final dayName = DateFormat('EEEE', 'en_US').format(selectedDate.value).toLowerCase();
      final ruleForToday = rules.studentRule.dailyRules[dayName];

      if (ruleForToday == null || !ruleForToday.isActive) {
        isHolidayState.value = true;
        dailyTitle = AppHelper.translate('weekend_holiday');
        holidayMessageState.value = AppHelper.translate('school_schedule_closed');
      }
    }

    final List<AttendanceSessionItem> sessions = [
      AttendanceSessionItem(id: null, title: dailyTitle, type: 'daily'),
    ];

    for (var doc in eventSnap.docs) {
      final event = CustomAttendanceSessionModel.fromFirestore(doc);
      if (event.isClosed) continue;
      if (event.targetParticipants == 'teacher') continue;
      sessions.add(AttendanceSessionItem(id: event.id, title: event.title, type: 'event'));
    }

    availableSessions.assignAll(sessions);
  }

  String _generateDocId() {
    final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
    final classId = selectedClass.value?.id ?? 'unknown';
    return selectedSessionId.value == null ? "${dateStr}_$classId" : "${dateStr}_${classId}_${selectedSessionId.value}";
  }

  Future<void> _fetchRecapDataOnly() async {
    if (selectedClass.value == null) return;

    final currentSession = availableSessions.firstWhereOrNull((s) => s.id == selectedSessionId.value);
    if (isHolidayState.value && currentSession?.type == 'daily') {
      currentRecap.value = null;
      filteredStudentDetails.clear();
      return;
    }

    final docId = _generateDocId();
    final docSnap = await dbRefs.institutionAttendanceRecapRef.doc(docId).get();

    if (docSnap.exists) {
      currentRecap.value = InstitutionAttendanceRecapModel.fromFirestore(docSnap);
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

      if (activeFilters.isNotEmpty) {
        if (!activeFilters.contains(detail.finalStatus)) return false;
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

      final currentData = Map<String, AttendanceStudentDetail>.from(currentRecap.value!.attendanceData);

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
      final List<RecapLog> currentLogs = List.from(currentRecap.value!.recapLogs)..add(newLog);

      currentRecap.value = currentRecap.value!.copyWith(
        attendanceData: currentData,
        presentCount: present,
        lateCount: late,
        sickCount: sick,
        permitCount: permit,
        absentCount: absent,
        earlyCount: early,
        recapLogs: currentLogs,
      );

      hasUnsavedChanges.value = true;
      applyFilters();
    } catch (e) {
      AppSnackbar.error(context, "${AppHelper.translate('failed_to_update_status')}: $e");
    }
  }

  // ===========================================================================
  // 🔹 FETCH RAW STUDENT STATUS (MENDUKUNG PER-SLOT & FULL-DAY PERMISSION)
  // ===========================================================================
  Future<Map<String, dynamic>> fetchRawStudentStatus(
    String studentId, {
    bool isGlobal = false,
    int? slotNumber,
  }) async {
    final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
    final attendanceDateOnly = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);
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
      // Cari izin sehari penuh atau izin per-slot yang menandai affectDailyStatus == true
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
      // Cek apakah ada izin per-slot atau full-day yang berlaku untuk slotNumber ini
      PermissionSlotDetail? matchedSlotPerm;
      for (final perm in activePerms) {
        final resolved = perm.resolveForSlot(slotNumber);
        if (resolved != null) {
          matchedSlotPerm = resolved;
          if (!perm.isFullDay) break; // Prioritaskan izin spesifik per-slot
        }
      }

      if (matchedSlotPerm != null) {
        rawStatus = matchedSlotPerm.status;
        rawNote = matchedSlotPerm.note;
      } else {
        rawStatus = 'none';
        final startOfDay = Timestamp.fromDate(attendanceDateOnly);
        final endOfDay = Timestamp.fromDate(attendanceDateOnly.add(const Duration(days: 1)));
        final subjectAttSnap = await dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: selectedClass.value!.id).where('date_time', isGreaterThanOrEqualTo: startOfDay).where('date_time', isLessThan: endOfDay).get();

        for (var doc in subjectAttSnap.docs) {
          final att = SubjectAttendanceModel.fromFirestore(doc);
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
      await dbRefs.institutionAttendanceRecapRef.doc(_generateDocId()).set(currentRecap.value!.toFirestore(exceptNull: true));
      hasUnsavedChanges.value = false;
      AppSnackbar.success(context, AppHelper.translate('changes_saved_successfully'));
    } catch (e) {
      AppSnackbar.error(context, "${AppHelper.translate('failed_to_save_changes')}: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }

  Future<void> unfinalizeRecap() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      final updatedRecap = currentRecap.value!.copyWith(isFinalized: false);
      await dbRefs.institutionAttendanceRecapRef.doc(_generateDocId()).set(updatedRecap.toFirestore(exceptNull: true));
      currentRecap.value = updatedRecap;
      AppSnackbar.success(context, AppHelper.translate('finalization_canceled'));
    } catch (e) {
      AppSnackbar.error(context, "${AppHelper.translate('failed_to_cancel_finalization')}: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }

  Future<void> finalizeRecap() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      final updatedRecap = currentRecap.value!.copyWith(isFinalized: true);
      await dbRefs.institutionAttendanceRecapRef.doc(_generateDocId()).set(updatedRecap.toFirestore(exceptNull: true));
      currentRecap.value = updatedRecap;
      hasUnsavedChanges.value = false;
      AppSnackbar.success(context, AppHelper.translate('attendance_data_finalized'));
    } catch (e) {
      AppSnackbar.error(context, "${AppHelper.translate('failed_to_finalize_recap')}: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }

  // ===========================================================================
  // 🔹 COMPILE & SAVE RECAP (PARALLEL FETCHING + DUKUNGAN PER-SLOT PERMISSION)
  // ===========================================================================
  Future<void> compileAndSaveRecap({
    required bool isFinal,
    required bool isHardSync,
  }) async {
    final targetClass = selectedClass.value;
    if (targetClass == null) {
      AppSnackbar.error(context, AppHelper.translate('select_class_first'));
      return;
    }

    isProcessingRecap.value = true;
    try {
      final docId = _generateDocId();
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final bool isEvent = selectedSessionId.value != null;

      final attendanceDateOnly = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);
      final endOfDay = Timestamp.fromDate(attendanceDateOnly.add(const Duration(days: 1)));
      final currentDay = DateFormat('EEEE', 'en_US').format(attendanceDateOnly);

      // Jalankan seluruh query Firestore secara paralel dalam 1 round-trip!
      final parallelQueries = await Future.wait([
        // [0] Siswa aktif di kelas
        dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: targetClass.id).where('admission_status', isEqualTo: 'active').get(),
        // [1] Perizinan & Penanganan Siswa (filter classroom_id & end_date >= startOfDay)
        dbRefs.studentPermissionRef.where('classroom_id', isEqualTo: targetClass.id).where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
        // [2] Record Mesin Tap Gerbang / Event
        selectedSessionId.value == null ? dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).get() : dbRefs.customAttendanceRecordsRef(sessionId: selectedSessionId.value!).get(),
        // [3] DayConfigs (jika belum ada di cache & bukan event)
        if (!isEvent && _cachedDayConfigs == null) dbRefs.scheduleRef.doc(runningYear).get() else Future.value(null),
        // [4] Jadwal Slot Kelas Hari Ini
        if (!isEvent) dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: currentDay).where('classroomId', isEqualTo: targetClass.id).get() else Future.value(null),
        // [5] Absensi Mapel Guru Hari Ini
        if (!isEvent) dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: targetClass.id).where('date_time', isGreaterThanOrEqualTo: startOfDay).where('date_time', isLessThan: endOfDay).get() else Future.value(null),
        // [6] Daftar Mapel (jika belum di-cache)
        if (!isEvent && _cachedSubjectMap == null) AcademyService.getSubject('') else Future.value(null),
        // [7] Daftar Guru (jika belum di-cache)
        if (!isEvent && _cachedTeacherMap == null) UserService.getUserByType('teacher') else Future.value(null),
      ]);

      final admissionSnap = parallelQueries[0] as QuerySnapshot;
      final permissionSnap = parallelQueries[1] as QuerySnapshot;
      final recordsSnap = parallelQueries[2] as QuerySnapshot;

      final classStudents = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

      List<ScheduleSlot> classSlots = [];
      List<SubjectAttendanceModel> todaySubjectAttendances = [];
      final Map<String, ClassSlotMetadata> compiledSlotMetadata = {};

      if (!isEvent) {
        final scheduleDocSnap = parallelQueries[3] as DocumentSnapshot?;
        if (scheduleDocSnap != null) {
          if (scheduleDocSnap.exists && (scheduleDocSnap.data() as Map).containsKey('dayConfigs')) {
            _cachedDayConfigs = ((scheduleDocSnap.data() as Map)['dayConfigs'] as List).map((e) => DayConfig.fromJson(e)).toList();
          } else {
            _cachedDayConfigs = [];
          }
        }

        final DayConfig? todayConfig = _cachedDayConfigs?.firstWhereOrNull((c) => c.day == currentDay && c.isActive);
        todayConfig?.ensureTimeRanges();

        final scheduleSnap = parallelQueries[4] as QuerySnapshot?;
        if (scheduleSnap != null) {
          classSlots = scheduleSnap.docs.map((d) => ScheduleSlot.fromJson(d.data() as Map<String, dynamic>)).toList();
        }

        final subjectAttSnap = parallelQueries[5] as QuerySnapshot?;
        if (subjectAttSnap != null) {
          todaySubjectAttendances = subjectAttSnap.docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();
        }

        final activeSubjects = parallelQueries[6] as List?;
        if (activeSubjects != null) {
          _cachedSubjectMap = {for (var subj in activeSubjects) subj.id!: subj.name ?? AppHelper.translate('unknown')};
        }

        final teachersList = parallelQueries[7] as List?;
        if (teachersList != null) {
          _cachedTeacherMap = {for (var teacher in teachersList) teacher.id!: teacher.name ?? AppHelper.translate('unknown')};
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

          compiledSlotMetadata[sNumStr] = ClassSlotMetadata(
            subjectName: subjectMap[slot.subjectId] ?? '-',
            teacherName: teacherMap[slot.teacherId] ?? '-',
            timeRange: timeRangeStr,
          );
        }
      }

      // ---> 1. KELOMPOKKAN PERIZINAN & PENANGANAN SISWA AKTIF (FULL-DAY & PER-SLOT) <---
      final Map<String, List<StudentPermissionModel>> activePermissionsByStudent = {};
      for (var doc in permissionSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.appliesToDate(attendanceDateOnly)) {
          activePermissionsByStudent.putIfAbsent(perm.studentId, () => []).add(perm);
        }
      }

      final recordsMap = {for (var d in recordsSnap.docs) d.id: d.data() as Map<String, dynamic>};

      Map<String, AttendanceStudentDetail> compiledData = {};
      if (currentRecap.value != null) {
        compiledData = Map<String, AttendanceStudentDetail>.from(currentRecap.value!.attendanceData);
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

        if (!isEvent) {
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
        } else {
          compiledSlots.clear();
        }

        // ---> 2. TERAPKAN DATA PERIZINAN & PENANGANAN SISWA (FULL-DAY & PER-SLOT) <---
        final List<StudentPermissionModel> studentPerms = activePermissionsByStudent[student.userId] ?? const [];

        final StudentPermissionModel? fullDayPerm = studentPerms.firstWhereOrNull((p) => p.isFullDay);
        final List<StudentPermissionModel> perSlotPerms = studentPerms.where((p) => !p.isFullDay).toList();

        // Evaluasi status harian dasar dari mesin tap gerbang terlebih dahulu
        if (!isEvent) {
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
        }

        String finalStatusToSave = computedFinalStatus;
        String? finalNotesToSave = computedNotes;
        bool isGlobalManual = false;
        String? globalEditedById;
        String? globalEditedByName;

        // A. Jika ada Full-Day Permission
        if (fullDayPerm != null) {
          finalStatusToSave = fullDayPerm.attendanceStatus;
          finalNotesToSave = fullDayPerm.reason;
          isGlobalManual = true;
          globalEditedById = fullDayPerm.issuerId;
          globalEditedByName = fullDayPerm.issuerName;

          if (!isEvent) {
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
        }

        // B. Jika ada Per-Slot Permission (Izin / Penanganan per jam pelajaran)
        if (perSlotPerms.isNotEmpty) {
          for (final slotPermDoc in perSlotPerms) {
            // Jika izin per-slot ini ditandai ikut mempengaruhi status harian global (mis. Pulang Cepat)
            if (slotPermDoc.affectDailyStatus && fullDayPerm == null) {
              finalStatusToSave = slotPermDoc.attendanceStatus;
              finalNotesToSave = slotPermDoc.reason;
              isGlobalManual = true;
              globalEditedById = slotPermDoc.issuerId;
              globalEditedByName = slotPermDoc.issuerName;
            }

            if (!isEvent) {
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
        }

        // C. Proteksi Soft Sync untuk edit manual di layar Rekap jika tidak ada override surat izin global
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
          classroomId: targetClass.id ?? existingDetail?.classroomId ?? '',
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

      // Hitung ulang kalkulasi dashboard recap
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

      final recapModel = InstitutionAttendanceRecapModel(
        id: docId,
        classroomId: targetClass.id ?? '',
        className: targetClass.name ?? AppHelper.translate('unknown'),
        title: selectedSessionId.value == null ? AppHelper.translate('daily_recap') : AppHelper.translate('event_recap'),
        date: Timestamp.fromDate(selectedDate.value),
        attendanceType: selectedSessionId.value == null ? 'daily' : 'event',
        isFinalized: isFinal || (currentRecap.value?.isFinalized ?? false),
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
          if (currentRecap.value?.recapLogs != null) ...currentRecap.value!.recapLogs,
        ],
      );

      currentRecap.value = recapModel;
      hasUnsavedChanges.value = true;
      applyFilters();

      final String message = isHardSync ? "Hard Sync ${targetClass.name} berhasil diterapkan ke Draft!" : "Soft Sync ${targetClass.name} berhasil diterapkan ke Draft!";
      AppSnackbar.success(context, message);
    } catch (e) {
      debugPrint(e.toString());
      AppSnackbar.error(context, "${AppHelper.translate('failed_to_sync')}: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }

  Future<void> deleteRecap() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      await dbRefs.institutionAttendanceRecapRef.doc(_generateDocId()).delete();
      currentRecap.value = null;
      filteredStudentDetails.clear();
      hasUnsavedChanges.value = false;
      AppSnackbar.success(context, AppHelper.translate('recap_data_deleted'));
    } catch (e) {
      AppSnackbar.error(context, "${AppHelper.translate('failed_to_delete_data')}: $e");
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
      final currentData = Map<String, AttendanceStudentDetail>.from(currentRecap.value!.attendanceData);

      if (!currentData.containsKey(studentId)) return;

      final oldDetail = currentData[studentId]!;
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final attendanceDateOnly = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      final permSnap = await dbRefs.studentPermissionRef.where('student_id', isEqualTo: studentId).where('end_date', isGreaterThanOrEqualTo: Timestamp.fromDate(attendanceDateOnly)).get();

      final List<StudentPermissionModel> activePerms = [];
      for (var doc in permSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.appliesToDate(attendanceDateOnly)) {
          activePerms.add(perm);
        }
      }

      final updatedSlots = Map<String, SlotAttendanceDetail>.from(oldDetail.slots);

      // 1. JIKA REKUES RESET PER-SLOT MAPEL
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
            final endOfDay = Timestamp.fromDate(attendanceDateOnly.add(const Duration(days: 1)));
            final subjectAttSnap = await dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: selectedClass.value!.id).where('date_time', isGreaterThanOrEqualTo: startOfDay).where('date_time', isLessThan: endOfDay).get();

            for (var doc in subjectAttSnap.docs) {
              final att = SubjectAttendanceModel.fromFirestore(doc);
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

      // 2. JIKA REKUES RESET GLOBAL STATUS (HARIAN)
      String finalStatus = oldDetail.finalStatus;
      String? finalNotes = oldDetail.notes;
      bool isGlobalManual = oldDetail.isManualOverride;

      if (resetGlobal) {
        isGlobalManual = false;

        final StudentPermissionModel? globalPerm = activePerms.firstWhereOrNull((p) => p.isFullDay || p.affectDailyStatus);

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

      currentRecap.value = currentRecap.value!.copyWith(
        attendanceData: currentData,
        presentCount: present,
        lateCount: late,
        sickCount: sick,
        permitCount: permit,
        absentCount: absent,
        earlyCount: early,
      );

      hasUnsavedChanges.value = true;
      applyFilters();

      AppSnackbar.success(
        context,
        AppHelper.translate('override_reset_success') ?? "Override berhasil dihapus. Status kembali ke nilai aslinya.",
      );
    } catch (e) {
      debugPrint(e.toString());
      AppSnackbar.error(context, "Gagal mereset override: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }
}
