import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:audioplayers/audioplayers.dart';

import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class StudentQrScannerController extends GetxController {
  final BuildContext context;
  StudentQrScannerController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final UserController _userController = Get.find<UserController>();

  // Memanggil setting controller untuk mendapatkan GMT Sekolah
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  late String myStudentId;
  late String myStudentName;
  List<String> myStudentClassIds = [];

  final isInitializing = true.obs;
  final isProcessing = false.obs;
  late MobileScannerController cameraController;

  final AudioPlayer _audioPlayer = AudioPlayer();

  // --- TIME MANAGEMENT ---
  Duration _timeOffset = Duration.zero;

  // Ambil offset sekolah dari database (Default: 7 untuk WIB)
  int get _schoolGmtOffset => settingController.schoolSetting.value?.gmtOffset ?? 7;

  // Getter Waktu UTC murni untuk Validasi Anti-Cheat dan Simpan DB
  DateTime get _trueNowUtc => DateTime.now().toUtc().add(_timeOffset);

  // Getter Waktu Sekolah terkalibrasi untuk Evaluasi Aturan Jam (Anti Manipulasi HP Siswa)
  DateTime get _trueSchoolTime {
    final utc = _trueNowUtc;
    final shifted = utc.add(Duration(hours: _schoolGmtOffset));
    return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute, shifted.second);
  }

  @override
  void onInit() {
    super.onInit();
    _audioPlayer.setReleaseMode(ReleaseMode.stop);

    cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );
    _initStudentData();
    _syncTimeOffset();
  }

  @override
  void onClose() {
    cameraController.dispose();
    _audioPlayer.dispose();
    super.onClose();
  }

  Future<bool> _syncTimeOffset() async {
    try {
      final internetTimeUtc = await AppService.getInternetTime(returnUtc: true);
      if (internetTimeUtc != null) {
        _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
        return true; // Berhasil sync
      }
      return false; // Gagal sync
    } catch (e) {
      debugPrint("Gagal sync waktu internet");
      return false; // Gagal sync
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

  Future<void> _initStudentData() async {
    isInitializing.value = true;
    try {
      final user = _userController.userData.value;
      if (user == null || user.id == null) {
        throw Exception("Sesi pengguna tidak valid. Silakan login ulang.");
      }

      myStudentId = user.id!;
      myStudentName = user.name ?? 'Unknown Student';

      final classrooms = await AcademyService.getStudentClassroom(myStudentId);
      myStudentClassIds = classrooms.map((c) => c.id).whereType<String>().toList();
    } catch (e) {
      debugPrint("Gagal memuat profil siswa: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal memuat profil: $e"), backgroundColor: Colors.red),
        );
      }
    } finally {
      isInitializing.value = false;
    }
  }

  // --- FUNGSI UTAMA: PROSES HASIL SCAN ---
  Future<void> processBarcode(String rawQrCode) async {
    if (isProcessing.value || isInitializing.value) return;

    isProcessing.value = true;

    try {
      // === [TAMBAHAN KEAMANAN KELAS BERAT] ===
      // Paksa sinkronisasi ulang persis saat QR terdeteksi.
      // Jika jam di HP baru saja diubah, _timeOffset akan terkalibrasi ulang.
      bool isTimeSynced = await _syncTimeOffset();

      // Jika gagal sync (karena internet dimatikan oleh siswa untuk curang), TOLAK!
      if (!isTimeSynced) {
        throw Exception("Gagal memvalidasi waktu. Pastikan koneksi internet Anda stabil dan tidak mematikan data.");
      }

      // 1. DEKRIPSI PAYLOAD
      final decryptedData = _decryptPayload(rawQrCode);
      if (decryptedData == null) throw Exception("QR Code tidak valid atau bukan milik sekolah ini.");

      final parts = decryptedData.split('|');

      // FORMAT BARU: Hanya 4 bagian (schoolId, session, mode, qrTimestamp)
      if (parts.length != 4) throw Exception("Format QR Code tidak dikenali. Pastikan aplikasi Kiosk sudah diperbarui.");

      final qrSchoolId = parts[0];
      final qrSession = parts[1];
      final qrMode = parts[2];
      final int qrTimestamp = int.tryParse(parts[3]) ?? 0;

      // 2. VALIDASI SCHOOL ID
      if (qrSchoolId != (dbRefs.schoolId.value ?? 'default')) {
        throw Exception("QR Code ini milik institusi lain.");
      }

      // 3. VALIDASI WAKTU ANTI-CHEAT (Menggunakan UTC Epoch murni, aman dari timezone)
      if (qrTimestamp == 0) throw Exception("Format waktu pada QR tidak valid.");

      final qrDateTimeUtc = DateTime.fromMillisecondsSinceEpoch(qrTimestamp, isUtc: true);
      final diffInSeconds = _trueNowUtc.difference(qrDateTimeUtc).inSeconds.abs();

      // Toleransi batas telat scan QR (Misal layarnya baru refresh tiap 10 detik, kita kasih jeda ekstra)
      if (diffInSeconds > 60) {
        throw Exception("QR Code kedaluwarsa. Silakan scan QR yang baru di layar Kiosk.");
      }

      // 4. MENDAPATKAN DATE STRING
      // Gunakan WAKTU SEKOLAH agar dokumen tersimpan pada hari yang benar sesuai lokasi sekolah
      final qrDateString = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);

      // 5. EVALUASI ATURAN ABSENSI & MENDAPATKAN RAW STATUS
      // Gunakan WAKTU SEKOLAH agar jam batas masuk/pulang tidak meleset
      String rawStatus = await _getRawStatusFromRules(_trueSchoolTime, qrSession, qrMode);

      // 6. SIMPAN KE FIRESTORE
      await _saveAttendanceToDatabase(
        session: qrSession,
        dateStr: qrDateString,
        mode: qrMode,
        rawStatus: rawStatus,
        rawPayload: rawQrCode,
        timestamp: _trueNowUtc, // PENTING: Simpan murni sebagai UTC agar konsisten di Firestore
      );

      // 7. BEEP SUKSES & FEEDBACK
      _playBeep(isSuccess: true);

      if (!context.mounted) return;

      String successMessage = "Absensi berhasil dicatat.";
      Color bgColor = Colors.green;

      if (qrMode == 'checkin') {
        if (rawStatus == 'late') {
          successMessage = "Absen Masuk berhasil, tapi Anda Terlambat.";
          bgColor = Colors.orange;
        } else {
          successMessage = "Absen Masuk sukses. Tepat Waktu!";
        }
      } else {
        if (rawStatus == 'early') {
          successMessage = "Absen Pulang sukses (Pulang Cepat).";
          bgColor = Colors.orange;
        } else if (rawStatus == 'late_checkout') {
          successMessage = "Absen Pulang sukses (Terlambat/Lembur).";
          bgColor = Colors.purple;
        } else {
          successMessage = "Absen Pulang sukses. Hati-hati di jalan!";
        }
      }

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            successMessage,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: bgColor,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

      // 8. NAVIGASI KEMBALI
      await Future.delayed(const Duration(milliseconds: 1500));
      if (context.mounted) context.pop();
    } catch (e) {
      _playBeep(isSuccess: false);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', ''), style: const TextStyle(color: Colors.white)),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

      await Future.delayed(const Duration(seconds: 2));
      isProcessing.value = false;
    }
  }

  // --- HELPER UNTUK KONVERSI WAKTU "HH:mm" -> DateTime ---
  DateTime _parseTime(DateTime referenceDate, String timeStr) {
    final parts = timeStr.split(':');
    return DateTime(referenceDate.year, referenceDate.month, referenceDate.day, int.parse(parts[0]), int.parse(parts[1]));
  }

  // --- MENGHITUNG GLOBAL STATUS KESIMPULAN ---
  String _calculateGlobalStatus(String? inStatus, String? outStatus) {
    if (inStatus == null) return 'absent';
    if (outStatus == null) return inStatus;

    if (inStatus == 'late' && outStatus == 'early') return 'late_and_early';
    if (inStatus == 'late') return 'late';
    if (outStatus == 'early') return 'early';
    return 'present';
  }

  // --- EVALUASI ATURAN ABSENSI (ALL-IN-ONE) ---
  Future<String> _getRawStatusFromRules(DateTime trueSchoolTimeNow, String session, String mode) async {
    if (session != 'daily') {
      final eventSnap = await dbRefs.customAttendancesRef.doc(session).get();
      if (!eventSnap.exists) throw Exception("Sesi acara tidak ditemukan.");
      final event = CustomAttendanceSessionModel.fromFirestore(eventSnap);

      if (event.isClosed) throw Exception("Sesi absen acara ini telah ditutup.");

      if (event.targetParticipants == 'selected_groups') {
        final targetIds = event.targetGroupIds ?? [];
        bool isParticipant = targetIds.any((targetId) => myStudentClassIds.contains(targetId));

        if (!isParticipant) {
          throw Exception("Anda bukan peserta pada acara ini.");
        }
      }

      final start = _parseTime(trueSchoolTimeNow, event.startTime);
      final end = _parseTime(trueSchoolTimeNow, event.endTime);

      if (mode == 'checkin') {
        int earlyTol = event.checkInEarlyTolerance ?? 60;
        int lateTol = event.checkInLateTolerance ?? 15;

        if (trueSchoolTimeNow.isBefore(start.subtract(Duration(minutes: earlyTol)))) throw Exception("Sesi absen masuk belum dibuka.");
        if (trueSchoolTimeNow.isAfter(start.add(Duration(minutes: lateTol)))) throw Exception("Batas waktu absen masuk telah berakhir.");
        if (trueSchoolTimeNow.isAfter(start)) return 'late';
        return 'present';
      } else {
        int earlyTol = event.checkOutEarlyTolerance ?? 30;
        int lateTol = event.checkOutLateTolerance ?? 60;

        if (trueSchoolTimeNow.isBefore(end.subtract(Duration(minutes: earlyTol)))) throw Exception("Belum waktunya absen pulang.");
        if (trueSchoolTimeNow.isBefore(end)) return 'early';
        if (trueSchoolTimeNow.isAfter(end.add(Duration(minutes: lateTol)))) return 'late_checkout';
        return 'present';
      }
    } else {
      final startOfDay = Timestamp.fromDate(DateTime(trueSchoolTimeNow.year, trueSchoolTimeNow.month, trueSchoolTimeNow.day));
      final endOfDay = Timestamp.fromDate(DateTime(trueSchoolTimeNow.year, trueSchoolTimeNow.month, trueSchoolTimeNow.day, 23, 59, 59));

      final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();
      AttendanceSpecialCaseModel? specialCase;
      if (specialSnap.docs.isNotEmpty) specialCase = AttendanceSpecialCaseModel.fromFirestore(specialSnap.docs.first);

      bool applySpecial = false;
      if (specialCase != null) {
        if (specialCase.appliesGlobally || specialCase.isForAllStudents) {
          applySpecial = true;
        } else if (specialCase.participantType == 'classroom') {
          final targetIds = specialCase.participantIds ?? [];
          bool isParticipant = targetIds.any((targetId) => myStudentClassIds.contains(targetId));
          if (isParticipant) applySpecial = true;
        }
      }

      if (applySpecial && specialCase!.isHoliday && !specialCase.allowDailyAttendance) {
        throw Exception("Hari libur, absensi dikunci.");
      }

      final rulesSnap = await dbRefs.attendanceRuleRef.get();
      if (!rulesSnap.exists) return 'present';
      final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);
      final rule = rules.studentRule.getRuleForDate(trueSchoolTimeNow);

      if ((rule == null || !rule.isActive) && !applySpecial) {
        if (!rules.studentRule.allowWeekendOverride) throw Exception("Jadwal absensi tutup (Akhir pekan).");
      }

      DateTime startTime = _parseTime(trueSchoolTimeNow, rule?.startTime ?? '07:00');
      DateTime endTime = _parseTime(trueSchoolTimeNow, rule?.endTime ?? '15:00');

      if (applySpecial && specialCase?.startAt != null) startTime = specialCase!.startAt!.toDate();
      if (applySpecial && specialCase?.endAt != null) endTime = specialCase!.endAt!.toDate();

      if (mode == 'checkin') {
        int earlyTol = rules.studentRule.checkInEarlyTolerance;
        int lateTol = rules.studentRule.checkInLateTolerance;
        if (applySpecial) {
          if (specialCase!.checkInEarlyTolerance != null) earlyTol = specialCase.checkInEarlyTolerance!;
          if (specialCase.checkInLateTolerance != null) lateTol = specialCase.checkInLateTolerance!;
        }

        if (trueSchoolTimeNow.isBefore(startTime.subtract(Duration(minutes: earlyTol)))) throw Exception("Sesi absen masuk belum dibuka.");
        if (trueSchoolTimeNow.isAfter(startTime.add(Duration(minutes: lateTol)))) throw Exception("Batas waktu absen masuk telah berakhir.");
        if (trueSchoolTimeNow.isAfter(startTime)) return 'late';
        return 'present';
      } else {
        int earlyTol = rules.studentRule.checkOutEarlyTolerance;
        int lateTol = rules.studentRule.checkOutLateTolerance;
        if (applySpecial) {
          if (specialCase!.checkOutEarlyTolerance != null) earlyTol = specialCase.checkOutEarlyTolerance!;
          if (specialCase!.checkOutLateTolerance != null) lateTol = specialCase.checkOutLateTolerance!;
        }

        if (trueSchoolTimeNow.isBefore(endTime.subtract(Duration(minutes: earlyTol)))) throw Exception("Belum waktunya absen pulang.");
        if (trueSchoolTimeNow.isBefore(endTime)) return 'early';
        if (trueSchoolTimeNow.isAfter(endTime.add(Duration(minutes: lateTol)))) return 'late_checkout';
        return 'present';
      }
    }
  }

  // --- HELPER: DEKRIPSI AES-256 ---
  String? _decryptPayload(String encryptedBase64) {
    try {
      final key = enc.Key.fromUtf8(encryptionKey);
      final iv = enc.IV.fromUtf8(encryptionKey.substring(0, 16));
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
      return encrypter.decrypt64(encryptedBase64, iv: iv);
    } catch (e) {
      return null;
    }
  }

  // --- HELPER: SIMPAN KE DB DENGAN LOGIKA GLOBAL STATUS ---
  Future<void> _saveAttendanceToDatabase({
    required String session,
    required String dateStr,
    required String mode,
    required String rawStatus,
    required String rawPayload,
    required DateTime timestamp,
  }) async {
    DocumentReference docRef = session == 'daily' ? dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).doc(myStudentId) : dbRefs.customAttendanceRecordsRef(sessionId: session).doc(myStudentId);

    String? previousInStatus;
    String? previousOutStatus;

    final docSnap = await docRef.get();
    if (docSnap.exists) {
      final existingRecord = AttendanceRecordModel.fromFirestore(docSnap);

      // ==========================================
      // VALIDASI PENCEGAHAN TIMPA DATA (DOUBLE SCAN)
      // ==========================================
      if (mode == 'checkin' && existingRecord.checkInTime != null) {
        throw Exception("Gagal: Anda sudah melakukan Absen Masuk sebelumnya.");
      }
      if (mode == 'checkout' && existingRecord.checkOutTime != null) {
        throw Exception("Gagal: Anda sudah melakukan Absen Pulang sebelumnya.");
      }

      previousInStatus = existingRecord.checkInStatus;
      previousOutStatus = existingRecord.checkOutStatus;
    }

    String globalStatus = _calculateGlobalStatus(
      mode == 'checkin' ? rawStatus : previousInStatus,
      mode == 'checkout' ? rawStatus : previousOutStatus,
    );

    final updateData = <String, dynamic>{
      'student_name': myStudentName,
      'status': globalStatus,
      'scanned_by': 'Student App QR',
      'scanned_payload': rawPayload,
    };

    if (mode == 'checkout') {
      updateData['check_out_time'] = Timestamp.fromDate(timestamp);
      updateData['check_out_status'] = rawStatus;
    } else {
      updateData['check_in_time'] = Timestamp.fromDate(timestamp);
      updateData['check_in_status'] = rawStatus;
    }

    await docRef.set(updateData, SetOptions(merge: true));
  }
}
