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
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// 🔹 IMPORT MODEL & VIEW UNTUK FACE VERIFICATION (FAST VERSI)
import 'package:skulhub/models/institution_attendance/attendance_device_setting_model.dart';
import 'package:skulhub/models/user/user_face_model.dart';

import '../../face_recognition/views/fast_face_verification_view.dart';

class BarcodeAttendanceController extends GetxController {
  final BuildContext context;
  final String? eventId;

  BarcodeAttendanceController({required this.context, this.eventId});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  // 🔹 KONTROL KAMERA QR
  late MobileScannerController cameraController;

  final isInitializingData = true.obs;
  final isProcessing = false.obs;
  final loadingScanner = false.obs;
  final isCameraMode = true.obs;
  final isCheckOutMode = false.obs;
  final isSyncing = false.obs;
  final pendingSyncCount = 0.obs;
  final useFrontCamera = true.obs;

  final externalScannerController = TextEditingController();
  final externalScannerFocus = FocusNode();

  final searchQuery = ''.obs;

  final recentCheckInScans = RxList<AttendanceRecordModel>([]);
  final recentCheckOutScans = RxList<AttendanceRecordModel>([]);

  final scannedCheckInIds = <String>{}.obs;
  final scannedCheckOutIds = <String>{}.obs;

  // 🔹 CACHE MEMORI (Untuk kecepatan 0 Latency)
  final Map<String, Map<String, String>> studentCache = {};
  final Map<String, UserFaceModel> faceCache = {};
  final unsyncedQueue = <String, Map<String, dynamic>>{}.obs;

  InstitutionAttendanceModel? dailyRules;
  AttendanceSpecialCaseModel? todaySpecialCase;
  CustomAttendanceSessionModel? eventRules;
  AttendanceDeviceSettingModel? deviceSettings;

  Timer? _syncTimer;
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
  // DATA INITIALIZATION (PRE-LOAD CACHE)
  // ===========================================================================

  List<AttendanceRecordModel> get filteredScans {
    final list = isCheckOutMode.value ? recentCheckOutScans : recentCheckInScans;
    if (searchQuery.value.isEmpty) {
      return list.take(20).toList();
    }
    return list
        .where(
          (record) => record.studentName.toLowerCase().contains(
            searchQuery.value.toLowerCase(),
          ),
        )
        .toList();
  }

  /// Helper untuk menampilkan nama jadwal khusus kelas siswa (jika ada) di UI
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
      _fetchExistingRecords(),
      _loadDeviceSettings(),
    ]);

    await _loadUnsyncedQueue();

    isInitializingData.value = false;
    if (!isCameraMode.value) externalScannerFocus.requestFocus();

    _syncTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (unsyncedQueue.isNotEmpty && !isSyncing.value) syncPendingData();
    });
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
          studentCache[admission.userId!] = {
            'id': admission.userId!,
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
  void toggleCheckOutMode(bool isOut) => isCheckOutMode.value = isOut;

  // ===========================================================================
  // EVALUASI WAKTU & STATUS (MENDUKUNG JADWAL BERBEDA PER KELAS / SHIFT)
  // ===========================================================================

  Future<void> _loadAttendanceRules() async {
    try {
      if (eventId != null) {
        final doc = await dbRefs.customAttendancesRef.doc(eventId).get();
        if (doc.exists) {
          eventRules = CustomAttendanceSessionModel.fromFirestore(doc);
        }
      } else {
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

  Future<void> _fetchExistingRecords() async {
    try {
      QuerySnapshot snap;
      if (eventId != null) {
        snap = await dbRefs.customAttendanceRecordsRef(sessionId: eventId!).get();
      } else {
        final targetDate = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);
        snap = await dbRefs.dailyAttendanceRecordsRef(dateId: targetDate).get();
      }

      final existingRecords = snap.docs.map((d) => AttendanceRecordModel.fromFirestore(d)).toList();
      List<AttendanceRecordModel> checkIns = [];
      List<AttendanceRecordModel> checkOuts = [];

      for (var record in existingRecords) {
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
      int.parse(parts[0]),
      int.parse(parts[1]),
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

  /// Resolves the effective AttendanceRule for a student based on their `class_id`.
  /// Automatically uses the class's custom schedule override if configured,
  /// or falls back to the school's default `studentRule`.
  AttendanceRule? _resolveStudentRule(Map<String, String> studentData) {
    if (dailyRules == null) return null;
    final classId = studentData['class_id'];
    return dailyRules!.getStudentRuleForClass(classId);
  }

  String _evaluateCheckInStatus(
    DateTime scanTime,
    Map<String, String> studentData,
  ) {
    if (eventId != null) {
      if (eventRules == null) return 'present';
      if (eventRules!.isClosed) return 'closed';
      if (!_isEventAppliesToStudent(studentData)) return 'not_participant';

      final start = _parseTime(eventRules!.startTime);
      int earlyTol = eventRules!.checkInEarlyTolerance ?? 60;
      int lateTol = eventRules!.checkInLateTolerance ?? 15;

      final earlyThreshold = start.subtract(Duration(minutes: earlyTol));
      final lateThreshold = start.add(Duration(minutes: lateTol));

      if (scanTime.isBefore(earlyThreshold)) return 'too_early';
      if (scanTime.isAfter(lateThreshold)) return 'too_late';
      if (scanTime.isAfter(start)) return 'late';
      return 'present';
    }

    final effectiveRule = _resolveStudentRule(studentData);
    if (effectiveRule == null) return 'present';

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
    if (eventId != null) {
      if (eventRules == null) return 'present';
      if (eventRules!.isClosed) return 'closed';
      if (!_isEventAppliesToStudent(studentData)) return 'not_participant';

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

    final effectiveRule = _resolveStudentRule(studentData);
    if (effectiveRule == null) return 'present';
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

  /// Helper untuk memberikan info jam jadwal spesifik kelas saat scan ditolak
  String _buildScheduleWindowInfo(
    DateTime scanTime,
    Map<String, String> studentData, {
    required bool isCheckOut,
  }) {
    final className = studentData['class_name'] ?? 'Kelas';
    final effectiveRule = _resolveStudentRule(studentData);
    final dayRule = effectiveRule?.getRuleForDate(scanTime);
    if (effectiveRule == null || dayRule == null) return className;

    final fmt = DateFormat('HH:mm');
    if (!isCheckOut) {
      final start = _parseTime(dayRule.startTime);
      final open = start.subtract(
        Duration(minutes: effectiveRule.checkInEarlyTolerance),
      );
      final close = start.add(
        Duration(minutes: effectiveRule.checkInLateTolerance),
      );
      return '$className (Jam Masuk ${dayRule.startTime}, Buka ${fmt.format(open)} - ${fmt.format(close)})';
    } else {
      final end = _parseTime(dayRule.endTime);
      final open = end.subtract(
        Duration(minutes: effectiveRule.checkOutEarlyTolerance),
      );
      return '$className (Jam Pulang ${dayRule.endTime}, Buka mulai ${fmt.format(open)})';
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
  // CORE SCAN LOGIC DENGAN SEAMLESS & CONDITIONAL FACE VERIFICATION
  // ===========================================================================

  Future<void> processBarcode(String code) async {
    if (isProcessing.value) return;

    final cleanedCode = code.trim();
    if (cleanedCode.isEmpty) return;

    final nowSchoolTime = _trueSchoolTime;
    final nowUtc = _trueNowUtc;

    // 🔹 Mencegah scan beruntun dari QR yang sama dalam 3 detik
    if (_lastScannedCode == cleanedCode && _lastScannedTime != null) {
      if (nowUtc.difference(_lastScannedTime!).inSeconds < 3) return;
    }

    _lastScannedCode = cleanedCode;
    _lastScannedTime = nowUtc;

    if (!isCameraMode.value) {
      externalScannerController.clear();
      externalScannerFocus.requestFocus();
    }

    // 🔹 1. Cek Siswa di RAM (Cache)
    final studentData = studentCache[cleanedCode];
    if (studentData == null) {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.error(context, "Siswa tidak ditemukan di database!"),
      );
      return;
    }

    final isOut = isCheckOutMode.value;

    // 🔹 2. Cek apakah sudah absen sebelumnya
    if (isOut && scannedCheckOutIds.contains(studentData['id'])) {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.warning(
          context,
          "${studentData['name']} sudah ABSEN PULANG.",
        ),
      );
      return;
    } else if (!isOut && scannedCheckInIds.contains(studentData['id'])) {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.warning(
          context,
          "${studentData['name']} sudah ABSEN MASUK.",
        ),
      );
      return;
    }

    // 🔹 3. Evaluasi Aturan Waktu Absensi Berdasarkan Kelas Siswa
    final statusMentah = isOut ? _evaluateCheckOutStatus(nowSchoolTime, studentData) : _evaluateCheckInStatus(nowSchoolTime, studentData);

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
          "DITOLAK! Batas waktu absen masuk berakhir untuk $info.",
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
          "DITOLAK! Mesin absen masuk belum dibuka untuk $info.",
        ),
      );
      return;
    }
    if (statusMentah == 'holiday' || statusMentah == 'weekend') {
      _playBeep(isSuccess: false);
      _showFastSnackbar(
        () => AppSnackbar.warning(
          context,
          "Jadwal libur untuk kelas ${studentData['class_name'] ?? '-'}, mesin dikunci.",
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

    // ===============================================================
    // 🔹 4. LOGIKA SEAMLESS & CONDITIONAL FAST FACE VERIFICATION
    // ===============================================================
    isProcessing.value = true;

    bool requiresFaceVerif = false;
    if (deviceSettings != null && deviceSettings!.enableFacial) {
      if (deviceSettings!.facialEnabledClassIds.isEmpty) {
        requiresFaceVerif = true;
      } else {
        requiresFaceVerif = deviceSettings!.facialEnabledClassIds.contains(
          studentData['class_id'],
        );
      }
    }

    if (requiresFaceVerif) {
      final faceData = faceCache[studentData['id']];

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

    // 🔹 5. SIMPAN KE DATABASE & ANTREAN OFFLINE
    String? previousInStatus;
    String? previousOutStatus;
    Timestamp? previousInTime;

    if (unsyncedQueue.containsKey(studentData['id'])) {
      final existing = unsyncedQueue[studentData['id']]!['record_data'];
      previousInStatus = existing['check_in_status'];
      previousOutStatus = existing['check_out_status'];
      if (existing['check_in_time'] != null) {
        previousInTime = existing['check_in_time'] is String ? Timestamp.fromDate(DateTime.parse(existing['check_in_time'])) : existing['check_in_time'];
      }
    } else {
      final existingCloudRecord = recentCheckInScans.firstWhereOrNull(
        (r) => r.id == studentData['id'],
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
      id: studentData['id']!,
      studentName: studentData['name']!,
      barcode: cleanedCode,
      checkInTime: isOut ? previousInTime : Timestamp.fromDate(nowUtc),
      checkOutTime: isOut ? Timestamp.fromDate(nowUtc) : null,
      checkInStatus: isOut ? previousInStatus : statusMentah,
      checkOutStatus: isOut ? statusMentah : previousOutStatus,
      status: globalStatus,
      scannedBy: 'Station Scanner',
    );

    if (isOut) {
      scannedCheckOutIds.add(studentData['id']!);
      recentCheckOutScans.insert(0, newRecord);
    } else {
      scannedCheckInIds.add(studentData['id']!);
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
        'target_date': DateFormat('dd-MM-yyyy').format(_trueSchoolTime),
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
        'target_date': DateFormat('dd-MM-yyyy').format(_trueSchoolTime),
        'saved_at_ms': _trueNowUtc.millisecondsSinceEpoch,
      };
    }
    _saveQueueToLocal();
  }

  Future<void> syncPendingData({bool showNotification = false}) async {
    if (unsyncedQueue.isEmpty) return;
    isSyncing.value = true;
    try {
      WriteBatch batch = FirebaseFirestore.instance.batch();
      List<String> successfullySyncedIds = [];
      int count = 0;

      final entries = Map<String, dynamic>.from(unsyncedQueue).entries.toList();

      for (var entry in entries) {
        if (count >= 490) break;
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

        CollectionReference recordsRef = eventId != null ? dbRefs.customAttendanceRecordsRef(sessionId: eventId!) : dbRefs.dailyAttendanceRecordsRef(dateId: targetDate);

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
        bool hasExpiredData = false;

        final Map<String, Map<String, dynamic>> tempQueue = {};

        decoded.forEach((key, value) {
          final payload = Map<String, dynamic>.from(value);
          if (nowMs - (payload['saved_at_ms'] ?? nowMs) > (3 * 24 * 60 * 60 * 1000)) {
            hasExpiredData = true;
          } else {
            tempQueue[key] = payload;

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
        });

        unsyncedQueue.assignAll(tempQueue);
        pendingSyncCount.value = unsyncedQueue.length;
        if (hasExpiredData) await _saveQueueToLocal();
      }
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  Future<void> _saveQueueToLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_queueStorageKey, jsonEncode(unsyncedQueue));
    pendingSyncCount.value = unsyncedQueue.length;
  }

  Future<void> removeFromQueue(String studentId) async {
    unsyncedQueue.remove(studentId);
    scannedCheckInIds.remove(studentId);
    scannedCheckOutIds.remove(studentId);
    await _saveQueueToLocal();
  }

  Future<void> clearAllQueue() async {
    unsyncedQueue.clear();
    await _saveQueueToLocal();
  }
}
