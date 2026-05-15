import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';

class StudentQrScannerController extends GetxController {
  final BuildContext context;
  StudentQrScannerController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();

  // TODO: Ambil ID dan Nama siswa dari AuthController/State Management Anda
  final String myStudentId = 'SAMPEL_STUDENT_ID';
  final String myStudentName = 'Nama Siswa';

  final isProcessing = false.obs;
  late MobileScannerController cameraController;

  @override
  void onInit() {
    super.onInit();
    cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );
  }

  @override
  void onClose() {
    cameraController.dispose();
    super.onClose();
  }

  // --- FUNGSI UTAMA: PROSES HASIL SCAN ---
  Future<void> processBarcode(String rawQrCode) async {
    if (isProcessing.value) return;

    isProcessing.value = true;
    cameraController.pause();

    try {
      // 1. DEKRIPSI PAYLOAD
      final decryptedData = _decryptPayload(rawQrCode);
      if (decryptedData == null) {
        throw Exception("QR Code tidak valid atau bukan milik sekolah ini.");
      }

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

      // 4. VALIDASI WAKTU QR (Maksimal 30 Detik)
      final qrDateTime = DateFormat('dd-MM-yyyy HH:mm:ss').parse('$qrDate $qrTime');
      final diffInSeconds = trueNow.difference(qrDateTime).inSeconds.abs();

      if (diffInSeconds > 30) {
        throw Exception("QR Code kedaluwarsa. Silakan scan QR yang baru di layar Kiosk.");
      }

      // 5. EVALUASI ATURAN ABSENSI
      String calculatedStatus = 'present';
      if (qrSession == 'daily') {
        calculatedStatus = await _evaluateDailyRules(trueNow, qrMode);
      } else {
        calculatedStatus = await _evaluateEventRules(trueNow, qrSession, qrMode);
      }

      // 6. SIMPAN KE FIRESTORE
      await _saveAttendanceToDatabase(
        session: qrSession,
        dateStr: qrDate,
        mode: qrMode,
        status: calculatedStatus,
        rawPayload: rawQrCode,
        timestamp: trueNow,
      );

      // 7. BERIKAN FEEDBACK SUKSES
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            qrMode == 'checkin' ? (calculatedStatus == 'late' ? "Absen Masuk sukses, tapi Anda Terlambat!" : "Absen Masuk sukses. Tepat Waktu!") : "Absen Pulang sukses. Hati-hati di jalan!",
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: calculatedStatus == 'late' ? Colors.orange : Colors.green,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

      // 8. NAVIGASI KEMBALI
      if (context.mounted) context.pop();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceAll('Exception: ', ''),
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

      await Future.delayed(const Duration(seconds: 2));
      isProcessing.value = false;
      cameraController.start();
    }
  }

  // --- HELPER UNTUK KONVERSI WAKTU "HH:mm" -> DateTime ---
  DateTime _parseTime(DateTime referenceDate, String timeStr) {
    final parts = timeStr.split(':');
    return DateTime(referenceDate.year, referenceDate.month, referenceDate.day, int.parse(parts[0]), int.parse(parts[1]));
  }

  // --- EVALUASI ATURAN HARIAN (DENGAN OVERRIDE SPECIAL CASES) ---
  Future<String> _evaluateDailyRules(DateTime trueNow, String mode) async {
    // 1. Cek Special Case (Libur Nasional / Pulang Cepat / Masuk Lambat)
    final startOfDay = Timestamp.fromDate(DateTime(trueNow.year, trueNow.month, trueNow.day));
    final endOfDay = Timestamp.fromDate(DateTime(trueNow.year, trueNow.month, trueNow.day, 23, 59, 59));

    final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();

    AttendanceSpecialCaseModel? specialCase;
    if (specialSnap.docs.isNotEmpty) {
      specialCase = AttendanceSpecialCaseModel.fromFirestore(specialSnap.docs.first);

      // Jika disetting libur dan absen harian tidak diizinkan sama sekali
      if (specialCase.isHoliday && !specialCase.allowDailyAttendance) {
        throw Exception("Hari libur (${specialCase.title ?? 'Nasional'}), absensi ditutup.");
      }
    }

    // 2. Ambil Aturan Global Toleransi
    final rulesSnap = await dbRefs.attendanceRuleRef.get();
    if (!rulesSnap.exists) return 'present'; // Fallback jika sekolah belum mengatur rules

    final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);

    // 3. Ambil Aturan Spesifik Hari Ini (Jadwal Normal)
    final dayRule = rules.studentRule.getRuleForDate(trueNow);

    // 4. Cek Hari Libur Akhir Pekan (Hanya jika tidak ada Special Case yang memaksa buka)
    if ((dayRule == null || !dayRule.isActive) && specialCase == null) {
      if (!rules.studentRule.allowWeekendOverride) {
        throw Exception("Absensi hari ini dinonaktifkan (Akhir pekan).");
      }
    }

    // 5. TENTUKAN WAKTU MULAI & SELESAI (Override jika ada Special Case)
    DateTime startTime = _parseTime(trueNow, dayRule?.startTime ?? '07:00');
    DateTime endTime = _parseTime(trueNow, dayRule?.endTime ?? '15:00');

    if (specialCase != null) {
      if (specialCase.startAt != null) {
        startTime = specialCase.startAt!.toDate(); // Timpa jam masuk dengan jam dari Special Case
      }
      if (specialCase.endAt != null) {
        endTime = specialCase.endAt!.toDate(); // Timpa jam pulang dengan jam dari Special Case
      }
    }

    // 6. KALKULASI STATUS
    if (mode == 'checkin') {
      final earlyTol = Duration(minutes: rules.studentRule.checkInEarlyTolerance);
      final lateTol = Duration(minutes: rules.studentRule.checkInLateTolerance);

      if (trueNow.isBefore(startTime.subtract(earlyTol))) {
        throw Exception("Mesin absensi belum dibuka. Silakan tunggu hingga ${DateFormat('HH:mm').format(startTime.subtract(earlyTol))}.");
      } else if (trueNow.isAfter(startTime.add(lateTol))) {
        return 'late'; // Masuk, tapi telat
      }
      return 'present'; // Tepat waktu
    } else if (mode == 'checkout') {
      if (trueNow.isBefore(endTime)) {
        throw Exception("Belum waktunya pulang! Jam pulang hari ini dimulai pukul ${DateFormat('HH:mm').format(endTime)}.");
      }
      return 'present';
    }

    return 'present';
  }

  // --- EVALUASI ATURAN EVENT / CUSTOM ---
  Future<String> _evaluateEventRules(DateTime trueNow, String eventId, String mode) async {
    final eventSnap = await dbRefs.customAttendancesRef.doc(eventId).get();
    if (!eventSnap.exists) throw Exception("Sesi acara ini sudah tidak ada atau dihapus.");

    final event = CustomAttendanceSessionModel.fromFirestore(eventSnap);
    if (event.isClosed) throw Exception("Sesi absen untuk acara ini telah ditutup oleh Admin.");

    final start = _parseTime(trueNow, event.startTime);
    final end = _parseTime(trueNow, event.endTime);

    if (mode == 'checkin') {
      // Buka absen 30 menit sebelum acara
      if (trueNow.isBefore(start.subtract(const Duration(minutes: 30)))) {
        throw Exception("Sesi absen acara belum dibuka.");
      }
      // Tolak jika acara sudah selesai
      if (trueNow.isAfter(end)) {
        throw Exception("Acara sudah selesai. Anda tidak dapat melakukan absen masuk.");
      }
      // Terlambat jika sudah lewat dari start time acara
      if (trueNow.isAfter(start)) return 'late';
    }

    return 'present';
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

  // --- HELPER: SIMPAN KE DB ---
  Future<void> _saveAttendanceToDatabase({
    required String session,
    required String dateStr,
    required String mode,
    required String status,
    required String rawPayload,
    required DateTime timestamp,
  }) async {
    DocumentReference docRef;

    if (session == 'daily') {
      docRef = dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).doc(myStudentId);
    } else {
      docRef = dbRefs.customAttendanceRecordsRef(sessionId: session).doc(myStudentId);
    }

    final updateData = <String, dynamic>{
      'student_name': myStudentName,
      'status': status,
      'scanned_by': 'Student App QR',
      'scanned_payload': rawPayload,
    };

    if (mode == 'checkout') {
      updateData['check_out_time'] = Timestamp.fromDate(timestamp);
    } else {
      updateData['check_in_time'] = Timestamp.fromDate(timestamp);
    }

    await docRef.set(updateData, SetOptions(merge: true));
  }
}
