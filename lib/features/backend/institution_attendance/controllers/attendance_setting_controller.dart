import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class DaySetting {
  final RxBool isActive;
  final TextEditingController startTime;
  final TextEditingController endTime;

  DaySetting({
    required bool active,
    required String start,
    required String end,
  }) : isActive = active.obs,
       startTime = TextEditingController(text: start),
       endTime = TextEditingController(text: end);

  void dispose() {
    startTime.dispose();
    endTime.dispose();
  }
}

/// State form pengaturan Poin Kehadiran Harian & Per Slot Mapel
/// (digunakan pada aturan siswa default maupun setiap override jadwal kelas/shift).
/// Mengatur Poin Negatif (`-` Alpa Slot/Harian/Terlambat) & Poin Positif (`+` Reward & Streak Harian).
class PointSettingForm {
  final RxBool enablePoints;
  final TextEditingController absentPerSlotPoint;
  final TextEditingController latePerSlotPoint;
  final TextEditingController absentFullDayFallbackPoint;
  final TextEditingController lateCheckInPoint;
  final TextEditingController earlyCheckOutPoint;
  final TextEditingController permissionPoint;
  final TextEditingController sickPoint;

  // --- Pengaturan Fleksibel Poin Positif (+) & Streak Harian ---
  final RxBool enableRewardPoints;
  final TextEditingController onTimeDailyRewardPoint;
  final RxBool enableStreakReward;
  final RxString streakPeriodMode; // 'monthly' | 'custom_days'
  final TextEditingController streakTargetDays;
  final TextEditingController streakRewardPoint;
  final RxBool allowExcusedInStreak;

  PointSettingForm({
    bool enable = true,
    double absentSlot = 1.5,
    double lateSlot = 0.5,
    double absentFullDayFallback = 10.0,
    double lateCheckIn = 1.0,
    double earlyCheckOut = 2.0,
    double permission = 0.0,
    double sick = 0.0,
    bool enableReward = true,
    double onTimeDailyReward = 0.0,
    bool enableStreak = true,
    String streakMode = 'monthly',
    int streakDays = 20,
    double streakReward = 20.0,
    bool allowExcusedStreak = false,
  }) : enablePoints = enable.obs,
       absentPerSlotPoint = TextEditingController(
         text: absentSlot.toStringAsFixed(1),
       ),
       latePerSlotPoint = TextEditingController(
         text: lateSlot.toStringAsFixed(1),
       ),
       absentFullDayFallbackPoint = TextEditingController(
         text: absentFullDayFallback.toStringAsFixed(1),
       ),
       lateCheckInPoint = TextEditingController(
         text: lateCheckIn.toStringAsFixed(1),
       ),
       earlyCheckOutPoint = TextEditingController(
         text: earlyCheckOut.toStringAsFixed(1),
       ),
       permissionPoint = TextEditingController(
         text: permission.toStringAsFixed(1),
       ),
       sickPoint = TextEditingController(text: sick.toStringAsFixed(1)),
       enableRewardPoints = enableReward.obs,
       onTimeDailyRewardPoint = TextEditingController(
         text: onTimeDailyReward.toStringAsFixed(1),
       ),
       enableStreakReward = enableStreak.obs,
       streakPeriodMode = streakMode.obs,
       streakTargetDays = TextEditingController(text: streakDays.toString()),
       streakRewardPoint = TextEditingController(
         text: streakReward.toStringAsFixed(1),
       ),
       allowExcusedInStreak = allowExcusedStreak.obs;

  factory PointSettingForm.fromConfig(AttendancePointConfig cfg) {
    return PointSettingForm(
      enable: cfg.enablePoints,
      absentSlot: cfg.absentPerSlotPoint,
      lateSlot: cfg.latePerSlotPoint,
      absentFullDayFallback: cfg.absentFullDayFallbackPoint,
      lateCheckIn: cfg.lateCheckInPoint,
      earlyCheckOut: cfg.earlyCheckOutPoint,
      permission: cfg.permissionPoint,
      sick: cfg.sickPoint,
      enableReward: cfg.enableRewardPoints,
      onTimeDailyReward: cfg.onTimeDailyRewardPoint,
      enableStreak: cfg.enableStreakReward,
      streakMode: cfg.streakPeriodMode,
      streakDays: cfg.streakTargetDays,
      streakReward: cfg.streakRewardPoint,
      allowExcusedStreak: cfg.allowExcusedInStreak,
    );
  }

  void applyFromConfig(AttendancePointConfig cfg) {
    enablePoints.value = cfg.enablePoints;
    absentPerSlotPoint.text = cfg.absentPerSlotPoint.toStringAsFixed(1);
    latePerSlotPoint.text = cfg.latePerSlotPoint.toStringAsFixed(1);
    absentFullDayFallbackPoint.text = cfg.absentFullDayFallbackPoint.toStringAsFixed(1);
    lateCheckInPoint.text = cfg.lateCheckInPoint.toStringAsFixed(1);
    earlyCheckOutPoint.text = cfg.earlyCheckOutPoint.toStringAsFixed(1);
    permissionPoint.text = cfg.permissionPoint.toStringAsFixed(1);
    sickPoint.text = cfg.sickPoint.toStringAsFixed(1);
    enableRewardPoints.value = cfg.enableRewardPoints;
    onTimeDailyRewardPoint.text = cfg.onTimeDailyRewardPoint.toStringAsFixed(1);
    enableStreakReward.value = cfg.enableStreakReward;
    streakPeriodMode.value = cfg.streakPeriodMode;
    streakTargetDays.text = cfg.streakTargetDays.toString();
    streakRewardPoint.text = cfg.streakRewardPoint.toStringAsFixed(1);
    allowExcusedInStreak.value = cfg.allowExcusedInStreak;
  }

  AttendancePointConfig toConfig() {
    double parse(TextEditingController c, double fallback) {
      final clean = c.text.trim().replaceAll(',', '.');
      return double.tryParse(clean) ?? fallback;
    }

    int parseInt(TextEditingController c, int fallback) {
      return (int.tryParse(c.text.trim()) ?? fallback).clamp(1, 365);
    }

    return AttendancePointConfig(
      enablePoints: enablePoints.value,
      absentPerSlotPoint: parse(absentPerSlotPoint, 1.5),
      latePerSlotPoint: parse(latePerSlotPoint, 0.5),
      absentFullDayFallbackPoint: parse(absentFullDayFallbackPoint, 10.0),
      lateCheckInPoint: parse(lateCheckInPoint, 1.0),
      earlyCheckOutPoint: parse(earlyCheckOutPoint, 2.0),
      permissionPoint: parse(permissionPoint, 0.0),
      sickPoint: parse(sickPoint, 0.0),
      enableRewardPoints: enableRewardPoints.value,
      onTimeDailyRewardPoint: parse(onTimeDailyRewardPoint, 0.0),
      enableStreakReward: enableStreakReward.value,
      streakPeriodMode: streakPeriodMode.value,
      streakTargetDays: parseInt(streakTargetDays, 20),
      streakRewardPoint: parse(streakRewardPoint, 20.0),
      allowExcusedInStreak: allowExcusedInStreak.value,
    );
  }

  void dispose() {
    absentPerSlotPoint.dispose();
    latePerSlotPoint.dispose();
    absentFullDayFallbackPoint.dispose();
    lateCheckInPoint.dispose();
    earlyCheckOutPoint.dispose();
    permissionPoint.dispose();
    sickPoint.dispose();
    onTimeDailyRewardPoint.dispose();
    streakTargetDays.dispose();
    streakRewardPoint.dispose();
  }
}

/// Form state for a custom per-class / shift attendance schedule override
class ClassScheduleOverrideForm {
  final String id;
  final TextEditingController nameController;
  final RxList<String> selectedClassroomIds;
  final Map<String, DaySetting> schedules;
  final TextEditingController checkInEarlyTolerance;
  final TextEditingController checkInLateTolerance;
  final TextEditingController checkOutEarlyTolerance;
  final TextEditingController checkOutLateTolerance;
  final PointSettingForm pointForm;
  final RxBool isExpanded;

  /// Sub-tab di dalam kartu override kelas: `'schedule'` (Jam & Toleransi) | `'points'` (Poin & Streak)
  final RxString activeSubTab;

  ClassScheduleOverrideForm({
    required this.id,
    required String name,
    required List<String> classroomIds,
    required this.schedules,
    int inEarly = 60,
    int inLate = 15,
    int outEarly = 30,
    int outLate = 60,
    PointSettingForm? pointForm,
    bool initiallyExpanded = true,
  }) : nameController = TextEditingController(text: name),
       selectedClassroomIds = RxList<String>(classroomIds),
       checkInEarlyTolerance = TextEditingController(text: inEarly.toString()),
       checkInLateTolerance = TextEditingController(text: inLate.toString()),
       checkOutEarlyTolerance = TextEditingController(
         text: outEarly.toString(),
       ),
       checkOutLateTolerance = TextEditingController(text: outLate.toString()),
       pointForm = pointForm ?? PointSettingForm(),
       isExpanded = initiallyExpanded.obs,
       activeSubTab = 'schedule'.obs;

  void dispose() {
    nameController.dispose();
    for (final day in schedules.values) {
      day.dispose();
    }
    checkInEarlyTolerance.dispose();
    checkInLateTolerance.dispose();
    checkOutEarlyTolerance.dispose();
    checkOutLateTolerance.dispose();
    pointForm.dispose();
  }
}

class AttendanceSettingController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = true.obs;
  final isSaving = false.obs;

  // Active tab: 'student_default' | 'class_overrides' | 'teacher'
  final RxString activeTab = 'student_default'.obs;

  // Sub-tab pada tab Jadwal Siswa Default agar tidak perlu scroll panjang untuk mengatur poin:
  // 'schedule' (Jam Kerja & Toleransi) | 'points' (Sistem Poin & Streak Harian)
  final RxString studentDefaultSubTab = 'schedule'.obs;

  final ruleData = Rxn<InstitutionAttendanceModel>();

  // Daftar kelas aktif di sekolah untuk dipilih pada jadwal khusus kelas
  final RxList<ClassroomModel> availableClassrooms = <ClassroomModel>[].obs;

  // Filter pencarian kelas di dialog/bottom sheet
  final RxString classroomSearchQuery = ''.obs;

  // --- 4 Toleransi Untuk Siswa Reguler (Default) ---
  final studentCheckInEarlyTolerance = TextEditingController();
  final studentCheckInLateTolerance = TextEditingController();
  final studentCheckOutEarlyTolerance = TextEditingController();
  final studentCheckOutLateTolerance = TextEditingController();

  // --- Pengaturan Poin Kehadiran Harian Untuk Siswa Reguler (Default) ---
  final studentPointForm = PointSettingForm();

  // --- 4 Toleransi Untuk Guru ---
  final teacherCheckInEarlyTolerance = TextEditingController();
  final teacherCheckInLateTolerance = TextEditingController();
  final teacherCheckOutEarlyTolerance = TextEditingController();
  final teacherCheckOutLateTolerance = TextEditingController();

  // Pengaturan per hari (Reguler Siswa & Guru)
  final studentSchedules = <String, DaySetting>{};
  final teacherSchedules = <String, DaySetting>{};

  // Pengaturan jadwal khusus per kelas / shift
  final RxList<ClassScheduleOverrideForm> classOverrides = <ClassScheduleOverrideForm>[].obs;

  final List<String> days = const [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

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
    for (final override in classOverrides) {
      override.dispose();
    }
    studentCheckInEarlyTolerance.dispose();
    studentCheckInLateTolerance.dispose();
    studentCheckOutEarlyTolerance.dispose();
    studentCheckOutLateTolerance.dispose();
    studentPointForm.dispose();
    teacherCheckInEarlyTolerance.dispose();
    teacherCheckInLateTolerance.dispose();
    teacherCheckOutEarlyTolerance.dispose();
    teacherCheckOutLateTolerance.dispose();
    super.onClose();
  }

  void _initScheduleMaps() {
    for (var day in days) {
      bool defaultActive = (day != 'saturday' && day != 'sunday');
      studentSchedules[day] = DaySetting(
        active: defaultActive,
        start: '07:00',
        end: '15:00',
      );
      teacherSchedules[day] = DaySetting(
        active: defaultActive,
        start: '06:30',
        end: '15:30',
      );
    }
  }

  Future<void> fetchRule() async {
    isLoading.value = true;
    try {
      final results = await Future.wait([
        dbRefs.attendanceRuleRef.get(),
        AcademyService.getClassroom().catchError((_) => <ClassroomModel>[]),
      ]);

      final doc = results[0] as DocumentSnapshot;
      final classrooms = List<ClassroomModel>.from(results[1] as List);
      classrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      availableClassrooms.assignAll(classrooms);

      if (doc.exists) {
        ruleData.value = InstitutionAttendanceModel.fromFirestore(doc);
      } else {
        ruleData.value = _createDefaultRule();
      }
      _populateFields();
    } catch (e) {
      debugPrint('Error fetching attendance rule: $e');
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate("failed_to_load_settings_id"),
        );
      }
    } finally {
      isLoading.value = false;
    }
  }

  InstitutionAttendanceModel _createDefaultRule() {
    final sRules = <String, DailyTimeRule>{};
    final tRules = <String, DailyTimeRule>{};
    for (var day in days) {
      bool active = (day != 'saturday' && day != 'sunday');
      sRules[day] = DailyTimeRule(
        isActive: active,
        startTime: '07:00',
        endTime: '15:00',
      );
      tRules[day] = DailyTimeRule(
        isActive: active,
        startTime: '06:30',
        endTime: '15:30',
      );
    }
    return InstitutionAttendanceModel(
      id: 'attendance_rule',
      institutionId: dbRefs.schoolId.value ?? '',
      teacherRule: AttendanceRule(dailyRules: tRules),
      studentRule: AttendanceRule(dailyRules: sRules),
      classScheduleOverrides: const [],
    );
  }

  void _populateFields() {
    final sRule = ruleData.value!.studentRule;
    final tRule = ruleData.value!.teacherRule;

    studentCheckInEarlyTolerance.text = sRule.checkInEarlyTolerance.toString();
    studentCheckInLateTolerance.text = sRule.checkInLateTolerance.toString();
    studentCheckOutEarlyTolerance.text = sRule.checkOutEarlyTolerance.toString();
    studentCheckOutLateTolerance.text = sRule.checkOutLateTolerance.toString();
    studentPointForm.applyFromConfig(sRule.pointConfig);

    teacherCheckInEarlyTolerance.text = tRule.checkInEarlyTolerance.toString();
    teacherCheckInLateTolerance.text = tRule.checkInLateTolerance.toString();
    teacherCheckOutEarlyTolerance.text = tRule.checkOutEarlyTolerance.toString();
    teacherCheckOutLateTolerance.text = tRule.checkOutLateTolerance.toString();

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

    for (final old in classOverrides) {
      old.dispose();
    }
    final loadedOverrides = <ClassScheduleOverrideForm>[];
    for (final ov in ruleData.value!.classScheduleOverrides) {
      final ovSchedules = <String, DaySetting>{};
      for (final day in days) {
        final dRule = ov.rule.dailyRules[day] ?? DailyTimeRule();
        ovSchedules[day] = DaySetting(
          active: dRule.isActive,
          start: dRule.startTime,
          end: dRule.endTime,
        );
      }
      loadedOverrides.add(
        ClassScheduleOverrideForm(
          id: ov.id,
          name: ov.name,
          classroomIds: List<String>.from(ov.classroomIds),
          schedules: ovSchedules,
          inEarly: ov.rule.checkInEarlyTolerance,
          inLate: ov.rule.checkInLateTolerance,
          outEarly: ov.rule.checkOutEarlyTolerance,
          outLate: ov.rule.checkOutLateTolerance,
          pointForm: PointSettingForm.fromConfig(ov.rule.pointConfig),
          initiallyExpanded: false,
        ),
      );
    }
    classOverrides.assignAll(loadedOverrides);
  }

  // --- HELPER MANAJEMEN JADWAL KHUSUS KELAS ---

  void addClassOverride() {
    final newSchedules = <String, DaySetting>{};
    for (final day in days) {
      final defaultDay = studentSchedules[day]!;
      newSchedules[day] = DaySetting(
        active: defaultDay.isActive.value,
        start: defaultDay.startTime.text,
        end: defaultDay.endTime.text,
      );
    }

    final index = classOverrides.length + 1;
    classOverrides.add(
      ClassScheduleOverrideForm(
        id: 'override_${DateTime.now().millisecondsSinceEpoch}_$index',
        name: '${AppHelper.translate("shift_group")} #$index',
        classroomIds: [],
        schedules: newSchedules,
        inEarly: int.tryParse(studentCheckInEarlyTolerance.text) ?? 60,
        inLate: int.tryParse(studentCheckInLateTolerance.text) ?? 15,
        outEarly: int.tryParse(studentCheckOutEarlyTolerance.text) ?? 30,
        outLate: int.tryParse(studentCheckOutLateTolerance.text) ?? 60,
        pointForm: PointSettingForm.fromConfig(studentPointForm.toConfig()),
        initiallyExpanded: true,
      ),
    );
  }

  void removeClassOverride(int index) {
    if (index < 0 || index >= classOverrides.length) return;
    final removed = classOverrides.removeAt(index);
    removed.dispose();
  }

  void toggleClassroomInOverride(int overrideIndex, String classroomId) {
    if (overrideIndex < 0 || overrideIndex >= classOverrides.length) return;
    final target = classOverrides[overrideIndex];

    if (target.selectedClassroomIds.contains(classroomId)) {
      target.selectedClassroomIds.remove(classroomId);
    } else {
      for (var i = 0; i < classOverrides.length; i++) {
        if (i != overrideIndex) {
          classOverrides[i].selectedClassroomIds.remove(classroomId);
        }
      }
      target.selectedClassroomIds.add(classroomId);
    }
  }

  String? getAssignedOverrideName(String classroomId, {int? excludeIndex}) {
    for (var i = 0; i < classOverrides.length; i++) {
      if (excludeIndex != null && i == excludeIndex) continue;
      if (classOverrides[i].selectedClassroomIds.contains(classroomId)) {
        final name = classOverrides[i].nameController.text.trim();
        return name.isEmpty ? '${AppHelper.translate("shift_group")} #${i + 1}' : name;
      }
    }
    return null;
  }

  String getClassroomName(String classroomId) {
    final found = availableClassrooms.firstWhereOrNull(
      (c) => c.id == classroomId,
    );
    return found?.name ?? classroomId;
  }

  int get totalOverriddenClassesCount {
    final unique = <String>{};
    for (final ov in classOverrides) {
      unique.addAll(ov.selectedClassroomIds);
    }
    return unique.length;
  }

  List<ClassroomModel> get filteredClassroomsForPicker {
    final q = classroomSearchQuery.value.trim().toLowerCase();
    if (q.isEmpty) return availableClassrooms;
    return availableClassrooms.where((c) {
      final name = (c.name ?? '').toLowerCase();
      final code = (c.code ?? '').toLowerCase();
      return name.contains(q) || code.contains(q);
    }).toList();
  }

  Future<void> saveRule() async {
    for (var i = 0; i < classOverrides.length; i++) {
      final ov = classOverrides[i];
      if (ov.nameController.text.trim().isEmpty) {
        ov.nameController.text = '${AppHelper.translate("shift_group")} #${i + 1}';
      }
    }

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

      final serializedOverrides = <ClassScheduleOverride>[];
      for (final ov in classOverrides) {
        final ovDailyMap = <String, DailyTimeRule>{};
        for (final day in days) {
          final dSetting = ov.schedules[day]!;
          ovDailyMap[day] = DailyTimeRule(
            isActive: dSetting.isActive.value,
            startTime: dSetting.startTime.text,
            endTime: dSetting.endTime.text,
          );
        }

        serializedOverrides.add(
          ClassScheduleOverride(
            id: ov.id,
            name: ov.nameController.text.trim(),
            classroomIds: ov.selectedClassroomIds.toList(),
            rule: AttendanceRule(
              dailyRules: ovDailyMap,
              checkInEarlyTolerance: int.tryParse(ov.checkInEarlyTolerance.text) ?? 60,
              checkInLateTolerance: int.tryParse(ov.checkInLateTolerance.text) ?? 15,
              checkOutEarlyTolerance: int.tryParse(ov.checkOutEarlyTolerance.text) ?? 30,
              checkOutLateTolerance: int.tryParse(ov.checkOutLateTolerance.text) ?? 60,
              pointConfig: ov.pointForm.toConfig(),
            ),
          ),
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
          pointConfig: studentPointForm.toConfig(),
        ),
        classScheduleOverrides: serializedOverrides,
        updatedAt: Timestamp.now(),
      );

      ruleData.value = updatedModel;
      await dbRefs.attendanceRuleRef.set(
        updatedModel.toFirestore(),
        SetOptions(merge: true),
      );
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate("attendance_settings_saved_successfully"),
        );
      }
    } catch (e) {
      debugPrint('Error saving rule: $e');
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate("failed_to_save_settings"),
        );
      }
    } finally {
      isSaving.value = false;
    }
  }
}
