import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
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

class AttendanceOption {
  final String sessionId;
  final String sessionTitle;
  final String mode;
  final String rawStatus;
  final bool isDaily;

  AttendanceOption({
    required this.sessionId,
    required this.sessionTitle,
    required this.mode,
    required this.rawStatus,
    required this.isDaily,
  });
}

// Tambahkan "with WidgetsBindingObserver" untuk melacak status background aplikasi
class StudentQrScannerController extends GetxController with WidgetsBindingObserver {
  final BuildContext context;
  StudentQrScannerController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final UserController _userController = Get.find<UserController>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  late String myStudentId;
  late String myStudentName;
  List<String> myStudentClassIds = [];

  final isInitializing = true.obs;
  final isProcessing = false.obs;
  late MobileScannerController cameraController;

  final AudioPlayer _audioPlayer = AudioPlayer();

  // --- STATE KEAMANAN WAKTU ---
  Duration _timeOffset = Duration.zero;
  bool _isTimeCalibrated = false;

  int get _schoolGmtOffset => settingController.schoolSetting.value?.gmtOffset ?? 7;
  DateTime get _trueNowUtc => DateTime.now().toUtc().add(_timeOffset);
  DateTime get _trueSchoolTime {
    final shifted = _trueNowUtc.add(Duration(hours: _schoolGmtOffset));
    return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute, shifted.second);
  }

  @override
  void onInit() {
    super.onInit();
    // Daftarkan observer untuk memantau status aplikasi (minimize/resume)
    WidgetsBinding.instance.addObserver(this);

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
    // Cabut observer saat halaman ditutup
    WidgetsBinding.instance.removeObserver(this);
    cameraController.dispose();
    _audioPlayer.dispose();
    super.onClose();
  }

  // MENDETEKSI JIKA SISWA KELUAR/MINIMIZE APLIKASI
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Jika siswa baru kembali dari background (misal habis buka Setting Jam),
      // BATALKAN status kalibrasi agar dipaksa validasi ulang!
      _isTimeCalibrated = false;
      _syncTimeOffset();
    }
  }

  Future<bool> _syncTimeOffset() async {
    try {
      final internetTimeUtc = await AppService.getInternetTime(returnUtc: true);
      if (internetTimeUtc != null) {
        _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
        _isTimeCalibrated = true; // Tandai bahwa waktu aman
        return true;
      }
      return false;
    } catch (e) {
      return false;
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
      if (user == null || user.id == null) throw Exception("Sesi pengguna tidak valid.");

      myStudentId = user.id!;
      myStudentName = user.name ?? 'Unknown Student';

      final classrooms = await AcademyService.getStudentClassroom(myStudentId);
      myStudentClassIds = classrooms.map((c) => c.id).whereType<String>().toList();
    } catch (e) {
      _showErrorSnackbar("Gagal memuat profil: $e");
    } finally {
      isInitializing.value = false;
    }
  }

  // === FUNGSI UTAMA SCANNER ===
  Future<void> processBarcode(String rawQrCode) async {
    if (isProcessing.value || isInitializing.value) return;
    isProcessing.value = true;

    // 1. REKAM WAKTU LOKAL SECARA INSTAN
    final localScanTimeUtc = DateTime.now().toUtc();

    try {
      // 2. FALLBACK KALIBRASI WAKTU
      // Jika _isTimeCalibrated false (karena init gagal atau baru kembali dari background),
      // BARU kita paksa fetch internet di sini sebagai pencegahan terakhir.
      if (!_isTimeCalibrated) {
        if (!await _syncTimeOffset()) {
          throw Exception("Sistem gagal memvalidasi keamanan waktu. Pastikan koneksi internet Anda aktif sebelum melakukan scan.");
        }
      }

      // 3. DEKRIPSI PAYLOAD
      final decryptedData = _decryptPayload(rawQrCode);
      if (decryptedData == null) throw Exception("QR Code tidak valid atau bukan milik sekolah ini.");

      final parts = decryptedData.split('|');
      if (parts.length != 2) throw Exception("Format QR Code tidak dikenali.");

      final qrSchoolId = parts[0];
      final int qrTimestamp = int.tryParse(parts[1]) ?? 0;

      if (qrSchoolId != (dbRefs.schoolId.value ?? 'default')) {
        throw Exception("QR Code ini milik institusi lain.");
      }

      if (qrTimestamp == 0) throw Exception("Format waktu pada QR tidak valid.");

      // 4. VALIDASI TOLERANSI 20 DETIK
      final qrDateTimeUtc = DateTime.fromMillisecondsSinceEpoch(qrTimestamp, isUtc: true);

      // Tambahkan offset (yang sudah terjamin validasinya) ke waktu jepretan kamera
      final trueScanTimeUtc = localScanTimeUtc.add(_timeOffset);

      final diffInSeconds = trueScanTimeUtc.difference(qrDateTimeUtc).inSeconds.abs();

      if (diffInSeconds > 20) {
        throw Exception("QR Code kedaluwarsa. Silakan scan ulang layar Kiosk.");
      }

      // 5. EVALUASI DAN SIMPAN KE DATABASE
      final options = await _findAvailableSessions();

      if (options.isEmpty) {
        throw Exception("Tidak ada sesi absensi yang terbuka, atau Anda sudah menyelesaikan absensi.");
      } else if (options.length == 1) {
        await _executeAttendance(options.first, rawQrCode, trueScanTimeUtc);
      } else {
        _showSelectionBottomSheet(options, rawQrCode, trueScanTimeUtc);
      }
    } catch (e) {
      _playBeep(isSuccess: false);
      _showErrorSnackbar(e.toString().replaceAll('Exception: ', ''));
      await Future.delayed(const Duration(seconds: 2));
      isProcessing.value = false;
    }
  }

  Future<List<AttendanceOption>> _findAvailableSessions() async {
    List<AttendanceOption> availableOptions = [];

    final dailyOpt = await _checkSessionAvailability('daily', 'Absensi Harian', true);
    if (dailyOpt != null) availableOptions.add(dailyOpt);

    final eventQuery = await dbRefs.customAttendancesRef.where('isClosed', isEqualTo: false).get();
    for (var doc in eventQuery.docs) {
      final event = CustomAttendanceSessionModel.fromFirestore(doc);

      bool isParticipant = true;
      if (event.targetParticipants == 'selected_groups') {
        isParticipant = (event.targetGroupIds ?? []).any((id) => myStudentClassIds.contains(id));
      }

      if (isParticipant) {
        final evtOpt = await _checkSessionAvailability(doc.id, event.title ?? 'Event', false);
        if (evtOpt != null) availableOptions.add(evtOpt);
      }
    }

    return availableOptions;
  }

  Future<AttendanceOption?> _checkSessionAvailability(String sessionId, String sessionName, bool isDaily) async {
    try {
      final dateStr = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);
      DocumentReference docRef = isDaily ? dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).doc(myStudentId) : dbRefs.customAttendanceRecordsRef(sessionId: sessionId).doc(myStudentId);

      final docSnap = await docRef.get();
      String determinedMode = 'checkin';

      if (docSnap.exists) {
        final record = AttendanceRecordModel.fromFirestore(docSnap);
        if (record.checkInTime != null) determinedMode = 'checkout';
        if (record.checkOutTime != null) return null;
      }

      String status = await _getRawStatusFromRules(_trueSchoolTime, sessionId, determinedMode);

      return AttendanceOption(
        sessionId: sessionId,
        sessionTitle: sessionName,
        mode: determinedMode,
        rawStatus: status,
        isDaily: isDaily,
      );
    } catch (e) {
      return null;
    }
  }

  void _showSelectionBottomSheet(List<AttendanceOption> options, String rawPayload, DateTime timestamp) {
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (BuildContext bottomSheetContext) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
              ),
              const SizedBox(height: 24),
              const Text(
                "Pilih Sesi Absensi",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                "Terdapat lebih dari satu absensi yang aktif saat ini.",
                style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ...options.map((opt) {
                final isCheckin = opt.mode == 'checkin';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(bottomSheetContext);
                      _executeAttendance(opt, rawPayload, timestamp);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                        borderRadius: BorderRadius.circular(16),
                        color: Theme.of(context).scaffoldBackgroundColor,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isCheckin ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isCheckin ? EvaIcons.logInOutline : EvaIcons.logOutOutline,
                              color: isCheckin ? Colors.green : Colors.orange,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  opt.sessionTitle,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isCheckin ? "Absen Masuk" : "Absen Pulang",
                                  style: TextStyle(
                                    color: isCheckin ? Colors.green : Colors.orange,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(EvaIcons.chevronRightOutline, color: Colors.grey),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  Navigator.pop(bottomSheetContext);
                  isProcessing.value = false;
                },
                child: const Text("Batal", style: TextStyle(color: Colors.redAccent)),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _executeAttendance(AttendanceOption option, String rawPayload, DateTime timestamp) async {
    try {
      final dateStr = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);

      await _saveAttendanceToDatabase(
        session: option.sessionId,
        dateStr: dateStr,
        mode: option.mode,
        rawStatus: option.rawStatus,
        rawPayload: rawPayload,
        timestamp: timestamp,
      );

      _playBeep(isSuccess: true);
      _showSuccessFeedback(option.mode, option.rawStatus);

      await Future.delayed(const Duration(milliseconds: 1500));
      if (context.mounted) context.pop();
    } catch (e) {
      _playBeep(isSuccess: false);
      _showErrorSnackbar(e.toString().replaceAll('Exception: ', ''));
      await Future.delayed(const Duration(seconds: 2));
      isProcessing.value = false;
    }
  }

  void _showSuccessFeedback(String mode, String rawStatus) {
    if (!context.mounted) return;
    String successMessage = "Absensi berhasil dicatat.";
    Color bgColor = Colors.green;

    if (mode == 'checkin') {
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
  }

  void _showErrorSnackbar(String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  DateTime _parseTime(DateTime referenceDate, String timeStr) {
    final parts = timeStr.split(':');
    return DateTime(referenceDate.year, referenceDate.month, referenceDate.day, int.parse(parts[0]), int.parse(parts[1]));
  }

  String _calculateGlobalStatus(String? inStatus, String? outStatus) {
    if (inStatus == null) return 'absent';
    if (outStatus == null) return inStatus;
    if (inStatus == 'late' && outStatus == 'early') return 'late_and_early';
    if (inStatus == 'late') return 'late';
    if (outStatus == 'early') return 'early';
    return 'present';
  }

  Future<String> _getRawStatusFromRules(DateTime trueSchoolTimeNow, String session, String mode) async {
    if (session != 'daily') {
      final eventSnap = await dbRefs.customAttendancesRef.doc(session).get();
      if (!eventSnap.exists) throw Exception("Sesi acara tidak ditemukan.");
      final event = CustomAttendanceSessionModel.fromFirestore(eventSnap);

      final start = _parseTime(trueSchoolTimeNow, event.startTime);
      final end = _parseTime(trueSchoolTimeNow, event.endTime);

      if (mode == 'checkin') {
        int earlyTol = event.checkInEarlyTolerance ?? 60;
        int lateTol = event.checkInLateTolerance ?? 15;
        if (trueSchoolTimeNow.isBefore(start.subtract(Duration(minutes: earlyTol)))) throw Exception("Belum masuk jam absen masuk.");
        if (trueSchoolTimeNow.isAfter(start.add(Duration(minutes: lateTol)))) throw Exception("Batas absen masuk berakhir.");
        if (trueSchoolTimeNow.isAfter(start)) return 'late';
        return 'present';
      } else {
        int earlyTol = event.checkOutEarlyTolerance ?? 30;
        int lateTol = event.checkOutLateTolerance ?? 60;
        if (trueSchoolTimeNow.isBefore(end.subtract(Duration(minutes: earlyTol)))) throw Exception("Belum masuk jam absen pulang.");
        if (trueSchoolTimeNow.isAfter(end.add(Duration(minutes: lateTol)))) return 'late_checkout';
        if (trueSchoolTimeNow.isBefore(end)) return 'early';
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
        if (!rules.studentRule.allowWeekendOverride) throw Exception("Jadwal libur (Akhir pekan).");
      }

      DateTime startTime = _parseTime(trueSchoolTimeNow, rule?.startTime ?? '07:00');
      DateTime endTime = _parseTime(trueSchoolTimeNow, rule?.endTime ?? '15:00');

      if (applySpecial && specialCase?.startAt != null) startTime = specialCase!.startAt!.toDate();
      if (applySpecial && specialCase?.endAt != null) endTime = specialCase!.endAt!.toDate();

      if (mode == 'checkin') {
        int earlyTol = applySpecial ? (specialCase!.checkInEarlyTolerance ?? rules.studentRule.checkInEarlyTolerance) : rules.studentRule.checkInEarlyTolerance;
        int lateTol = applySpecial ? (specialCase!.checkInLateTolerance ?? rules.studentRule.checkInLateTolerance) : rules.studentRule.checkInLateTolerance;

        if (trueSchoolTimeNow.isBefore(startTime.subtract(Duration(minutes: earlyTol)))) throw Exception("Belum masuk jam absen masuk.");
        if (trueSchoolTimeNow.isAfter(startTime.add(Duration(minutes: lateTol)))) throw Exception("Batas absen masuk berakhir.");
        if (trueSchoolTimeNow.isAfter(startTime)) return 'late';
        return 'present';
      } else {
        int earlyTol = applySpecial ? (specialCase!.checkOutEarlyTolerance ?? rules.studentRule.checkOutEarlyTolerance) : rules.studentRule.checkOutEarlyTolerance;
        int lateTol = applySpecial ? (specialCase!.checkOutLateTolerance ?? rules.studentRule.checkOutLateTolerance) : rules.studentRule.checkOutLateTolerance;

        if (trueSchoolTimeNow.isBefore(endTime.subtract(Duration(minutes: earlyTol)))) throw Exception("Belum masuk jam absen pulang.");
        if (trueSchoolTimeNow.isAfter(endTime.add(Duration(minutes: lateTol)))) return 'late_checkout';
        if (trueSchoolTimeNow.isBefore(endTime)) return 'early';
        return 'present';
      }
    }
  }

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
