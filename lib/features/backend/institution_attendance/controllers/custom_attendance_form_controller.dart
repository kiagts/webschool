import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../utils/services/academy_service.dart';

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
  final isFetchingTeachers = false.obs;

  bool get isEditMode => existingSession != null;

  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final officerSearchController = TextEditingController();

  final checkInEarlyToleranceCtrl = TextEditingController();
  final checkInLateToleranceCtrl = TextEditingController();
  final checkOutEarlyToleranceCtrl = TextEditingController();
  final checkOutLateToleranceCtrl = TextEditingController();
  final defaultMenstruationDaysCtrl = TextEditingController(text: '7');

  // Kategori kegiatan: 'prayer' | 'routine' | 'extracurricular' | 'event'
  final selectedCategory = 'event'.obs;

  // Frekuensi Jadwal: 'single' (1 Tanggal) | 'date_range' (Rentang Tanggal) | 'recurring' (Rutin Mingguan)
  // CATATAN KEAMANAN DATABASE: Dikunci saat Edit Mode agar struktur koleksi record tidak berubah!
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
  // 'all' = Semua Kelas Peserta | 'selected' = Pilih Kelas Tertentu
  final facialTargetMode = 'all'.obs;
  final facialEnabledClassIds = <String>[].obs;

  /// Daftar kelas yang dapat dipilih untuk verifikasi wajah:
  /// Jika target peserta adalah 'selected_groups', maka hanya menampilkan kelas peserta yang dipilih.
  List<Map<String, dynamic>> get availableFacialClasses {
    if (selectedParticipant.value == 'selected_groups' && selectedClassIds.isNotEmpty) {
      return availableClasses.where((cls) => selectedClassIds.contains(cls['id'])).toList();
    }
    return availableClasses;
  }

  // Petugas / Guru Pembimbing khusus kegiatan ini (Terpisah dari Petugas Absen Harian)
  final availableTeachersAndStaff = <UserModel>[].obs;
  final filteredTeachersAndStaff = <UserModel>[].obs;
  final selectedOfficerIds = <String>[].obs;
  final selectedOfficerNamesMap = <String, String>{}.obs;
  final allowOfficerStatusOverride = true.obs;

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
    _fetchTeachersAndStaff();

    // Otomatis aktifkan izin haid ketika pengguna memilih kategori 'prayer' (Ibadah)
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
    super.onClose();
  }

  void _autoAssignCreatorIfTeacher() {
    try {
      if (!Get.isRegistered<UserController>()) return;
      final currentUser = Get.find<UserController>().userData.value;
      if (currentUser == null || currentUser.id == null) return;
      final role = (currentUser.role ?? '').toLowerCase();
      if (role == 'teacher' || role == 'staff') {
        selectedOfficerIds.add(currentUser.id!);
        selectedOfficerNamesMap[currentUser.id!] = currentUser.name ?? AppHelper.translate('supervising_teacher');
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

  /// Mengubah tipe jadwal HANYA diizinkan saat membuat kegiatan baru (`!isEditMode`).
  /// Saat Edit Mode, tipe jadwal dikunci sepenuhnya agar path penyimpanan database tidak rusak.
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

  Future<void> _fetchTeachersAndStaff() async {
    isFetchingTeachers.value = true;
    try {
      final results = await Future.wait([
        dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'teacher').get(),
        dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'staff').get(),
      ]);

      final List<UserModel> users = [];
      for (final doc in results[0].docs) {
        users.add(UserModel.fromFirestore(doc));
      }
      for (final doc in results[1].docs) {
        users.add(UserModel.fromFirestore(doc));
      }

      users.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      availableTeachersAndStaff.assignAll(users);
      filteredTeachersAndStaff.assignAll(users);

      for (final u in users) {
        if (u.id != null && selectedOfficerIds.contains(u.id)) {
          selectedOfficerNamesMap[u.id!] = u.name ?? AppHelper.translate('teacher');
        }
      }
    } catch (e) {
      debugPrint('Error fetching teachers and staff: $e');
    } finally {
      isFetchingTeachers.value = false;
    }
  }

  void searchTeachersAndStaff(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      filteredTeachersAndStaff.assignAll(availableTeachersAndStaff);
    } else {
      filteredTeachersAndStaff.assignAll(
        availableTeachersAndStaff.where((u) {
          final name = (u.name ?? '').toLowerCase();
          final email = (u.email ?? '').toLowerCase();
          return name.contains(q) || email.contains(q);
        }).toList(),
      );
    }
  }

  void toggleOfficerSelection(UserModel user) {
    final uid = user.id;
    if (uid == null) return;
    if (selectedOfficerIds.contains(uid)) {
      selectedOfficerIds.remove(uid);
      selectedOfficerNamesMap.remove(uid);
    } else {
      selectedOfficerIds.add(uid);
      selectedOfficerNamesMap[uid] = user.name ?? AppHelper.translate('teacher');
    }
  }

  void removeOfficerById(String uid) {
    selectedOfficerIds.remove(uid);
    selectedOfficerNamesMap.remove(uid);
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

    enableFacial.value = data.enableFacial;
    facialEnabledClassIds.assignAll(data.normalizedFacialEnabledClassIds);
    facialTargetMode.value = data.normalizedFacialEnabledClassIds.isNotEmpty ? 'selected' : 'all';

    selectedOfficerIds.assignAll(data.assignedOfficerIds);
    for (int i = 0; i < data.assignedOfficerIds.length; i++) {
      final id = data.assignedOfficerIds[i];
      final name = i < data.assignedOfficerNames.length ? data.assignedOfficerNames[i] : AppHelper.translate('officer');
      selectedOfficerNamesMap[id] = name;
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
      AppSnackbar.error(
        context,
        AppHelper.translate("error_event_title_empty"),
      );
      return;
    }

    // 🔒 Kunci penuh scheduleType pada saat Edit Mode agar tidak pernah berubah
    final String lockedScheduleType = isEditMode ? existingSession!.scheduleType : scheduleType.value;
    final bool lockedIsRecurring = lockedScheduleType == 'recurring';
    final bool lockedIsDateRange = lockedScheduleType == 'date_range';

    if (!lockedIsRecurring && selectedDate.value == null) {
      AppSnackbar.error(context, AppHelper.translate("error_event_date_empty"));
      return;
    }
    if (lockedIsDateRange) {
      if (selectedEndDate.value == null) {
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
        AppSnackbar.error(
          context,
          AppHelper.translate("end_date_cannot_be_before_start_date"),
        );
        return;
      }
    }
    if (lockedIsRecurring && recurringDays.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate("select_active_days"));
      return;
    }
    if (startTime.value == null || endTime.value == null) {
      AppSnackbar.error(context, AppHelper.translate("error_event_time_empty"));
      return;
    }
    if (selectedParticipant.value == 'selected_groups' && selectedClassIds.isEmpty) {
      AppSnackbar.error(
        context,
        AppHelper.translate("error_target_class_empty"),
      );
      return;
    }

    final bool effectiveEnableFacial = selectedParticipant.value == 'teacher' ? false : enableFacial.value;
    if (effectiveEnableFacial && facialTargetMode.value == 'selected' && facialEnabledClassIds.isEmpty) {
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
      final List<String> officerNames = officerIds.map((id) => selectedOfficerNamesMap[id] ?? AppHelper.translate('teacher')).toList();

      final List<String> effectiveFacialClassIds = (effectiveEnableFacial && facialTargetMode.value == 'selected') ? facialEnabledClassIds.toList() : const [];

      final int parsedDefaultMenstruationDays = (int.tryParse(defaultMenstruationDaysCtrl.text.trim()) ?? 7).clamp(1, 30);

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
        allowOfficerStatusOverride: allowOfficerStatusOverride.value,
        enableCustomPermission: enableCustomPermission.value,
        enableMenstruationPermit: enableCustomPermission.value ? enableMenstruationPermit.value : false,
        syncInstitutionPermission: syncInstitutionPermission.value,
        defaultMenstruationDays: parsedDefaultMenstruationDays,
        enableFacial: effectiveEnableFacial,
        facialEnabledClassIds: effectiveFacialClassIds,
        isClosed: isClose.value,
        createdAt: existingSession?.createdAt ?? Timestamp.now(),
        updatedAt: Timestamp.now(),
        totalExpected: existingSession?.totalExpected ?? 0,
        presentCount: existingSession?.presentCount ?? 0,
        checkInEarlyTolerance: int.tryParse(
          checkInEarlyToleranceCtrl.text.trim(),
        ),
        checkInLateTolerance: int.tryParse(
          checkInLateToleranceCtrl.text.trim(),
        ),
        checkOutEarlyTolerance: requireCheckOut.value ? int.tryParse(checkOutEarlyToleranceCtrl.text.trim()) : null,
        checkOutLateTolerance: requireCheckOut.value ? int.tryParse(checkOutLateToleranceCtrl.text.trim()) : null,
      );

      await docRef.set(
        model.toFirestore(exceptNull: false),
        SetOptions(merge: true),
      );

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate("success_event_saved"),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      debugPrint('Error saving custom attendance: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_to_save_data"));
      }
    } finally {
      isSaving.value = false;
    }
  }
}
