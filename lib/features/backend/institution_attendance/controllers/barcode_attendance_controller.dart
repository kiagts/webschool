import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_officer_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_permission_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/permission/student_menstruation_cycle_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// IMPORT MODEL & VIEW UNTUK FACE VERIFICATION (FAST VERSI)
import 'package:skulhub/models/institution_attendance/attendance_device_setting_model.dart';
import 'package:skulhub/models/user/user_face_model.dart';

import '../../face_recognition/views/fast_face_verification_view.dart';

class BarcodeAttendanceController extends GetxController {
  final BuildContext context;
  final String? eventId;

  BarcodeAttendanceController({required this.context, this.eventId});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  late MobileScannerController cameraController;

  final isInitializingData = true.obs;
  final isProcessing = false.obs;
  final loadingScanner = false.obs;
  final isCameraMode = true.obs;
  final isCheckOutMode = false.obs;
  final isSyncing = false.obs;
  final pendingSyncCount = 0.obs;
  final useFrontCamera = true.obs;
  final supportsCheckOutRx = true.obs;

  /// Hak akses scan sesi (pada Custom Attendance: Hanya Petugas yang ditugaskan, Admin, atau Kepala Sekolah)
  final canScanSession = true.obs;

  /// Hak akses ubah status kehadiran (pada Custom Attendance: Hanya Petugas dengan level Rekap 'scan_and_recap', Admin, atau Kepala Sekolah)
  final canOverrideStatus = false.obs;

  /// Label level petugas aktif untuk ditampilkan di header UI
  final officerAccessLevelLabel = ''.obs;

  final RxnString selectedOverrideStatus = RxnString(null);

  final externalScannerController = TextEditingController();
  final externalScannerFocus = FocusNode();

  final searchQuery = ''.obs;

  final recentCheckInScans = RxList<AttendanceRecordModel>([]);
  final recentCheckOutScans = RxList<AttendanceRecordModel>([]);

  final scannedCheckInIds = <String>{}.obs;
  final scannedCheckOutIds = <String>{}.obs;

  /// Peta siswa yang sedang memiliki izin aktif pada tanggal scan (agar tidak terjadi data double saat di-scan)
  final Map<String, CustomAttendancePermissionModel> activePermissionsByStudent = {};
  final Map<String, String> existingPermissionStatusByStudent = {};

  final Map<String, Map<String, String>> studentCache = {};
  final Map<String, UserFaceModel> faceCache = {};
  final unsyncedQueue = <String, Map<String, dynamic>>{}.obs;

  InstitutionAttendanceModel? dailyRules;
  AttendanceSpecialCaseModel? todaySpecialCase;
  CustomAttendanceSessionModel? eventRules;
  AttendanceDeviceSettingModel? deviceSettings;

  Timer? _syncTimer;
  Timer? _quickSyncDebounce;
  String _lastScannedCode = '';
  DateTime? _lastScannedTime;
  late final String _queueStorageKey;

  Duration _timeOffset = Duration.zero;

  int get _schoolGmtOffset => settingController.schoolSetting.value?.gmtOffset ?? 7;
  DateTime get _trueNowUtc => DateTime.now().toUtc().add(_timeOffset);
  DateTime get _trueSchoolTime {
    final utc = _trueNowUtc;
    final shifted = utc.add(Duration(hours: _schoolGmtOffset));
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
    );
  }

  bool get supportsCheckOut => supportsCheckOutRx.value;

  String get _currentScannerName {
    if (Get.isRegistered<UserController>()) {
      final name = Get.find<UserController>().userData.value?.name;
      if (name != null && name.trim().isNotEmpty) return name.trim();
    }
    return 'Station Scanner';
  }

  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void onInit() {
    super.onInit();
    _queueStorageKey = 'unsynced_attendance_${eventId ?? 'daily'}';
    _audioPlayer.setReleaseMode(ReleaseMode.stop);

    cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: useFrontCamera.value ? CameraFacing.front : CameraFacing.back,
    );

    _initializeSystem();

    ever(isCameraMode, (isCamera) {
      if (!isCamera && !isInitializingData.value) {
        Future.delayed(
          const Duration(milliseconds: 200),
          () => externalScannerFocus.requestFocus(),
        );
      } else {
        externalScannerFocus.unfocus();
      }
    });
  }

  @override
  void onClose() {
    _syncTimer?.cancel();
    _quickSyncDebounce?.cancel();
    cameraController.dispose();
    externalScannerController.dispose();
    externalScannerFocus.dispose();
    _audioPlayer.dispose();
    super.onClose();
  }

  void switchScannerCamera() {
    cameraController.switchCamera();
    useFrontCamera.value = !useFrontCamera.value;
  }

  void setOverrideStatus(String? status) {
    if (!canOverrideStatus.value) return;
    selectedOverrideStatus.value = status;
  }

  void _showFastSnackbar(void Function() showAction) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      showAction();
    }
  }

  Future<void> _playBeep({bool isSuccess = true}) async {
    try {
      await _audioPlayer.stop();
      final sourcePath = isSuccess ? 'audio/success_beep.mp3' : 'audio/error_beep.mp3';
      await _audioPlayer.play(AssetSource(sourcePath));
    } catch (e) {
      debugPrint("Gagal memutar audio: $e");
    }
  }

  // ===========================================================================
  // DATA INITIALIZATION (PRE-LOAD CACHE & OFFICER PERMISSION)
  // ===========================================================================

  List<AttendanceRecordModel> get filteredScans {
    final list = (supportsCheckOutRx.value && isCheckOutMode.value) ? recentCheckOutScans : recentCheckInScans;
    if (searchQuery.value.trim().isEmpty) {
      return list.take(20).toList();
    }
    final q = searchQuery.value.trim().toLowerCase();
    return list.where((record) {
      final matchName = record.studentName.toLowerCase().contains(q);
      final className = (studentCache[record.id]?['class_name'] ?? '').toLowerCase();
      return matchName || className.contains(q);
    }).toList();
  }

  String? getStudentScheduleBadge(String studentId) {
    if (dailyRules == null) return null;
    final classId = studentCache[studentId]?['class_id'];
    return dailyRules!.getClassOverride(classId)?.name;
  }

  int get activeClassOverrideCount => dailyRules?.classScheduleOverrides.where((o) => o.classroomIds.isNotEmpty).length ?? 0;

  Future<void> _initializeSystem() async {
    isInitializingData.value = true;
    await _syncInternetTime();

    await Future.wait([
      _loadAttendanceRules(),
      _loadActiveStudentsAndFacesToCache(),
      _loadDeviceSettings(),
    ]);

    await _checkOfficerRecapPermission();
    await _fetchExistingRecords();
    await _loadUnsyncedQueue();

    isInitializingData.value = false;
    if (!isCameraMode.value) externalScannerFocus.requestFocus();

    if (unsyncedQueue.isNotEmpty && !isSyncing.value) {
      syncPendingData();
    }

    _syncTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (unsyncedQueue.isNotEmpty && !isSyncing.value) syncPendingData();
    });
  }

  /// Memeriksa hak akses petugas absensi dan level rekap:
  /// - Pada Custom Attendance (`eventId != null`):
  ///   1. Yang bisa absen (`canScanSession`) adalah Petugas yang ditugaskan di `eventRules` (baik Guru, Staf, maupun Siswa), Admin, atau Kepala Sekolah.
  ///   2. Yang bisa ubah status kehadiran (`canOverrideStatus`) adalah Petugas dengan level Rekap (`scan_and_recap`), Admin, atau Kepala Sekolah.
  Future<void> _checkOfficerRecapPermission() async {
    try {
      if (!Get.isRegistered<UserController>()) {
        if (eventId != null) {
          canScanSession.value = false;
          canOverrideStatus.value = false;
        }
        return;
      }
      final currentUser = Get.find<UserController>().userData.value;
      if (currentUser == null || currentUser.id == null) {
        if (eventId != null) {
          canScanSession.value = false;
          canOverrideStatus.value = false;
        }
        return;
      }

      final role = (currentUser.role ?? '').trim().toLowerCase();
      if (CustomAttendanceSessionModel.isAdminOrPrincipalRole(role)) {
        canScanSession.value = true;
        canOverrideStatus.value = true;
        officerAccessLevelLabel.value = AppHelper.translate('admin_or_principal');
        return;
      }

      if (eventId != null) {
        if (eventRules != null) {
          final allowedToScan = eventRules!.canUserActAsOfficer(
            currentUser.id,
            role,
          );
          final allowedToRecap = eventRules!.canUserOverrideOrRecap(
            currentUser.id,
            role,
          );
          canScanSession.value = allowedToScan;
          canOverrideStatus.value = allowedToRecap;

          if (allowedToScan) {
            officerAccessLevelLabel.value = allowedToRecap ? AppHelper.translate('officer_level_scan_and_recap') : AppHelper.translate('officer_level_scan_only');
          } else {
            officerAccessLevelLabel.value = '';
          }
        } else {
          canScanSession.value = false;
          canOverrideStatus.value = false;
          officerAccessLevelLabel.value = '';
        }
        return;
      }

      if (CustomAttendanceSessionModel.isTeacherOrStaffRole(role)) {
        final officerDoc = await dbRefs.attendanceOfficerRef.doc(currentUser.id).get();
        if (officerDoc.exists) {
          final officer = AttendanceOfficerModel.fromFirestore(officerDoc);
          canOverrideStatus.value = officer.canRecapAttendance;
          officerAccessLevelLabel.value = officer.canRecapAttendance ? AppHelper.translate('officer_level_scan_and_recap') : AppHelper.translate('officer_level_scan_only');
        }
      }
    } catch (e) {
      debugPrint("Gagal memeriksa hak akses petugas: $e");
    }
  }

  Future<void> _loadDeviceSettings() async {
    try {
      final settingDoc = await dbRefs.attendanceDeviceSettingRef.get();
      if (settingDoc.exists) {
        deviceSettings = AttendanceDeviceSettingModel.fromFirestore(settingDoc);
      }
    } catch (e) {
      debugPrint("Gagal memuat setting perangkat: $e");
    }
  }

  Future<void> _loadActiveStudentsAndFacesToCache() async {
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      QuerySnapshot admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();

      for (var doc in admissionSnap.docs) {
        StudentAdmissionModel admission = StudentAdmissionModel.fromFirestore(
          doc,
        );
        if ((admission.userId ?? '').isNotEmpty) {
          final uid = admission.userId!.trim();
          studentCache[uid] = {
            'id': uid,
            'name': admission.name ?? 'Unknown Student',
            'class_name': admission.className ?? '-',
            'class_id': admission.classroomId ?? '',
          };
        }
      }

      QuerySnapshot faceSnap = await dbRefs.userFacesRef.where('running_year', isEqualTo: runningYear).where('status', isEqualTo: FaceStatus.confirmed.name).get();

      for (var doc in faceSnap.docs) {
        UserFaceModel face = UserFaceModel.fromFirestore(doc);
        if (face.userId != null) {
          faceCache[face.userId!] = face;
        }
      }
    } catch (e) {
      debugPrint("Error loading cache: $e");
    }
  }

  Future<void> _syncInternetTime() async {
    DateTime? internetTimeUtc = await AppService.getInternetTime(
      returnUtc: true,
    );
    if (internetTimeUtc != null) {
      _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
    }
  }

  void toggleMode(bool isCamera) => isCameraMode.value = isCamera;

  void toggleCheckOutMode(bool isOut) {
    if (!supportsCheckOutRx.value) {
      isCheckOutMode.value = false;
      return;
    }
    isCheckOutMode.value = isOut;
    if (isOut && selectedOverrideStatus.value == 'late') {
      selectedOverrideStatus.value = null;
    } else if (!isOut && (selectedOverrideStatus.value == 'early' || selectedOverrideStatus.value == 'late_checkout')) {
      selectedOverrideStatus.value = null;
    }
  }

  // ===========================================================================
  // EVALUASI WAKTU & STATUS (DAILY MULTI-KELAS + CUSTOM SHOLAT/KEGIATAN)
  // ===========================================================================

  Future<void> _loadAttendanceRules() async {
    try {
      if (eventId != null) {
        final doc = await dbRefs.customAttendancesRef.doc(eventId).get();
        if (doc.exists) {
          eventRules = CustomAttendanceSessionModel.fromFirestore(doc);
          supportsCheckOutRx.value = eventRules!.requireCheckOut;
          if (!eventRules!.requireCheckOut) {
            isCheckOutMode.value = false;
          }
        } else {
          supportsCheckOutRx.value = false;
          isCheckOutMode.value = false;
        }
      } else {
        supportsCheckOutRx.value = true;
        final ruleDoc = await dbRefs.attendanceRuleRef.get();
        if (ruleDoc.exists) {
          dailyRules = InstitutionAttendanceModel.fromFirestore(ruleDoc);
        }

        final today = _trueSchoolTime;
        final startOfDay = Timestamp.fromDate(
          DateTime(today.year, today.month, today.day),
        );
        final endOfDay = Timestamp.fromDate(
          DateTime(today.year, today.month, today.day, 23, 59, 59),
        );

        final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();
        if (specialSnap.docs.isNotEmpty) {
          todaySpecialCase = AttendanceSpecialCaseModel.fromFirestore(
            specialSnap.docs.first,
          );
        }
      }
    } catch (e) {
      debugPrint("Error loading rules: $e");
    }
  }

  CollectionReference _getTargetCollectionRef(String targetDate) {
    if (eventId != null) {
      if (eventRules != null) {
        return eventRules!.getRecordsCollection(dbRefs, targetDate);
      }
      return dbRefs.customAttendanceRecordsRef(sessionId: eventId!);
    }
    return dbRefs.dailyAttendanceRecordsRef(dateId: targetDate);
  }

  Future<void> _fetchExistingRecords() async {
    try {
      final targetDate = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);
      final QuerySnapshot snap = await _getTargetCollectionRef(
        targetDate,
      ).get();

      final existingRecords = snap.docs.map((d) => AttendanceRecordModel.fromFirestore(d)).toList();
      List<AttendanceRecordModel> checkIns = [];
      List<AttendanceRecordModel> checkOuts = [];

      existingPermissionStatusByStudent.clear();
      for (var record in existingRecords) {
        final st = (record.status ?? record.checkInStatus ?? '').trim().toLowerCase();
        if (st == 'menstruation' || st == 'permission' || st == 'dispensation' || st == 'sick') {
          existingPermissionStatusByStudent[record.id] = st;
        }
        if (record.checkInTime != null) {
          scannedCheckInIds.add(record.id);
          checkIns.add(record);
        }
        if (record.checkOutTime != null) {
          scannedCheckOutIds.add(record.id);
          checkOuts.add(record);
        }
      }
      checkIns.sort((a, b) => (b.checkInTime!).compareTo(a.checkInTime!));
      checkOuts.sort((a, b) => (b.checkOutTime!).compareTo(a.checkOutTime!));

      recentCheckInScans.assignAll(checkIns);
      recentCheckOutScans.assignAll(checkOuts);

      // Muat daftar perizinan aktif pada sesi Custom Attendance untuk mencegah data double saat scan
      activePermissionsByStudent.clear();
      if (eventId != null && eventRules != null) {
        final permSnap = await eventRules!.getPermissionsCollection(dbRefs).get();
        final todaySchool = _trueSchoolTime;
        for (final doc in permSnap.docs) {
          final perm = CustomAttendancePermissionModel.fromFirestore(doc);
          if (perm.isActive && perm.appliesToDate(todaySchool)) {
            activePermissionsByStudent[perm.studentId.trim()] = perm;
          }
        }
      }
    } catch (e) {
      debugPrint("Error fetching existing records: $e");
    }
  }

  DateTime _parseTime(String timeStr) {
    final parts = timeStr.split(':');
    return DateTime(
      _trueSchoolTime.year,
      _trueSchoolTime.month,
      _trueSchoolTime.day,
      int.tryParse(parts[0]) ?? 0,
      parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
  }

  bool _isEventAppliesToStudent(Map<String, String> studentData) {
    if (eventRules == null) return false;
    final ev = eventRules!;
    if (ev.targetParticipants == 'all' || ev.targetParticipants == 'student') {
      return true;
    }
    if (ev.targetParticipants == 'selected_groups' && ev.targetGroupIds != null) {
      return ev.targetGroupIds!.contains(studentData['class_id']);
    }
    return false;
  }

  bool _isSpecialCaseAppliesToStudent(Map<String, String> studentData) {
    if (todaySpecialCase == null) return false;
    final sc = todaySpecialCase!;
    if (sc.appliesGlobally || sc.isForAllStudents) return true;
    if (sc.participantType == 'classroom' && sc.participantIds != null) {
      return sc.participantIds!.contains(studentData['class_id']);
    }
    return false;
  }

  AttendanceRule _resolveStudentRule(Map<String, String> studentData) {
    if (dailyRules == null) return AttendanceRule.fromMap(const {});
    final classId = studentData['class_id'];
    return dailyRules!.getStudentRuleForClass(classId);
  }

  String? _effectiveCheckInOverride() {
    if (!canOverrideStatus.value) return null;
    final st = selectedOverrideStatus.value;
    if (st == 'present' || st == 'late') return st;
    return null;
  }

  String? _effectiveCheckOutOverride() {
    if (!canOverrideStatus.value) return null;
    final st = selectedOverrideStatus.value;
    if (st == 'present' || st == 'early' || st == 'late_checkout') return st;
    return null;
  }

  String _evaluateCheckInStatus(
    DateTime scanTime,
    Map<String, String> studentData,
  ) {
    final overrideSt = _effectiveCheckInOverride();

    if (eventId != null) {
      if (!canScanSession.value) return 'not_authorized_officer';
      if (eventRules == null) return overrideSt ?? 'present';
      if (eventRules!.isClosed) return 'closed';
      if (!eventRules!.allowsTeacherScan) return 'scan_method_disabled';
      if (!_isEventAppliesToStudent(studentData)) return 'not_participant';

      if (overrideSt != null) return overrideSt;

      if (!eventRules!.isActiveOnDate(scanTime)) return 'holiday';

      final start = _parseTime(eventRules!.startTime);
      final end = _parseTime(eventRules!.endTime);
      final int earlyTol = eventRules!.checkInEarlyTolerance ?? 15;

      final earlyThreshold = start.subtract(Duration(minutes: earlyTol));
      final DateTime lateThreshold;
      if (eventRules!.checkInLateTolerance != null) {
        lateThreshold = start.add(Duration(minutes: eventRules!.checkInLateTolerance!));
      } else if (!eventRules!.requireCheckOut) {
        lateThreshold = end.isAfter(start) ? end : start.add(const Duration(minutes: 30));
      } else {
        final fallbackClose = start.add(const Duration(minutes: 15));
        lateThreshold = (end.isAfter(start) && fallbackClose.isAfter(end)) ? end : fallbackClose;
      }

      if (scanTime.isBefore(earlyThreshold)) return 'too_early';
      if (scanTime.isAfter(lateThreshold)) return 'too_late';
      if (scanTime.isAfter(start)) return 'late';
      return 'present';
    }

    if (overrideSt != null) return overrideSt;

    final effectiveRule = _resolveStudentRule(studentData);

    bool applySpecial = _isSpecialCaseAppliesToStudent(studentData);
    if (applySpecial && todaySpecialCase!.isHoliday && !todaySpecialCase!.allowDailyAttendance) {
      return 'holiday';
    }

    final rule = effectiveRule.getRuleForDate(scanTime);
    if ((rule == null || !rule.isActive) && !applySpecial) {
      if (!effectiveRule.allowWeekendOverride) return 'weekend';
    }

    DateTime startTime = _parseTime(rule?.startTime ?? '07:00');
    if (applySpecial && todaySpecialCase?.startAt != null) {
      startTime = todaySpecialCase!.startAt!.toDate();
    }

    int earlyTol = effectiveRule.checkInEarlyTolerance;
    int lateTol = effectiveRule.checkInLateTolerance;
    if (applySpecial) {
      if (todaySpecialCase!.checkInEarlyTolerance != null) {
        earlyTol = todaySpecialCase!.checkInEarlyTolerance!;
      }
      if (todaySpecialCase!.checkInLateTolerance != null) {
        lateTol = todaySpecialCase!.checkInLateTolerance!;
      }
    }

    final earlyThreshold = startTime.subtract(Duration(minutes: earlyTol));
    final lateThreshold = startTime.add(Duration(minutes: lateTol));

    if (scanTime.isBefore(earlyThreshold)) return 'too_early';
    if (scanTime.isAfter(lateThreshold)) return 'too_late';
    if (scanTime.isAfter(startTime)) return 'late';
    return 'present';
  }

  String _evaluateCheckOutStatus(
    DateTime scanTime,
    Map<String, String> studentData,
  ) {
    final overrideSt = _effectiveCheckOutOverride();

    if (eventId != null) {
      if (!canScanSession.value) return 'not_authorized_officer';
      if (eventRules == null) return overrideSt ?? 'present';
      if (eventRules!.isClosed) return 'closed';
      if (!eventRules!.allowsTeacherScan) return 'scan_method_disabled';
      if (!_isEventAppliesToStudent(studentData)) return 'not_participant';

      if (overrideSt != null) return overrideSt;

      final end = _parseTime(eventRules!.endTime);
      int earlyTol = eventRules!.checkOutEarlyTolerance ?? 30;
      int lateTol = eventRules!.checkOutLateTolerance ?? 60;

      if (scanTime.isBefore(end.subtract(Duration(minutes: earlyTol)))) {
        return 'too_early_checkout';
      }
      if (scanTime.isBefore(end)) return 'early';
      if (scanTime.isAfter(end.add(Duration(minutes: lateTol)))) {
        return 'late_checkout';
      }
      return 'present';
    }

    if (overrideSt != null) return overrideSt;

    final effectiveRule = _resolveStudentRule(studentData);
    final rule = effectiveRule.getRuleForDate(scanTime);
    if (rule == null) return 'present';

    bool applySpecial = _isSpecialCaseAppliesToStudent(studentData);
    DateTime endTime = _parseTime(rule.endTime);
    if (applySpecial && todaySpecialCase?.endAt != null) {
      endTime = todaySpecialCase!.endAt!.toDate();
    }

    int earlyTol = effectiveRule.checkOutEarlyTolerance;
    int lateTol = effectiveRule.checkOutLateTolerance;
    if (applySpecial) {
      if (todaySpecialCase!.checkOutEarlyTolerance != null) {
        earlyTol = todaySpecialCase!.checkOutEarlyTolerance!;
      }
      if (todaySpecialCase!.checkOutLateTolerance != null) {
        lateTol = todaySpecialCase!.checkOutLateTolerance!;
      }
    }

    if (scanTime.isBefore(endTime.subtract(Duration(minutes: earlyTol)))) {
      return 'too_early_checkout';
    }
    if (scanTime.isBefore(endTime)) return 'early';
    if (scanTime.isAfter(endTime.add(Duration(minutes: lateTol)))) {
      return 'late_checkout';
    }
    return 'present';
  }

  String _buildScheduleWindowInfo(
    DateTime scanTime,
    Map<String, String> studentData, {
    required bool isCheckOut,
  }) {
    if (eventId != null && eventRules != null) {
      return '${eventRules!.title} (${eventRules!.startTime} - ${eventRules!.endTime})';
    }
    final className = studentData['class_name'] ?? 'Kelas';
    final effectiveRule = _resolveStudentRule(studentData);
    final dayRule = effectiveRule.getRuleForDate(scanTime);
    if (dayRule == null) return className;

    final fmt = DateFormat('HH:mm');
    if (!isCheckOut) {
      final start = _parseTime(dayRule.startTime);
      final open = start.subtract(
        Duration(minutes: effectiveRule.checkInEarlyTolerance),
      );
      final close = start.add(
        Duration(minutes: effectiveRule.checkInLateTolerance),
      );
      return '$className (Masuk ${dayRule.startTime}, Buka ${fmt.format(open)} - ${fmt.format(close)})';
    } else {
      final end = _parseTime(dayRule.endTime);
      final open = end.subtract(
        Duration(minutes: effectiveRule.checkOutEarlyTolerance),
      );
      return '$className (Pulang ${dayRule.endTime}, Buka mulai ${fmt.format(open)})';
    }
  }

  String _calculateGlobalStatus(String? inStatus, String? outStatus) {
    if (inStatus == null) return 'absent';
    if (outStatus == null) return inStatus;

    if (inStatus == 'late' && outStatus == 'early') return 'late_and_early';
    if (inStatus == 'late') return 'late';
    if (outStatus == 'early') return 'early';
    return 'present';
  }

  // ===========================================================================
  // UBAH STATUS LANGSUNG DARI RIWAYAT SCAN (KHUSUS LEVEL REKAP / ADMIN / KEPSEK)
  // ===========================================================================

  Future<void> updateScannedRecordStatus(
    String studentId,
    String newStatus,
  ) async {
    if (!canOverrideStatus.value) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('not_authorized_officer_modify_recap'),
        );
      }
      return;
    }
    final isOut = supportsCheckOutRx.value ? isCheckOutMode.value : false;
    final targetDate = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);

    try {
      final inIdx = recentCheckInScans.indexWhere((r) => r.id == studentId);
      final outIdx = recentCheckOutScans.indexWhere((r) => r.id == studentId);

      final AttendanceRecordModel? inRec = inIdx >= 0 ? recentCheckInScans[inIdx] : null;
      final AttendanceRecordModel? outRec = outIdx >= 0 ? recentCheckOutScans[outIdx] : null;
      final AttendanceRecordModel? baseRec = isOut ? (outRec ?? inRec) : (inRec ?? outRec);

      final String? newInStatus = isOut ? (inRec?.checkInStatus ?? outRec?.checkInStatus) : newStatus;
      final String? newOutStatus = isOut ? newStatus : (outRec?.checkOutStatus ?? inRec?.checkOutStatus);
      final String newGlobal = _calculateGlobalStatus(
        newInStatus,
        newOutStatus,
      );

      if (baseRec != null) {
        final updated = AttendanceRecordModel(
          id: baseRec.id,
          studentName: baseRec.studentName,
          barcode: baseRec.barcode,
          checkInTime: inRec?.checkInTime ?? outRec?.checkInTime,
          checkOutTime: outRec?.checkOutTime ?? inRec?.checkOutTime,
          checkInStatus: newInStatus,
          checkOutStatus: newOutStatus,
          status: newGlobal,
          scannedBy: baseRec.scannedBy,
        );

        if (inIdx >= 0) {
          recentCheckInScans[inIdx] = updated;
          recentCheckInScans.refresh();
        }
        if (outIdx >= 0) {
          recentCheckOutScans[outIdx] = updated;
          recentCheckOutScans.refresh();
        }
      }

      if (unsyncedQueue.containsKey(studentId)) {
        final recData = Map<String, dynamic>.from(
          unsyncedQueue[studentId]!['record_data'],
        );
        if (isOut) {
          recData['check_out_status'] = newStatus;
        } else {
          recData['check_in_status'] = newStatus;
        }
        recData['status'] = newGlobal;
        unsyncedQueue[studentId]!['record_data'] = recData;
        unsyncedQueue.refresh();
        await _saveQueueToLocal();
      }

      try {
        final colRef = _getTargetCollectionRef(targetDate);
        final modelToSave = AttendanceRecordModel(
          id: studentId,
          studentName: baseRec?.studentName ?? studentCache[studentId]?['name'] ?? 'Unknown',
          barcode: baseRec?.barcode ?? studentId,
          checkInTime: inRec?.checkInTime ?? outRec?.checkInTime,
          checkOutTime: outRec?.checkOutTime ?? inRec?.checkOutTime,
          checkInStatus: newInStatus,
          checkOutStatus: newOutStatus,
          status: newGlobal,
          scannedBy: baseRec?.scannedBy ?? _currentScannerName,
        );
        await colRef
            .doc(studentId)
            .set(
              modelToSave.toFirestore(exceptNull: true),
              SetOptions(merge: true),
            );
      } catch (_) {
        if (!unsyncedQueue.containsKey(studentId) && baseRec != null) {
          _addRecordToLocalQueue(
            baseRec,
            isOut,
            newStatus,
            newGlobal,
            baseRec.checkInTime,
            newInStatus,
          );
        }
      }

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("data_updated"));
      }
    } catch (e) {
      debugPrint("Gagal mengubah status record: $e");
    }
  }

  // ===========================================================================
  // CORE SCAN LOGIC DENGAN SEAMLESS & CONDITIONAL FACE VERIFICATION
  // ===========================================================================

  /// Mengakhiri masa izin multi-hari/haid lebih awal secara otomatis saat siswi melakukan scan kartu QR
  /// sehingga langsung tercatat Hadir hari ini tanpa dialog konfirmasi yang menghambat antrean scan.
  Future<void> _autoEndPermissionEarlyOnScan({
    required Map<String, String> studentData,
    required CustomAttendancePermissionModel activePerm,
    required DateTime scanTime,
  }) async {
    if (eventId == null || eventId!.isEmpty) return;
    final String studentId = (studentData['id'] ?? activePerm.studentId).trim();
    final DateTime todayStart = DateTime(scanTime.year, scanTime.month, scanTime.day);
    final DateTime pStart = activePerm.startDate.toDate();
    final DateTime pStartNorm = DateTime(pStart.year, pStart.month, pStart.day);
    final int actualCompletedDays = todayStart.difference(pStartNorm).inDays;

    try {
      final WriteBatch batch = FirebaseFirestore.instance.batch();
      final CollectionReference permCol = eventRules != null ? eventRules!.getPermissionsCollection(dbRefs) : dbRefs.customAttendancePermissionsRef(sessionId: eventId!);
      final DocumentReference permRef = permCol.doc(activePerm.id);

      final String? currentUid = Get.isRegistered<UserController>() ? Get.find<UserController>().userData.value?.id : null;

      final DateTime newLastPermitDay = todayStart.isAfter(pStartNorm) ? todayStart.subtract(const Duration(days: 1)) : pStartNorm;
      final Timestamp newEndTs = Timestamp.fromDate(
        DateTime(
          newLastPermitDay.year,
          newLastPermitDay.month,
          newLastPermitDay.day,
          23,
          59,
          59,
        ),
      );

      if (todayStart.isAfter(pStartNorm)) {
        batch.update(permRef, {
          'end_date': newEndTs,
          'ended_early_at': Timestamp.fromDate(scanTime),
          if (currentUid != null) 'ended_early_by': currentUid,
          'updated_at': Timestamp.fromDate(scanTime),
        });
      } else {
        batch.update(permRef, {
          'is_active': false,
          'ended_early_at': Timestamp.fromDate(scanTime),
          if (currentUid != null) 'ended_early_by': currentUid,
          'updated_at': Timestamp.fromDate(scanTime),
        });
      }

      // Bersihkan status izin pada draf rekap kelas hari ini jika belum difinalisasi
      final String dateStr = DateFormat('dd-MM-yyyy').format(scanTime);
      final String classId = (studentData['class_id'] ?? activePerm.classroomId).trim();
      if (classId.isNotEmpty) {
        final CollectionReference recapsCol = eventRules != null ? eventRules!.getRecapsCollection(dbRefs, dateStr) : dbRefs.customAttendancesRef.doc(eventId!).collection('daily_records').doc(dateStr).collection('recaps');
        final DocumentReference recapRef = recapsCol.doc(classId);
        final DocumentSnapshot recapSnap = await recapRef.get();
        final Map<String, dynamic>? recapData = recapSnap.data() as Map<String, dynamic>?;
        if (recapSnap.exists && recapData?['is_finalized'] != true) {
          batch.update(recapRef, {
            'attendance_data.$studentId.final_status': 'present',
            'attendance_data.$studentId.permission_id': FieldValue.delete(),
            'attendance_data.$studentId.permission_source': FieldValue.delete(),
            'attendance_data.$studentId.permission_type': FieldValue.delete(),
          });
        }
      }

      await batch.commit();

      // Sinkronkan durasi aktual ke koleksi student_menstruation_cycles/{studentId}
      if (activePerm.isMenstruation && studentId.isNotEmpty) {
        final DocumentReference cycleRef = dbRefs.studentMenstruationCycleDocRef(studentId);
        final DocumentSnapshot cycleSnap = await cycleRef.get();
        StudentMenstruationCycleModel cycleModel = cycleSnap.exists
            ? StudentMenstruationCycleModel.fromFirestore(cycleSnap)
            : StudentMenstruationCycleModel(
                studentId: studentId,
                studentName: studentData['name'] ?? activePerm.studentName,
                classroomId: classId,
                className: studentData['class_name'] ?? activePerm.className,
              );

        cycleModel = cycleModel.upsertPeriodLog(
          MenstruationPeriodLog(
            id: activePerm.id,
            startDate: activePerm.startDate,
            endDate: newEndTs,
            plannedDays: activePerm.totalDurationDays,
            actualDays: actualCompletedDays > 0 ? actualCompletedDays : 1,
            endedEarly: true,
            sessionId: eventId,
            sessionTitle: eventRules?.title ?? activePerm.sessionTitle,
            recordedBy: _currentScannerName,
            notes: activePerm.reason,
          ),
          updatedStudentName: studentData['name'] ?? activePerm.studentName,
          updatedClassroomId: classId,
          updatedClassName: studentData['class_name'] ?? activePerm.className,
        );

        await cycleRef.set(cycleModel.toFirestore(), SetOptions(merge: true));
      }

      activePermissionsByStudent.remove(studentId);
      existingPermissionStatusByStudent.remove(studentId);

      _showFastSnackbar(
        () => AppSnackbar.success(
          context,
          AppHelper.translate(
            'permission_ended_early_success',
            args: [studentData['name'] ?? activePerm.studentName],
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error auto-ending permission early on barcode scan: $e');
    }
  }

  Future<void> processBarcode(String code) async {
    if (isProcessing.value) return;

    final cleanedCode = code.trim();
    if (cleanedCode.isEmpty) return;

    final nowSchoolTime = _trueSchoolTime;
    final nowUtc = _trueNowUtc;

    if (_lastScannedCode == cleanedCode && _lastScannedTime != null) {
      if (nowUtc.difference(_lastScannedTime!).inSeconds < 3) return;
    }

    _lastScannedCode = cleanedCode;
    _lastScannedTime = nowUtc;

    if (!isCameraMode.value) {
      externalScannerController.clear();
      externalScannerFocus.requestFocus();
    }

    final studentData = studentCache[cleanedCode];
    if (studentData == null) {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.error(context, "Siswa tidak ditemukan di database!"),
      );
      return;
    }

    final resolvedStudentId = studentData['id'] ?? cleanedCode;
    final isOut = supportsCheckOutRx.value ? isCheckOutMode.value : false;

    // DETEKSI OTOMATIS SAAT SCAN QR:
    // Jika siswi sebelumnya sedang dalam masa izin aktif (misal izin haid 7 hari tetapi hari ke-5 sudah suci)
    // lalu melakukan scan kartu QR untuk hadir mengikuti kegiatan hari ini:
    // -> Otomatis akhiri masa izin lebih cepat (potong endDate ke kemarin) & langsung catat HADIR hari ini!
    final activePerm = activePermissionsByStudent[resolvedStudentId];
    if (activePerm != null) {
      await _autoEndPermissionEarlyOnScan(
        studentData: studentData,
        activePerm: activePerm,
        scanTime: nowSchoolTime,
      );
    } else if (existingPermissionStatusByStudent.containsKey(resolvedStudentId)) {
      existingPermissionStatusByStudent.remove(resolvedStudentId);
    }

    if (isOut && scannedCheckOutIds.contains(resolvedStudentId)) {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.warning(
          context,
          "${studentData['name']} sudah ABSEN PULANG.",
        ),
      );
      return;
    } else if (!isOut && scannedCheckInIds.contains(resolvedStudentId)) {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.warning(
          context,
          "${studentData['name']} sudah tercatat HADIR.",
        ),
      );
      return;
    }

    final statusMentah = isOut ? _evaluateCheckOutStatus(nowSchoolTime, studentData) : _evaluateCheckInStatus(nowSchoolTime, studentData);

    if (statusMentah == 'not_authorized_officer') {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.error(
          context,
          AppHelper.translate('not_authorized_officer_scan_event'),
        ),
      );
      return;
    }
    if (statusMentah == 'scan_method_disabled') {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.error(
          context,
          "DITOLAK! Sesi ini diatur khusus untuk Siswa Scan QR.",
        ),
      );
      return;
    }
    if (statusMentah == 'too_late') {
      final info = _buildScheduleWindowInfo(
        nowSchoolTime,
        studentData,
        isCheckOut: false,
      );
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.error(
          context,
          "DITOLAK! Batas waktu absen telah berakhir untuk $info.",
        ),
      );
      return;
    }
    if (statusMentah == 'too_early_checkout') {
      final info = _buildScheduleWindowInfo(
        nowSchoolTime,
        studentData,
        isCheckOut: true,
      );
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.error(
          context,
          "DITOLAK! Belum masuk zona waktu absen pulang untuk $info.",
        ),
      );
      return;
    }
    if (statusMentah == 'not_participant') {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.error(
          context,
          "DITOLAK! ${studentData['name']} bukan peserta sesi ini.",
        ),
      );
      return;
    }
    if (statusMentah == 'too_early') {
      final info = _buildScheduleWindowInfo(
        nowSchoolTime,
        studentData,
        isCheckOut: false,
      );
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.warning(
          context,
          "DITOLAK! Sesi absen belum dibuka untuk $info.",
        ),
      );
      return;
    }
    if (statusMentah == 'holiday' || statusMentah == 'weekend') {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.warning(
          context,
          "Jadwal tidak aktif hari ini, sesi dikunci.",
        ),
      );
      return;
    }
    if (statusMentah == 'closed') {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.error(
          context,
          "Sesi absensi telah ditutup sepenuhnya.",
        ),
      );
      return;
    }

    isProcessing.value = true;

    bool requiresFaceVerif = false;
    if (eventId != null && eventRules != null) {
      // Pada Custom Attendance, gunakan pengaturan verifikasi wajah mandiri per sesi & per kelas
      requiresFaceVerif = eventRules!.requiresFacialForClass(
        studentData['class_id'],
      );
    } else if (deviceSettings != null && deviceSettings!.enableFacial) {
      // Pada Daily Attendance, gunakan pengaturan global perangkat
      if (deviceSettings!.facialEnabledClassIds.isEmpty) {
        requiresFaceVerif = true;
      } else {
        requiresFaceVerif = deviceSettings!.facialEnabledClassIds.contains(
          studentData['class_id'],
        );
      }
    }

    if (requiresFaceVerif) {
      final faceData = faceCache[resolvedStudentId];

      if (faceData == null || faceData.embedding == null) {
        _playBeep(isSuccess: false);
        _showFastSnackbar(
          () => AppSnackbar.error(
            context,
            "DITOLAK! ${studentData['name']} belum memiliki data wajah yang di-Approve Admin.",
          ),
        );
        isProcessing.value = false;
        return;
      }

      try {
        loadingScanner.value = true;
        await cameraController.stop();
        cameraController.dispose();
      } catch (_) {}

      final result = await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(
          builder: (context) => FastFaceVerificationView(
            referenceEmbedding: faceData.embedding!,
            useFrontCamera: useFrontCamera.value,
          ),
        ),
      );

      await Future.delayed(const Duration(milliseconds: 300));

      cameraController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: useFrontCamera.value ? CameraFacing.front : CameraFacing.back,
      );

      await Future.delayed(const Duration(milliseconds: 300));

      loadingScanner.value = false;

      if (result == null || result is! Map || result['isMatch'] != true) {
        _playBeep(isSuccess: false);
        _showFastSnackbar(
          () => AppSnackbar.error(
            context,
            "Verifikasi wajah GAGAL. Absensi dibatalkan.",
          ),
        );

        isProcessing.value = false;
        return;
      }
    }

    String? previousInStatus;
    String? previousOutStatus;
    Timestamp? previousInTime;

    if (unsyncedQueue.containsKey(resolvedStudentId)) {
      final existing = unsyncedQueue[resolvedStudentId]!['record_data'];
      previousInStatus = existing['check_in_status'];
      previousOutStatus = existing['check_out_status'];
      if (existing['check_in_time'] != null) {
        previousInTime = existing['check_in_time'] is String ? Timestamp.fromDate(DateTime.parse(existing['check_in_time'])) : existing['check_in_time'];
      }
    } else {
      final existingCloudRecord = recentCheckInScans.firstWhereOrNull(
        (r) => r.id == resolvedStudentId,
      );
      if (existingCloudRecord != null) {
        previousInStatus = existingCloudRecord.checkInStatus ?? 'present';
        previousInTime = existingCloudRecord.checkInTime;
      }
    }

    String globalStatus = _calculateGlobalStatus(
      isOut ? previousInStatus : statusMentah,
      isOut ? statusMentah : previousOutStatus,
    );

    final newRecord = AttendanceRecordModel(
      id: resolvedStudentId,
      studentName: studentData['name']!,
      barcode: cleanedCode,
      checkInTime: isOut ? previousInTime : Timestamp.fromDate(nowUtc),
      checkOutTime: isOut ? Timestamp.fromDate(nowUtc) : null,
      checkInStatus: isOut ? previousInStatus : statusMentah,
      checkOutStatus: isOut ? statusMentah : previousOutStatus,
      status: globalStatus,
      scannedBy: _currentScannerName,
    );

    if (isOut) {
      scannedCheckOutIds.add(resolvedStudentId);
      recentCheckOutScans.insert(0, newRecord);
    } else {
      scannedCheckInIds.add(resolvedStudentId);
      recentCheckInScans.insert(0, newRecord);
    }

    _addRecordToLocalQueue(
      newRecord,
      isOut,
      statusMentah,
      globalStatus,
      previousInTime,
      previousInStatus,
    );

    _playBeep(isSuccess: true);
    isProcessing.value = false;

    _quickSyncDebounce?.cancel();
    _quickSyncDebounce = Timer(const Duration(seconds: 2), () {
      if (unsyncedQueue.isNotEmpty && !isSyncing.value) {
        syncPendingData();
      }
    });
  }

  // ===========================================================================
  // QUEUE & SYNC LOGIC
  // ===========================================================================

  void _addRecordToLocalQueue(
    AttendanceRecordModel record,
    bool isOut,
    String rawStatus,
    String globalStatus,
    Timestamp? prevInTime,
    String? prevInStatus,
  ) {
    final targetDate = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);
    Map<String, dynamic> recordJson = record.toFirestore(exceptNull: true);

    if (!isOut && record.checkInTime != null) {
      recordJson['check_in_time'] = record.checkInTime!.toDate().toIso8601String();
    }
    if (isOut && record.checkOutTime != null) {
      recordJson['check_out_time'] = record.checkOutTime!.toDate().toIso8601String();
    }

    if (unsyncedQueue.containsKey(record.id)) {
      final existingData = Map<String, dynamic>.from(
        unsyncedQueue[record.id]!['record_data'],
      );
      existingData.addAll(recordJson);

      if (isOut) {
        existingData['check_out_status'] = rawStatus;
      } else {
        existingData['check_in_status'] = rawStatus;
      }
      existingData['status'] = globalStatus;

      unsyncedQueue[record.id] = {
        'record_data': existingData,
        'target_date': targetDate,
        'saved_at_ms': _trueNowUtc.millisecondsSinceEpoch,
      };
    } else {
      final payloadData = recordJson;
      if (isOut && prevInTime != null) {
        payloadData['check_in_time'] = prevInTime.toDate().toIso8601String();
      }
      if (isOut && prevInStatus != null) {
        payloadData['check_in_status'] = prevInStatus;
      }

      unsyncedQueue[record.id] = {
        'record_data': payloadData,
        'target_date': targetDate,
        'saved_at_ms': _trueNowUtc.millisecondsSinceEpoch,
      };
    }
    _saveQueueToLocal();
  }

  Future<void> syncPendingData({bool showNotification = false}) async {
    if (unsyncedQueue.isEmpty || isSyncing.value) return;
    isSyncing.value = true;
    try {
      WriteBatch batch = FirebaseFirestore.instance.batch();
      List<String> successfullySyncedIds = [];
      final Set<String> touchedSubcollectionDates = {};
      int count = 0;

      final entries = Map<String, dynamic>.from(unsyncedQueue).entries.toList();

      for (var entry in entries) {
        if (count >= 450) break;
        final studentId = entry.key;
        final payload = entry.value;
        final recordData = Map<String, dynamic>.from(payload['record_data']);
        final targetDate = payload['target_date'] as String;

        if (recordData.containsKey('check_in_time') && recordData['check_in_time'] is String) {
          recordData['check_in_time'] = Timestamp.fromDate(
            DateTime.parse(recordData['check_in_time']),
          );
        }
        if (recordData.containsKey('check_out_time') && recordData['check_out_time'] is String) {
          recordData['check_out_time'] = Timestamp.fromDate(
            DateTime.parse(recordData['check_out_time']),
          );
        }

        final CollectionReference recordsRef = _getTargetCollectionRef(
          targetDate,
        );

        // Jika kegiatan menggunakan subcollection tanggal (`daily_records/{targetDate}/records`),
        // daftarkan juga dokumen induk `daily_records/{targetDate}` agar cascade delete bekerja sempurna
        if (eventId != null && eventRules != null && eventRules!.usesDateSubcollection && !touchedSubcollectionDates.contains(targetDate)) {
          touchedSubcollectionDates.add(targetDate);
          final dateDocRef = dbRefs.customAttendancesRef.doc(eventId).collection('daily_records').doc(targetDate);
          batch.set(dateDocRef, {
            'date_id': targetDate,
            'updated_at': Timestamp.now(),
          }, SetOptions(merge: true));
          count++;
        }

        batch.set(
          recordsRef.doc(studentId),
          recordData,
          SetOptions(merge: true),
        );
        successfullySyncedIds.add(studentId);
        count++;
      }

      await batch.commit();

      for (String id in successfullySyncedIds) {
        unsyncedQueue.remove(id);
      }

      unsyncedQueue.refresh();
      recentCheckInScans.refresh();
      recentCheckOutScans.refresh();

      await _saveQueueToLocal();
      if (showNotification && context.mounted && successfullySyncedIds.isNotEmpty) {
        AppSnackbar.success(
          context,
          "${successfullySyncedIds.length} data berhasil disinkron.",
        );
      }
    } catch (e) {
      if (showNotification && context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate("failed_to_sync_check_network"),
        );
      }
    } finally {
      isSyncing.value = false;
    }
  }

  Future<void> _loadUnsyncedQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? queueJson = prefs.getString(_queueStorageKey);
      if (queueJson != null) {
        final decoded = jsonDecode(queueJson) as Map<String, dynamic>;
        final nowMs = _trueNowUtc.millisecondsSinceEpoch;
        final todayDateStr = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);
        bool hasExpiredData = false;

        final Map<String, Map<String, dynamic>> tempQueue = {};

        decoded.forEach((key, value) {
          final payload = Map<String, dynamic>.from(value);
          if (nowMs - (payload['saved_at_ms'] ?? nowMs) > (3 * 24 * 60 * 60 * 1000)) {
            hasExpiredData = true;
          } else {
            tempQueue[key] = payload;

            if (payload['target_date'] == todayDateStr) {
              final recData = payload['record_data'] as Map<String, dynamic>;
              Timestamp? cIn;
              Timestamp? cOut;

              if (recData['check_in_time'] != null) {
                cIn = Timestamp.fromDate(
                  DateTime.parse(recData['check_in_time']),
                );
              }
              if (recData['check_out_time'] != null) {
                cOut = Timestamp.fromDate(
                  DateTime.parse(recData['check_out_time']),
                );
              }

              final recordObj = AttendanceRecordModel(
                id: key,
                studentName: recData['student_name'] ?? 'Unknown',
                barcode: recData['barcode'],
                checkInTime: cIn,
                checkOutTime: cOut,
                checkInStatus: recData['check_in_status'],
                checkOutStatus: recData['check_out_status'],
                status: recData['status'] ?? '',
                scannedBy: recData['scanned_by'] ?? '',
              );

              if (cIn != null) {
                scannedCheckInIds.add(key);
                if (!recentCheckInScans.any((r) => r.id == key)) {
                  recentCheckInScans.insert(0, recordObj);
                }
              }
              if (cOut != null) {
                scannedCheckOutIds.add(key);
                if (!recentCheckOutScans.any((r) => r.id == key)) {
                  recentCheckOutScans.insert(0, recordObj);
                }
              }
            }
          }
        });

        unsyncedQueue.assignAll(tempQueue);
        pendingSyncCount.value = unsyncedQueue.length;
        if (hasExpiredData) await _saveQueueToLocal();
      }
    } catch (e) {
      debugPrint("Error loading unsynced queue: $e");
    }
  }

  Future<void> _saveQueueToLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_queueStorageKey, jsonEncode(unsyncedQueue));
    pendingSyncCount.value = unsyncedQueue.length;
  }

  Future<void> removeFromQueue(String studentId) async {
    final queued = unsyncedQueue.remove(studentId);
    if (queued != null) {
      final recData = queued['record_data'] as Map<String, dynamic>?;
      if (recData != null) {
        if (recData.containsKey('check_out_time')) {
          scannedCheckOutIds.remove(studentId);
          recentCheckOutScans.removeWhere((r) => r.id == studentId);
        } else {
          scannedCheckInIds.remove(studentId);
          recentCheckInScans.removeWhere((r) => r.id == studentId);
        }
      }
    }
    unsyncedQueue.refresh();
    await _saveQueueToLocal();
  }

  Future<void> clearAllQueue() async {
    final queuedIds = unsyncedQueue.keys.toList();
    for (final studentId in queuedIds) {
      final recData = unsyncedQueue[studentId]?['record_data'] as Map<String, dynamic>?;
      if (recData != null) {
        if (recData.containsKey('check_out_time')) {
          scannedCheckOutIds.remove(studentId);
          recentCheckOutScans.removeWhere((r) => r.id == studentId);
        } else {
          scannedCheckInIds.remove(studentId);
          recentCheckInScans.removeWhere((r) => r.id == studentId);
        }
      }
    }
    unsyncedQueue.clear();
    unsyncedQueue.refresh();
    await _saveQueueToLocal();
  }
}
