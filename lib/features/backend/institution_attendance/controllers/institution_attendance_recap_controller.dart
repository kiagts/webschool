import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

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

  final isLoading = true.obs;
  final isProcessingRecap = false.obs;
  final isFetchingData = false.obs;

  final selectedDate = DateTime.now().obs;

  final availableSessions = RxList<AttendanceSessionItem>([]);
  final selectedSessionId = RxnString();

  final currentRecap = Rxn<InstitutionAttendanceRecapModel>();
  final filteredStudentDetails = RxList<MapEntry<String, AttendanceStudentDetail>>([]);

  final hasUnsavedChanges = false.obs;

  // --- STATE KHUSUS HARI LIBUR ---
  final isHolidayState = false.obs;
  final holidayMessageState = ''.obs;

  // --- FITUR FILTER & SEARCH ---
  final activeFilters = <String>{}.obs;
  final searchQuery = ''.obs;

  final availableClasses = RxList<ClassroomModel>([]);
  final selectedClass = Rxn<ClassroomModel>();

  @override
  void onInit() {
    super.onInit();
    debounce(searchQuery, (_) => applyFilters(), time: const Duration(milliseconds: 200));
    fetchInitialData();
  }

  Future<void> fetchInitialData() async {
    isLoading.value = true;
    try {
      await _fetchClasses();
      await _fetchSessions();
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

    final startOfDay = Timestamp.fromDate(DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day));
    final endOfDay = Timestamp.fromDate(DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day, 23, 59, 59));

    String dailyTitle = AppHelper.translate('daily_attendance');

    final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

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
    } else {
      final rulesSnap = await dbRefs.attendanceRuleRef.get();
      if (rulesSnap.exists) {
        final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);
        final dayName = DateFormat('EEEE', 'en_US').format(selectedDate.value).toLowerCase();
        final ruleForToday = rules.studentRule.dailyRules[dayName];

        if (ruleForToday == null || !ruleForToday.isActive) {
          isHolidayState.value = true;
          dailyTitle = AppHelper.translate('weekend_holiday');
          holidayMessageState.value = AppHelper.translate('school_schedule_closed');
        }
      }
    }

    List<AttendanceSessionItem> sessions = [AttendanceSessionItem(id: null, title: dailyTitle, type: 'daily')];

    final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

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
      if (query.isNotEmpty && !detail.name.toLowerCase().contains(query)) return false;

      // Jika ada filter yang aktif, cek apakah status akhir siswa masuk dalam filter
      // (Bisa multi-select card)
      if (activeFilters.isNotEmpty) {
        if (!activeFilters.contains(detail.finalStatus)) return false;
      }

      return true;
    }).toList();

    results.sort((a, b) => a.value.name.compareTo(b.value.name));
    filteredStudentDetails.assignAll(results);
  }

  Future<void> updateStudentStatus(String studentId, String newStatus, String? notes) async {
    if (currentRecap.value == null) return;
    try {
      var currentData = Map<String, AttendanceStudentDetail>.from(currentRecap.value!.attendanceData);
      if (currentData.containsKey(studentId)) {
        final oldDetail = currentData[studentId]!;
        currentData[studentId] = AttendanceStudentDetail(
          name: oldDetail.name,
          nisn: oldDetail.nisn,
          className: oldDetail.className,
          classroomId: oldDetail.classroomId,
          checkIn: oldDetail.checkIn,
          checkOut: oldDetail.checkOut,
          finalStatus: newStatus,
          notes: notes?.trim().isEmpty == true ? null : notes,
          slots: oldDetail.slots,
        );
      }

      int present = 0, late = 0, sick = 0, permit = 0, absent = 0, early = 0;
      currentData.forEach((_, detail) {
        if (detail.finalStatus == 'present')
          present++;
        else if (detail.finalStatus == 'late')
          late++;
        else if (detail.finalStatus == 'sick')
          sick++;
        else if (detail.finalStatus == 'permission')
          permit++;
        else if (detail.finalStatus == 'absent')
          absent++;
        else if (detail.finalStatus == 'early')
          early++;
        else if (detail.finalStatus == 'late_and_early') {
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
    } catch (e) {
      AppSnackbar.error(context, "${AppHelper.translate('failed_to_update_status')}: $e");
    }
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

  Future<void> compileAndSaveRecap({required bool isFinal, required bool isHardSync}) async {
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

      final admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: targetClass.id).where('admission_status', isEqualTo: 'active').get();
      final classStudents = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

      final attendanceDateOnly = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);
      final endOfDay = Timestamp.fromDate(attendanceDateOnly.add(const Duration(days: 1)));
      final currentDay = DateFormat('EEEE', 'en_US').format(attendanceDateOnly);

      List<ScheduleSlot> classSlots = [];
      List<SubjectAttendanceModel> todaySubjectAttendances = [];
      Map<String, ClassSlotMetadata> compiledSlotMetadata = {};
      DayConfig? todayConfig;
      Map<String, String> subjectMap = {};
      Map<String, String> teacherMap = {};

      if (!isEvent) {
        final scheduleDocSnap = await dbRefs.scheduleRef.doc(runningYear).get();
        List<DayConfig> dayConfigs = [];
        if (scheduleDocSnap.exists && (scheduleDocSnap.data() as Map).containsKey('dayConfigs')) {
          dayConfigs = ((scheduleDocSnap.data() as Map)['dayConfigs'] as List).map((e) => DayConfig.fromJson(e)).toList();
        }
        todayConfig = dayConfigs.firstWhereOrNull((c) => c.day == currentDay && c.isActive);
        todayConfig?.ensureTimeRanges();

        final scheduleSnap = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: currentDay).where('classroomId', isEqualTo: targetClass.id).get();
        classSlots = scheduleSnap.docs.map((d) => ScheduleSlot.fromJson(d.data())).toList();

        final subjectAttSnap = await dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: targetClass.id).where('date_time', isGreaterThanOrEqualTo: startOfDay).where('date_time', isLessThan: endOfDay).get();
        todaySubjectAttendances = subjectAttSnap.docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();

        final activeSubjects = await AcademyService.getSubject('');
        subjectMap = {for (var subj in activeSubjects) subj.id!: subj.name ?? AppHelper.translate('unknown')};

        final teachersSnap = await UserService.getUserByType('teacher');
        teacherMap = {for (var teacher in teachersSnap) teacher.id!: teacher.name ?? AppHelper.translate('unknown')};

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

      QuerySnapshot recordsSnap = selectedSessionId.value == null ? await dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).get() : await dbRefs.customAttendanceRecordsRef(sessionId: selectedSessionId.value!).get();
      final recordsMap = {for (var d in recordsSnap.docs) d.id: d.data() as Map<String, dynamic>};

      Map<String, AttendanceStudentDetail> compiledData = {};
      if (currentRecap.value != null) {
        compiledData = Map<String, AttendanceStudentDetail>.from(currentRecap.value!.attendanceData);
      }

      for (var student in classStudents) {
        final rec = recordsMap[student.userId];
        final existingDetail = compiledData[student.userId];

        String finalStatus = 'absent';
        Timestamp? inTime, outTime;
        String inStatus = 'none', outStatus = 'none';

        if (rec != null) {
          finalStatus = rec['status'] ?? 'absent';
          inTime = rec['check_in_time'];
          outTime = rec['check_out_time'];
          inStatus = rec['check_in_status'] ?? 'none';
          outStatus = rec['check_out_status'] ?? 'none';
        }

        Map<String, SlotAttendanceDetail> compiledSlots = {};
        if (!isHardSync && existingDetail != null) {
          compiledSlots = Map<String, SlotAttendanceDetail>.from(existingDetail.slots);
        }

        if (!isEvent) {
          for (var slot in classSlots) {
            if (slot.slotNumber == null || slot.subjectId == null) continue;
            final sNum = slot.slotNumber!;
            final sNumStr = sNum.toString();

            final matchingAtt = todaySubjectAttendances.firstWhereOrNull((att) => att.subjectId == slot.subjectId && att.slotNumbers != null && att.slotNumbers!.contains(sNum));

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

            String computedSlotStatus = originalSlotStatus;

            final newSlotDetail = SlotAttendanceDetail(
              slotNumber: sNum,
              status: computedSlotStatus,
              time: slotTime,
              subjectId: slot.subjectId,
              teacherId: slot.teacherId,
              notes: slotNotes,
            );

            // Soft Sync maupun Hard Sync akan sama-sama memperbarui slot dari data absensi guru
            compiledSlots[sNumStr] = newSlotDetail;
          }

          if (inTime != null && outTime == null) {
            if (finalStatus != 'sick' && finalStatus != 'permission') {
              if (inStatus == 'late' || finalStatus == 'late') {
                finalStatus = 'late_and_early';
              } else {
                finalStatus = 'early';
              }
            }
          }

          if ((finalStatus == 'absent' || finalStatus == 'none') && inTime == null && outTime == null) {
            bool isPresentInClass = compiledSlots.values.any((s) => s.status == 'present' || s.status == 'late' || s.status == 'early');
            bool isSickInClass = compiledSlots.values.any((s) => s.status == 'sick');
            bool isPermitInClass = compiledSlots.values.any((s) => s.status == 'permission');

            if (isPresentInClass) {
              finalStatus = 'present';
            } else if (isSickInClass) {
              finalStatus = 'sick';
            } else if (isPermitInClass) {
              finalStatus = 'permission';
            }
          }
        } else {
          compiledSlots.clear();
        }

        if (!isHardSync && existingDetail != null) {
          if (inTime != null && outTime == null) {
            if (existingDetail.finalStatus == 'sick' || existingDetail.finalStatus == 'permission') {
              finalStatus = existingDetail.finalStatus;
            } else if (inStatus == 'late') {
              finalStatus = 'late_and_early';
            } else {
              finalStatus = 'early';
            }
          } else if (existingDetail.finalStatus != 'absent' && existingDetail.finalStatus != 'none') {
            finalStatus = existingDetail.finalStatus;
          }
        }

        compiledData[student.userId!] = AttendanceStudentDetail(
          name: student.name ?? existingDetail?.name ?? AppHelper.translate('unknown'),
          className: targetClass.name ?? existingDetail?.className ?? '-',
          classroomId: targetClass.id ?? existingDetail?.classroomId ?? '',
          checkIn: CheckProcessDetail(time: inTime ?? existingDetail?.checkIn.time, status: inStatus != 'none' ? inStatus : (existingDetail?.checkIn.status ?? 'none')),
          checkOut: CheckProcessDetail(time: outTime ?? existingDetail?.checkOut.time, status: outStatus != 'none' ? outStatus : (existingDetail?.checkOut.status ?? 'none')),
          finalStatus: finalStatus,
          notes: existingDetail?.notes,
          slots: compiledSlots,
        );
      }

      int present = 0, late = 0, sick = 0, permit = 0, absent = 0, early = 0;
      compiledData.forEach((_, detail) {
        if (detail.finalStatus == 'present')
          present++;
        else if (detail.finalStatus == 'late')
          late++;
        else if (detail.finalStatus == 'sick')
          sick++;
        else if (detail.finalStatus == 'permission')
          permit++;
        else if (detail.finalStatus == 'absent')
          absent++;
        else if (detail.finalStatus == 'early')
          early++;
        else if (detail.finalStatus == 'late_and_early') {
          late++;
          early++;
        }
      });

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
          RecapLog(action: isFinal ? 'final_recap' : 'initial_recap', userId: dbRefs.auth.currentUser?.uid ?? 'sys', userName: 'Admin', timestamp: Timestamp.now()),
          if (currentRecap.value?.recapLogs != null) ...currentRecap.value!.recapLogs,
        ],
      );

      // Hanya update state lokal untuk di-review. Tidak menyimpan langsung.
      currentRecap.value = recapModel;
      hasUnsavedChanges.value = true;
      applyFilters();

      String message = isHardSync ? "Hard Sync ${targetClass.name} berhasil diterapkan ke Draft!" : "Soft Sync ${targetClass.name} berhasil diterapkan ke Draft!";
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
}
