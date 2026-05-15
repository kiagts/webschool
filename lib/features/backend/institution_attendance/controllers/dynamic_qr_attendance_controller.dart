import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:encrypt/encrypt.dart' as enc; // Import package encrypt
import 'package:skulhub/constans/app_constants.dart'; // Untuk mendapatkan encryptionKey
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class DynamicQrAttendanceController extends GetxController {
  final String? sessionId;
  final String? sessionTitle;

  DynamicQrAttendanceController({this.sessionId, this.sessionTitle});

  final dbRefs = Get.find<FirestoreReferences>();

  // --- STATE ---
  final isCheckOutMode = false.obs;
  final qrDataString = ''.obs;
  final countdown = 10.obs; // Timer 10 Detik

  // List riwayat scan terbaru (Real-time)
  final recentScans = RxList<AttendanceRecordModel>([]);

  StreamSubscription<QuerySnapshot>? _recordSubscription;
  Timer? _countdownTimer;
  bool _isFirstLoad = true;

  @override
  void onInit() {
    super.onInit();
    _generateQrData();
    _startCountdownTimer();
    _listenToRealtimeScans();
  }

  @override
  void onClose() {
    _recordSubscription?.cancel();
    _countdownTimer?.cancel();
    super.onClose();
  }

  void toggleMode(bool isCheckOut) {
    isCheckOutMode.value = isCheckOut;
    _generateQrData();
    _startCountdownTimer(); // Reset timer saat ganti mode
  }

  // --- LOGIKA COUNTDOWN TIMER 10 DETIK ---
  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    countdown.value = 10;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (countdown.value > 1) {
        countdown.value--;
      } else {
        // Generate ulang QR setiap 10 detik lalu reset timer
        _generateQrData();
        countdown.value = 10;
      }
    });
  }

  // --- MEMBUAT PAYLOAD QR CODE (AES-256 ENCRYPTED) ---
  void _generateQrData() {
    final schoolId = dbRefs.schoolId.value ?? 'default';
    final now = DateTime.now();
    final dateStr = DateFormat('dd-MM-yyyy').format(now);
    final timeStr = DateFormat('HH:mm:ss').format(now);
    final session = sessionId ?? 'daily';
    final mode = isCheckOutMode.value ? 'checkout' : 'checkin';

    // 1. Plain Text Asli
    final plainText = '$schoolId|$dateStr|$session|$mode|$timeStr';

    // 2. Proses Enkripsi
    try {
      // Key harus 32 karakter (Dari app_constants.dart)
      final key = enc.Key.fromUtf8(encryptionKey);

      // IV menggunakan 16 karakter pertama dari encryptionKey
      final iv = enc.IV.fromUtf8(encryptionKey.substring(0, 16));

      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
      final encrypted = encrypter.encrypt(plainText, iv: iv);

      // 3. Masukkan hasil enkripsi Base64 ke dalam QR
      qrDataString.value = encrypted.base64;
    } catch (e) {
      debugPrint("Gagal mengenkripsi QR Data: $e");
      qrDataString.value = 'ERROR_ENCRYPTION';
    }
  }

  // --- MENDENGARKAN SCAN REAL-TIME DARI HP SISWA ---
  void _listenToRealtimeScans() {
    final dateStr = DateFormat('dd-MM-yyyy').format(DateTime.now());

    CollectionReference recordsRef;
    if (sessionId != null) {
      recordsRef = dbRefs.customAttendanceRecordsRef(sessionId: sessionId!);
    } else {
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

        return timeB.compareTo(timeA); // Descending (Terbaru di atas)
      });

      recentScans.assignAll(currentRecords.take(20).toList());

      // Jika ada absen yang berhasil masuk, langsung refresh QR dan Reset Timer
      // Ini mencegah payload bekas dipakai oleh siswa berikutnya!
      if (!_isFirstLoad) {
        _generateQrData();
        _startCountdownTimer();
      }
      _isFirstLoad = false;
    });
  }

  // --- HELPER UNTUK PESAN SAPAAN ---
  String getGreetingMessage(AttendanceRecordModel record) {
    // Ambil nama panggilan (kata pertama)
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
