import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:kiosk_mode/kiosk_mode.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class DynamicQrAttendanceController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();

  // --- STATE ---
  final qrDataString = ''.obs;
  final countdown = 10.obs;
  final isAppPinned = false.obs;

  Timer? _countdownTimer;

  @override
  void onInit() {
    super.onInit();
    _checkCurrentKioskStatus();
    _generateQrData();
    _startCountdownTimer();
  }

  @override
  void onClose() {
    _countdownTimer?.cancel();
    // Pastikan mematikan Kiosk Mode dan mengembalikan UI Bar saat controller dihancurkan
    _disableKioskMode();
    super.onClose();
  }

  Future<void> _checkCurrentKioskStatus() async {
    // Sinkronisasi state awal dengan status bawaan perangkat
    final mode = await getKioskMode();
    isAppPinned.value = mode == KioskMode.enabled;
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

  void _generateQrData() {
    final schoolId = dbRefs.schoolId.value ?? 'default';
    final qrTimestamp = DateTime.now().toUtc().millisecondsSinceEpoch.toString();
    final plainText = '$schoolId|$qrTimestamp';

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

  Future<void> toggleAppPinning() async {
    if (isAppPinned.value) {
      await _disableKioskMode();
    } else {
      await _enableKioskMode();
    }
  }

  Future<void> _enableKioskMode() async {
    try {
      // Sembunyikan Status Bar dan Navigation Bar (Full Screen)
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

      // Panggil package Kiosk Mode
      final bool isStarted = await startKioskMode();
      if (isStarted) {
        isAppPinned.value = true;
      } else {
        // Jika gagal (misal belum diizinkan di setting OS), kembalikan UI
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
    } catch (e) {
      debugPrint("Gagal mengaktifkan kiosk mode: $e");
    }
  }

  Future<void> _disableKioskMode() async {
    try {
      // Matikan Kiosk Mode
      await stopKioskMode();

      // Kembalikan Status Bar dan Navigation Bar
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      isAppPinned.value = false;
    } catch (e) {
      debugPrint("Gagal mematikan kiosk mode: $e");
    }
  }
}
