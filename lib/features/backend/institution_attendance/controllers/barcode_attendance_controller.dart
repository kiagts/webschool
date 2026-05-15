import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/app_service.dart'; // Import AppService
import 'package:skulhub/utils/ui/app_snackbar.dart';

class BarcodeAttendanceController extends GetxController {
  final BuildContext context;
  final String? eventId;

  BarcodeAttendanceController({required this.context, this.eventId});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  // --- STATE UI ---
  final isInitializingData = true.obs;
  final isCameraMode = true.obs;
  final isSyncing = false.obs;
  final pendingSyncCount = 0.obs;

  final externalScannerController = TextEditingController();
  final externalScannerFocus = FocusNode();
  final recentScans = RxList<AttendanceRecordModel>([]);

  // --- CACHE MEMORY ---
  final Map<String, Map<String, String>> studentCache = {};
  Map<String, Map<String, dynamic>> unsyncedQueue = {};

  // --- ATTENDANCE RULES CACHE ---
  InstitutionAttendanceModel? dailyRules;
  AttendanceSpecialCaseModel? todaySpecialCase;
  CustomAttendanceSessionModel? eventRules;

  Timer? _syncTimer;
  String _lastScannedCode = '';
  DateTime? _lastScannedTime;
  late final String _queueStorageKey;

  // --- VARIABEL SINKRONISASI WAKTU INTERNET ---
  Duration _timeOffset = Duration.zero;

  @override
  void onInit() {
    super.onInit();
    _queueStorageKey = 'unsynced_attendance_${eventId ?? 'daily'}';
    _initializeSystem();

    ever(isCameraMode, (isCamera) {
      if (!isCamera && !isInitializingData.value) {
        Future.delayed(const Duration(milliseconds: 200), () => externalScannerFocus.requestFocus());
      } else {
        externalScannerFocus.unfocus();
      }
    });
  }

  @override
  void onClose() {
    _syncTimer?.cancel();
    externalScannerController.dispose();
    externalScannerFocus.dispose();
    super.onClose();
  }

  // Waktu Nyata Anti-Cheat
  DateTime get _trueNow => DateTime.now().add(_timeOffset);

  Future<void> _initializeSystem() async {
    isInitializingData.value = true;

    // Sinkronisasi Waktu Internet di Awal
    await _syncInternetTime();

    await Future.wait([
      _loadUnsyncedQueue(),
      _loadActiveStudentsToCache(),
      _loadAttendanceRules(),
    ]);

    isInitializingData.value = false;
    if (!isCameraMode.value) externalScannerFocus.requestFocus();

    _syncTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (unsyncedQueue.isNotEmpty && !isSyncing.value) syncPendingData();
    });
  }

  Future<void> _syncInternetTime() async {
    DateTime? internetTime = await AppService.getInternetTime();
    if (internetTime != null) {
      _timeOffset = internetTime.difference(DateTime.now());
    }
  }

  void toggleMode(bool isCamera) => isCameraMode.value = isCamera;

  // =========================================================================
  // 1. MEMUAT ATURAN ABSENSI (RULES)
  // =========================================================================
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

        final today = _trueNow;
        final startOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day));
        final endOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day, 23, 59, 59));

        final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();

        if (specialSnap.docs.isNotEmpty) {
          todaySpecialCase = AttendanceSpecialCaseModel.fromFirestore(specialSnap.docs.first);
        }
      }
    } catch (e) {
      debugPrint("Error loading rules: $e");
    }
  }

  // =========================================================================
  // 2. LOGIKA EVALUASI WAKTU (DENGAN SPECIAL CASE OVERRIDE)
  // =========================================================================
  DateTime _parseTime(String timeStr) {
    final parts = timeStr.split(':');
    final now = _trueNow;
    return DateTime(now.year, now.month, now.day, int.parse(parts[0]), int.parse(parts[1]));
  }

  String _evaluateAttendanceStatus(DateTime scanTime) {
    // A. EVALUASI MODE EVENT CUSTOM
    if (eventId != null && eventRules != null) {
      if (eventRules!.isClosed) return 'closed';

      final start = _parseTime(eventRules!.startTime);
      final end = _parseTime(eventRules!.endTime);

      if (scanTime.isBefore(start.subtract(const Duration(minutes: 30)))) return 'too_early';
      if (scanTime.isAfter(end)) return 'closed';
      if (scanTime.isAfter(start)) return 'late';
      return 'present';
    }

    // B. EVALUASI MODE HARIAN
    if (dailyRules == null) return 'present';

    // 1. Cek Special Case (Libur)
    if (todaySpecialCase != null) {
      if (todaySpecialCase!.isHoliday && !todaySpecialCase!.allowDailyAttendance) {
        return 'holiday';
      }
    }

    // 2. Ambil Aturan Jadwal Harian
    final rule = dailyRules!.studentRule.getRuleForDate(scanTime);

    // Cek Libur Akhir Pekan (Kecuali di-override Special Case)
    if ((rule == null || !rule.isActive) && todaySpecialCase == null) {
      if (!dailyRules!.studentRule.allowWeekendOverride) return 'weekend';
    }

    // 3. Tentukan Jam Masuk (Gunakan Override jika ada)
    DateTime startTime = _parseTime(rule?.startTime ?? '07:00');

    if (todaySpecialCase != null && todaySpecialCase!.startAt != null) {
      startTime = todaySpecialCase!.startAt!.toDate();
    }

    final earlyTol = Duration(minutes: dailyRules!.studentRule.checkInEarlyTolerance);
    final lateTol = Duration(minutes: dailyRules!.studentRule.checkInLateTolerance);

    // 4. Kalkulasi Status
    if (scanTime.isBefore(startTime.subtract(earlyTol))) {
      return 'too_early';
    } else if (scanTime.isAfter(startTime.add(lateTol))) {
      return 'late';
    } else {
      return 'present';
    }
  }

  // =========================================================================
  // 3. PROSES SCAN BARCODE
  // =========================================================================
  Future<void> processBarcode(String code) async {
    final cleanedCode = code.trim();
    if (cleanedCode.isEmpty) return;

    final now = _trueNow; // Gunakan waktu internet yang sudah divalidasi
    if (_lastScannedCode == cleanedCode && _lastScannedTime != null) {
      if (now.difference(_lastScannedTime!).inSeconds < 3) return;
    }

    _lastScannedCode = cleanedCode;
    _lastScannedTime = now;

    if (!isCameraMode.value) {
      externalScannerController.clear();
      externalScannerFocus.requestFocus();
    }

    // 1. Cek Siswa di Cache Memory
    final studentData = studentCache[cleanedCode];
    if (studentData == null) {
      if (context.mounted) AppSnackbar.error(context, "Siswa tidak terdaftar/aktif!");
      _addFailedRecordToUI(cleanedCode, "Tidak Ditemukan");
      return;
    }

    // 2. Evaluasi Waktu Absen
    final status = _evaluateAttendanceStatus(now);

    // 3. Tangani penolakan scan
    if (status == 'too_early') {
      if (context.mounted) AppSnackbar.warning(context, "Mesin absen belum dibuka.");
      _addFailedRecordToUI(cleanedCode, "Terlalu Cepat (Ditolak)");
      return;
    }
    if (status == 'holiday' || status == 'weekend') {
      if (context.mounted) AppSnackbar.warning(context, "Hari ini libur, absensi ditutup.");
      _addFailedRecordToUI(cleanedCode, "Hari Libur (Ditolak)");
      return;
    }
    if (status == 'closed') {
      if (context.mounted) AppSnackbar.error(context, "Sesi absensi telah ditutup.");
      _addFailedRecordToUI(cleanedCode, "Sesi Ditutup");
      return;
    }

    // 4. Proses Rekam Sukses (Hadir / Terlambat)
    final newRecord = AttendanceRecordModel(
      id: studentData['id']!,
      studentName: studentData['name']!,
      barcode: cleanedCode,
      checkInTime: Timestamp.fromDate(now), // Pastikan menyimpan Jam Asli Internet
      status: status,
      scannedBy: 'Station Scanner',
    );

    recentScans.insert(0, newRecord);
    if (recentScans.length > 20) recentScans.removeLast();

    _addRecordToLocalQueue(newRecord);
  }

  // =========================================================================
  // FUNGSI LAINNYA (QUEUE, CACHE, FIRESTORE SYNC)
  // =========================================================================

  void _addRecordToLocalQueue(AttendanceRecordModel record) {
    Map<String, dynamic> recordJson = record.toFirestore(exceptNull: true);
    if (record.checkInTime != null) {
      recordJson['check_in_time'] = record.checkInTime!.toDate().toIso8601String();
    }
    Map<String, dynamic> queuePayload = {
      'record_data': recordJson,
      'target_date': DateFormat('dd-MM-yyyy').format(_trueNow),
      'saved_at_ms': _trueNow.millisecondsSinceEpoch,
    };
    unsyncedQueue[record.id] = queuePayload;
    _saveQueueToLocal();
    update();
  }

  Future<void> syncPendingData({bool showNotification = false}) async {
    if (unsyncedQueue.isEmpty) return;
    isSyncing.value = true;
    try {
      WriteBatch batch = FirebaseFirestore.instance.batch();
      List<String> successfullySyncedIds = [];
      int count = 0;
      final entries = unsyncedQueue.entries.toList();

      for (var entry in entries) {
        if (count >= 490) break;
        final studentId = entry.key;
        final payload = entry.value;
        final recordData = Map<String, dynamic>.from(payload['record_data']);
        final targetDate = payload['target_date'] as String;

        if (recordData.containsKey('check_in_time') && recordData['check_in_time'] is String) {
          recordData['check_in_time'] = Timestamp.fromDate(DateTime.parse(recordData['check_in_time']));
        }

        CollectionReference recordsRef = eventId != null ? dbRefs.customAttendanceRecordsRef(sessionId: eventId!) : dbRefs.dailyAttendanceRecordsRef(dateId: targetDate);

        batch.set(recordsRef.doc(studentId), recordData, SetOptions(merge: true));
        successfullySyncedIds.add(studentId);
        count++;
      }

      await batch.commit();
      for (String id in successfullySyncedIds) unsyncedQueue.remove(id);
      await _saveQueueToLocal();
      update();
      if (showNotification && context.mounted && successfullySyncedIds.isNotEmpty) {
        AppSnackbar.success(context, "${successfullySyncedIds.length} data disinkronisasi.");
      }
    } catch (e) {
      if (showNotification && context.mounted) AppSnackbar.error(context, "Gagal sinkron. Periksa jaringan.");
    } finally {
      isSyncing.value = false;
    }
  }

  void _addFailedRecordToUI(String code, String errorMessage) {
    recentScans.insert(
      0,
      AttendanceRecordModel(
        id: 'UNKNOWN',
        studentName: errorMessage,
        barcode: code,
        checkInTime: Timestamp.now(),
        status: 'absent',
      ),
    );
    if (recentScans.length > 20) recentScans.removeLast();
  }

  Future<void> _loadUnsyncedQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? queueJson = prefs.getString(_queueStorageKey);
      if (queueJson != null) {
        final decoded = jsonDecode(queueJson) as Map<String, dynamic>;
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        bool hasExpiredData = false;

        decoded.forEach((key, value) {
          final payload = Map<String, dynamic>.from(value);
          if (nowMs - (payload['saved_at_ms'] ?? nowMs) > (3 * 24 * 60 * 60 * 1000)) {
            hasExpiredData = true;
          } else {
            unsyncedQueue[key] = payload;
          }
        });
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

  Future<void> _loadActiveStudentsToCache() async {
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      // FILTER SISWA AKTIF SAJA
      QuerySnapshot admissionSnap = await dbRefs.studentAdmissionRef
          .where('running_year', isEqualTo: runningYear)
          .where('admission_status', isEqualTo: 'active') // <-- UPDATE INI
          .get();

      for (var doc in admissionSnap.docs) {
        StudentAdmissionModel admission = StudentAdmissionModel.fromFirestore(doc);
        if ((admission.userId ?? '').isNotEmpty) {
          studentCache[admission.userId!] = {'id': admission.userId!, 'name': admission.name ?? 'Unknown Student'};
        }
      }
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  Future<void> removeFromQueue(String studentId) async {
    unsyncedQueue.remove(studentId);
    await _saveQueueToLocal();
    update();
  }

  Future<void> clearAllQueue() async {
    unsyncedQueue.clear();
    await _saveQueueToLocal();
    update();
  }
}
