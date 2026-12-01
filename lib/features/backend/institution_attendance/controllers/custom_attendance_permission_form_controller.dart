import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/permission/student_menstruation_cycle_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Controller khusus untuk Form Input & Edit Perizinan Custom Attendance
/// (`CustomAttendancePermissionFormScreen`).
///
/// Menyimpan data perizinan ke subcollection (1 dokumen per `studentId` via WriteBatch):
/// `school/{schoolId}/custom_attendances/{sessionId}/permissions`
///
/// Mendukung:
/// - **Status Kehadiran (`selectedAttendanceStatus`)**:
///   Hanya 4 status: `'permission'` (Izin), `'sick'` (Sakit), `'present'` (Hadir), `'absent'` (Absen/Alpa).
/// - **Kategori Alasan (`selectedPermissionType`) & Teks Alasan (`reasonController`)**:
///   Memilih cepat alasan seperti `'menstruation'` (Izin Haid), `'dispensation'` (Dispensasi),
///   `'permission'` (Izin Kegiatan), `'sick'` (Sakit), atau `'other'` (Lainnya) beserta input teks alasan.
/// - Memuat **seluruh siswa aktif** sekaligus lintas kelas + **Scan Barcode Kartu Siswa**
/// - **Pencegahan Data Izin Ganda (Anti-Double Overlap)** pada rentang tanggal yang beririsan.
class CustomAttendancePermissionFormController extends GetxController {
  final BuildContext context;
  final CustomAttendanceSessionModel? initialSession;
  final String? initialClassId;
  final DateTime? initialDate;
  final String? preselectedStudentId;
  final CustomAttendancePermissionModel? existingPermission;

  CustomAttendancePermissionFormController({
    required this.context,
    this.initialSession,
    this.initialClassId,
    this.initialDate,
    this.preselectedStudentId,
    this.existingPermission,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  bool get isEditMode => existingPermission != null;

  final isLoading = true.obs;
  final isFetchingStudents = false.obs;
  final isFetchingPermissions = false.obs;
  final isSaving = false.obs;

  // Sesi Custom Attendance
  final allSessions = RxList<CustomAttendanceSessionModel>([]);
  final selectedSession = Rxn<CustomAttendanceSessionModel>();

  // Daftar Kelas & Filter Kelas Opsional (null = Semua Kelas Aktif)
  final allClasses = <ClassroomModel>[];
  final classNamesById = <String, String>{};
  final availableClasses = RxList<ClassroomModel>([]);
  final selectedClass = Rxn<ClassroomModel>(); // null berarti "Semua Kelas"

  // Seluruh Siswa Aktif (Lintas Kelas)
  final allActiveStudents = <StudentAdmissionModel>[];
  final studentByIdMap = <String, StudentAdmissionModel>{};
  final classStudents = RxList<StudentAdmissionModel>([]);
  final filteredStudents = RxList<StudentAdmissionModel>([]);
  final selectedStudentIds = <String>[].obs;
  final selectedStudentNamesMap = <String, String>{}.obs;
  final selectedStudentClassesMap = <String, String>{}.obs;
  final studentSearchController = TextEditingController();

  // --- FITUR PEMINDAI BARCODE / QR ID SISWA ---
  final isBarcodeScannerOpen = false.obs;
  final isCameraScanMode = true.obs;
  final useFrontCamera = false.obs;
  MobileScannerController? barcodeCameraController;
  final externalBarcodeController = TextEditingController();
  final externalBarcodeFocus = FocusNode();
  final AudioPlayer _audioPlayer = AudioPlayer();
  String _lastScannedCode = '';
  DateTime? _lastScannedTime;

  /// Status Kehadiran yang dipilih: `'permission'` | `'sick'` | `'present'` | `'absent'`
  final selectedAttendanceStatus = 'permission'.obs;

  /// Kategori Alasan yang dipilih: `'menstruation'` | `'dispensation'` | `'permission'` | `'sick'` | `'other'`
  final selectedPermissionType = 'menstruation'.obs;

  final startDate = DateTime.now().obs;
  final endDate = DateTime.now().obs;
  final reasonController = TextEditingController();

  // Daftar Perizinan yang sudah tercatat pada Sesi terpilih (untuk validasi anti-double overlap)
  final sessionPermissions = RxList<CustomAttendancePermissionModel>([]);

  /// Peta Riwayat & Profil Siklus Menstruasi per Siswi (`studentId -> StudentMenstruationCycleModel`)
  final studentMenstruationCyclesMap = <String, StudentMenstruationCycleModel>{}.obs;

  String? get _currentUserId => userController.userData.value?.id;
  String? get _currentUserRole => userController.userData.value?.role;
  String get _currentUserName => userController.userData.value?.name ?? AppHelper.translate('officer');

  bool get isPrayerOrMenstruationEnabled {
    final s = selectedSession.value;
    if (s == null) return true;
    return s.enableMenstruationPermit || s.category == 'prayer';
  }

  int get defaultMaxMenstruationDays => selectedSession.value?.defaultMenstruationDays ?? 7;

  int get selectedDurationDays {
    final s = DateTime(
      startDate.value.year,
      startDate.value.month,
      startDate.value.day,
    );
    final e = DateTime(
      endDate.value.year,
      endDate.value.month,
      endDate.value.day,
    );
    final diff = e.difference(s).inDays + 1;
    return diff < 1 ? 1 : diff;
  }

  /// Mencari apakah siswa [studentId] sudah memiliki izin aktif pada sesi ini
  /// yang rentang tanggalnya beririsan (overlap) dengan [customStart] s/d [customEnd]
  CustomAttendancePermissionModel? getOverlappingPermissionForStudent(
    String studentId, {
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final cleanId = studentId.trim();
    if (cleanId.isEmpty) return null;
    final sDate = customStart ?? startDate.value;
    final eDate = customEnd ?? endDate.value;

    return sessionPermissions.firstWhereOrNull((p) {
      if (!p.isActive) return false;
      if (p.studentId.trim() != cleanId) return false;
      if (isEditMode && existingPermission != null && p.id == existingPermission!.id) {
        return false;
      }
      return p.overlapsWithRange(sDate, eDate);
    });
  }

  /// Mengambil model siklus menstruasi untuk siswi utama yang sedang dipilih di form
  StudentMenstruationCycleModel? get primarySelectedStudentCycle {
    if (selectedStudentIds.isEmpty) return null;
    final uid = selectedStudentIds.first.trim();
    if (uid.isEmpty) return null;
    return studentMenstruationCyclesMap[uid];
  }

  /// Mengevaluasi keabsahan & prediksi siklus menstruasi untuk siswi yang sedang dipilih
  MenstruationVerificationResult? get primaryMenstruationVerification {
    if (selectedPermissionType.value != 'menstruation') return null;
    final cycle = primarySelectedStudentCycle;
    if (cycle == null) return null;
    return cycle.evaluateTrustVerification(
      referenceDate: startDate.value,
      requestedDurationDays: selectedDurationDays,
      maxAllowedDays: defaultMaxMenstruationDays,
      ignoreLogId: existingPermission?.id,
    );
  }

  /// Memuat data siklus menstruasi siswi dari `student_menstruation_cycles/{studentId}`
  /// serta menggabungkan riwayat izin haid dari sesi ini jika belum tercatat di dokumen siklus.
  Future<void> loadStudentMenstruationCycle(String studentId) async {
    final uid = studentId.trim();
    if (uid.isEmpty) return;

    try {
      final stModel = studentByIdMap[uid];
      final stName = selectedStudentNamesMap[uid] ?? stModel?.name ?? existingPermission?.studentName ?? AppHelper.translate('students');
      final stClassId = stModel?.classroomId ?? existingPermission?.classroomId ?? '';
      final stClassName = stModel != null ? resolveStudentClassName(stModel) : (selectedStudentClassesMap[uid] ?? existingPermission?.className ?? '-');

      final docSnap = await dbRefs.studentMenstruationCycleDocRef(uid).get();
      StudentMenstruationCycleModel cycle;
      if (docSnap.exists) {
        cycle = StudentMenstruationCycleModel.fromFirestore(docSnap);
      } else {
        cycle = StudentMenstruationCycleModel(
          studentId: uid,
          studentName: stName,
          classroomId: stClassId,
          className: stClassName,
        );
      }

      // Sinkronkan juga catatan izin haid yang sudah ada di sessionPermissions
      final pastMenstruationPerms = sessionPermissions.where(
        (p) => p.studentId.trim() == uid && p.isMenstruation && (!isEditMode || p.id != existingPermission?.id),
      );
      for (final mp in pastMenstruationPerms) {
        cycle = cycle.upsertPeriodLog(
          MenstruationPeriodLog(
            id: mp.id,
            startDate: mp.startDate,
            endDate: mp.endDate,
            plannedDays: mp.totalDurationDays,
            actualDays: mp.totalDurationDays,
            endedEarly: mp.endedEarlyAt != null,
            sessionId: mp.sessionId,
            sessionTitle: mp.sessionTitle,
            recordedBy: mp.issuerName,
            notes: mp.reason,
          ),
          updatedStudentName: stName,
          updatedClassroomId: stClassId,
          updatedClassName: stClassName,
        );
      }

      studentMenstruationCyclesMap[uid] = cycle;
      studentMenstruationCyclesMap.refresh();
    } catch (e) {
      debugPrint('Error loading student menstruation cycle ($uid): $e');
    }
  }

  /// Menyimpan catatan izin haid ke koleksi `student_menstruation_cycles/{studentId}`
  Future<void> _syncSavedMenstruationToCycleHistory(
    List<CustomAttendancePermissionModel> savedModels,
  ) async {
    for (final perm in savedModels) {
      if (!perm.isMenstruation) continue;
      final uid = perm.studentId.trim();
      if (uid.isEmpty) continue;

      try {
        await loadStudentMenstruationCycle(uid);
        final currentCycle =
            studentMenstruationCyclesMap[uid] ??
            StudentMenstruationCycleModel(
              studentId: uid,
              studentName: perm.studentName,
              classroomId: perm.classroomId,
              className: perm.className,
            );

        final updatedCycle = currentCycle.upsertPeriodLog(
          MenstruationPeriodLog(
            id: perm.id,
            startDate: perm.startDate,
            endDate: perm.endDate,
            plannedDays: perm.totalDurationDays,
            actualDays: perm.totalDurationDays,
            endedEarly: perm.endedEarlyAt != null,
            sessionId: perm.sessionId,
            sessionTitle: perm.sessionTitle,
            recordedBy: perm.issuerName,
            notes: perm.reason,
          ),
          updatedStudentName: perm.studentName,
          updatedClassroomId: perm.classroomId,
          updatedClassName: perm.className,
        );

        await dbRefs.studentMenstruationCycleDocRef(uid).set(updatedCycle.toFirestore(), SetOptions(merge: true));
        studentMenstruationCyclesMap[uid] = updatedCycle;
      } catch (e) {
        debugPrint('Error syncing menstruation cycle history for $uid: $e');
      }
    }
  }

  @override
  void onInit() {
    super.onInit();
    _audioPlayer.setReleaseMode(ReleaseMode.stop);
    final baseDate = initialDate ?? DateTime.now();
    startDate.value = DateTime(baseDate.year, baseDate.month, baseDate.day);
    endDate.value = DateTime(baseDate.year, baseDate.month, baseDate.day);

    if (existingPermission != null) {
      _populateFromExisting(existingPermission!);
    }

    _initializeData();
  }

  @override
  void onClose() {
    barcodeCameraController?.dispose();
    _audioPlayer.dispose();
    super.onClose();
  }

  void _populateFromExisting(CustomAttendancePermissionModel perm) {
    selectedAttendanceStatus.value = CustomAttendancePermissionModel.normalizeAttendanceStatus(
      perm.attendanceStatus,
      fallbackReasonCategory: perm.permissionType,
    );
    selectedPermissionType.value = perm.permissionType;
    startDate.value = perm.startDate.toDate();
    endDate.value = perm.endDate.toDate();
    reasonController.text = perm.reason;
    selectedStudentIds.assignAll([perm.studentId]);
    selectedStudentNamesMap[perm.studentId] = perm.studentName;
    selectedStudentClassesMap[perm.studentId] = perm.className;
    loadStudentMenstruationCycle(perm.studentId);
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchSessions(),
        _fetchClasses(),
      ]);

      _refreshAvailableClassesForSession();

      if (selectedSession.value != null && !isEditMode) {
        if (isPrayerOrMenstruationEnabled) {
          selectedAttendanceStatus.value = 'permission';
          selectedPermissionType.value = 'menstruation';
          reasonController.text = CustomAttendancePermissionModel.defaultReasonForType(
            'menstruation',
          );
        } else {
          selectedAttendanceStatus.value = 'permission';
          selectedPermissionType.value = 'permission';
          reasonController.text = '';
        }
      }

      await Future.wait([
        fetchAllActiveStudents(),
        fetchPermissionsForCurrentSessionAndClass(),
      ]);

      // Jika ada preselectedStudentId, cek apakah siswa tersebut sudah punya izin aktif di rentang tanggal ini
      if (preselectedStudentId != null && !isEditMode) {
        final uid = preselectedStudentId!.trim();
        final overlap = getOverlappingPermissionForStudent(uid);
        if (overlap != null) {
          selectedStudentIds.remove(uid);
          selectedStudentNamesMap.remove(uid);
          selectedStudentClassesMap.remove(uid);
          if (context.mounted) {
            AppSnackbar.warning(
              context,
              AppHelper.translate(
                'student_already_has_active_permission_warning',
                args: [
                  overlap.studentName,
                  overlap.permissionTypeLabel,
                  overlap.formattedDateRange,
                ],
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint(
        "Error initializing CustomAttendancePermissionFormController: $e",
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchSessions() async {
    try {
      final snap = await dbRefs.customAttendancesRef.get();
      final List<CustomAttendanceSessionModel> list = [];

      for (final doc in snap.docs) {
        final s = CustomAttendanceSessionModel.fromFirestore(doc);
        if (s.isClosed) continue;
        if (s.targetParticipants == 'teacher') continue;
        if (s.canUserActAsOfficer(_currentUserId, _currentUserRole) || s.canUserOverrideOrRecap(_currentUserId, _currentUserRole)) {
          list.add(s);
        }
      }

      list.sort((a, b) => b.date.compareTo(a.date));
      allSessions.assignAll(list);

      if (initialSession != null) {
        selectedSession.value = list.firstWhereOrNull((s) => s.id == initialSession!.id) ?? initialSession;
      } else if (existingPermission != null) {
        selectedSession.value = list.firstWhereOrNull(
          (s) => s.id == existingPermission!.sessionId,
        );
      } else if (list.isNotEmpty) {
        selectedSession.value = list.first;
      }
    } catch (e) {
      debugPrint("Error fetching custom sessions for permission form: $e");
    }
  }

  Future<void> _fetchClasses() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      classrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      allClasses
        ..clear()
        ..addAll(classrooms);
      classNamesById.clear();
      for (final c in classrooms) {
        if (c.id != null && c.id!.isNotEmpty) {
          classNamesById[c.id!] = c.name ?? '-';
        }
      }
      availableClasses.assignAll(classrooms);
    } catch (e) {
      debugPrint("Error fetching classes for permission form: $e");
    }
  }

  void _refreshAvailableClassesForSession() {
    final s = selectedSession.value;
    if (s != null && s.targetParticipants == 'selected_groups' && s.targetGroupIds != null && s.targetGroupIds!.isNotEmpty) {
      final targeted = allClasses.where((c) => s.targetGroupIds!.contains(c.id)).toList();
      availableClasses.assignAll(targeted.isNotEmpty ? targeted : allClasses);
    } else {
      availableClasses.assignAll(allClasses);
    }

    if (isEditMode && existingPermission != null) {
      final targetClassId = existingPermission!.classroomId;
      selectedClass.value = availableClasses.firstWhereOrNull((c) => c.id == targetClassId);
    } else {
      selectedClass.value = null;
    }
  }

  Future<void> changeSession(CustomAttendanceSessionModel session) async {
    if (isEditMode) return;
    selectedSession.value = session;
    _refreshAvailableClassesForSession();

    if (!isPrayerOrMenstruationEnabled && selectedPermissionType.value == 'menstruation') {
      setPermissionType('permission');
    } else if (isPrayerOrMenstruationEnabled && selectedPermissionType.value != 'menstruation' && reasonController.text.isEmpty) {
      setPermissionType('menstruation');
    }

    _rebuildEligibleStudentsList();
    await fetchPermissionsForCurrentSessionAndClass();
    _revalidateSelectedStudentsOnDateOrSessionChange();
  }

  Future<void> changeClass(ClassroomModel? newClass) async {
    if (isEditMode) return;
    selectedClass.value = newClass;
    _rebuildEligibleStudentsList();
  }

  Future<void> fetchAllActiveStudents() async {
    isFetchingStudents.value = true;
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final QuerySnapshot snap;
      if (runningYear.isNotEmpty) {
        snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
      } else {
        snap = await dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: 'active').get();
      }

      final list = snap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((s) => s.userId != null && s.userId!.trim().isNotEmpty).toList()
        ..sort(
          (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
        );

      allActiveStudents
        ..clear()
        ..addAll(list);
      studentByIdMap.clear();
      for (final st in list) {
        final uid = st.userId!.trim();
        studentByIdMap[uid] = st;
      }

      _rebuildEligibleStudentsList();

      if (preselectedStudentId != null && !isEditMode) {
        final found = studentByIdMap[preselectedStudentId!.trim()];
        if (found != null && found.userId != null) {
          final uid = found.userId!.trim();
          selectedStudentIds.assignAll([uid]);
          selectedStudentNamesMap[uid] = found.name ?? AppHelper.translate('students');
          selectedStudentClassesMap[uid] = resolveStudentClassName(found);
          loadStudentMenstruationCycle(uid);
        }
      }
    } catch (e) {
      debugPrint("Error fetching all active students for permission form: $e");
    } finally {
      isFetchingStudents.value = false;
    }
  }

  String resolveStudentClassName(StudentAdmissionModel st) {
    final direct = (st.className ?? '').trim();
    if (direct.isNotEmpty && direct != '-') return direct;
    final clsId = (st.classroomId ?? '').trim();
    if (clsId.isNotEmpty && classNamesById.containsKey(clsId)) {
      return classNamesById[clsId]!;
    }
    return '-';
  }

  void _rebuildEligibleStudentsList() {
    final s = selectedSession.value;
    final clsFilter = selectedClass.value?.id;

    final eligible = allActiveStudents.where((st) {
      final stClassId = (st.classroomId ?? '').trim();
      if (s != null && s.targetParticipants == 'selected_groups' && s.targetGroupIds != null && s.targetGroupIds!.isNotEmpty) {
        if (!s.targetGroupIds!.contains(stClassId)) return false;
      }
      if (clsFilter != null && clsFilter.isNotEmpty && stClassId != clsFilter) {
        return false;
      }
      return true;
    }).toList();

    classStudents.assignAll(eligible);
    searchStudents(studentSearchController.text);
  }

  Future<void> fetchPermissionsForCurrentSessionAndClass() async {
    final s = selectedSession.value;
    if (s == null) {
      sessionPermissions.clear();
      return;
    }

    isFetchingPermissions.value = true;
    try {
      final snap = await s.getPermissionsCollection(dbRefs).get();

      final list = snap.docs.map((d) => CustomAttendancePermissionModel.fromFirestore(d)).where((p) => p.isActive).toList()..sort((a, b) => b.startDate.compareTo(a.startDate));

      sessionPermissions.assignAll(list);
    } catch (e) {
      debugPrint("Error fetching session permissions: $e");
    } finally {
      isFetchingPermissions.value = false;
    }
  }

  void searchStudents(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      filteredStudents.assignAll(classStudents);
    } else {
      filteredStudents.assignAll(
        classStudents.where((s) {
          final name = (s.name ?? '').toLowerCase();
          final uid = (s.userId ?? '').trim().toLowerCase();
          final clsName = resolveStudentClassName(s).toLowerCase();
          return name.contains(q) || uid.contains(q) || clsName.contains(q);
        }).toList(),
      );
    }
  }

  void _revalidateSelectedStudentsOnDateOrSessionChange() {
    if (isEditMode || selectedStudentIds.isEmpty) return;

    final List<String> conflictingNames = [];
    final List<String> idsToRemove = [];

    for (final uid in selectedStudentIds) {
      final overlap = getOverlappingPermissionForStudent(uid);
      if (overlap != null) {
        idsToRemove.add(uid);
        conflictingNames.add(
          "${overlap.studentName} (${overlap.permissionTypeLabel}: ${overlap.formattedDateRange})",
        );
      }
    }

    if (idsToRemove.isNotEmpty) {
      for (final uid in idsToRemove) {
        selectedStudentIds.remove(uid);
        selectedStudentNamesMap.remove(uid);
        selectedStudentClassesMap.remove(uid);
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        AppSnackbar.warning(
          context,
          AppHelper.translate(
            'students_removed_due_to_overlapping_permission',
            args: [conflictingNames.join(', ')],
          ),
        );
      }
    }
  }

  // ===========================================================================
  // BARCODE / QR SCANNER UNTUK MEMILIH SISWA DENGAN CEPAT
  // ===========================================================================

  void toggleBarcodeScanner() {
    if (isBarcodeScannerOpen.value) {
      closeBarcodeScanner();
    } else {
      openBarcodeScanner();
    }
  }

  void openBarcodeScanner() {
    barcodeCameraController?.dispose();
    barcodeCameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: useFrontCamera.value ? CameraFacing.front : CameraFacing.back,
    );
    isBarcodeScannerOpen.value = true;
    if (!isCameraScanMode.value) {
      Future.delayed(
        const Duration(milliseconds: 180),
        () => externalBarcodeFocus.requestFocus(),
      );
    }
  }

  void closeBarcodeScanner() {
    isBarcodeScannerOpen.value = false;
    externalBarcodeFocus.unfocus();
    try {
      barcodeCameraController?.stop();
      barcodeCameraController?.dispose();
      barcodeCameraController = null;
    } catch (_) {}
  }

  void switchScannerHardwareMode(bool useCamera) {
    isCameraScanMode.value = useCamera;
    if (!useCamera) {
      Future.delayed(
        const Duration(milliseconds: 150),
        () => externalBarcodeFocus.requestFocus(),
      );
    } else {
      externalBarcodeFocus.unfocus();
    }
  }

  void switchScannerCameraFacing() {
    useFrontCamera.value = !useFrontCamera.value;
    barcodeCameraController?.switchCamera();
  }

  Future<void> _playBeep({bool isSuccess = true}) async {
    try {
      await _audioPlayer.stop();
      final sourcePath = isSuccess ? 'audio/success_beep.mp3' : 'audio/error_beep.mp3';
      await _audioPlayer.play(AssetSource(sourcePath));
    } catch (_) {}
  }

  void processStudentBarcode(String rawCode) {
    final cleaned = rawCode.trim();
    if (cleaned.isEmpty) return;

    final now = DateTime.now();
    if (_lastScannedCode == cleaned && _lastScannedTime != null) {
      if (now.difference(_lastScannedTime!).inMilliseconds < 1800) return;
    }
    _lastScannedCode = cleaned;
    _lastScannedTime = now;

    if (!isCameraScanMode.value) {
      externalBarcodeController.clear();
      externalBarcodeFocus.requestFocus();
    }

    final matched = allActiveStudents.firstWhereOrNull((st) {
      final uid = (st.userId ?? '').trim();
      return uid == cleaned;
    });

    if (matched == null || (matched.userId ?? '').trim().isEmpty) {
      _playBeep(isSuccess: false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        AppSnackbar.error(
          context,
          AppHelper.translate(
            'student_not_found_by_barcode_id',
            args: [cleaned],
          ),
        );
      }
      return;
    }

    final s = selectedSession.value;
    final stClassId = (matched.classroomId ?? '').trim();
    if (s != null && s.targetParticipants == 'selected_groups' && s.targetGroupIds != null && s.targetGroupIds!.isNotEmpty && !s.targetGroupIds!.contains(stClassId)) {
      _playBeep(isSuccess: false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        AppSnackbar.warning(
          context,
          AppHelper.translate(
            'student_not_in_participating_class_warning',
            args: [
              matched.name ?? AppHelper.translate('student'),
              resolveStudentClassName(matched),
            ],
          ),
        );
      }
      return;
    }

    final uid = matched.userId!.trim();
    final stName = matched.name ?? AppHelper.translate('students');
    final stClass = resolveStudentClassName(matched);

    final existingOverlap = getOverlappingPermissionForStudent(uid);
    if (existingOverlap != null) {
      _playBeep(isSuccess: false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        AppSnackbar.warning(
          context,
          AppHelper.translate(
            'duplicate_permission_scan_rejected',
            args: [
              stName,
              stClass,
              existingOverlap.permissionTypeLabel,
              existingOverlap.formattedDateRange,
            ],
          ),
        );
      }
      return;
    }

    if (isEditMode) {
      selectedStudentIds.assignAll([uid]);
      selectedStudentNamesMap
        ..clear()
        ..[uid] = stName;
      selectedStudentClassesMap
        ..clear()
        ..[uid] = stClass;
      _playBeep(isSuccess: true);
      return;
    }

    if (selectedStudentIds.contains(uid)) {
      _playBeep(isSuccess: false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        AppSnackbar.warning(
          context,
          AppHelper.translate('student_already_selected_in_list', args: [stName]),
        );
      }
      return;
    }

    selectedStudentIds.add(uid);
    selectedStudentNamesMap[uid] = stName;
    selectedStudentClassesMap[uid] = stClass;
    loadStudentMenstruationCycle(uid);
    _playBeep(isSuccess: true);

    if (context.mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      AppSnackbar.success(
        context,
        AppHelper.translate('student_added_via_barcode', args: [stName, stClass]),
      );
    }
  }

  void toggleStudentSelection(StudentAdmissionModel student) {
    final uid = student.userId?.trim();
    if (uid == null || uid.isEmpty) return;

    final stName = student.name ?? AppHelper.translate('students');
    final stClass = resolveStudentClassName(student);

    if (selectedStudentIds.contains(uid) && !isEditMode) {
      selectedStudentIds.remove(uid);
      selectedStudentNamesMap.remove(uid);
      selectedStudentClassesMap.remove(uid);
      return;
    }

    final existingOverlap = getOverlappingPermissionForStudent(uid);
    if (existingOverlap != null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        AppSnackbar.warning(
          context,
          AppHelper.translate(
            'cannot_select_student_overlapping_permission',
            args: [
              stName,
              stClass,
              existingOverlap.permissionTypeLabel,
              existingOverlap.formattedDateRange,
            ],
          ),
        );
      }
      return;
    }

    if (isEditMode) {
      selectedStudentIds.assignAll([uid]);
      selectedStudentNamesMap
        ..clear()
        ..[uid] = stName;
      selectedStudentClassesMap
        ..clear()
        ..[uid] = stClass;
      return;
    }

    selectedStudentIds.add(uid);
    selectedStudentNamesMap[uid] = stName;
    selectedStudentClassesMap[uid] = stClass;
    loadStudentMenstruationCycle(uid);
  }

  void removeSelectedStudent(String uid) {
    if (isEditMode) return;
    selectedStudentIds.remove(uid);
    selectedStudentNamesMap.remove(uid);
    selectedStudentClassesMap.remove(uid);
  }

  void selectAllFilteredStudents() {
    if (isEditMode) return;
    int skippedCount = 0;

    for (final s in filteredStudents) {
      final uid = s.userId?.trim();
      if (uid != null && uid.isNotEmpty) {
        final overlap = getOverlappingPermissionForStudent(uid);
        if (overlap != null) {
          skippedCount++;
          continue;
        }
        if (!selectedStudentIds.contains(uid)) {
          selectedStudentIds.add(uid);
        }
        selectedStudentNamesMap[uid] = s.name ?? AppHelper.translate('students');
        selectedStudentClassesMap[uid] = resolveStudentClassName(s);
      }
    }

    if (skippedCount > 0 && context.mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      AppSnackbar.warning(
        context,
        AppHelper.translate(
          'n_students_skipped_overlapping_permission',
          args: [skippedCount.toString()],
        ),
      );
    }
  }

  void clearSelectedStudents() {
    if (isEditMode) return;
    selectedStudentIds.clear();
    selectedStudentNamesMap.clear();
    selectedStudentClassesMap.clear();
  }

  /// Mengubah Status Kehadiran (`'permission'` | `'sick'` | `'present'` | `'absent'`)
  void setAttendanceStatus(String status) {
    selectedAttendanceStatus.value = status;
    if (status == 'sick' && selectedPermissionType.value != 'sick') {
      setPermissionType('sick', keepAttendanceStatus: true);
    } else if (status == 'permission' && selectedPermissionType.value == 'sick') {
      setPermissionType('permission', keepAttendanceStatus: true);
    }
  }

  /// Mengubah Kategori Alasan (`'menstruation'` | `'dispensation'` | `'permission'` | `'sick'` | `'other'`)
  void setPermissionType(String type, {bool keepAttendanceStatus = false}) {
    final prevDefault = CustomAttendancePermissionModel.defaultReasonForType(
      selectedPermissionType.value,
    );
    selectedPermissionType.value = type;

    if (!keepAttendanceStatus) {
      if (type == 'sick') {
        selectedAttendanceStatus.value = 'sick';
      } else if (type == 'menstruation' || type == 'permission') {
        selectedAttendanceStatus.value = 'permission';
      } else if (type == 'dispensation' && selectedAttendanceStatus.value != 'present') {
        selectedAttendanceStatus.value = 'permission';
      }
    }

    final currentText = reasonController.text.trim();
    if (currentText.isEmpty || currentText == prevDefault) {
      if (type == 'menstruation' || type == 'dispensation' || type == 'sick' || type == 'permission') {
        reasonController.text = CustomAttendancePermissionModel.defaultReasonForType(type);
      } else {
        reasonController.text = '';
      }
    }
  }

  void applyDurationPreset(int days) {
    final cleanDays = days.clamp(1, 60);
    final s = DateTime(
      startDate.value.year,
      startDate.value.month,
      startDate.value.day,
    );
    endDate.value = s.add(Duration(days: cleanDays - 1));
    _revalidateSelectedStudentsOnDateOrSessionChange();
  }

  void setStartDate(DateTime picked) {
    final s = DateTime(picked.year, picked.month, picked.day);
    startDate.value = s;
    if (endDate.value.isBefore(s)) {
      endDate.value = s;
    }
    _revalidateSelectedStudentsOnDateOrSessionChange();
  }

  void setEndDate(DateTime picked) {
    final e = DateTime(picked.year, picked.month, picked.day);
    if (e.isBefore(startDate.value)) {
      endDate.value = startDate.value;
    } else {
      endDate.value = e;
    }
    _revalidateSelectedStudentsOnDateOrSessionChange();
  }

  /// Menyimpan perizinan ke subcollection `school/{schoolId}/custom_attendances/{sessionId}/permissions`
  Future<bool> savePermission() async {
    final s = selectedSession.value;

    if (s == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('select_event_session_first'),
      );
      return false;
    }
    if (selectedStudentIds.isEmpty) {
      AppSnackbar.error(
        context,
        AppHelper.translate('select_at_least_one_student_for_permission'),
      );
      return false;
    }

    final startOnly = DateTime(
      startDate.value.year,
      startDate.value.month,
      startDate.value.day,
    );
    final endOnly = DateTime(
      endDate.value.year,
      endDate.value.month,
      endDate.value.day,
      23,
      59,
      59,
    );
    if (endOnly.isBefore(startOnly)) {
      AppSnackbar.error(
        context,
        AppHelper.translate('end_date_cannot_be_before_start_date'),
      );
      return false;
    }

    final List<String> duplicateInfos = [];
    for (final studentId in selectedStudentIds) {
      final overlap = getOverlappingPermissionForStudent(
        studentId,
        customStart: startOnly,
        customEnd: endOnly,
      );
      if (overlap != null) {
        duplicateInfos.add(
          "${overlap.studentName} (${overlap.permissionTypeLabel}: ${overlap.formattedDateRange})",
        );
      }
    }

    if (duplicateInfos.isNotEmpty) {
      if (context.mounted) {
        AppSnackbar.warning(
          context,
          AppHelper.translate(
            'duplicate_permission_save_blocked',
            args: [duplicateInfos.join(', ')],
          ),
        );
      }
      return false;
    }

    isSaving.value = true;
    try {
      final officerId = _currentUserId ?? 'sys';
      final officerName = _currentUserName;
      final attStatus = CustomAttendancePermissionModel.normalizeAttendanceStatus(
        selectedAttendanceStatus.value,
        fallbackReasonCategory: selectedPermissionType.value,
      );
      final pType = selectedPermissionType.value;
      final reasonText = reasonController.text.trim().isNotEmpty ? reasonController.text.trim() : CustomAttendancePermissionModel.defaultReasonForType(pType);

      final permCol = s.getPermissionsCollection(dbRefs);
      final batch = FirebaseFirestore.instance.batch();
      final List<CustomAttendancePermissionModel> savedModels = [];

      for (final studentId in selectedStudentIds) {
        final admission = studentByIdMap[studentId];
        final studentName = selectedStudentNamesMap[studentId] ?? admission?.name ?? existingPermission?.studentName ?? AppHelper.translate('students');

        final resolvedClassId = (admission?.classroomId ?? existingPermission?.classroomId ?? selectedClass.value?.id ?? '').trim();
        final resolvedClassName = admission != null ? resolveStudentClassName(admission) : (selectedStudentClassesMap[studentId] ?? existingPermission?.className ?? selectedClass.value?.name ?? '-');
        final resolvedNisn = existingPermission?.nisn;

        DocumentReference docRef;
        Timestamp createdAt = Timestamp.now();

        if (isEditMode && existingPermission != null && existingPermission!.studentId == studentId) {
          docRef = permCol.doc(existingPermission!.id);
          createdAt = existingPermission!.createdAt;
        } else {
          docRef = permCol.doc();
        }

        final model = CustomAttendancePermissionModel(
          id: docRef.id,
          sessionId: s.id,
          sessionTitle: s.title,
          category: s.category,
          studentId: studentId,
          studentName: studentName,
          nisn: resolvedNisn,
          classroomId: resolvedClassId,
          className: resolvedClassName,
          permissionType: pType,
          attendanceStatus: attStatus,
          reason: reasonText,
          startDate: Timestamp.fromDate(startOnly),
          endDate: Timestamp.fromDate(endOnly),
          issuerId: officerId,
          issuerName: officerName,
          isActive: true,
          createdAt: createdAt,
          updatedAt: Timestamp.now(),
        );

        batch.set(docRef, model.toFirestore(), SetOptions(merge: true));
        savedModels.add(model);
      }

      await batch.commit();

      await _syncSavedPermissionsToExistingRecaps(s, savedModels);
      await _syncSavedMenstruationToCycleHistory(savedModels);
      await fetchPermissionsForCurrentSessionAndClass();

      if (!isEditMode) {
        selectedStudentIds.clear();
        selectedStudentNamesMap.clear();
        selectedStudentClassesMap.clear();
      }

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate(
            'permission_saved_for_n_students',
            args: [
              savedModels.first.permissionTypeLabel,
              savedModels.length.toString(),
            ],
          ),
        );
      }
      return true;
    } catch (e) {
      debugPrint("Error saving custom attendance permission: $e");
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_save_permission')}: $e",
        );
      }
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> _syncSavedPermissionsToExistingRecaps(
    CustomAttendanceSessionModel session,
    List<CustomAttendancePermissionModel> perms,
  ) async {
    if (perms.isEmpty) return;
    try {
      final Map<String, List<CustomAttendancePermissionModel>> permsByClass = {};
      for (final p in perms) {
        if (p.classroomId.trim().isEmpty) continue;
        permsByClass.putIfAbsent(p.classroomId.trim(), () => []).add(p);
      }

      final first = perms.first;
      final startD = first.startDate.toDate();
      final endD = first.endDate.toDate();
      final daysCount = first.totalDurationDays.clamp(1, 14);

      for (int i = 0; i < daysCount; i++) {
        final d = DateTime(startD.year, startD.month, startD.day).add(Duration(days: i));
        if (d.isAfter(DateTime(endD.year, endD.month, endD.day))) break;
        if (!session.isActiveOnDate(d)) continue;

        final dateKey = DateFormat('dd-MM-yyyy').format(d);
        final recordsCol = session.getRecordsCollection(dbRefs, dateKey);

        for (final entry in permsByClass.entries) {
          final classId = entry.key;
          final classPerms = entry.value;

          final recapRef = session.getRecapsCollection(dbRefs, dateKey).doc(classId);
          final recapSnap = await recapRef.get();
          if (!recapSnap.exists) continue;

          final recap = CustomAttendanceRecapModel.fromFirestore(recapSnap);
          if (recap.isFinalized) continue;

          final updatedData = Map<String, CustomAttendanceStudentDetail>.from(
            recap.attendanceData,
          );
          final recBatch = FirebaseFirestore.instance.batch();

          for (final perm in classPerms) {
            final oldDetail = updatedData[perm.studentId];
            if (oldDetail != null) {
              updatedData[perm.studentId] = oldDetail.copyWith(
                finalStatus: perm.attendanceStatus,
                notes: perm.reason,
                permissionId: perm.id,
                permissionSource: 'custom',
                permissionType: perm.permissionType,
                permissionStartDate: perm.startDate,
                permissionEndDate: perm.endDate,
                isManualOverride: true,
                editedById: perm.issuerId,
                editedByName: perm.issuerName,
              );

              if (perm.attendanceStatus == 'absent') {
                recBatch.delete(recordsCol.doc(perm.studentId));
              } else {
                final recordModel = AttendanceRecordModel(
                  id: perm.studentId,
                  studentName: perm.studentName,
                  barcode: perm.studentId,
                  checkInTime: oldDetail.checkIn.time ?? Timestamp.now(),
                  checkOutTime: oldDetail.checkOut.time,
                  checkInStatus: perm.attendanceStatus,
                  checkOutStatus: oldDetail.checkOut.status != 'none' ? oldDetail.checkOut.status : null,
                  status: perm.attendanceStatus,
                  scannedBy: perm.issuerName ?? AppHelper.translate('officer'),
                );
                recBatch.set(
                  recordsCol.doc(perm.studentId),
                  {
                    ...recordModel.toFirestore(exceptNull: true),
                    'notes': perm.reason,
                    'permission_source': 'custom',
                    'permission_type': perm.permissionType,
                  },
                  SetOptions(merge: true),
                );
              }
            }
          }

          int present = 0, late = 0, sick = 0, permit = 0, menstruation = 0, dispensation = 0, customPerm = 0, instPerm = 0, absent = 0, early = 0, lateAndEarly = 0;

          updatedData.forEach((_, detail) {
            if (detail.isMenstruation) menstruation++;
            if (detail.isDispensation) dispensation++;
            if (detail.hasCustomPermission) {
              customPerm++;
            } else if (detail.hasInstitutionPermission) {
              instPerm++;
            }

            switch (detail.finalStatus) {
              case 'present':
                present++;
                break;
              case 'late':
                late++;
                break;
              case 'sick':
                sick++;
                break;
              case 'permission':
                permit++;
                break;
              case 'absent':
                absent++;
                break;
              case 'early':
                early++;
                break;
              case 'late_and_early':
                late++;
                early++;
                lateAndEarly++;
                break;
            }
          });

          final updatedRecap = recap.copyWith(
            attendanceData: updatedData,
            presentCount: present,
            lateCount: late,
            sickCount: sick,
            permitCount: permit,
            menstruationCount: menstruation,
            dispensationCount: dispensation,
            customPermissionCount: customPerm,
            institutionPermissionCount: instPerm,
            absentCount: absent,
            earlyCount: early,
            lateAndEarlyCount: lateAndEarly,
          );

          await Future.wait([
            recapRef.set(updatedRecap.toFirestore(exceptNull: true)),
            recBatch.commit(),
          ]);
        }
      }
    } catch (e) {
      debugPrint("Error syncing saved permissions to existing recaps: $e");
    }
  }
}
