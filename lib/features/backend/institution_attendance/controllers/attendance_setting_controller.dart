import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';

class DaySetting {
  final RxBool isActive;
  final TextEditingController startTime;
  final TextEditingController endTime;

  DaySetting({required bool active, required String start, required String end}) : isActive = active.obs, startTime = TextEditingController(text: start), endTime = TextEditingController(text: end);

  void dispose() {
    startTime.dispose();
    endTime.dispose();
  }
}

class AttendanceSettingController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = true.obs;
  final isSaving = false.obs;

  final ruleData = Rxn<InstitutionAttendanceModel>();

  // --- 4 Toleransi Untuk Siswa ---
  final studentCheckInEarlyTolerance = TextEditingController();
  final studentCheckInLateTolerance = TextEditingController();
  final studentCheckOutEarlyTolerance = TextEditingController();
  final studentCheckOutLateTolerance = TextEditingController();

  // --- 4 Toleransi Untuk Guru ---
  final teacherCheckInEarlyTolerance = TextEditingController();
  final teacherCheckInLateTolerance = TextEditingController();
  final teacherCheckOutEarlyTolerance = TextEditingController();
  final teacherCheckOutLateTolerance = TextEditingController();

  // Pengaturan per hari
  final studentSchedules = <String, DaySetting>{};
  final teacherSchedules = <String, DaySetting>{};
  final List<String> days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];

  final BuildContext context;
  AttendanceSettingController({required this.context});

  @override
  void onInit() {
    super.onInit();
    _initScheduleMaps();
    fetchRule();
  }

  @override
  void onClose() {
    for (var day in days) {
      studentSchedules[day]?.dispose();
      teacherSchedules[day]?.dispose();
    }
    studentCheckInEarlyTolerance.dispose();
    studentCheckInLateTolerance.dispose();
    studentCheckOutEarlyTolerance.dispose();
    studentCheckOutLateTolerance.dispose();
    teacherCheckInEarlyTolerance.dispose();
    teacherCheckInLateTolerance.dispose();
    teacherCheckOutEarlyTolerance.dispose();
    teacherCheckOutLateTolerance.dispose();
    super.onClose();
  }

  void _initScheduleMaps() {
    for (var day in days) {
      bool defaultActive = (day != 'saturday' && day != 'sunday');
      studentSchedules[day] = DaySetting(active: defaultActive, start: '07:00', end: '15:00');
      teacherSchedules[day] = DaySetting(active: defaultActive, start: '06:30', end: '15:30');
    }
  }

  Future<void> fetchRule() async {
    isLoading.value = true;
    try {
      final doc = await dbRefs.attendanceRuleRef.get();
      if (doc.exists) {
        ruleData.value = InstitutionAttendanceModel.fromFirestore(doc);
      } else {
        ruleData.value = _createDefaultRule();
      }
      _populateFields();
    } catch (e) {
      debugPrint('Error fetching attendance rule: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_load_settings_id"));
    } finally {
      isLoading.value = false;
    }
  }

  InstitutionAttendanceModel _createDefaultRule() {
    final sRules = <String, DailyTimeRule>{};
    final tRules = <String, DailyTimeRule>{};
    for (var day in days) {
      bool active = (day != 'saturday' && day != 'sunday');
      sRules[day] = DailyTimeRule(isActive: active, startTime: '07:00', endTime: '15:00');
      tRules[day] = DailyTimeRule(isActive: active, startTime: '06:30', endTime: '15:30');
    }
    return InstitutionAttendanceModel(
      id: 'attendance_rule',
      institutionId: dbRefs.schoolId.value ?? '',
      teacherRule: AttendanceRule(dailyRules: tRules),
      studentRule: AttendanceRule(dailyRules: sRules),
    );
  }

  void _populateFields() {
    final sRule = ruleData.value!.studentRule;
    final tRule = ruleData.value!.teacherRule;

    // Populasikan 4 Toleransi Siswa
    studentCheckInEarlyTolerance.text = sRule.checkInEarlyTolerance.toString();
    studentCheckInLateTolerance.text = sRule.checkInLateTolerance.toString();
    studentCheckOutEarlyTolerance.text = sRule.checkOutEarlyTolerance.toString();
    studentCheckOutLateTolerance.text = sRule.checkOutLateTolerance.toString();

    // Populasikan 4 Toleransi Guru
    teacherCheckInEarlyTolerance.text = tRule.checkInEarlyTolerance.toString();
    teacherCheckInLateTolerance.text = tRule.checkInLateTolerance.toString();
    teacherCheckOutEarlyTolerance.text = tRule.checkOutEarlyTolerance.toString();
    teacherCheckOutLateTolerance.text = tRule.checkOutLateTolerance.toString();

    // Populasikan Jadwal Harian
    for (var day in days) {
      final sDay = sRule.dailyRules[day] ?? DailyTimeRule();
      studentSchedules[day]!.isActive.value = sDay.isActive;
      studentSchedules[day]!.startTime.text = sDay.startTime;
      studentSchedules[day]!.endTime.text = sDay.endTime;

      final tDay = tRule.dailyRules[day] ?? DailyTimeRule();
      teacherSchedules[day]!.isActive.value = tDay.isActive;
      teacherSchedules[day]!.startTime.text = tDay.startTime;
      teacherSchedules[day]!.endTime.text = tDay.endTime;
    }
  }

  Future<void> saveRule() async {
    isSaving.value = true;
    try {
      final sRulesMap = <String, DailyTimeRule>{};
      final tRulesMap = <String, DailyTimeRule>{};

      for (var day in days) {
        sRulesMap[day] = DailyTimeRule(
          isActive: studentSchedules[day]!.isActive.value,
          startTime: studentSchedules[day]!.startTime.text,
          endTime: studentSchedules[day]!.endTime.text,
        );
        tRulesMap[day] = DailyTimeRule(
          isActive: teacherSchedules[day]!.isActive.value,
          startTime: teacherSchedules[day]!.startTime.text,
          endTime: teacherSchedules[day]!.endTime.text,
        );
      }

      final updatedModel = InstitutionAttendanceModel(
        id: 'attendance_rule',
        institutionId: dbRefs.schoolId.value ?? '',
        teacherRule: AttendanceRule(
          dailyRules: tRulesMap,
          checkInEarlyTolerance: int.tryParse(teacherCheckInEarlyTolerance.text) ?? 60,
          checkInLateTolerance: int.tryParse(teacherCheckInLateTolerance.text) ?? 15,
          checkOutEarlyTolerance: int.tryParse(teacherCheckOutEarlyTolerance.text) ?? 30,
          checkOutLateTolerance: int.tryParse(teacherCheckOutLateTolerance.text) ?? 60,
        ),
        studentRule: AttendanceRule(
          dailyRules: sRulesMap,
          checkInEarlyTolerance: int.tryParse(studentCheckInEarlyTolerance.text) ?? 60,
          checkInLateTolerance: int.tryParse(studentCheckInLateTolerance.text) ?? 15,
          checkOutEarlyTolerance: int.tryParse(studentCheckOutEarlyTolerance.text) ?? 30,
          checkOutLateTolerance: int.tryParse(studentCheckOutLateTolerance.text) ?? 60,
        ),
        updatedAt: Timestamp.now(),
      );

      await dbRefs.attendanceRuleRef.set(updatedModel.toFirestore(), SetOptions(merge: true));
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate("attendance_settings_saved_successfully"));
    } catch (e) {
      debugPrint('Error saving rule: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_save_settings"));
    } finally {
      isSaving.value = false;
    }
  }
}
