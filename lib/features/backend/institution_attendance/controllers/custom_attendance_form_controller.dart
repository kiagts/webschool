import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../utils/services/academy_service.dart';

/// Kandidat petugas kegiatan (mendukung Guru, Staf, maupun Siswa Aktif)
class CustomOfficerCandidate {
  final String id;
  final String name;
  final String role; // 'teacher' | 'staff' | 'student'
  final String? email;
  final String? nisn;
  final String? classId;
  final String? className;

  const CustomOfficerCandidate({
    required this.id,
    required this.name,
    required this.role,
    this.email,
    this.nisn,
    this.classId,
    this.className,
  });

  bool get isStudent => role == 'student';

  String get subtitle {
    if (isStudent) {
      final cls = (className ?? '').trim();
      final idStr = (nisn ?? '').trim();
      if (cls.isNotEmpty && idStr.isNotEmpty) return '$cls • $idStr';
      if (cls.isNotEmpty) return cls;
      if (idStr.isNotEmpty) return 'ID: $idStr';
      return AppHelper.translate('student');
    }
    return (email ?? '').trim();
  }
}

class CustomAttendanceFormController extends GetxController {
  final BuildContext context;
  final CustomAttendanceSessionModel? existingSession;

  CustomAttendanceFormController({
    required this.context,
    this.existingSession,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final isSaving = false.obs;
  final isFetchingClasses = false.obs;
  final isFetchingOfficers = false.obs;

  bool get isEditMode => existingSession != null;

  /// Tab pengelompokan Form Custom Attendance agar tidak perlu scroll panjang:
  /// - `'general_schedule'`: 1. Info & Jadwal
  /// - `'participants_officers'`: 2. Peserta & Petugas
  /// - `'permission_points'`: 3. Perizinan & Sistem Poin
  final activeFormTab = 'general_schedule'.obs;

  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final officerSearchController = TextEditingController();

  final checkInEarlyToleranceCtrl = TextEditingController();
  final checkInLateToleranceCtrl = TextEditingController();
  final checkOutEarlyToleranceCtrl = TextEditingController();
  final checkOutLateToleranceCtrl = TextEditingController();
  final defaultMenstruationDaysCtrl = TextEditingController(text: '7');

  // --- PENGATURAN POIN KEHADIRAN KEGIATAN, DETEKSI BOLOS & STREAK REWARD ---
  final enablePoints = true.obs;
  final absentPointCtrl = TextEditingController(text: '10.0');
  final exemptIfAbsentFullDayInDaily = true.obs;
  final absentFullDayCustomPointCtrl = TextEditingController(text: '0.0');
  final latePointCtrl = TextEditingController(text: '2.0');
  final earlyLeavePointCtrl = TextEditingController(text: '3.0');
  final permissionPointCtrl = TextEditingController(text: '0.0');

  // --- POIN POSITIF (+) & STREAK KEGIATAN / SHOLAT YANG FLEKSIBEL ---
  final enableRewardPoints = true.obs;
  final onTimePresentRewardPointCtrl = TextEditingController(text: '0.0');
  final enableStreakReward = true.obs;
  final streakPeriodMode = 'monthly'.obs; // 'monthly' | 'custom_sessions'
  final streakTargetSessionsCtrl = TextEditingController(text: '15');
  final streakRewardPointCtrl = TextEditingController(text: '15.0');
  final freezeStreakOnMenstruationAndDispensation = true.obs;

  // Kategori kegiatan: 'prayer' | 'routine' | 'extracurricular' | 'event'
  final selectedCategory = 'event'.obs;

  // Frekuensi Jadwal: 'single' (1 Tanggal) | 'date_range' (Rentang Tanggal) | 'recurring' (Rutin Mingguan)
  final scheduleType = 'single'.obs;
  bool get isRecurring => scheduleType.value == 'recurring';
  bool get isDateRange => scheduleType.value == 'date_range';

  final recurringDays = <String>[
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
  ].obs;

  // Metode scan QR: 'both' | 'student_scan' | 'teacher_scan'
  final scanMethod = 'both'.obs;

  // Apakah wajib scan keluar/pulang (2x scan) atau cukup 1x scan kehadiran
  final requireCheckOut = false.obs;

  final selectedDate = Rxn<DateTime>(DateTime.now());
  final selectedEndDate = Rxn<DateTime>(
    DateTime.now().add(const Duration(days: 2)),
  );
  final startTime = Rxn<TimeOfDay>();
  final endTime = Rxn<TimeOfDay>();
  final selectedParticipant = 'all'.obs;
  final isClose = RxBool(false);

  // Kelas peserta
  final availableClasses = RxList<Map<String, dynamic>>([]);
  final selectedClassIds = <String>[].obs;

  // --- PENGATURAN PERIZINAN KHUSUS KEGIATAN & IZIN HAID ---
  final enableCustomPermission = true.obs;
  final enableMenstruationPermit = false.obs;
  final syncInstitutionPermission = true.obs;

  // --- VERIFIKASI WAJAH FLEKSIBEL PER SESI & PER KELAS ---
  final enableFacial = false.obs;
  final facialTargetMode = 'all'.obs;
  final facialEnabledClassIds = <String>[].obs;

  List<Map<String, dynamic>> get availableFacialClasses {
    if (selectedParticipant.value == 'selected_groups' && selectedClassIds.isNotEmpty) {
      return availableClasses.where((cls) => selectedClassIds.contains(cls['id'])).toList();
    }
    return availableClasses;
  }

  // --- PETUGAS KEGIATAN (GURU, STAF, & SISWA) BESERTA LEVEL AKSES ---
  final availableOfficerCandidates = <CustomOfficerCandidate>[].obs;
  final filteredOfficerCandidates = <CustomOfficerCandidate>[].obs;

  final officerRoleFilter = 'all'.obs;
  final officerStudentClassFilter = RxnString(null);

  final selectedOfficerIds = <String>[].obs;
  final selectedOfficerNamesMap = <String, String>{}.obs;
  final selectedOfficerRolesMap = <String, String>{}.obs;
  final selectedOfficerClassesMap = <String, String>{}.obs;
  final selectedOfficerLevelsMap = <String, String>{}.obs;

  final allowOfficerStatusOverride = true.obs;

  int get scanOnlyOfficersCount => selectedOfficerIds
      .where(
        (id) => getOfficerLevel(id) == CustomAttendanceSessionModel.officerLevelScanOnly,
      )
      .length;

  int get recapOfficersCount => selectedOfficerIds
      .where(
        (id) => getOfficerLevel(id) == CustomAttendanceSessionModel.officerLevelScanAndRecap,
      )
      .length;

  static const List<Map<String, String>> weekDaysList = [
    {'id': 'monday', 'labelKey': 'mon_short', 'fallback': 'Sen'},
    {'id': 'tuesday', 'labelKey': 'tue_short', 'fallback': 'Sel'},
    {'id': 'wednesday', 'labelKey': 'wed_short', 'fallback': 'Rab'},
    {'id': 'thursday', 'labelKey': 'thu_short', 'fallback': 'Kam'},
    {'id': 'friday', 'labelKey': 'fri_short', 'fallback': 'Jum'},
    {'id': 'saturday', 'labelKey': 'sat_short', 'fallback': 'Sab'},
    {'id': 'sunday', 'labelKey': 'sun_short', 'fallback': 'Min'},
  ];

  @override
  void onInit() {
    super.onInit();
    _fetchClasses();
    _fetchAllOfficerCandidates();

    ever<String>(selectedCategory, (cat) {
      if (cat == 'prayer') {
        enableCustomPermission.value = true;
        enableMenstruationPermit.value = true;
      }
    });

    if (existingSession != null) {
      _populateForm();
    } else {
      _autoAssignCreatorIfTeacher();
    }
  }

  @override
  void onClose() {
    titleController.dispose();
    descriptionController.dispose();
    officerSearchController.dispose();
    checkInEarlyToleranceCtrl.dispose();
    checkInLateToleranceCtrl.dispose();
    checkOutEarlyToleranceCtrl.dispose();
    checkOutLateToleranceCtrl.dispose();
    defaultMenstruationDaysCtrl.dispose();
    absentPointCtrl.dispose();
    absentFullDayCustomPointCtrl.dispose();
    latePointCtrl.dispose();
    earlyLeavePointCtrl.dispose();
    permissionPointCtrl.dispose();
    onTimePresentRewardPointCtrl.dispose();
    streakTargetSessionsCtrl.dispose();
    streakRewardPointCtrl.dispose();
    super.onClose();
  }

  void _autoAssignCreatorIfTeacher() {
    try {
      if (!Get.isRegistered<UserController>()) return;
      final currentUser = Get.find<UserController>().userData.value;
      if (currentUser == null || currentUser.id == null) return;
      final role = (currentUser.role ?? '').toLowerCase();
      if (role == 'teacher' || role == 'staff') {
        final uid = currentUser.id!;
        selectedOfficerIds.add(uid);
        selectedOfficerNamesMap[uid] = currentUser.name ?? AppHelper.translate('supervising_teacher');
        selectedOfficerRolesMap[uid] = role;
        selectedOfficerLevelsMap[uid] = CustomAttendanceSessionModel.officerLevelScanAndRecap;
      }
    } catch (_) {}
  }

  void toggleTargetClassSelection(String classId) {
    if (selectedClassIds.contains(classId)) {
      selectedClassIds.remove(classId);
      facialEnabledClassIds.remove(classId);
    } else {
      selectedClassIds.add(classId);
    }
  }

  void toggleFacialClassSelection(String classId) {
    if (facialEnabledClassIds.contains(classId)) {
      facialEnabledClassIds.remove(classId);
    } else {
      facialEnabledClassIds.add(classId);
    }
  }

  void selectAllFacialClasses() {
    final ids = availableFacialClasses.map((c) => c['id']?.toString() ?? '').where((id) => id.isNotEmpty).toList();
    facialEnabledClassIds.assignAll(ids);
  }

  void clearFacialClasses() {
    facialEnabledClassIds.clear();
  }

  void setScheduleType(String type) {
    if (isEditMode) {
      AppSnackbar.warning(
        context,
        AppHelper.translate('schedule_type_locked_warning'),
      );
      return;
    }
    scheduleType.value = type;
    if (type == 'date_range' && selectedEndDate.value == null) {
      final base = selectedDate.value ?? DateTime.now();
      selectedEndDate.value = base.add(const Duration(days: 2));
    }
  }

  /// Template cepat untuk mempermudah pembuatan sesi Sholat Musholla / Kegiatan Sekolah
  void applyPreset(String presetKey) {
    if (isEditMode) return;

    if (presetKey == 'dzuhur') {
      selectedCategory.value = 'prayer';
      titleController.text = 'Sholat Dzuhur Berjamaah';
      descriptionController.text = 'Absensi kehadiran sholat Dzuhur di Musholla';
      scheduleType.value = 'recurring';
      recurringDays.assignAll([
        'monday',
        'tuesday',
        'wednesday',
        'thursday',
        'friday',
      ]);
      startTime.value = const TimeOfDay(hour: 12, minute: 0);
      endTime.value = const TimeOfDay(hour: 13, minute: 0);
      scanMethod.value = 'both';
      requireCheckOut.value = false;
      selectedParticipant.value = 'student';
      enableCustomPermission.value = true;
      enableMenstruationPermit.value = true;
      syncInstitutionPermission.value = true;
      defaultMenstruationDaysCtrl.text = '7';
      enablePoints.value = true;
      absentPointCtrl.text = '10.0';
      exemptIfAbsentFullDayInDaily.value = true;
      latePointCtrl.text = '2.0';
      enableRewardPoints.value = true;
      enableStreakReward.value = true;
      streakPeriodMode.value = 'monthly';
      streakTargetSessionsCtrl.text = '15';
      streakRewardPointCtrl.text = '15.0';
      freezeStreakOnMenstruationAndDispensation.value = true;
      checkInEarlyToleranceCtrl.text = '15';
      checkInLateToleranceCtrl.text = '30';
    } else if (presetKey == 'dhuha') {
      selectedCategory.value = 'prayer';
      titleController.text = 'Sholat Dhuha';
      descriptionController.text = 'Absensi pembiasaan sholat Dhuha di Musholla';
      scheduleType.value = 'recurring';
      recurringDays.assignAll([
        'monday',
        'tuesday',
        'wednesday',
        'thursday',
        'friday',
      ]);
      startTime.value = const TimeOfDay(hour: 7, minute: 0);
      endTime.value = const TimeOfDay(hour: 7, minute: 45);
      scanMethod.value = 'both';
      requireCheckOut.value = false;
      selectedParticipant.value = 'student';
      enableCustomPermission.value = true;
      enableMenstruationPermit.value = true;
      syncInstitutionPermission.value = true;
      defaultMenstruationDaysCtrl.text = '7';
      enablePoints.value = true;
      absentPointCtrl.text = '10.0';
      exemptIfAbsentFullDayInDaily.value = true;
      latePointCtrl.text = '2.0';
      enableRewardPoints.value = true;
      enableStreakReward.value = true;
      streakPeriodMode.value = 'monthly';
      streakTargetSessionsCtrl.text = '15';
      streakRewardPointCtrl.text = '15.0';
      freezeStreakOnMenstruationAndDispensation.value = true;
      checkInEarlyToleranceCtrl.text = '15';
      checkInLateToleranceCtrl.text = '20';
    } else if (presetKey == 'morning_assembly') {
      selectedCategory.value = 'routine';
      titleController.text = 'Apel & Pembiasaan Pagi';
      descriptionController.text = 'Kegiatan literasi dan apel pagi siswa';
      scheduleType.value = 'recurring';
      recurringDays.assignAll([
        'monday',
        'tuesday',
        'wednesday',
        'thursday',
        'friday',
      ]);
      startTime.value = const TimeOfDay(hour: 6, minute: 45);
      endTime.value = const TimeOfDay(hour: 7, minute: 15);
      scanMethod.value = 'both';
      requireCheckOut.value = false;
      selectedParticipant.value = 'student';
      enableCustomPermission.value = true;
      enableMenstruationPermit.value = false;
      syncInstitutionPermission.value = true;
      enablePoints.value = true;
      absentPointCtrl.text = '5.0';
      exemptIfAbsentFullDayInDaily.value = true;
      latePointCtrl.text = '1.5';
      checkInEarlyToleranceCtrl.text = '15';
      checkInLateToleranceCtrl.text = '15';
    } else if (presetKey == 'extracurricular') {
      selectedCategory.value = 'extracurricular';
      titleController.text = 'Ekstrakurikuler';
      descriptionController.text = 'Absensi kegiatan ekstrakurikuler sore';
      scheduleType.value = 'recurring';
      recurringDays.assignAll(['friday', 'saturday']);
      startTime.value = const TimeOfDay(hour: 15, minute: 0);
      endTime.value = const TimeOfDay(hour: 17, minute: 0);
      scanMethod.value = 'both';
      requireCheckOut.value = false;
      selectedParticipant.value = 'student';
      enableCustomPermission.value = true;
      enableMenstruationPermit.value = false;
      syncInstitutionPermission.value = true;
      enablePoints.value = true;
      absentPointCtrl.text = '5.0';
      exemptIfAbsentFullDayInDaily.value = true;
      latePointCtrl.text = '1.0';
    } else if (presetKey == 'seminar') {
      selectedCategory.value = 'event';
      titleController.text = '';
      descriptionController.text = '';
      scheduleType.value = 'single';
      selectedDate.value = DateTime.now();
      startTime.value = const TimeOfDay(hour: 8, minute: 0);
      endTime.value = const TimeOfDay(hour: 12, minute: 0);
      scanMethod.value = 'both';
      requireCheckOut.value = true;
      enableCustomPermission.value = true;
      enableMenstruationPermit.value = false;
      syncInstitutionPermission.value = true;
      enablePoints.value = true;
      absentPointCtrl.text = '10.0';
      exemptIfAbsentFullDayInDaily.value = true;
      latePointCtrl.text = '2.0';
      earlyLeavePointCtrl.text = '3.0';
    }
  }

  void toggleRecurringDay(String dayId) {
    if (recurringDays.contains(dayId)) {
      if (recurringDays.length > 1) {
        recurringDays.remove(dayId);
      }
    } else {
      recurringDays.add(dayId);
    }
  }

  Future<void> _fetchClasses() async {
    isFetchingClasses.value = true;
    try {
      final classModels = await AcademyService.getClassroom();
      final classes = classModels.map((cls) {
        return {
          'id': cls.id,
          'name': cls.name ?? AppHelper.translate("unknown_class"),
        };
      }).toList();

      classes.sort(
        (a, b) => (a['name'] as String).compareTo(b['name'] as String),
      );
      availableClasses.assignAll(classes);
    } catch (e) {
      debugPrint('Error fetching classes: $e');
    } finally {
      isFetchingClasses.value = false;
    }
  }

  Future<void> _fetchAllOfficerCandidates() async {
    isFetchingOfficers.value = true;
    try {
      String runningYear = '';
      if (Get.isRegistered<InstitutionSettingController>()) {
        runningYear = Get.find<InstitutionSettingController>().schoolSetting.value?.runningYear ?? '';
      }

      final futures = <Future<QuerySnapshot>>[
        dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'teacher').get(),
        dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'staff').get(),
        if (runningYear.isNotEmpty) dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get() else dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: 'active').get(),
      ];

      final results = await Future.wait(futures);
      final Map<String, CustomOfficerCandidate> candidateMap = {};

      for (final doc in results[0].docs) {
        final u = UserModel.fromFirestore(doc);
        if ((u.id ?? '').isNotEmpty) {
          candidateMap[u.id!] = CustomOfficerCandidate(
            id: u.id!,
            name: u.name ?? AppHelper.translate('teacher'),
            role: 'teacher',
            email: u.email,
          );
        }
      }

      for (final doc in results[1].docs) {
        final u = UserModel.fromFirestore(doc);
        if ((u.id ?? '').isNotEmpty) {
          candidateMap[u.id!] = CustomOfficerCandidate(
            id: u.id!,
            name: u.name ?? 'Staff',
            role: 'staff',
            email: u.email,
          );
        }
      }

      for (final doc in results[2].docs) {
        final st = StudentAdmissionModel.fromFirestore(doc);
        final uid = (st.userId ?? '').trim();
        if (uid.isNotEmpty && !candidateMap.containsKey(uid)) {
          candidateMap[uid] = CustomOfficerCandidate(
            id: uid,
            name: st.name ?? AppHelper.translate('student'),
            role: 'student',
            classId: st.classroomId,
            className: st.className,
          );
        }
      }

      final candidates = candidateMap.values.toList()
        ..sort((a, b) {
          if (a.isStudent != b.isStudent) {
            return a.isStudent ? 1 : -1;
          }
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });

      availableOfficerCandidates.assignAll(candidates);
      _applyOfficerFilters();

      for (final c in candidates) {
        if (selectedOfficerIds.contains(c.id)) {
          selectedOfficerNamesMap[c.id] = c.name;
          selectedOfficerRolesMap[c.id] = c.role;
          if (c.className != null && c.className!.isNotEmpty) {
            selectedOfficerClassesMap[c.id] = c.className!;
          }
        }
      }
    } catch (e) {
      debugPrint(
        'Error fetching officer candidates (teachers, staff, students): $e',
      );
    } finally {
      isFetchingOfficers.value = false;
    }
  }

  void setOfficerRoleFilter(String roleFilter) {
    officerRoleFilter.value = roleFilter;
    if (roleFilter != 'student') {
      officerStudentClassFilter.value = null;
    }
    _applyOfficerFilters();
  }

  void setOfficerStudentClassFilter(String? classId) {
    officerStudentClassFilter.value = classId;
    _applyOfficerFilters();
  }

  void searchTeachersAndStaff(String query) {
    _applyOfficerFilters(queryOverride: query);
  }

  void _applyOfficerFilters({String? queryOverride}) {
    final q = (queryOverride ?? officerSearchController.text).trim().toLowerCase();
    final roleFilter = officerRoleFilter.value;
    final clsFilter = officerStudentClassFilter.value;

    filteredOfficerCandidates.assignAll(
      availableOfficerCandidates.where((c) {
        if (roleFilter == 'teacher_staff' && c.isStudent) return false;
        if (roleFilter == 'student' && !c.isStudent) return false;
        if (clsFilter != null && clsFilter.isNotEmpty) {
          if (!c.isStudent || c.classId != clsFilter) return false;
        }
        if (q.isEmpty) return true;
        final matchName = c.name.toLowerCase().contains(q);
        final matchEmail = (c.email ?? '').toLowerCase().contains(q);
        final matchNisn = (c.nisn ?? '').toLowerCase().contains(q);
        final matchClass = (c.className ?? '').toLowerCase().contains(q);
        final matchId = c.id.toLowerCase().contains(q);
        return matchName || matchEmail || matchNisn || matchClass || matchId;
      }).toList(),
    );
  }

  String getOfficerLevel(String uid) {
    return selectedOfficerLevelsMap[uid] ?? CustomAttendanceSessionModel.officerLevelScanOnly;
  }

  String getOfficerRole(String uid) {
    return selectedOfficerRolesMap[uid] ?? 'teacher';
  }

  String? getOfficerClassName(String uid) {
    return selectedOfficerClassesMap[uid];
  }

  void setOfficerLevel(String uid, String level) {
    if (!selectedOfficerIds.contains(uid)) return;
    selectedOfficerLevelsMap[uid] = CustomAttendanceSessionModel.normalizeOfficerLevel(level);
    selectedOfficerLevelsMap.refresh();
    _syncAllowOfficerOverrideFlag();
  }

  void toggleOfficerLevel(String uid) {
    final current = getOfficerLevel(uid);
    final next = current == CustomAttendanceSessionModel.officerLevelScanAndRecap ? CustomAttendanceSessionModel.officerLevelScanOnly : CustomAttendanceSessionModel.officerLevelScanAndRecap;
    setOfficerLevel(uid, next);
  }

  void toggleOfficerCandidateSelection(CustomOfficerCandidate candidate) {
    final uid = candidate.id;
    if (uid.isEmpty) return;

    if (selectedOfficerIds.contains(uid)) {
      removeOfficerById(uid);
    } else {
      selectedOfficerIds.add(uid);
      selectedOfficerNamesMap[uid] = candidate.name;
      selectedOfficerRolesMap[uid] = candidate.role;
      if (candidate.className != null && candidate.className!.isNotEmpty) {
        selectedOfficerClassesMap[uid] = candidate.className!;
      }
      selectedOfficerLevelsMap[uid] = candidate.isStudent ? CustomAttendanceSessionModel.officerLevelScanOnly : CustomAttendanceSessionModel.officerLevelScanAndRecap;
      _syncAllowOfficerOverrideFlag();
    }
  }

  bool addOfficerByBarcode(String rawCode) {
    final clean = rawCode.trim();
    if (clean.isEmpty) return false;

    final candidate = availableOfficerCandidates.firstWhereOrNull(
      (c) => c.id == clean || (c.nisn != null && c.nisn!.trim() == clean),
    );
    if (candidate == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('student_or_officer_not_found_by_barcode'),
      );
      return false;
    }

    if (!selectedOfficerIds.contains(candidate.id)) {
      selectedOfficerIds.add(candidate.id);
      selectedOfficerNamesMap[candidate.id] = candidate.name;
      selectedOfficerRolesMap[candidate.id] = candidate.role;
      if (candidate.className != null && candidate.className!.isNotEmpty) {
        selectedOfficerClassesMap[candidate.id] = candidate.className!;
      }
      selectedOfficerLevelsMap[candidate.id] = candidate.isStudent ? CustomAttendanceSessionModel.officerLevelScanOnly : CustomAttendanceSessionModel.officerLevelScanAndRecap;
      _syncAllowOfficerOverrideFlag();
    }

    AppSnackbar.success(
      context,
      "${candidate.name} (${candidate.isStudent ? (candidate.className ?? AppHelper.translate('student')) : candidate.role.toUpperCase()}) ditambahkan sebagai petugas.",
    );
    return true;
  }

  void removeOfficerById(String uid) {
    selectedOfficerIds.remove(uid);
    selectedOfficerNamesMap.remove(uid);
    selectedOfficerRolesMap.remove(uid);
    selectedOfficerClassesMap.remove(uid);
    selectedOfficerLevelsMap.remove(uid);
    _syncAllowOfficerOverrideFlag();
  }

  void _syncAllowOfficerOverrideFlag() {
    allowOfficerStatusOverride.value = selectedOfficerLevelsMap.values.any(
      (lvl) => lvl == CustomAttendanceSessionModel.officerLevelScanAndRecap,
    );
  }

  TimeOfDay? _parseTime(String timeStr) {
    if (timeStr.isEmpty) return null;
    final parts = timeStr.split(':');
    if (parts.length == 2) {
      return TimeOfDay(
        hour: int.tryParse(parts[0]) ?? 0,
        minute: int.tryParse(parts[1]) ?? 0,
      );
    }
    return null;
  }

  String _formatTime(TimeOfDay? time) {
    if (time == null) return "00:00";
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  void _populateForm() {
    final data = existingSession!;
    titleController.text = data.title;
    descriptionController.text = data.description;
    selectedCategory.value = data.category;
    scheduleType.value = data.scheduleType;
    if (data.recurringDays.isNotEmpty) {
      recurringDays.assignAll(data.recurringDays);
    }
    scanMethod.value = data.scanMethod;
    requireCheckOut.value = data.requireCheckOut;
    selectedDate.value = data.date.toDate();
    if (data.endDate != null) {
      selectedEndDate.value = data.endDate!.toDate();
    } else {
      selectedEndDate.value = data.date.toDate().add(const Duration(days: 1));
    }
    startTime.value = _parseTime(data.startTime);
    endTime.value = _parseTime(data.endTime);
    selectedParticipant.value = data.targetParticipants;
    isClose.value = data.isClosed;
    allowOfficerStatusOverride.value = data.allowOfficerStatusOverride;

    enableCustomPermission.value = data.enableCustomPermission;
    enableMenstruationPermit.value = data.enableMenstruationPermit;
    syncInstitutionPermission.value = data.syncInstitutionPermission;
    defaultMenstruationDaysCtrl.text = data.defaultMenstruationDays.toString();

    final pt = data.pointConfig;
    enablePoints.value = pt.enablePoints;
    absentPointCtrl.text = pt.absentPoint.toStringAsFixed(1);
    exemptIfAbsentFullDayInDaily.value = pt.exemptIfAbsentFullDayInDaily;
    absentFullDayCustomPointCtrl.text = pt.absentFullDayCustomPoint.toStringAsFixed(1);
    latePointCtrl.text = pt.latePoint.toStringAsFixed(1);
    earlyLeavePointCtrl.text = pt.earlyLeavePoint.toStringAsFixed(1);
    permissionPointCtrl.text = pt.permissionPoint.toStringAsFixed(1);
    enableRewardPoints.value = pt.enableRewardPoints;
    onTimePresentRewardPointCtrl.text = pt.onTimePresentRewardPoint.toStringAsFixed(1);
    enableStreakReward.value = pt.enableStreakReward;
    streakPeriodMode.value = pt.streakPeriodMode;
    streakTargetSessionsCtrl.text = pt.streakTargetSessions.toString();
    streakRewardPointCtrl.text = pt.streakRewardPoint.toStringAsFixed(1);
    freezeStreakOnMenstruationAndDispensation.value = pt.freezeStreakOnMenstruationAndDispensation;

    enableFacial.value = data.enableFacial;
    facialEnabledClassIds.assignAll(data.normalizedFacialEnabledClassIds);
    facialTargetMode.value = data.normalizedFacialEnabledClassIds.isNotEmpty ? 'selected' : 'all';

    selectedOfficerIds.assignAll(data.assignedOfficerIds);
    for (int i = 0; i < data.assignedOfficerIds.length; i++) {
      final id = data.assignedOfficerIds[i];
      final name = i < data.assignedOfficerNames.length ? data.assignedOfficerNames[i] : AppHelper.translate('officer');
      selectedOfficerNamesMap[id] = name;
      selectedOfficerRolesMap[id] = data.getOfficerRole(id);
      selectedOfficerLevelsMap[id] = data.getOfficerLevel(id);
      if (data.assignedOfficerClasses.containsKey(id)) {
        selectedOfficerClassesMap[id] = data.assignedOfficerClasses[id]!;
      }
    }

    checkInEarlyToleranceCtrl.text = data.checkInEarlyTolerance?.toString() ?? '';
    checkInLateToleranceCtrl.text = data.checkInLateTolerance?.toString() ?? '';
    checkOutEarlyToleranceCtrl.text = data.checkOutEarlyTolerance?.toString() ?? '';
    checkOutLateToleranceCtrl.text = data.checkOutLateTolerance?.toString() ?? '';

    if (data.targetParticipants == 'selected_groups' && data.targetGroupIds != null) {
      selectedClassIds.assignAll(data.targetGroupIds!);
    }
  }

  Future<void> saveSession() async {
    if (titleController.text.trim().isEmpty) {
      activeFormTab.value = 'general_schedule';
      AppSnackbar.error(
        context,
        AppHelper.translate("error_event_title_empty"),
      );
      return;
    }

    final String lockedScheduleType = isEditMode ? existingSession!.scheduleType : scheduleType.value;
    final bool lockedIsRecurring = lockedScheduleType == 'recurring';
    final bool lockedIsDateRange = lockedScheduleType == 'date_range';

    if (!lockedIsRecurring && selectedDate.value == null) {
      activeFormTab.value = 'general_schedule';
      AppSnackbar.error(context, AppHelper.translate("error_event_date_empty"));
      return;
    }
    if (lockedIsDateRange) {
      if (selectedEndDate.value == null) {
        activeFormTab.value = 'general_schedule';
        AppSnackbar.error(context, AppHelper.translate('select_end_date'));
        return;
      }
      final startOnly = DateTime(
        selectedDate.value!.year,
        selectedDate.value!.month,
        selectedDate.value!.day,
      );
      final endOnly = DateTime(
        selectedEndDate.value!.year,
        selectedEndDate.value!.month,
        selectedEndDate.value!.day,
      );
      if (endOnly.isBefore(startOnly)) {
        activeFormTab.value = 'general_schedule';
        AppSnackbar.error(
          context,
          AppHelper.translate("end_date_cannot_be_before_start_date"),
        );
        return;
      }
    }
    if (lockedIsRecurring && recurringDays.isEmpty) {
      activeFormTab.value = 'general_schedule';
      AppSnackbar.error(context, AppHelper.translate("select_active_days"));
      return;
    }
    if (startTime.value == null || endTime.value == null) {
      activeFormTab.value = 'general_schedule';
      AppSnackbar.error(context, AppHelper.translate("error_event_time_empty"));
      return;
    }
    if (selectedParticipant.value == 'selected_groups' && selectedClassIds.isEmpty) {
      activeFormTab.value = 'participants_officers';
      AppSnackbar.error(
        context,
        AppHelper.translate("error_target_class_empty"),
      );
      return;
    }

    final bool effectiveEnableFacial = selectedParticipant.value == 'teacher' ? false : enableFacial.value;
    if (effectiveEnableFacial && facialTargetMode.value == 'selected' && facialEnabledClassIds.isEmpty) {
      activeFormTab.value = 'participants_officers';
      AppSnackbar.error(
        context,
        AppHelper.translate('error_facial_class_empty'),
      );
      return;
    }

    isSaving.value = true;
    try {
      final docRef = existingSession != null ? dbRefs.customAttendancesRef.doc(existingSession!.id) : dbRefs.customAttendancesRef.doc();

      final effectiveDate = selectedDate.value ?? DateTime.now();
      final effectiveEndDate = lockedIsDateRange ? (selectedEndDate.value ?? effectiveDate) : null;

      final List<String> officerIds = selectedOfficerIds.toList();
      final List<String> officerNames = officerIds
          .map(
            (id) => selectedOfficerNamesMap[id] ?? AppHelper.translate('officer'),
          )
          .toList();

      final Map<String, String> officerLevels = {};
      final Map<String, String> officerRoles = {};
      final Map<String, String> officerClasses = {};

      for (final uid in officerIds) {
        officerLevels[uid] = getOfficerLevel(uid);
        officerRoles[uid] = getOfficerRole(uid);
        if (selectedOfficerClassesMap.containsKey(uid) && selectedOfficerClassesMap[uid]!.isNotEmpty) {
          officerClasses[uid] = selectedOfficerClassesMap[uid]!;
        }
      }

      final bool hasAnyRecapOfficer = officerLevels.values.any(
        (lvl) => lvl == CustomAttendanceSessionModel.officerLevelScanAndRecap,
      );

      final List<String> effectiveFacialClassIds = (effectiveEnableFacial && facialTargetMode.value == 'selected') ? facialEnabledClassIds.toList() : const [];

      final int parsedDefaultMenstruationDays = (int.tryParse(defaultMenstruationDaysCtrl.text.trim()) ?? 7).clamp(
        1,
        30,
      );

      double parsePt(TextEditingController c, double fallback) {
        final clean = c.text.trim().replaceAll(',', '.');
        return double.tryParse(clean) ?? fallback;
      }

      int parseIntPt(TextEditingController c, int fallback) {
        return (int.tryParse(c.text.trim()) ?? fallback).clamp(1, 365);
      }

      final compiledPointConfig = CustomAttendancePointConfig(
        enablePoints: enablePoints.value,
        absentPoint: parsePt(absentPointCtrl, 10.0),
        exemptIfAbsentFullDayInDaily: exemptIfAbsentFullDayInDaily.value,
        absentFullDayCustomPoint: parsePt(absentFullDayCustomPointCtrl, 0.0),
        latePoint: parsePt(latePointCtrl, 2.0),
        earlyLeavePoint: parsePt(earlyLeavePointCtrl, 3.0),
        permissionPoint: parsePt(permissionPointCtrl, 0.0),
        sickPoint: parsePt(permissionPointCtrl, 0.0),
        enableRewardPoints: enableRewardPoints.value,
        onTimePresentRewardPoint: parsePt(onTimePresentRewardPointCtrl, 0.0),
        enableStreakReward: enableStreakReward.value,
        streakPeriodMode: streakPeriodMode.value,
        streakTargetSessions: parseIntPt(streakTargetSessionsCtrl, 15),
        streakRewardPoint: parsePt(streakRewardPointCtrl, 15.0),
        freezeStreakOnMenstruationAndDispensation: freezeStreakOnMenstruationAndDispensation.value,
      );

      final model = CustomAttendanceSessionModel(
        id: docRef.id,
        title: titleController.text.trim(),
        description: descriptionController.text.trim(),
        category: selectedCategory.value,
        scheduleType: lockedScheduleType,
        date: Timestamp.fromDate(effectiveDate),
        endDate: effectiveEndDate != null ? Timestamp.fromDate(effectiveEndDate) : null,
        startTime: _formatTime(startTime.value),
        endTime: _formatTime(endTime.value),
        isRecurring: lockedIsRecurring,
        recurringDays: recurringDays.toList(),
        scanMethod: scanMethod.value,
        requireCheckOut: requireCheckOut.value,
        targetParticipants: selectedParticipant.value,
        targetGroupIds: selectedParticipant.value == 'selected_groups' ? selectedClassIds.toList() : [],
        assignedOfficerIds: officerIds,
        assignedOfficerNames: officerNames,
        assignedOfficerLevels: officerLevels,
        assignedOfficerRoles: officerRoles,
        assignedOfficerClasses: officerClasses,
        allowOfficerStatusOverride: officerIds.isEmpty ? true : hasAnyRecapOfficer,
        enableCustomPermission: enableCustomPermission.value,
        enableMenstruationPermit: enableMenstruationPermit.value,
        syncInstitutionPermission: syncInstitutionPermission.value,
        defaultMenstruationDays: parsedDefaultMenstruationDays,
        pointConfig: compiledPointConfig,
        enableFacial: effectiveEnableFacial,
        facialEnabledClassIds: effectiveFacialClassIds,
        totalExpected: existingSession?.totalExpected ?? 0,
        presentCount: existingSession?.presentCount ?? 0,
        isClosed: isClose.value,
        checkInEarlyTolerance: checkInEarlyToleranceCtrl.text.isEmpty ? null : int.tryParse(checkInEarlyToleranceCtrl.text),
        checkInLateTolerance: checkInLateToleranceCtrl.text.isEmpty ? null : int.tryParse(checkInLateToleranceCtrl.text),
        checkOutEarlyTolerance: (!requireCheckOut.value || checkOutEarlyToleranceCtrl.text.isEmpty) ? null : int.tryParse(checkOutEarlyToleranceCtrl.text),
        checkOutLateTolerance: (!requireCheckOut.value || checkOutLateToleranceCtrl.text.isEmpty) ? null : int.tryParse(checkOutLateToleranceCtrl.text),
        createdAt: existingSession?.createdAt ?? Timestamp.now(),
        updatedAt: Timestamp.now(),
      );

      await docRef.set(model.toFirestore(), SetOptions(merge: true));

      if (context.mounted) {
        Navigator.pop(context, true);
        AppSnackbar.success(
          context,
          existingSession != null ? AppHelper.translate("event_session_updated_success") : AppHelper.translate("new_event_session_created_success"),
        );
      }
    } catch (e) {
      debugPrint('Error saving session: $e');
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate("failed_to_save")}: $e",
        );
      }
    } finally {
      isSaving.value = false;
    }
  }
}
