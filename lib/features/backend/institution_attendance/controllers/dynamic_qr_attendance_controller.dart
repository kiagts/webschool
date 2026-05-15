import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

// Import AppService untuk mendapatkan waktu internet
import 'package:skulhub/utils/services/app_service.dart';

class DynamicQrAttendanceController extends GetxController {
  final String? sessionId; // null = Harian (termasuk Special Cases), String = Custom Event
  final String? sessionTitle;

  DynamicQrAttendanceController({this.sessionId, this.sessionTitle});

  final dbRefs = Get.find<FirestoreReferences>();

  // --- STATE ---
  final isCheckOutMode = false.obs;
  final qrDataString = ''.obs;
  final countdown = 10.obs;

  final recentScans = RxList<AttendanceRecordModel>([]);

  StreamSubscription<QuerySnapshot>? _recordSubscription;
  Timer? _countdownTimer;
  bool _isFirstLoad = true;

  // --- VARIABEL SINKRONISASI WAKTU ---
  Duration _timeOffset = Duration.zero;
  final isSyncingTime = true.obs;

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

  // --- INISIALISASI (SINKRONISASI JAM) ---
  Future<void> _initializeSystem() async {
    isSyncingTime.value = true;

    // 1. Dapatkan jam asli dari Internet
    DateTime? internetTime = await AppService.getInternetTime();

    if (internetTime != null) {
      // 2. Hitung selisih jam internet dengan jam lokal device Kiosk
      _timeOffset = internetTime.difference(DateTime.now());
    }

    isSyncingTime.value = false;

    // 3. Mulai jalankan mesin QR
    _generateQrData();
    _startCountdownTimer();
    _listenToRealtimeScans();
  }

  // Fungsi untuk mendapatkan "Waktu Nyata" saat ini tanpa hit API berulang kali
  DateTime get _trueNow {
    return DateTime.now().add(_timeOffset);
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
        countdown.value = 10;
      }
    });
  }

  // --- MEMBUAT PAYLOAD QR CODE (AES-256 ENCRYPTED) DENGAN TRUE TIME ---
  void _generateQrData() {
    // Jika masih sinkronisasi waktu, jangan buat QR dulu
    if (isSyncingTime.value) return;

    final schoolId = dbRefs.schoolId.value ?? 'default';

    // MENGGUNAKAN TRUE NOW (Waktu Internet yang sudah dikalkulasi)
    final now = _trueNow;

    final dateStr = DateFormat('dd-MM-yyyy').format(now);
    final timeStr = DateFormat('HH:mm:ss').format(now);
    final session = sessionId ?? 'daily';
    final mode = isCheckOutMode.value ? 'checkout' : 'checkin';

    final plainText = '$schoolId|$dateStr|$session|$mode|$timeStr';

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

  // --- MENDENGARKAN SCAN REAL-TIME DARI HP SISWA ---
  void _listenToRealtimeScans() {
    // Kita gunakan waktu lokal tablet untuk mencari dokumen hari ini (tidak masalah karena nama dokumen hanya tanggal)
    final dateStr = DateFormat('dd-MM-yyyy').format(DateTime.now());

    CollectionReference recordsRef;
    if (sessionId != null) {
      // Ini Custom Event
      recordsRef = dbRefs.customAttendanceRecordsRef(sessionId: sessionId!);
    } else {
      // Ini Daily Attendance (Termasuk Special Cases)
      recordsRef = dbRefs.dailyAttendanceRecordsRef(dateId: dateStr);
    }

    _recordSubscription = recordsRef.snapshots().listen((snapshot) {
      List<AttendanceRecordModel> currentRecords = [];

      for (var doc in snapshot.docs) {
        currentRecords.add(AttendanceRecordModel.fromFirestore(doc));
      }

      currentRecords.sort((a, b) {
        Timestamp? timeA = isCheckOutMode.value ? (a.checkOutTime ?? a.checkInTime) : a.checkInTime;
        Timestamp? timeB = isCheckOutMode.value ? (b.checkOutTime ?? b.checkInTime) : b.checkInTime;

        if (timeA == null && timeB == null) return 0;
        if (timeA == null) return 1;
        if (timeB == null) return -1;

        return timeB.compareTo(timeA);
      });

      recentScans.assignAll(currentRecords.take(20).toList());

      if (!_isFirstLoad && !isSyncingTime.value) {
        _generateQrData();
        _startCountdownTimer();
      }
      _isFirstLoad = false;
    });
  }

  String getGreetingMessage(AttendanceRecordModel record) {
    final firstName = record.studentName.split(' ').first;

    if (isCheckOutMode.value) {
      if (record.checkOutTime != null) {
        return "Terima kasih $firstName, absen pulang sukses!";
      }
      return "Menunggu absen pulang $firstName...";
    } else {
      if (record.status == 'present') {
        return "Halo $firstName! Anda absen tepat waktu.";
      } else if (record.status == 'late') {
        return "Maaf $firstName, Anda terlambat hari ini.";
      } else {
        return "Kehadiran $firstName tercatat.";
      }
    }
  }
}
