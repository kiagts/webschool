import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/app_service.dart';

class DynamicQrAttendanceController extends GetxController {
  final String? sessionId;
  final String? sessionTitle;

  DynamicQrAttendanceController({this.sessionId, this.sessionTitle});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  // --- STATE ---
  final isCheckOutMode = false.obs;
  final qrDataString = ''.obs;
  final countdown = 10.obs;

  // --- RIWAYAT UI YANG DIPISAH & PENCARIAN ---
  final searchQuery = ''.obs;
  final recentCheckInScans = RxList<AttendanceRecordModel>([]);
  final recentCheckOutScans = RxList<AttendanceRecordModel>([]);

  final kioskStatusMessage = ''.obs;
  final Map<String, Map<String, String>> studentCache = {};

  InstitutionAttendanceModel? dailyRules;
  AttendanceSpecialCaseModel? todaySpecialCase;
  CustomAttendanceSessionModel? eventRules;

  StreamSubscription<QuerySnapshot>? _recordSubscription;
  Timer? _countdownTimer;
  bool _isFirstLoad = true;

  // --- TIME MANAGEMENT ---
  Duration _timeOffset = Duration.zero;
  final isSyncingTime = true.obs;

  int get _schoolGmtOffset => settingController.schoolSetting.value?.gmtOffset ?? 7;

  // Getter Waktu UTC murni untuk Payload QR
  DateTime get _trueNowUtc => DateTime.now().toUtc().add(_timeOffset);

  // Getter Waktu Sekolah terkalibrasi untuk evaluasi aturan jam (Independen dari zona waktu HP)
  DateTime get _trueSchoolTime {
    final utc = _trueNowUtc;
    final shifted = utc.add(Duration(hours: _schoolGmtOffset));
    return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute, shifted.second);
  }

  @override
  void onInit() {
    super.onInit();
    _initializeSystem();
  }

  @override
  void onClose() {
    _recordSubscription?.cancel();
    _countdownTimer?.cancel();
    super.onClose();
  }

  // --- MENGAMBIL LIST BERDASARKAN MODE (MASUK/PULANG) ---
  List<AttendanceRecordModel> get filteredScans {
    final list = isCheckOutMode.value ? recentCheckOutScans : recentCheckInScans;
    if (searchQuery.value.isEmpty) {
      return list.take(20).toList();
    }
    return list.where((record) => record.studentName.toLowerCase().contains(searchQuery.value.toLowerCase())).toList();
  }

  Future<void> _initializeSystem() async {
    isSyncingTime.value = true;

    // Ambil waktu dari fungsi Firebase dalam format UTC murni
    DateTime? internetTimeUtc = await AppService.getInternetTime(returnUtc: true);
    if (internetTimeUtc != null) {
      // Bandingkan UTC internet dengan UTC HP
      _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
    }

    await Future.wait([
      _loadAttendanceRules(),
      _loadActiveStudentsToCache(),
    ]);

    isSyncingTime.value = false;
    _generateQrData();
    _startCountdownTimer();
    _listenToRealtimeScans();
  }

  Future<void> _loadAttendanceRules() async {
    try {
      if (sessionId != null) {
        final doc = await dbRefs.customAttendancesRef.doc(sessionId).get();
        if (doc.exists) eventRules = CustomAttendanceSessionModel.fromFirestore(doc);
      } else {
        final ruleDoc = await dbRefs.attendanceRuleRef.get();
        if (ruleDoc.exists) dailyRules = InstitutionAttendanceModel.fromFirestore(ruleDoc);

        // Gunakan _trueSchoolTime untuk mengecek berdasarkan kalender waktu sekolah
        final today = _trueSchoolTime;
        final startOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day));
        final endOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day, 23, 59, 59));

        final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();
        if (specialSnap.docs.isNotEmpty) todaySpecialCase = AttendanceSpecialCaseModel.fromFirestore(specialSnap.docs.first);
      }
    } catch (e) {
      debugPrint("Error loading rules: $e");
    }
  }

  Future<void> _loadActiveStudentsToCache() async {
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      QuerySnapshot admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();

      for (var doc in admissionSnap.docs) {
        StudentAdmissionModel admission = StudentAdmissionModel.fromFirestore(doc);
        if ((admission.userId ?? '').isNotEmpty) {
          studentCache[admission.userId!] = {
            'id': admission.userId!,
            'name': admission.name ?? 'Unknown Student',
            'class_name': admission.className ?? '-',
          };
        }
      }
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  void toggleMode(bool isCheckOut) {
    isCheckOutMode.value = isCheckOut;
    _generateQrData();
    _startCountdownTimer();
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    countdown.value = 10;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (countdown.value > 1) {
        countdown.value--;
      } else {
        _generateQrData();
        countdown.value = 10; // Reset ke 10 detik
      }
    });
  }

  DateTime _parseTime(String timeStr) {
    final parts = timeStr.split(':');
    // Selalu gunakan _trueSchoolTime untuk mencocokkan jadwal absensi (misal: "07:00")
    final now = _trueSchoolTime;
    return DateTime(now.year, now.month, now.day, int.parse(parts[0]), int.parse(parts[1]));
  }

  String? _evaluateGlobalKioskStatus(DateTime now, bool isOut) {
    if (sessionId != null) {
      if (eventRules == null) return "Memuat aturan acara...";
      if (eventRules!.isClosed) return "Sesi acara telah ditutup secara manual.";

      final start = _parseTime(eventRules!.startTime);
      final end = _parseTime(eventRules!.endTime);

      if (!isOut) {
        int earlyTol = eventRules!.checkInEarlyTolerance ?? 60;
        int lateTol = eventRules!.checkInLateTolerance ?? 15;
        if (now.isBefore(start.subtract(Duration(minutes: earlyTol)))) return "Sesi absen masuk belum dibuka.";
        if (now.isAfter(start.add(Duration(minutes: lateTol)))) return "Batas waktu absensi masuk telah berakhir.";
      } else {
        int earlyTol = eventRules!.checkOutEarlyTolerance ?? 30;
        int lateTol = eventRules!.checkOutLateTolerance ?? 60;
        if (now.isBefore(end.subtract(Duration(minutes: earlyTol)))) return "Sesi absen pulang belum dibuka.";
        if (now.isAfter(end.add(Duration(minutes: lateTol)))) return "Batas waktu absensi pulang telah berakhir.";
      }
      return null;
    }

    if (dailyRules == null) return "Memuat aturan harian...";

    bool isHoliday = todaySpecialCase != null && todaySpecialCase!.isHoliday && !todaySpecialCase!.allowDailyAttendance;
    if (isHoliday) return "Hari ini libur. Kiosk Absensi dikunci.";

    final rule = dailyRules!.studentRule.getRuleForDate(now);
    if ((rule == null || !rule.isActive) && todaySpecialCase == null) {
      if (!dailyRules!.studentRule.allowWeekendOverride) return "Jadwal absensi tutup (Akhir pekan).";
    }

    DateTime startTime = _parseTime(rule?.startTime ?? '07:00');
    DateTime endTime = _parseTime(rule?.endTime ?? '15:00');

    if (todaySpecialCase?.startAt != null) startTime = todaySpecialCase!.startAt!.toDate();
    if (todaySpecialCase?.endAt != null) endTime = todaySpecialCase!.endAt!.toDate();

    if (!isOut) {
      int earlyTol = todaySpecialCase?.checkInEarlyTolerance ?? dailyRules!.studentRule.checkInEarlyTolerance;
      int lateTol = todaySpecialCase?.checkInLateTolerance ?? dailyRules!.studentRule.checkInLateTolerance;

      if (now.isBefore(startTime.subtract(Duration(minutes: earlyTol)))) return "Sesi absen masuk belum dibuka.";
      if (now.isAfter(startTime.add(Duration(minutes: lateTol)))) return "Batas waktu absensi masuk telah berakhir.";
    } else {
      int earlyTol = todaySpecialCase?.checkOutEarlyTolerance ?? dailyRules!.studentRule.checkOutEarlyTolerance;
      int lateTol = todaySpecialCase?.checkOutLateTolerance ?? dailyRules!.studentRule.checkOutLateTolerance;

      if (now.isBefore(endTime.subtract(Duration(minutes: earlyTol)))) return "Sesi absen pulang belum dibuka.";
      if (now.isAfter(endTime.add(Duration(minutes: lateTol)))) return "Batas waktu absensi pulang telah berakhir.";
    }
    return null;
  }

  void _generateQrData() {
    if (isSyncingTime.value) return;

    // 1. Evaluasi aturan buka/tutup absensi pakai WAKTU SEKOLAH
    final statusMsg = _evaluateGlobalKioskStatus(_trueSchoolTime, isCheckOutMode.value);

    if (statusMsg != null) {
      kioskStatusMessage.value = statusMsg;
      qrDataString.value = '';
      return;
    }

    kioskStatusMessage.value = '';
    final schoolId = dbRefs.schoolId.value ?? 'default';
    final session = sessionId ?? 'daily';
    final mode = isCheckOutMode.value ? 'checkout' : 'checkin';

    // 2. Buat Payload QR menggunakan WAKTU UTC EPOCH murni
    final qrTimestamp = _trueNowUtc.millisecondsSinceEpoch.toString();

    // Format QR Baru (Lebih ringkas, hanya 4 bagian, tidak bergantung format tanggal/jam text)
    final plainText = '$schoolId|$session|$mode|$qrTimestamp';

    try {
      final key = enc.Key.fromUtf8(encryptionKey);
      final iv = enc.IV.fromUtf8(encryptionKey.substring(0, 16));
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
      final encrypted = encrypter.encrypt(plainText, iv: iv);
      qrDataString.value = encrypted.base64;
    } catch (e) {
      debugPrint("Gagal mengenkripsi QR Data: $e");
      qrDataString.value = 'ERROR_ENCRYPTION';
    }
  }

  void _listenToRealtimeScans() {
    // Gunakan _trueSchoolTime untuk memastikan penarikan data sesuai hari sekolah yang berjalan
    final dateStr = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);

    CollectionReference recordsRef;
    if (sessionId != null) {
      recordsRef = dbRefs.customAttendanceRecordsRef(sessionId: sessionId!);
    } else {
      recordsRef = dbRefs.dailyAttendanceRecordsRef(dateId: dateStr);
    }

    _recordSubscription = recordsRef.snapshots().listen((snapshot) {
      List<AttendanceRecordModel> checkIns = [];
      List<AttendanceRecordModel> checkOuts = [];

      for (var doc in snapshot.docs) {
        final record = AttendanceRecordModel.fromFirestore(doc);
        if (record.checkInTime != null) checkIns.add(record);
        if (record.checkOutTime != null) checkOuts.add(record);
      }

      checkIns.sort((a, b) => b.checkInTime!.compareTo(a.checkInTime!));
      checkOuts.sort((a, b) => b.checkOutTime!.compareTo(a.checkOutTime!));

      recentCheckInScans.assignAll(checkIns);
      recentCheckOutScans.assignAll(checkOuts);

      if (!_isFirstLoad && !isSyncingTime.value) {
        _generateQrData();
        _startCountdownTimer();
      }
      _isFirstLoad = false;
    });
  }
}
