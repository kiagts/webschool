import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_form_screen.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/schedule/teacher_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SubjectAttendanceAdminViewController extends GetxController {
  final ClassroomModel classroom;
  SubjectAttendanceAdminViewController({required this.classroom});

  final firestoreRefs = FirestoreReferences.instance;
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  //final selectedTeacherId = Rxn<String>();
  String? runningYear;
  final teachingAssignments = RxList<TeachingAssignmentModel>();
  final subjects = RxList<SubjectModel>();
  final listData = RxList<SubjectAttendanceModel>();
  final selectedSubject = Rxn<SubjectModel>();
  final listStudent = RxList<UserModel>();
  final isLoading = RxBool(false);
  final gettingStudent = RxBool(false);
  final index = RxInt(0);
  final teacherSlots = RxList<ScheduleSlot>();
  final dayConfigs = RxList<DayConfig>();
  final canEditSelectedAttendance = RxBool(false);
  final invalidSlotsDetected = RxMap<String, bool>({}); // Map to track invalid slots per attendance ID

  @override
  void onReady() {
    super.onReady();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '';
    initData();
  }

  Future<void> fetchSubjectsTeachingAssignments() async {
    String? teacherId = user.value?.role == 'admin' ? null : user.value?.id;
    Query query = firestoreRefs.teachingAssignmentRef;
    if (teacherId != '') {
      query = query.where('teacher_id', isEqualTo: teacherId);
    }
    query = query.where('classroom_id', isEqualTo: classroom.id ?? 'xxx');
    query = query.where('running_year', isEqualTo: runningYear);
    QuerySnapshot snapshot = await query.get();

    teachingAssignments.assignAll(snapshot.docs.map<TeachingAssignmentModel>((document) => TeachingAssignmentModel.fromFirestore(document)));
    subjects.assignAll(await AcademyService.getSubjectByListId(teachingAssignments.map((e) => e.subjectId).toSet().toList()));
  }

  Future<Timestamp> getServerTime() async {
    try {
      final result = await AppService.getInternetTime();
      if (result == null) {
        throw Exception('Failed to parse server time');
      }
      return Timestamp.fromDate(result);
    } catch (e) {
      debugPrint('Error fetching server time: $e');
      return Timestamp.now();
    }
  }

  Future<void> fetchDayConfigs() async {
    if (runningYear == null) return;

    try {
      DocumentSnapshot settingsDoc = await firestoreRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          List<dynamic> configs = data['dayConfigs'];
          dayConfigs.value = configs.map((json) => DayConfig.fromJson(json)).toList();
          for (var config in dayConfigs) {
            config.ensureTimeRanges();
          }
        }
      }
      if (dayConfigs.isEmpty) {
        dayConfigs.value = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'].map((day) => DayConfig(day: day)).toList();
        for (var config in dayConfigs) {
          config.ensureTimeRanges();
        }
      }
    } catch (e) {
      debugPrint('Error fetching day configs: $e');
    }
  }

  Future<void> validateAllAttendanceSlots() async {
    if (listData.isEmpty) {
      invalidSlotsDetected.clear();
      return;
    }

    // Skip slot validation for admins
    if (user.value?.role == 'admin') {
      for (var attendance in listData) {
        invalidSlotsDetected[attendance.id!] = false;
      }
      await checkSelectedAttendanceSlot();
      return;
    }

    // Proceed with slot validation for non-admins
    for (var attendance in listData) {
      if (attendance.slotNumbers != null && attendance.slotNumbers!.isNotEmpty) {
        final attendanceDate = attendance.dateTime!.toDate();
        final currentDay = DateFormat('EEEE').format(attendanceDate);
        final currentSlotNumbers = attendance.slotNumbers!;
        final validSlots = teacherSlots.where((slot) => slot.day == currentDay && slot.classroomId == attendance.classroomId && slot.subjectId == attendance.subjectId && slot.slotNumber != null && currentSlotNumbers.contains(slot.slotNumber)).map((slot) => slot.slotNumber!).toSet();

        invalidSlotsDetected[attendance.id!] = currentSlotNumbers.any((slotNumber) => !validSlots.contains(slotNumber));
      } else {
        invalidSlotsDetected[attendance.id!] = false;
      }
    }

    debugPrint(invalidSlotsDetected.toString());
    await checkSelectedAttendanceSlot();
  }

  Future<void> checkSelectedAttendanceSlot() async {
    if (listData.isEmpty || index.value < 0 || index.value >= listData.length) {
      canEditSelectedAttendance.value = false;
      return;
    }

    final selectedAttendance = listData[index.value];
    final attendanceDate = selectedAttendance.dateTime!.toDate();
    final currentDay = DateFormat('EEEE').format(attendanceDate);
    final serverTime = await getServerTime();
    final now = serverTime.toDate();

    // Check if attendance is from today
    final attendanceDateOnly = DateTime(attendanceDate.year, attendanceDate.month, attendanceDate.day);
    final currentDateOnly = DateTime(now.year, now.month, now.day);
    if (attendanceDateOnly.isAtSameMomentAs(currentDateOnly)) {
      // For teachers, check if current time is within valid slot time range
      if (user.value?.role == 'teacher') {
        final dayConfig = dayConfigs.firstWhereOrNull((config) => config.day == currentDay && config.isActive);
        if (dayConfig != null && selectedAttendance.slotNumbers != null) {
          bool isValidTime = false;
          for (var slotNumber in selectedAttendance.slotNumbers!) {
            final slotIndex = slotNumber - 1;
            if (slotIndex >= 0 && slotIndex < dayConfig.timeRanges.length) {
              final timeRange = dayConfig.timeRanges[slotIndex];
              final slotStart = DateTime(
                now.year,
                now.month,
                now.day,
                timeRange.startTime.hour,
                timeRange.startTime.minute,
              );
              final slotEnd = DateTime(
                now.year,
                now.month,
                now.day,
                timeRange.endTime.hour,
                timeRange.endTime.minute,
              );
              if (now.isAfter(slotStart) && now.isBefore(slotEnd)) {
                isValidTime = true;
                break;
              }
            }
          }
          canEditSelectedAttendance.value = isValidTime;
        } else {
          canEditSelectedAttendance.value = false;
        }
      } else {
        // Admins can always edit
        canEditSelectedAttendance.value = true;
      }
    } else {
      // Only admins can edit past attendance
      canEditSelectedAttendance.value = user.value?.role == 'admin';
    }
  }

  Future<void> initData() async {
    isLoading.value = true;
    await fetchDayConfigs();
    await fetchSubjectsTeachingAssignments();
    getClassStudent();
    isLoading.value = false;
    index.value = 0;
    selectedSubject.value = null;
    invalidSlotsDetected.clear();
    getClassStudent();
  }

  String timestampToString(Timestamp? timestamp) {
    return AppHelper.dateFormat(timestamp: timestamp ?? Timestamp.now(), format: 'd MMM yy');
  }

  String formatSlots(SubjectAttendanceModel attendance, BuildContext context) {
    if (attendance.slotNumbers == null || attendance.slotNumbers!.isEmpty) return 'No slots';
    final attendanceDate = attendance.dateTime!.toDate();
    final currentDay = DateFormat('EEEE').format(attendanceDate);
    final dayConfig = dayConfigs.firstWhereOrNull((config) => config.day == currentDay && config.isActive);
    if (dayConfig == null) return 'No schedule';

    return attendance.slotNumbers!
        .map((slotNumber) {
          final slotIndex = slotNumber - 1;
          if (slotIndex >= 0 && slotIndex < dayConfig.timeRanges.length) {
            final timeRange = dayConfig.timeRanges[slotIndex];
            return 'Slot $slotNumber (${timeRange.format(context)})';
          }
          return 'Slot $slotNumber';
        })
        .join(', ');
  }

  void getClassStudent() async {
    if (gettingStudent.value) return;
    gettingStudent.value = true;
    listStudent.value = await UserService.getStudentByClass(classroom.id ?? fiEqualSafety);
    listStudent.sort((a, b) => (a.name?.toLowerCase() ?? '').compareTo((b.name?.toLowerCase() ?? '')));
    gettingStudent.value = false;
  }

  void getAttendance() async {
    if (isLoading.value || selectedSubject.value == null) return;
    index.value = 0;
    isLoading.value = true;

    QuerySnapshot getAtt = await firestoreRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroom.id ?? fiEqualSafety).where('subject_id', isEqualTo: selectedSubject.value?.id!).get();
    List<SubjectAttendanceModel> tmpList = [];

    var futureLoop = getAtt.docs.map((document) async {
      SubjectAttendanceModel data = SubjectAttendanceModel.fromFirestore(document);
      tmpList.add(data);
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();

    await Future.wait(futureLoop);
    listData.value = tmpList;
    // Sort descending by dateTime
    listData.sort((a, b) => (b.dateTime ?? Timestamp.now()).compareTo(a.dateTime ?? Timestamp.now()));

    await validateAllAttendanceSlots();
    isLoading.value = false;
  }

  void getToAdd(BuildContext context) async {
    if (selectedSubject.value == null) {
      AppSnackbar.error(context, AppHelper.translate('select_subject').toSentenceCase());
      isLoading.value = false;
      return;
    }
    String? teacherId = teachingAssignments.firstWhereOrNull((e) => e.subjectId == selectedSubject.value?.id)?.teacherId;
    if (teacherId == null) return;

    final add = await AppRoutes.pushGlobalScreen(
      child: SubjectAttendanceFormScreen(
        classroom: classroom,
        subject: selectedSubject.value!,
        teacherId: teacherId,
      ),
    );
    if (add != null) {
      listData.add(add);
      // Re-sort after adding
      listData.sort((a, b) => (b.dateTime ?? Timestamp.now()).compareTo(a.dateTime ?? Timestamp.now()));
      index.value = listData.indexWhere((element) => element.id == add.id);
      if (index.value == -1) {
        index.value = 0;
        getAttendance();
        return;
      }

      isLoading.value = true;
      await validateAllAttendanceSlots();
      isLoading.value = false;
    }
  }

  void getToEdit(BuildContext context) async {
    if (listData.isEmpty || index.value < 0 || index.value >= listData.length) {
      AppSnackbar.error(context, AppHelper.translate('value_is_empty').toSentenceCase());
      isLoading.value = false;
      return;
    }

    final attendance = listData[index.value];
    String? teacherId = teachingAssignments.firstWhereOrNull((e) => e.subjectId == selectedSubject.value?.id)?.teacherId;
    if (teacherId == null) return;

    final edit = await AppRoutes.pushGlobalScreen(
      child: SubjectAttendanceFormScreen(
        classroom: classroom,
        subject: selectedSubject.value!,
        teacherId: teacherId,
        attendance: attendance,
      ),
    );

    if (edit != null) {
      final editIndex = listData.indexWhere((att) => att.id == edit.id);
      if (editIndex != -1) {
        listData[editIndex] = edit;
        // Re-sort after editing
        listData.sort((a, b) => (b.dateTime ?? Timestamp.now()).compareTo(a.dateTime ?? Timestamp.now()));
        index.value = listData.indexWhere((element) => element.id == edit.id);
        if (index.value == -1) {
          index.value = 0;
          getAttendance();
          return;
        }

        isLoading.value = true;
        await validateAllAttendanceSlots();
        isLoading.value = false;
      } else {
        index.value = 0;
        getAttendance();
      }
    }
  }

  void deleteAttendance(BuildContext context, String attendanceId) async {
    if (isLoading.value) return;
    final attendance = listData.firstWhereOrNull((att) => att.id == attendanceId);
    if (attendance == null) return;
    if (user.value?.role != 'admin' && user.value?.id != attendance.teacherId) return;

    isLoading.value = true;
    try {
      await firestoreRefs.subjectAttendanceRef.doc(attendanceId).delete();
      listData.removeWhere((att) => att.id == attendanceId);
      invalidSlotsDetected.remove(attendanceId);
      if (index.value >= listData.length) {
        index.value = listData.isNotEmpty ? listData.length - 1 : 0;
      }
      await checkSelectedAttendanceSlot();
      AppSnackbar.success(context, AppHelper.translate('attendance_deleted').toSentenceCase());
    } catch (e) {
      debugPrint('Error deleting attendance: $e');
      AppSnackbar.error(context, AppHelper.translate('error_deleting_attendance').toSentenceCase());
    } finally {
      isLoading.value = false;
    }
  }

  String getTotalAttendance({required String status, required String studentId}) {
    int count = 0;
    for (var attendance in listData) {
      if ((attendance.attendanceData?[studentId]?['status'] ?? '') == status) {
        count += 1;
      }
    }
    return '$count';
  }
}
