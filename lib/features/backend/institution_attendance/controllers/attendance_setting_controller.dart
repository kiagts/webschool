import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../models/institution_attendance/institution_attendance_model.dart';

class AttendanceSettingController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = true.obs;
  final isSaving = false.obs;

  final ruleData = Rxn<InstitutionAttendanceModel>();

  // Text Controllers untuk Student
  final studentStartTime = TextEditingController();
  final studentEndTime = TextEditingController();
  final studentCheckInEarlyTolerance = TextEditingController();
  final studentCheckInLateTolerance = TextEditingController();

  // Text Controllers untuk Teacher
  final teacherStartTime = TextEditingController();
  final teacherEndTime = TextEditingController();
  final teacherCheckInEarlyTolerance = TextEditingController();
  final teacherCheckInLateTolerance = TextEditingController();

  final studentWorkdays = <String>[].obs;
  final teacherWorkdays = <String>[].obs;

  final BuildContext context;
  AttendanceSettingController({required this.context});

  @override
  void onInit() {
    super.onInit();
    fetchRule();
  }

  Future<void> fetchRule() async {
    isLoading.value = true;
    try {
      final doc = await dbRefs.attendanceRuleRef.get();
      if (doc.exists) {
        ruleData.value = InstitutionAttendanceModel.fromFirestore(doc);
      } else {
        // Jika belum ada, gunakan default
        ruleData.value = InstitutionAttendanceModel(
          id: 'attendance_rule',
          institutionId: dbRefs.schoolId.value ?? '',
          teacherRule: AttendanceRule(workdays: ['monday', 'tuesday', 'wednesday', 'thursday', 'friday'], startTime: '07:00', endTime: '15:00'),
          studentRule: AttendanceRule(workdays: ['monday', 'tuesday', 'wednesday', 'thursday', 'friday'], startTime: '07:00', endTime: '14:30'),
        );
      }
      _populateFields();
    } catch (e) {
      debugPrint('Error fetching attendance rule: $e');
      if (context.mounted) AppSnackbar.error(context, 'Failed to load settings.');
    } finally {
      isLoading.value = false;
    }
  }

  void _populateFields() {
    final sRule = ruleData.value!.studentRule;
    final tRule = ruleData.value!.teacherRule;

    studentStartTime.text = sRule.startTime;
    studentEndTime.text = sRule.endTime;
    studentCheckInEarlyTolerance.text = sRule.checkInEarlyTolerance.toString();
    studentCheckInLateTolerance.text = sRule.checkInLateTolerance.toString();
    studentWorkdays.assignAll(sRule.workdays);

    teacherStartTime.text = tRule.startTime;
    teacherEndTime.text = tRule.endTime;
    teacherCheckInEarlyTolerance.text = tRule.checkInEarlyTolerance.toString();
    teacherCheckInLateTolerance.text = tRule.checkInLateTolerance.toString();
    teacherWorkdays.assignAll(tRule.workdays);
  }

  void toggleWorkday(String day, bool isTeacher) {
    final list = isTeacher ? teacherWorkdays : studentWorkdays;
    if (list.contains(day)) {
      list.remove(day);
    } else {
      list.add(day);
    }
  }

  Future<void> saveRule() async {
    isSaving.value = true;
    try {
      final updatedModel = InstitutionAttendanceModel(
        id: 'attendance_rule',
        institutionId: dbRefs.schoolId.value ?? '',
        teacherRule: AttendanceRule(
          workdays: teacherWorkdays,
          startTime: teacherStartTime.text,
          endTime: teacherEndTime.text,
          checkInEarlyTolerance: int.tryParse(teacherCheckInEarlyTolerance.text) ?? 10,
          checkInLateTolerance: int.tryParse(teacherCheckInLateTolerance.text) ?? 10,
        ),
        studentRule: AttendanceRule(
          workdays: studentWorkdays,
          startTime: studentStartTime.text,
          endTime: studentEndTime.text,
          checkInEarlyTolerance: int.tryParse(studentCheckInEarlyTolerance.text) ?? 10,
          checkInLateTolerance: int.tryParse(studentCheckInLateTolerance.text) ?? 10,
        ),
        updatedAt: Timestamp.now(),
      );

      await dbRefs.attendanceRuleRef.set(updatedModel.toFirestore(), SetOptions(merge: true));
      if (context.mounted) AppSnackbar.success(context, 'Attendance settings updated!');
    } catch (e) {
      debugPrint('Error saving rule: $e');
      if (context.mounted) AppSnackbar.error(context, 'Failed to save settings.');
    } finally {
      isSaving.value = false;
    }
  }
}
