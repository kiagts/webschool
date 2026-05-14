import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// Sesuaikan path ke model Anda
import '../../../../models/institution_attendance/institution_attendance_model.dart';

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

  // Toleransi (Tetap Global)
  final studentCheckInEarlyTolerance = TextEditingController();
  final studentCheckInLateTolerance = TextEditingController();
  final teacherCheckInEarlyTolerance = TextEditingController();
  final teacherCheckInLateTolerance = TextEditingController();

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
      if (context.mounted) AppSnackbar.error(context, 'Gagal memuat pengaturan.');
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

    // Populasikan Toleransi
    studentCheckInEarlyTolerance.text = sRule.checkInEarlyTolerance.toString();
    studentCheckInLateTolerance.text = sRule.checkInLateTolerance.toString();
    teacherCheckInEarlyTolerance.text = tRule.checkInEarlyTolerance.toString();
    teacherCheckInLateTolerance.text = tRule.checkInLateTolerance.toString();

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
          checkInEarlyTolerance: int.tryParse(teacherCheckInEarlyTolerance.text) ?? 10,
          checkInLateTolerance: int.tryParse(teacherCheckInLateTolerance.text) ?? 10,
        ),
        studentRule: AttendanceRule(
          dailyRules: sRulesMap,
          checkInEarlyTolerance: int.tryParse(studentCheckInEarlyTolerance.text) ?? 10,
          checkInLateTolerance: int.tryParse(studentCheckInLateTolerance.text) ?? 10,
        ),
        updatedAt: Timestamp.now(),
      );

      await dbRefs.attendanceRuleRef.set(updatedModel.toFirestore(), SetOptions(merge: true));
      if (context.mounted) AppSnackbar.success(context, 'Pengaturan absensi berhasil disimpan!');
    } catch (e) {
      debugPrint('Error saving rule: $e');
      if (context.mounted) AppSnackbar.error(context, 'Gagal menyimpan pengaturan.');
    } finally {
      isSaving.value = false;
    }
  }
}
