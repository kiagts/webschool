import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:audioplayers/audioplayers.dart'; // Import audioplayers

import 'package:skulhub/constans/app_constants.dart';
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

  late String myStudentId;
  late String myStudentName;
  List<String> myStudentClassIds = [];

  final isInitializing = true.obs;
  final isProcessing = false.obs;
  late MobileScannerController cameraController;

  // Instance AudioPlayer
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void onInit() {
    super.onInit();

    // Set release mode agar memori efisien
    _audioPlayer.setReleaseMode(ReleaseMode.stop);

    cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );
    _initStudentData();
  }

  @override
  void onClose() {
    cameraController.dispose();
    _audioPlayer.dispose(); // Cegah memory leak
    super.onClose();
  }

  // --- HELPER UNTUK AUDIO BEEP ---
  Future<void> _playBeep({bool isSuccess = true}) async {
    try {
      await _audioPlayer.stop();
      final sourcePath = isSuccess ? 'audio/success_beep.mp3' : 'audio/error_beep.mp3';
      await _audioPlayer.play(AssetSource(sourcePath));
    } catch (e) {
      debugPrint("Gagal memutar audio: $e");
    }
  }

  // --- INISIALISASI DATA SISWA ---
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
  // --- FUNGSI UTAMA: PROSES HASIL SCAN ---
  Future<void> processBarcode(String rawQrCode) async {
    // Jika sedang memproses atau inisialisasi, abaikan scan yang masuk
    if (isProcessing.value || isInitializing.value) return;

    // Kunci pintu agar frame QR selanjutnya tidak diproses
    isProcessing.value = true;

    // cameraController.pause(); <--- BARIS INI DIHAPUS

    try {
      // 1. DEKRIPSI PAYLOAD
      final decryptedData = _decryptPayload(rawQrCode);
      if (decryptedData == null) throw Exception("QR Code tidak valid atau bukan milik sekolah ini.");

      final parts = decryptedData.split('|');
      if (parts.length != 5) throw Exception("Format QR Code tidak dikenali.");

      final qrSchoolId = parts[0];
      final qrDate = parts[1];
      final qrSession = parts[2];
      final qrMode = parts[3];
      final qrTime = parts[4];

      // 2. VALIDASI SCHOOL ID
      if (qrSchoolId != (dbRefs.schoolId.value ?? 'default')) {
        throw Exception("QR Code ini milik institusi lain.");
      }

      // 3. WAKTU INTERNET ANTI-CHEAT
      DateTime trueNow = await AppService.getInternetTime() ?? DateTime.now();

      // 4. VALIDASI WAKTU QR (Maksimal 20 Detik)
      final qrDateTime = DateFormat('dd-MM-yyyy HH:mm:ss').parse('$qrDate $qrTime');
      final diffInSeconds = trueNow.difference(qrDateTime).inSeconds.abs();

      if (diffInSeconds > 20) {
        throw Exception("QR Code kedaluwarsa. Silakan scan QR yang baru di layar Kiosk.");
      }

      // 5. EVALUASI ATURAN ABSENSI & MENDAPATKAN RAW STATUS
      String rawStatus = await _getRawStatusFromRules(trueNow, qrSession, qrMode);

      // 6. SIMPAN KE FIRESTORE
      await _saveAttendanceToDatabase(
        session: qrSession,
        dateStr: qrDate,
        mode: qrMode,
        rawStatus: rawStatus,
        rawPayload: rawQrCode,
        timestamp: trueNow,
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

      // Hapus antrean snackbar sebelum menampilkan yang baru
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
      // Tunggu 1.5 detik agar audio selesai diputar dan notifikasi terbaca
      await Future.delayed(const Duration(milliseconds: 1500));
      if (context.mounted) context.pop();
    } catch (e) {
      // BEEP ERROR KETIKA GAGAL / EXCEPTION
      _playBeep(isSuccess: false);

      if (!context.mounted) return;

      // Hapus antrean snackbar error juga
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

      // Tunggu 2 detik untuk membiarkan siswa membaca pesan errornya
      await Future.delayed(const Duration(seconds: 2));

      // Buka kembali gerbang validasi untuk scan selanjutnya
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
  Future<String> _getRawStatusFromRules(DateTime trueNow, String session, String mode) async {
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

      final start = _parseTime(trueNow, event.startTime);
      final end = _parseTime(trueNow, event.endTime);

      if (mode == 'checkin') {
        int earlyTol = event.checkInEarlyTolerance ?? 60;
        int lateTol = event.checkInLateTolerance ?? 15;

        if (trueNow.isBefore(start.subtract(Duration(minutes: earlyTol)))) throw Exception("Sesi absen masuk belum dibuka.");
        if (trueNow.isAfter(start.add(Duration(minutes: lateTol)))) throw Exception("Batas waktu absen masuk telah berakhir.");
        if (trueNow.isAfter(start)) return 'late';
        return 'present';
      } else {
        int earlyTol = event.checkOutEarlyTolerance ?? 30;
        int lateTol = event.checkOutLateTolerance ?? 60;

        if (trueNow.isBefore(end.subtract(Duration(minutes: earlyTol)))) throw Exception("Belum waktunya absen pulang.");
        if (trueNow.isBefore(end)) return 'early';
        if (trueNow.isAfter(end.add(Duration(minutes: lateTol)))) return 'late_checkout';
        return 'present';
      }
    } else {
      final startOfDay = Timestamp.fromDate(DateTime(trueNow.year, trueNow.month, trueNow.day));
      final endOfDay = Timestamp.fromDate(DateTime(trueNow.year, trueNow.month, trueNow.day, 23, 59, 59));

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
      final rule = rules.studentRule.getRuleForDate(trueNow);

      if ((rule == null || !rule.isActive) && !applySpecial) {
        if (!rules.studentRule.allowWeekendOverride) throw Exception("Jadwal absensi tutup (Akhir pekan).");
      }

      DateTime startTime = _parseTime(trueNow, rule?.startTime ?? '07:00');
      DateTime endTime = _parseTime(trueNow, rule?.endTime ?? '15:00');

      if (applySpecial && specialCase?.startAt != null) startTime = specialCase!.startAt!.toDate();
      if (applySpecial && specialCase?.endAt != null) endTime = specialCase!.endAt!.toDate();

      if (mode == 'checkin') {
        int earlyTol = rules.studentRule.checkInEarlyTolerance;
        int lateTol = rules.studentRule.checkInLateTolerance;
        if (applySpecial) {
          if (specialCase!.checkInEarlyTolerance != null) earlyTol = specialCase.checkInEarlyTolerance!;
          if (specialCase!.checkInLateTolerance != null) lateTol = specialCase.checkInLateTolerance!;
        }

        if (trueNow.isBefore(startTime.subtract(Duration(minutes: earlyTol)))) throw Exception("Sesi absen masuk belum dibuka.");
        if (trueNow.isAfter(startTime.add(Duration(minutes: lateTol)))) throw Exception("Batas waktu absen masuk telah berakhir.");
        if (trueNow.isAfter(startTime)) return 'late';
        return 'present';
      } else {
        int earlyTol = rules.studentRule.checkOutEarlyTolerance;
        int lateTol = rules.studentRule.checkOutLateTolerance;
        if (applySpecial) {
          if (specialCase!.checkOutEarlyTolerance != null) earlyTol = specialCase.checkOutEarlyTolerance!;
          if (specialCase!.checkOutLateTolerance != null) lateTol = specialCase.checkOutLateTolerance!;
        }

        if (trueNow.isBefore(endTime.subtract(Duration(minutes: earlyTol)))) throw Exception("Belum waktunya absen pulang.");
        if (trueNow.isBefore(endTime)) return 'early';
        if (trueNow.isAfter(endTime.add(Duration(minutes: lateTol)))) return 'late_checkout';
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
