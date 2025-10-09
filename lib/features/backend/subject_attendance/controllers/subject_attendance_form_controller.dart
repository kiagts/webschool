import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/school_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/schedule/teacher_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SubjectAttendanceFormController extends GetxController {
  final ClassroomModel classroom;
  final SubjectModel subject;
  final SubjectAttendanceModel? attendance;
  final String teacherId;
  final BuildContext context;

  SubjectAttendanceFormController({
    required this.classroom,
    required this.subject,
    this.attendance,
    required this.context,
    required this.teacherId,
  });

  final firestoreRefs = FirestoreReferences.instance;
  final SchoolSettingController schoolSettingController = Get.find<SchoolSettingController>();
  String? runningYear;
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  final listStudent = RxList<UserModel>();
  final titleTX = TextEditingController();
  final attNoteTX = TextEditingController();
  final singleNoteTX = TextEditingController();
  final bulkStatus = RxString('not_set');
  final studentAttendanceStatus = RxMap<String, Map<String, String>>();
  final isLoading = RxBool(false);
  final saving = RxBool(false);
  final firstLoading = RxBool(true);
  final dateTime = Rxn<Timestamp>();
  final teacherSlots = RxList<ScheduleSlot>();
  final dayConfigs = RxList<DayConfig>();
  final canEditAttendance = RxBool(false);
  final isAdmin = RxBool(false);
  final hasExistingAttendance = RxBool(false);
  final availableSlots = RxList<Map<String, dynamic>>([]);
  final selectedSlotNumbers = RxList<int>([]);
  final noSlotsScheduled = RxBool(false);
  final slotsExhausted = RxBool(false);
  final hasInvalidSlots = RxBool(false);

  Future<void> fetchDayConfigs() async {
    if (runningYear == null) return;

    try {
      isLoading.value = true;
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
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchTeacherSchedule() async {
    if (runningYear == null) return;

    try {
      isLoading.value = true;
      QuerySnapshot scheduleSnapshot = await firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').where('teacherId', isEqualTo: teacherId).get();

      teacherSlots.value = scheduleSnapshot.docs.map((doc) => ScheduleSlot.fromJson(doc.data() as Map<String, dynamic>)).toList();
    } catch (e) {
      debugPrint('Error fetching teacher schedule: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchAvailableSlots(String currentDay, DateTime attendanceDate) async {
    try {
      isLoading.value = true;
      availableSlots.clear();
      noSlotsScheduled.value = false;
      slotsExhausted.value = false;

      final dayConfig = dayConfigs.firstWhereOrNull((config) => config.day == currentDay && config.isActive);
      if (dayConfig == null) {
        debugPrint('No active DayConfig found for $currentDay');
        noSlotsScheduled.value = true;
        return;
      }

      final attendanceDateOnly = DateTime(attendanceDate.year, attendanceDate.month, attendanceDate.day);
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);
      final endOfDay = Timestamp.fromDate(attendanceDateOnly.add(const Duration(days: 1)));

      Query query = firestoreRefs.subjectAttendanceRef
          .where('teacher_id', isEqualTo: teacherId)
          .where('classroom_id', isEqualTo: classroom.id)
          .where('subject_id', isEqualTo: subject.id)
          .where('running_year', isEqualTo: runningYear)
          .where('date_time', isGreaterThanOrEqualTo: startOfDay)
          .where('date_time', isLessThan: endOfDay);

      QuerySnapshot existingAttendance = await query.get();
      List<int> usedSlots = [];
      for (var doc in existingAttendance.docs) {
        SubjectAttendanceModel att = SubjectAttendanceModel.fromFirestore(doc);
        if (att.slotNumbers != null) {
          usedSlots.addAll(att.slotNumbers!);
        }
      }

      final validSlots = teacherSlots.where((slot) => slot.day == currentDay && slot.classroomId == classroom.id && slot.subjectId == subject.id && slot.slotNumber != null).toList();

      print('valid Slots $validSlots');

      if (validSlots.isEmpty) {
        noSlotsScheduled.value = true;
        return;
      }

      availableSlots.value = validSlots
          .map((slot) {
            final slotIndex = slot.slotNumber! - 1;
            final timeRange = dayConfig.timeRanges[slotIndex];
            return {
              'slotNumber': slot.slotNumber,
              'timeRange': timeRange,
              'isAvailable': !usedSlots.contains(slot.slotNumber),
            };
          })
          //.where((slot) => slot['isAvailable'] == true)
          .toList();

      if (attendance != null && attendance!.slotNumbers != null) {
        hasInvalidSlots.value = attendance!.slotNumbers!.any((slotNumber) => !validSlots.any((slot) => slot.slotNumber == slotNumber));
      }

      if (availableSlots.isEmpty && attendance == null) {
        slotsExhausted.value = true;
      }
    } catch (e) {
      debugPrint('Error fetching available slots: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> checkCurrentSlot(BuildContext context) async {
    try {
      isLoading.value = true;
      final serverTime = await AppService.getInternetTime();
      final now = serverTime ?? DateTime.now();
      final currentDay = DateFormat('EEEE').format(now);
      final attendanceDate = attendance?.dateTime?.toDate() ?? now;
      final attendanceDateOnly = DateTime(attendanceDate.year, attendanceDate.month, attendanceDate.day);
      final currentDateOnly = DateTime(now.year, now.month, now.day);

      await fetchAvailableSlots(currentDay, attendanceDate);

      if (isAdmin.value) {
        canEditAttendance.value = true;
        return;
      }

      if (attendanceDateOnly.isAtSameMomentAs(currentDateOnly)) {
        final dayConfig = dayConfigs.firstWhereOrNull((config) => config.day == currentDay && config.isActive);
        if (dayConfig == null) {
          canEditAttendance.value = false;
          return;
        }

        bool isValidTime = false;
        for (var slot in teacherSlots) {
          if (slot.day == currentDay && slot.classroomId == classroom.id && slot.subjectId == subject.id && slot.slotNumber != null) {
            final slotIndex = slot.slotNumber! - 1;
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
        }
        canEditAttendance.value = isValidTime && !slotsExhausted.value && !noSlotsScheduled.value;
      } else {
        canEditAttendance.value = false;
      }
    } catch (e) {
      debugPrint('Error checking current slot: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteAttendance(BuildContext context) async {
    if (attendance == null || saving.value) return;
    try {
      saving.value = true;
      await firestoreRefs.subjectAttendanceRef.doc(attendance!.id).delete();
      AppSnackbar.success(context, tr('attendance_deleted'));
      Navigator.pop(context);
    } catch (e) {
      debugPrint('Error deleting attendance: $e');
      AppSnackbar.error(context, tr('error_deleting_attendance'));
    } finally {
      saving.value = false;
    }
  }

  void editTitle(BuildContext context) {
    AppModal.show(
      context: context,
      builder: (p0) => inputSheet(
        title: AppHelper.translate('attendance_title').toTitleCase(),
        controller: titleTX,
        onSubmit: () {
          Navigator.pop(context);
        },
      ),
    );
  }

  void editNote(BuildContext context) {
    AppModal.show(
      context: context,
      builder: (p0) => inputSheet(
        title: AppHelper.translate('attendance_note').toTitleCase(),
        controller: attNoteTX,
        onSubmit: () {
          Navigator.pop(context);
        },
      ),
    );
  }

  Future<void> selectDateTime(BuildContext context) async {
    final now = await AppService.getInternetTime() ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null) return;

    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(now));
    if (time == null) return;

    final newDateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    dateTime.value = Timestamp.fromDate(newDateTime);

    final currentDay = DateFormat('EEEE').format(newDateTime);
    await fetchAvailableSlots(currentDay, newDateTime);
    await checkCurrentSlot(context);
  }

  void changeStatusAll(String status) {
    if (!canEditAttendance.value) return;
    for (var student in listStudent) {
      studentAttendanceStatus[student.id ?? ''] = {
        'status': status,
        'note': studentAttendanceStatus[student.id]?['note'] ?? '',
      };
    }
    studentAttendanceStatus.refresh();
  }

  void changeAttendanceStatus(String? studentId, String status) {
    if (!canEditAttendance.value || studentId == null) return;
    studentAttendanceStatus[studentId] = {
      'status': status,
      'note': studentAttendanceStatus[studentId]?['note'] ?? '',
    };
    studentAttendanceStatus.refresh();
  }

  void changeAttendanceNotes(BuildContext parentContext, String? studentId, String note) {
    if (!canEditAttendance.value || studentId == null) return;
    if (studentAttendanceStatus[studentId]?['note'] == null || studentAttendanceStatus[studentId]?['status'] == null) {
      AppSnackbar.error(parentContext, tr('attendance_for_this_student_not_set'));
    } else {
      studentAttendanceStatus[studentId]!['note'] = note;
      studentAttendanceStatus.refresh();
    }
  }

  Future<void> saveAttendance(BuildContext context) async {
    if (!canEditAttendance.value || saving.value) return;
    if (titleTX.text == '') {
      AppSnackbar.error(context, tr('title_is_required'));
      return;
    }
    if (studentAttendanceStatus.values.length < listStudent.length) {
      AppSnackbar.error(context, tr('select_student_attendance_status'));
      return;
    }
    if (selectedSlotNumbers.isEmpty) {
      AppSnackbar.error(context, tr('select_at_least_one_slot'));
      return;
    }

    try {
      isLoading.value = true;
      saving.value = true;
      DocumentReference ref = firestoreRefs.subjectAttendanceRef.doc(attendance?.id);
      SubjectAttendanceModel data = SubjectAttendanceModel(
        id: ref.id,
        title: titleTX.text,
        listStudentId: listStudent.map((element) => element.id!).toSet().toList(),
        classroomId: classroom.id,
        attendanceData: studentAttendanceStatus,
        subjectId: subject.id ?? '',
        note: attNoteTX.text,
        teacherId: teacherId,
        dateTime: dateTime.value,
        runningYear: schoolSettingController.schoolSetting.value?.runningYear ?? '',
        slotNumbers: selectedSlotNumbers.toList(),
      );

      await ref.set(data.toFirestore(), SetOptions(merge: true));
      Navigator.pop(context, data);
    } finally {
      isLoading.value = false;
      saving.value = false;
    }
  }

  Future<void> getStudent() async {
    try {
      isLoading.value = true;
      listStudent.value = await UserService.getStudentByClass(classroom.id ?? 'xxx');
      listStudent.sort((a, b) => (a.name?.toLowerCase() ?? '').compareTo(b.name?.toLowerCase() ?? ''));
      if (attendance == null) {
        for (var student in listStudent) {
          studentAttendanceStatus[student.id ?? ''] = {'status': 'not_set', 'note': ''};
        }
      }
    } catch (e) {
      debugPrint('Error fetching students: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void initData() async {
    try {
      isLoading.value = true;
      runningYear = schoolSettingController.schoolSetting.value?.runningYear;
      isAdmin.value = user.value?.role == 'admin';

      await getStudent();
      await fetchDayConfigs();
      await fetchTeacherSchedule();

      if (attendance != null) {
        titleTX.text = attendance!.title ?? '';
        attNoteTX.text = attendance!.note ?? '';
        dateTime.value = attendance!.dateTime;
        selectedSlotNumbers.assignAll(attendance!.slotNumbers ?? []);

        if (attendance!.attendanceData != null && attendance!.attendanceData is Map) {
          studentAttendanceStatus.value = Map<String, Map<String, String>>.from(
            attendance!.attendanceData!.map(
              (key, value) => MapEntry(
                key,
                value is Map ? Map<String, String>.from(value) : {'status': 'not_set', 'note': ''},
              ),
            ),
          );
        } else {
          debugPrint('Warning: attendanceData is null or invalid');
          studentAttendanceStatus.value = {};
          for (var student in listStudent) {
            studentAttendanceStatus[student.id ?? ''] = {'status': 'not_set', 'note': ''};
          }
        }
      } else {
        dateTime.value = Timestamp.fromDate((await AppService.getInternetTime() ?? DateTime.now()));
      }

      await checkCurrentSlot(context);
    } catch (e) {
      debugPrint('Error in initData: $e');
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  String timestampToString(Timestamp? timestamp) {
    return AppHelper.dateFormat(timestamp: timestamp ?? Timestamp.now(), format: 'yyyy-MM-dd hh:mm a');
  }

  Widget inputSheet({VoidCallback? onSubmit, required TextEditingController controller, required String title}) => Container(
    constraints: const BoxConstraints(maxWidth: 500),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(kBorderRadius),
    ),
    margin: EdgeInsets.all(kSpacing),
    padding: const EdgeInsets.all(kSpacing),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: kSpacing * 2,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        TextField(
          style: AppDecoration.inputTextStyle(context),
          decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('type_here').toSentenceCase()),
          controller: controller,
          maxLines: 3,
        ),

        Align(
          alignment: Alignment.topRight,
          child: DynamicButton(
            onTap: () async {
              isLoading.value = true;
              if (onSubmit == null) return;
              onSubmit();
              isLoading.value = false;
            },
            isLoading: isLoading.value,
            builder: (isHovered) {
              return Text(
                tr('save').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
              );
            },
          ),
        ),
      ],
    ),
  );

  Color getAttendanceColor(String status) {
    switch (status) {
      case 'present':
        return Colors.green;
      case 'absent':
        return Colors.redAccent;
      case 'permission':
        return Colors.blueGrey;
      case 'sick':
        return Colors.grey;
      default:
        return Colors.grey.shade300;
    }
  }
}
