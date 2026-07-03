import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_form_screen.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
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

// Date Range Picker Import
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

class SubjectAttendanceAdminViewController extends GetxController {
  final ClassroomModel classroom;
  SubjectAttendanceAdminViewController({required this.classroom});

  final firestoreRefs = FirestoreReferences.instance;
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  String? runningYear;
  final teachingAssignments = RxList<TeachingAssignmentModel>();
  final subjects = RxList<SubjectModel>();
  final listData = RxList<SubjectAttendanceModel>();
  final selectedSubject = Rxn<SubjectModel>();

  // Date Range Variable
  final selectedDateRange = Rxn<drp.DateRange>();

  final listStudent = RxList<UserModel>();
  final isLoading = RxBool(false);
  final gettingStudent = RxBool(false);
  final index = RxInt(0);
  final teacherSlots = RxList<ScheduleSlot>();
  final dayConfigs = RxList<DayConfig>();
  final canEditSelectedAttendance = RxBool(false);
  final invalidSlotsDetected = RxMap<String, bool>({});

  @override
  void onReady() {
    super.onReady();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '';
    initData();
  }

  void initData() async {
    isLoading.value = true;
    await fetchSubjectsTeachingAssignments();
    await fetchDayConfigs();
    await fetchStudents();
    isLoading.value = false;
  }

  Future<void> fetchStudents() async {
    gettingStudent.value = true;
    try {
      listStudent.assignAll(await UserService.getStudentByClass(classroom.id!));
      listStudent.sort((a, b) => ((a.name ?? '').trim().toLowerCase()).compareTo((b.name ?? '').trim().toLowerCase()));
    } catch (e) {
      debugPrint('Error fetching students: $e');
    } finally {
      gettingStudent.value = false;
    }
  }

  Map<String, int> getAggregatedStats() {
    int present = 0;
    int absent = 0;
    int permission = 0;
    int sick = 0;
    int na = 0;

    // Total expected records = Sessions * Students
    // N/A is calculated as remaining checks not found in the explicit status

    for (var attendance in listData) {
      for (var student in listStudent) {
        final status = attendance.attendanceData?[student.id]?['status'] ?? '';

        switch (status) {
          case 'present':
            present++;
            break;
          case 'absent':
            absent++;
            break;
          case 'permission':
            permission++;
            break;
          case 'sick':
            sick++;
            break;
          default:
            na++;
            break;
        }
      }
    }

    return {
      'present': present,
      'absent': absent,
      'permission': permission,
      'sick': sick,
      'na': na,
    };
  }

  Future<void> fetchSubjectsTeachingAssignments() async {
    String? teacherId = user.value?.role == 'admin' ? null : user.value?.id;
    Query query = firestoreRefs.teachingAssignmentRef;
    if (teacherId != null && teacherId.isNotEmpty) {
      query = query.where('teacher_id', isEqualTo: teacherId);
    }
    query = query.where('classroom_id', isEqualTo: classroom.id ?? 'xxx');
    query = query.where('running_year', isEqualTo: runningYear);
    QuerySnapshot snapshot = await query.get();

    teachingAssignments.assignAll(snapshot.docs.map<TeachingAssignmentModel>((document) => TeachingAssignmentModel.fromFirestore(document)));
    subjects.assignAll(await AcademyService.getSubjectByListId(teachingAssignments.map((e) => e.subjectId).toSet().toList()));
  }

  // --- Updated getAttendance: Client Side Sorting ---
  Future<void> getAttendance() async {
    if (selectedSubject.value == null) {
      listData.clear();
      return;
    }

    isLoading.value = true;
    listData.clear();
    index.value = 0;

    try {
      Query query = firestoreRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroom.id).where('subject_id', isEqualTo: selectedSubject.value!.id).where('running_year', isEqualTo: runningYear);

      // Apply Date Range Filter
      if (selectedDateRange.value != null) {
        DateTime start = DateUtils.dateOnly(selectedDateRange.value!.start);
        DateTime end = DateUtils.dateOnly(selectedDateRange.value!.end).add(const Duration(days: 1));

        query = query.where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(start)).where('date_time', isLessThan: Timestamp.fromDate(end));
      }

      // REMOVED: query = query.orderBy('date_time', descending: true);

      QuerySnapshot snapshot = await query.get();

      listData.assignAll(snapshot.docs.map((doc) => SubjectAttendanceModel.fromFirestore(doc)).toList());

      // ADDED: Client side sorting (Newest first)
      listData.sort((a, b) => (b.dateTime ?? Timestamp.now()).compareTo(a.dateTime ?? Timestamp.now()));

      await validateAllAttendanceSlots();
    } catch (e) {
      debugPrint("Error fetching attendance: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // --- Functions Preserved from your snippets ---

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

  // --- End of Preserved Functions ---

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
    if (user.value?.role == 'admin') {
      for (var attendance in listData) {
        invalidSlotsDetected[attendance.id!] = false;
      }
      await checkSelectedAttendanceSlot();
      return;
    }
    for (var attendance in listData) {
      if (attendance.slotNumbers != null && attendance.slotNumbers!.isNotEmpty) {
        final attendanceDate = attendance.dateTime!.toDate();
        final currentDay = DateFormat('EEEE', 'en_US').format(attendanceDate);
        final currentSlotNumbers = attendance.slotNumbers!;
        final validSlots = teacherSlots.where((slot) => slot.day == currentDay && slot.classroomId == attendance.classroomId && slot.subjectId == attendance.subjectId && slot.slotNumber != null && currentSlotNumbers.contains(slot.slotNumber)).map((slot) => slot.slotNumber!).toSet();
        invalidSlotsDetected[attendance.id!] = currentSlotNumbers.any((slotNumber) => !validSlots.contains(slotNumber));
      } else {
        invalidSlotsDetected[attendance.id!] = false;
      }
    }
    await checkSelectedAttendanceSlot();
  }

  Future<void> checkSelectedAttendanceSlot() async {
    if (listData.isEmpty || index.value < 0 || index.value >= listData.length) {
      canEditSelectedAttendance.value = false;
      return;
    }
    if (user.value?.role == 'admin' || user.value?.role == 'teacher') {
      canEditSelectedAttendance.value = true;
      return;
    }

    // final attendance = listData[index.value];
    // final serverTime = await getServerTime();
    // final creationTime = attendance.dateTime!;
    // final difference = serverTime.toDate().difference(creationTime.toDate()).inHours;
    //
    // bool isTeacher = user.value?.id == attendance.teacherId;
    // bool isRecent = difference < 24;
    //
    // canEditSelectedAttendance.value = isTeacher && isRecent;
  }

  void deleteAttendance(BuildContext context, String attendanceId) async {
    if (isLoading.value) return;
    final attendance = listData.firstWhereOrNull((att) => att.id == attendanceId);
    if (attendance == null) return;

    // Only Admin or the Creator (Teacher) can delete
    if (user.value?.role != 'admin' && user.value?.id != attendance.teacherId) {
      AppSnackbar.error(context, AppHelper.translate('permission_denied'));
      return;
    }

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
        count++;
      }
    }
    return count.toString();
  }

  String formatSlots(SubjectAttendanceModel attendance, BuildContext context) {
    if (attendance.slotNumbers == null || attendance.slotNumbers!.isEmpty) {
      return '';
    }
    return attendance.slotNumbers!.join(', ');
  }
}
