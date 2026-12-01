import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:kiosk_mode/kiosk_mode.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_officer_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class DynamicQrAttendanceController extends GetxController {
  /// Nullable parameter untuk Event / Kegiatan (null = Daily Attendance)
  final String? eventId;
  final String? eventTitle;

  /// Nullable parameter untuk Status Kehadiran ('present', 'late', 'early', atau null = Otomatis Sesuai Jam)
  final String? initialForcedStatus;

  DynamicQrAttendanceController({
    this.eventId,
    this.eventTitle,
    this.initialForcedStatus,
  });

  final dbRefs = Get.find<FirestoreReferences>();

  // --- STATE ---
  final qrDataString = ''.obs;
  final countdown = 10.obs;
  final isAppPinned = false.obs;

  // Hak akses override status:
  // - Untuk Absensi Harian: Admin, Principal, atau Officer dengan canRecapAttendance == true
  // - Untuk Event/Kegiatan: Admin, Principal, atau Guru Pembimbing yang ditugaskan pada Event tersebut
  final canOverrideStatus = false.obs;

  // Nullable parameter status yang sedang aktif ('present', 'late', 'early', atau null)
  final RxnString selectedForcedStatus = RxnString(null);

  /// Mode Kompatibilitas Aplikasi Lama (2 parameter '$schoolId|$qrTimestamp'):
  /// - Default `true` pada Absensi Harian normal (tanpa status override & tanpa eventId).
  /// - Default `false` jika sedang membuka QR untuk Event (`activeEventId != null`) atau
  ///   sedang menyetel status khusus (`selectedForcedStatus != null`).
  final RxBool legacyCompatibleMode = true.obs;

  String? get activeEventId => (eventId != null && eventId!.trim().isNotEmpty) ? eventId!.trim() : null;

  String get displaySessionTitle => activeEventId != null ? (eventTitle ?? AppHelper.translate("additional_event")) : AppHelper.translate("daily_attendance_label");

  Timer? _countdownTimer;

  @override
  void onInit() {
    super.onInit();
    selectedForcedStatus.value = (initialForcedStatus != null && initialForcedStatus!.trim().isNotEmpty) ? initialForcedStatus!.trim() : null;

    legacyCompatibleMode.value = (activeEventId == null && selectedForcedStatus.value == null);

    _checkCurrentKioskStatus();
    _checkOfficerRecapPermission();
    _generateQrData();
    _startCountdownTimer();
  }

  @override
  void onClose() {
    _countdownTimer?.cancel();
    _disableKioskMode();
    super.onClose();
  }

  /// Mengecek hak akses ubah status QR:
  /// - Jika `activeEventId != null` (Kegiatan/Ekskul/Musholla): mengecek `event.canUserOverrideOrRecap`
  ///   dari dokumen kegiatan (terpisah dari petugas absen harian).
  /// - Jika `activeEventId == null` (Absensi Harian): mengecek `attendanceOfficerRef`.
  Future<void> _checkOfficerRecapPermission() async {
    try {
      if (!Get.isRegistered<UserController>()) return;
      final currentUser = Get.find<UserController>().userData.value;
      if (currentUser == null || currentUser.id == null) return;

      final role = (currentUser.role ?? '').toLowerCase();
      if (role == 'admin' || role == 'principal') {
        canOverrideStatus.value = true;
        return;
      }

      if (activeEventId != null) {
        final evDoc = await dbRefs.customAttendancesRef.doc(activeEventId).get();
        if (evDoc.exists) {
          final ev = CustomAttendanceSessionModel.fromFirestore(evDoc);
          canOverrideStatus.value = ev.canUserOverrideOrRecap(
            currentUser.id,
            role,
          );
        }
        return;
      }

      if (role == 'teacher' || role == 'staff') {
        final officerDoc = await dbRefs.attendanceOfficerRef.doc(currentUser.id).get();
        if (officerDoc.exists) {
          final officer = AttendanceOfficerModel.fromFirestore(officerDoc);
          canOverrideStatus.value = officer.canRecapAttendance;
        }
      }
    } catch (e) {
      debugPrint("Gagal memeriksa hak akses petugas di Dynamic QR: $e");
    }
  }

  void setForcedStatus(String? statusVal) {
    if (!canOverrideStatus.value) return;
    selectedForcedStatus.value = statusVal;
    if (statusVal != null) {
      legacyCompatibleMode.value = false;
    } else if (activeEventId == null) {
      legacyCompatibleMode.value = true;
    }
    _generateQrData();
    _startCountdownTimer();
  }

  void toggleLegacyCompatibleMode(bool val) {
    legacyCompatibleMode.value = val;
    if (val) {
      selectedForcedStatus.value = null;
    }
    _generateQrData();
    _startCountdownTimer();
  }

  Future<void> _checkCurrentKioskStatus() async {
    try {
      final mode = await getKioskMode();
      isAppPinned.value = mode == KioskMode.enabled;
    } catch (_) {
      isAppPinned.value = false;
    }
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

    final String? statusParam = selectedForcedStatus.value;
    final String? eventParam = activeEventId;

    String plainText;
    if (legacyCompatibleMode.value && statusParam == null) {
      plainText = '$schoolId|$qrTimestamp';
    } else if (statusParam != null && eventParam == null) {
      plainText = '$schoolId|$qrTimestamp|$statusParam';
    } else {
      plainText = '$schoolId|$qrTimestamp|${statusParam ?? ""}|${eventParam ?? ""}';
    }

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
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      final bool isStarted = await startKioskMode();
      if (isStarted) {
        isAppPinned.value = true;
      } else {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
    } catch (e) {
      debugPrint("Gagal mengaktifkan kiosk mode: $e");
    }
  }

  Future<void> _disableKioskMode() async {
    try {
      await stopKioskMode();
    } catch (e) {
      debugPrint("Gagal mematikan kiosk mode: $e");
    }
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {}
    isAppPinned.value = false;
  }
}
