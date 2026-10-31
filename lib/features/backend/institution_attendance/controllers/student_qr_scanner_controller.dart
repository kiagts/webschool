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
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/utils/services/academy_service.dart';

// 🔹 IMPORT MODEL & VIEW UNTUK FACE VERIFICATION
import 'package:skulhub/models/institution_attendance/attendance_device_setting_model.dart';
import 'package:skulhub/models/user/user_face_model.dart';

import '../../face_recognition/views/face_verification_view.dart';

// Model UI untuk menampilkan daftar absen beserta Info Waktu & Jadwal Kelas
class AttendanceSessionUI {
  final String id;
  final String title;
  final String? description;
  final bool isDaily;

  // Nama grup jadwal khusus kelas (misal: "Shift Siang")
  final String? scheduleGroupBadge;

  // Penanda Status Libur
  final bool isHoliday;
  final String? holidayMessage;

  final String checkInTimeRange;
  final String checkOutTimeRange;

  final String? checkInTime;
  final String? checkOutTime;
  final String? checkInStatus;
  final String? checkOutStatus;

  bool get hasCheckedIn => checkInTime != null;
  bool get hasCheckedOut => checkOutTime != null;

  AttendanceSessionUI({
    required this.id,
    required this.title,
    this.description,
    required this.isDaily,
    required this.checkInTimeRange,
    required this.checkOutTimeRange,
    this.scheduleGroupBadge,
    this.isHoliday = false,
    this.holidayMessage,
    this.checkInTime,
    this.checkOutTime,
    this.checkInStatus,
    this.checkOutStatus,
  });
}

class StudentQrScannerController extends GetxController with WidgetsBindingObserver {
  final BuildContext context;
  StudentQrScannerController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final UserController _userController = Get.find<UserController>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  late String myStudentId;
  late String myStudentName;
  List<String> myStudentClassIds = [];
  List<String> myStudentClassNames = [];

  final isInitializing = true.obs;
  final isProcessing = false.obs;
  final isScanningMode = false.obs;
  final availableSessions = <AttendanceSessionUI>[].obs;

  late MobileScannerController cameraController;
  final AudioPlayer _audioPlayer = AudioPlayer();

  Duration _timeOffset = Duration.zero;
  bool _isTimeCalibrated = false;

  String? selectedSessionId;
  String? selectedMode;
  String? selectedSessionTitle;

  int get _schoolGmtOffset => settingController.schoolSetting.value?.gmtOffset ?? 7;
  DateTime get _trueNowUtc => DateTime.now().toUtc().add(_timeOffset);
  DateTime get _trueSchoolTime {
    final shifted = _trueNowUtc.add(Duration(hours: _schoolGmtOffset));
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
    );
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _audioPlayer.setReleaseMode(ReleaseMode.stop);

    cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );

    _initStudentData();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    cameraController.dispose();
    _audioPlayer.dispose();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isTimeCalibrated = false;
      _fetchTodaySessions();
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

  // ===========================================================================
  // FUNGSI DIALOG CUSTOM UNTUK MENGGANTIKAN SNACKBAR
  // ===========================================================================
  void _showResultDialog({
    required bool isSuccess,
    required String title,
    required String message,
    required VoidCallback onConfirm,
    String buttonText = "Tutup",
  }) {
    if (!context.mounted) return;

    final color = isSuccess ? const Color(0xFF4CAF50) : const Color(0xFFE56A63);
    final icon = isSuccess ? EvaIcons.checkmarkCircle2 : EvaIcons.closeCircleOutline;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return PopScope(
          canPop: false,
          child: Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            backgroundColor: Theme.of(dialogContext).cardColor,
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: 48),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(
                        dialogContext,
                      ).colorScheme.onSurface.withOpacity(0.8),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color.withOpacity(0.1),
                        foregroundColor: color,
                        elevation: 0,
                        shadowColor: Colors.transparent,
                        surfaceTintColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () {
                        if (dialogContext.mounted) {
                          dialogContext.pop();
                        }
                        onConfirm();
                      },
                      child: Text(
                        buttonText,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _getSuccessMessage(String mode, String rawStatus) {
    if (mode == 'checkin') {
      if (rawStatus == 'late') {
        return AppHelper.translate("check_in_success_but_late");
      }
      return AppHelper.translate("check_in_success_on_time");
    } else {
      if (rawStatus == 'early') {
        return AppHelper.translate("check_out_success_early");
      }
      if (rawStatus == 'late_checkout') {
        return AppHelper.translate("check_out_success_late_overtime");
      }
      return AppHelper.translate("check_out_success_safe_trip");
    }
  }

  // ===========================================================================
  // INITIALIZATION & FETCH DATA (DENGAN RESOLUSI JADWAL PER KELAS SISWA)
  // ===========================================================================

  Future<void> _initStudentData() async {
    isInitializing.value = true;
    try {
      final user = _userController.userData.value;
      if (user == null || user.id == null) {
        throw Exception("Sesi pengguna tidak valid.");
      }

      myStudentId = user.id!;
      myStudentName = user.name ?? 'Unknown Student';

      final classrooms = await AcademyService.getStudentClassroom(myStudentId);
      myStudentClassIds = classrooms.map((c) => c.id).whereType<String>().toList();
      myStudentClassNames = classrooms.map((c) => c.name).whereType<String>().toList();

      await _fetchTodaySessions();
    } catch (e) {
      _showResultDialog(
        isSuccess: false,
        title: AppHelper.translate("failed_to_load_data"),
        message: e.toString().replaceAll('Exception: ', ''),
        buttonText: "Tutup",
        onConfirm: () {},
      );
    } finally {
      isInitializing.value = false;
    }
  }

  Future<Map<String, String>> _getSessionTimeRanges(
    String sessionId,
    bool isDaily, {
    InstitutionAttendanceModel? preloadedRules,
    AttendanceSpecialCaseModel? preloadedSpecialCase,
  }) async {
    final now = _trueSchoolTime;
    final formatter = DateFormat('HH:mm');

    try {
      if (!isDaily) {
        final doc = await dbRefs.customAttendancesRef.doc(sessionId).get();
        if (!doc.exists) return {'in': '--:--', 'out': '--:--'};
        final event = CustomAttendanceSessionModel.fromFirestore(doc);

        final start = _parseTime(now, event.startTime);
        final end = _parseTime(now, event.endTime);

        final inStart = start.subtract(
          Duration(minutes: event.checkInEarlyTolerance ?? 60),
        );
        final inEnd = start;

        final outStart = end;
        final outEnd = end.add(
          Duration(minutes: event.checkOutLateTolerance ?? 120),
        );

        return {
          'in': '${formatter.format(inStart)} - ${formatter.format(inEnd)}',
          'out': '${formatter.format(outStart)} - ${formatter.format(outEnd)}',
        };
      } else {
        AttendanceSpecialCaseModel? specialCase = preloadedSpecialCase;
        if (specialCase == null) {
          final startOfDay = Timestamp.fromDate(
            DateTime(now.year, now.month, now.day),
          );
          final endOfDay = Timestamp.fromDate(
            DateTime(now.year, now.month, now.day, 23, 59, 59),
          );
          final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();
          if (specialSnap.docs.isNotEmpty) {
            specialCase = AttendanceSpecialCaseModel.fromFirestore(
              specialSnap.docs.first,
            );
          }
        }

        bool applySpecial = false;
        if (specialCase != null) {
          if (specialCase.appliesGlobally || specialCase.isForAllStudents) {
            applySpecial = true;
          } else if (specialCase.participantType == 'classroom') {
            bool isParticipant = (specialCase.participantIds ?? []).any(
              (id) => myStudentClassIds.contains(id),
            );
            if (isParticipant) applySpecial = true;
          }
        }

        InstitutionAttendanceModel? rules = preloadedRules;
        if (rules == null) {
          final rulesSnap = await dbRefs.attendanceRuleRef.get();
          rules = rulesSnap.exists ? InstitutionAttendanceModel.fromFirestore(rulesSnap) : null;
        }

        // 🔹 Resolusi aturan berdasarkan kelas siswa (atau fallback ke studentRule reguler)
        final effectiveStudentRule = rules?.getStudentRuleForClasses(
          myStudentClassIds,
        );
        final rule = effectiveStudentRule?.getRuleForDate(now);

        DateTime startTime = _parseTime(now, rule?.startTime ?? '07:00');
        DateTime endTime = _parseTime(now, rule?.endTime ?? '15:00');

        if (applySpecial && specialCase?.startAt != null) {
          startTime = specialCase!.startAt!.toDate();
        }
        if (applySpecial && specialCase?.endAt != null) {
          endTime = specialCase!.endAt!.toDate();
        }

        int inEarly = applySpecial ? (specialCase?.checkInEarlyTolerance ?? effectiveStudentRule?.checkInEarlyTolerance ?? 60) : (effectiveStudentRule?.checkInEarlyTolerance ?? 60);
        int outLate = applySpecial ? (specialCase?.checkOutLateTolerance ?? effectiveStudentRule?.checkOutLateTolerance ?? 120) : (effectiveStudentRule?.checkOutLateTolerance ?? 120);

        final inStart = startTime.subtract(Duration(minutes: inEarly));
        final inEnd = startTime;

        final outStart = endTime;
        final outEnd = endTime.add(Duration(minutes: outLate));

        return {
          'in': '${formatter.format(inStart)} - ${formatter.format(inEnd)}',
          'out': '${formatter.format(outStart)} - ${formatter.format(outEnd)}',
        };
      }
    } catch (e) {
      return {'in': '--:--', 'out': '--:--'};
    }
  }

  Future<void> _fetchTodaySessions() async {
    isInitializing.value = true;

    if (!_isTimeCalibrated) {
      final internetTimeUtc = await AppService.getInternetTime(returnUtc: true);
      if (internetTimeUtc != null) {
        _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
        _isTimeCalibrated = true;
      }
    }

    List<AttendanceSessionUI> sessions = [];
    final dateStr = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);
    final formatter = DateFormat('HH:mm');

    final startOfDay = Timestamp.fromDate(
      DateTime(
        _trueSchoolTime.year,
        _trueSchoolTime.month,
        _trueSchoolTime.day,
      ),
    );
    final endOfDay = Timestamp.fromDate(
      DateTime(
        _trueSchoolTime.year,
        _trueSchoolTime.month,
        _trueSchoolTime.day,
        23,
        59,
        59,
      ),
    );

    bool isHoliday = false;
    String dailyTitle = AppHelper.translate("daily_attendance_label");
    String holidayMessage = 'Today is Free!';
    String dailyDesc = 'Jadwal Rutin Sekolah';
    String? scheduleBadge;

    final results = await Future.wait([
      dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get(),
      dbRefs.attendanceRuleRef.get(),
    ]);

    final specialSnap = results[0] as QuerySnapshot;
    final rulesSnap = results[1] as DocumentSnapshot;
    final rules = rulesSnap.exists ? InstitutionAttendanceModel.fromFirestore(rulesSnap) : null;

    // Cek apakah kelas siswa memiliki Jadwal Khusus Kelas / Shift
    final classOverride = rules?.getClassOverrideForClasses(myStudentClassIds);
    final effectiveStudentRule = rules?.getStudentRuleForClasses(
      myStudentClassIds,
    );

    if (classOverride != null) {
      scheduleBadge = classOverride.name;
      dailyDesc = 'Jadwal Kelas: ${classOverride.name}';
    } else if (myStudentClassNames.isNotEmpty) {
      dailyDesc = 'Jadwal Reguler • ${myStudentClassNames.join(", ")}';
    }

    AttendanceSpecialCaseModel? validSpecialCase;
    for (var doc in specialSnap.docs) {
      final sc = AttendanceSpecialCaseModel.fromFirestore(doc);
      if (sc.appliesGlobally || sc.isForAllStudents) {
        validSpecialCase = sc;
        break;
      } else if (sc.participantType == 'classroom') {
        if ((sc.participantIds ?? []).any(
          (id) => myStudentClassIds.contains(id),
        )) {
          validSpecialCase = sc;
          break;
        }
      }
    }

    if (validSpecialCase != null) {
      if (!validSpecialCase.allowDailyAttendance) {
        isHoliday = true;
        dailyTitle = validSpecialCase.title ?? 'Holiday';
        holidayMessage = validSpecialCase.note ?? 'Today is Free!';
        dailyDesc = validSpecialCase.description ?? AppHelper.translate("daily_attendance_disabled");
      } else {
        isHoliday = false;
        dailyTitle = validSpecialCase.title ?? AppHelper.translate("daily_attendance_special");
        dailyDesc = validSpecialCase.description ?? 'Jadwal Khusus Berlangsung Hari Ini';
      }
    } else if (effectiveStudentRule != null) {
      final dayName = DateFormat(
        'EEEE',
        'en_US',
      ).format(_trueSchoolTime).toLowerCase();
      final ruleForToday = effectiveStudentRule.dailyRules[dayName];

      if (ruleForToday == null || !ruleForToday.isActive) {
        isHoliday = true;
        dailyTitle = 'Holiday';
        holidayMessage = 'Today is Free!';
        dailyDesc = classOverride != null ? 'Jadwal Libur (${classOverride.name})' : 'Libur Akhir Pekan';
      }
    }

    if (isHoliday) {
      sessions.add(
        AttendanceSessionUI(
          id: 'daily',
          title: dailyTitle,
          description: dailyDesc,
          scheduleGroupBadge: scheduleBadge,
          isDaily: true,
          checkInTimeRange: '--:--',
          checkOutTimeRange: '--:--',
          isHoliday: true,
          holidayMessage: holidayMessage,
        ),
      );
    } else {
      final ranges = await _getSessionTimeRanges(
        'daily',
        true,
        preloadedRules: rules,
        preloadedSpecialCase: validSpecialCase,
      );
      final dailyDoc = await dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).doc(myStudentId).get();

      String? cInTime;
      String? cOutTime;
      String? cInStatus;
      String? cOutStatus;

      if (dailyDoc.exists) {
        final rec = AttendanceRecordModel.fromFirestore(dailyDoc);
        cInTime = rec.checkInTime != null ? formatter.format(rec.checkInTime!.toDate()) : null;
        cOutTime = rec.checkOutTime != null ? formatter.format(rec.checkOutTime!.toDate()) : null;
        cInStatus = rec.checkInStatus;
        cOutStatus = rec.checkOutStatus;
      }

      sessions.add(
        AttendanceSessionUI(
          id: 'daily',
          title: dailyTitle,
          description: dailyDesc,
          scheduleGroupBadge: scheduleBadge,
          isDaily: true,
          checkInTimeRange: ranges['in']!,
          checkOutTimeRange: ranges['out']!,
          checkInTime: cInTime,
          checkOutTime: cOutTime,
          checkInStatus: cInStatus,
          checkOutStatus: cOutStatus,
        ),
      );
    }

    final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

    for (var doc in eventSnap.docs) {
      final event = CustomAttendanceSessionModel.fromFirestore(doc);
      if (event.isClosed) continue;

      bool isParticipant = false;
      if (event.targetParticipants == 'all' || event.targetParticipants == 'student') {
        isParticipant = true;
      } else if (event.targetParticipants == 'selected_groups') {
        isParticipant = (event.targetGroupIds ?? []).any(
          (id) => myStudentClassIds.contains(id),
        );
      }

      if (isParticipant) {
        final ranges = await _getSessionTimeRanges(doc.id, false);
        final evtDoc = await dbRefs.customAttendanceRecordsRef(sessionId: doc.id).doc(myStudentId).get();

        String? cInTime;
        String? cOutTime;
        String? cInStatus;
        String? cOutStatus;

        if (evtDoc.exists) {
          final rec = AttendanceRecordModel.fromFirestore(evtDoc);
          cInTime = rec.checkInTime != null ? formatter.format(rec.checkInTime!.toDate()) : null;
          cOutTime = rec.checkOutTime != null ? formatter.format(rec.checkOutTime!.toDate()) : null;
          cInStatus = rec.checkInStatus;
          cOutStatus = rec.checkOutStatus;
        }

        sessions.add(
          AttendanceSessionUI(
            id: doc.id,
            title: event.title,
            description: event.description.isNotEmpty ? event.description : AppHelper.translate("additional_event"),
            isDaily: false,
            checkInTimeRange: ranges['in']!,
            checkOutTimeRange: ranges['out']!,
            checkInTime: cInTime,
            checkOutTime: cOutTime,
            checkInStatus: cInStatus,
            checkOutStatus: cOutStatus,
          ),
        );
      }
    }

    availableSessions.assignAll(sessions);
    isInitializing.value = false;
  }

  void startScan(String sessionId, String sessionTitle, String mode) {
    selectedSessionId = sessionId;
    selectedSessionTitle = sessionTitle;
    selectedMode = mode;
    isScanningMode.value = true;
  }

  Future<void> cancelScan() async {
    isScanningMode.value = false;
    selectedSessionId = null;
    selectedMode = null;
    try {
      await cameraController.stop();
    } catch (e) {
      debugPrint("Kamera sudah berhenti.");
    }
  }

  // ===========================================================================
  // SCANNING LOGIC WITH CONDITIONAL FACE VERIFICATION
  // ===========================================================================

  Future<void> processBarcode(String rawQrCode) async {
    if (isProcessing.value || selectedSessionId == null || selectedMode == null) {
      return;
    }
    isProcessing.value = true;

    try {
      await cameraController.stop();
    } catch (_) {}

    final localScanTimeUtc = DateTime.now().toUtc();

    try {
      if (!_isTimeCalibrated) {
        final internetTimeUtc = await AppService.getInternetTime(
          returnUtc: true,
        );
        if (internetTimeUtc != null) {
          _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
          _isTimeCalibrated = true;
        } else {
          throw Exception(
            "Gagal memvalidasi keamanan waktu. Pastikan koneksi internet aktif.",
          );
        }
      }

      final decryptedData = _decryptPayload(rawQrCode);
      if (decryptedData == null) {
        throw Exception("QR Code tidak valid atau bukan milik sekolah ini.");
      }

      final parts = decryptedData.split('|');
      if (parts.length != 2) {
        throw Exception("Format QR Code tidak dikenali.");
      }

      final qrSchoolId = parts[0];
      final int qrTimestamp = int.tryParse(parts[1]) ?? 0;

      if (qrSchoolId != (dbRefs.schoolId.value ?? 'default')) {
        throw Exception("QR Code milik institusi lain.");
      }
      if (qrTimestamp == 0) {
        throw Exception("Format waktu pada QR tidak valid.");
      }

      final qrDateTimeUtc = DateTime.fromMillisecondsSinceEpoch(
        qrTimestamp,
        isUtc: true,
      );
      final trueScanTimeUtc = localScanTimeUtc.add(_timeOffset);

      if (trueScanTimeUtc.difference(qrDateTimeUtc).inSeconds.abs() > 20) {
        throw Exception("QR Code kedaluwarsa. Silakan scan ulang layar Kiosk.");
      }

      final rawStatus = await _getRawStatusFromRules(
        _trueSchoolTime,
        selectedSessionId!,
        selectedMode!,
      );

      await _validateAndExecuteAttendance(
        selectedSessionId!,
        selectedMode!,
        rawStatus,
        rawQrCode,
        trueScanTimeUtc,
      );
    } catch (e) {
      _playBeep(isSuccess: false);
      _showResultDialog(
        isSuccess: false,
        title: "Scan Gagal",
        message: e.toString().replaceAll('Exception: ', ''),
        buttonText: AppHelper.translate("try_scan_again"),
        onConfirm: () async {
          try {
            await cameraController.start();
          } catch (_) {}
        },
      );
    } finally {
      isProcessing.value = false;
    }
  }

  Future<void> _validateAndExecuteAttendance(
    String sessionId,
    String mode,
    String rawStatus,
    String rawPayload,
    DateTime timestamp,
  ) async {
    bool requiresFaceVerif = false;

    final settingDoc = await dbRefs.attendanceDeviceSettingRef.get();
    if (settingDoc.exists) {
      final settings = AttendanceDeviceSettingModel.fromFirestore(settingDoc);

      if (settings.enableFacial) {
        if (settings.facialEnabledClassIds.isEmpty) {
          requiresFaceVerif = true;
        } else {
          requiresFaceVerif = settings.facialEnabledClassIds.any(
            (id) => myStudentClassIds.contains(id),
          );
        }
      }
    }

    if (requiresFaceVerif) {
      final faceDoc = await dbRefs.userFacesRef.doc(myStudentId).get();

      if (!faceDoc.exists) {
        throw Exception(
          "Sistem mewajibkan absensi wajah, namun Anda belum merekam data wajah. Silakan rekam profil wajah Anda melalui menu akun.",
        );
      }

      final faceData = UserFaceModel.fromFirestore(faceDoc);
      if (faceData.status != FaceStatus.confirmed) {
        throw Exception(
          "Data wajah Anda masih berstatus '${faceData.status.name}'. Harus 'Verified' oleh admin untuk dapat melakukan absen.",
        );
      }
      if (faceData.embedding == null) {
        throw Exception(
          "Model biometrik wajah tidak valid. Silakan rekam ulang profil wajah Anda.",
        );
      }

      isProcessing.value = false;

      final result = await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(
          builder: (context) => FaceVerificationView(referenceEmbedding: faceData.embedding!),
        ),
      );

      isProcessing.value = true;

      if (result == null || result is! Map || result['isMatch'] != true) {
        throw Exception("Verifikasi identitas wajah gagal atau dibatalkan.");
      }
    }

    await _executeAttendance(sessionId, mode, rawStatus, rawPayload, timestamp);
  }

  Future<void> _executeAttendance(
    String sessionId,
    String mode,
    String rawStatus,
    String rawPayload,
    DateTime timestamp,
  ) async {
    try {
      final dateStr = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);

      await _saveAttendanceToDatabase(
        session: sessionId,
        dateStr: dateStr,
        mode: mode,
        rawStatus: rawStatus,
        rawPayload: rawPayload,
        timestamp: timestamp,
      );

      _playBeep(isSuccess: true);
      await _fetchTodaySessions();

      _showResultDialog(
        isSuccess: true,
        title: AppHelper.translate("attendance_successful"),
        message: _getSuccessMessage(mode, rawStatus),
        buttonText: "Selesai",
        onConfirm: () async {
          await cancelScan();
        },
      );
    } catch (e) {
      _playBeep(isSuccess: false);
      _showResultDialog(
        isSuccess: false,
        title: AppHelper.translate("failed_to_save"),
        message: e.toString().replaceAll('Exception: ', ''),
        buttonText: AppHelper.translate("try_scan_again"),
        onConfirm: () async {
          try {
            await cameraController.start();
          } catch (_) {}
        },
      );
    }
  }

  // ===========================================================================
  // HELPER METHODS (MENDUKUNG JADWAL KHUSUS PER KELAS / SHIFT)
  // ===========================================================================

  DateTime _parseTime(DateTime referenceDate, String timeStr) {
    final parts = timeStr.split(':');
    return DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
      int.parse(parts[0]),
      int.parse(parts[1]),
    );
  }

  String _calculateGlobalStatus(String? inStatus, String? outStatus) {
    if (inStatus == null) return 'absent';
    if (outStatus == null) return inStatus;
    if (inStatus == 'late' && outStatus == 'early') return 'late_and_early';
    if (inStatus == 'late') return 'late';
    if (outStatus == 'early') return 'early';
    return 'present';
  }

  Future<String> _getRawStatusFromRules(
    DateTime trueSchoolTimeNow,
    String session,
    String mode,
  ) async {
    final fmt = DateFormat('HH:mm');

    if (session != 'daily') {
      final eventSnap = await dbRefs.customAttendancesRef.doc(session).get();
      if (!eventSnap.exists) throw Exception("Sesi acara tidak ditemukan.");
      final event = CustomAttendanceSessionModel.fromFirestore(eventSnap);

      final start = _parseTime(trueSchoolTimeNow, event.startTime);
      final end = _parseTime(trueSchoolTimeNow, event.endTime);

      if (mode == 'checkin') {
        int earlyTol = event.checkInEarlyTolerance ?? 60;
        int lateTol = event.checkInLateTolerance ?? 120;

        final openTime = start.subtract(Duration(minutes: earlyTol));
        final closeTime = start.add(Duration(minutes: lateTol));

        if (trueSchoolTimeNow.isBefore(openTime)) {
          throw Exception(
            "Sesi absen masuk belum dibuka (Buka pukul ${fmt.format(openTime)}).",
          );
        }
        if (trueSchoolTimeNow.isAfter(closeTime)) {
          throw Exception(
            "Batas waktu absen masuk telah lewat (Tutup pukul ${fmt.format(closeTime)}).",
          );
        }
        if (trueSchoolTimeNow.isAfter(start)) return 'late';
        return 'present';
      } else {
        int earlyTol = event.checkOutEarlyTolerance ?? 30;
        int lateTol = event.checkOutLateTolerance ?? 120;

        final openTime = end.subtract(Duration(minutes: earlyTol));
        final closeTime = end.add(Duration(minutes: lateTol));

        if (trueSchoolTimeNow.isBefore(openTime)) {
          throw Exception(
            "Belum masuk jam absen pulang (Buka pukul ${fmt.format(openTime)}).",
          );
        }
        if (trueSchoolTimeNow.isAfter(closeTime)) return 'late_checkout';
        if (trueSchoolTimeNow.isBefore(end)) return 'early';
        return 'present';
      }
    } else {
      final startOfDay = Timestamp.fromDate(
        DateTime(
          trueSchoolTimeNow.year,
          trueSchoolTimeNow.month,
          trueSchoolTimeNow.day,
        ),
      );
      final endOfDay = Timestamp.fromDate(
        DateTime(
          trueSchoolTimeNow.year,
          trueSchoolTimeNow.month,
          trueSchoolTimeNow.day,
          23,
          59,
          59,
        ),
      );

      final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();
      AttendanceSpecialCaseModel? specialCase;
      if (specialSnap.docs.isNotEmpty) {
        specialCase = AttendanceSpecialCaseModel.fromFirestore(
          specialSnap.docs.first,
        );
      }

      bool applySpecial = false;
      if (specialCase != null) {
        if (specialCase.appliesGlobally || specialCase.isForAllStudents) {
          applySpecial = true;
        } else if (specialCase.participantType == 'classroom') {
          if ((specialCase.participantIds ?? []).any(
            (id) => myStudentClassIds.contains(id),
          )) {
            applySpecial = true;
          }
        }
      }

      if (applySpecial && !specialCase!.allowDailyAttendance) {
        throw Exception("Absensi harian ditiadakan pada hari ini.");
      }

      final rulesSnap = await dbRefs.attendanceRuleRef.get();
      if (!rulesSnap.exists) return 'present';
      final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);

      // 🔹 Gunakan aturan spesifik kelas siswa (atau fallback ke studentRule reguler)
      final effectiveStudentRule = rules.getStudentRuleForClasses(
        myStudentClassIds,
      );
      final rule = effectiveStudentRule.getRuleForDate(trueSchoolTimeNow);

      if ((rule == null || !rule.isActive) && !applySpecial) {
        throw Exception("Jadwal libur untuk kelas Anda hari ini.");
      }

      DateTime startTime = _parseTime(
        trueSchoolTimeNow,
        rule?.startTime ?? '07:00',
      );
      DateTime endTime = _parseTime(
        trueSchoolTimeNow,
        rule?.endTime ?? '15:00',
      );

      if (applySpecial && specialCase?.startAt != null) {
        startTime = specialCase!.startAt!.toDate();
      }
      if (applySpecial && specialCase?.endAt != null) {
        endTime = specialCase!.endAt!.toDate();
      }

      if (mode == 'checkin') {
        int earlyTol = applySpecial ? (specialCase!.checkInEarlyTolerance ?? effectiveStudentRule.checkInEarlyTolerance) : effectiveStudentRule.checkInEarlyTolerance;
        int lateTol = applySpecial ? (specialCase!.checkInLateTolerance ?? effectiveStudentRule.checkInLateTolerance) : effectiveStudentRule.checkInLateTolerance;

        final openTime = startTime.subtract(Duration(minutes: earlyTol));
        final closeTime = startTime.add(Duration(minutes: lateTol));

        if (trueSchoolTimeNow.isBefore(openTime)) {
          throw Exception(
            "Sesi absen masuk kelas Anda belum dibuka (Buka pukul ${fmt.format(openTime)}).",
          );
        }
        if (trueSchoolTimeNow.isAfter(closeTime)) {
          throw Exception(
            "Batas absen masuk kelas Anda telah berakhir (Tutup pukul ${fmt.format(closeTime)}).",
          );
        }
        if (trueSchoolTimeNow.isAfter(startTime)) return 'late';
        return 'present';
      } else {
        int earlyTol = applySpecial ? (specialCase!.checkOutEarlyTolerance ?? effectiveStudentRule.checkOutEarlyTolerance) : effectiveStudentRule.checkOutEarlyTolerance;
        int lateTol = applySpecial ? (specialCase!.checkOutLateTolerance ?? effectiveStudentRule.checkOutLateTolerance) : effectiveStudentRule.checkOutLateTolerance;

        final openTime = endTime.subtract(Duration(minutes: earlyTol));
        final closeTime = endTime.add(Duration(minutes: lateTol));

        if (trueSchoolTimeNow.isBefore(openTime)) {
          throw Exception(
            "Belum masuk jam absen pulang kelas Anda (Buka pukul ${fmt.format(openTime)}).",
          );
        }
        if (trueSchoolTimeNow.isAfter(closeTime)) return 'late_checkout';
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
      if (mode == 'checkin' && existingRecord.checkInTime != null) {
        throw Exception("Anda sudah Absen Masuk.");
      }
      if (mode == 'checkout' && existingRecord.checkOutTime != null) {
        throw Exception("Anda sudah Absen Pulang.");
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
