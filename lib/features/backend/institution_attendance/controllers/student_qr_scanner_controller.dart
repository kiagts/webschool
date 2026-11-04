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

class AttendanceSessionUI {
  final String id;
  final String title;
  final String? description;
  final bool isDaily;
  final String category;

  final String? scheduleGroupBadge;
  final bool requireCheckOut;
  final bool allowsStudentScan;
  final bool isRecurring;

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
    this.category = 'event',
    required this.checkInTimeRange,
    required this.checkOutTimeRange,
    this.scheduleGroupBadge,
    this.requireCheckOut = true,
    this.allowsStudentScan = true,
    this.isRecurring = false,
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

  final Map<String, CustomAttendanceSessionModel> _customSessionsMap = {};

  late MobileScannerController cameraController;
  final AudioPlayer _audioPlayer = AudioPlayer();

  Duration _timeOffset = Duration.zero;
  bool _isTimeCalibrated = false;

  String? selectedSessionId;
  String? selectedMode;
  String? selectedSessionTitle;
  bool selectedSessionRequireCheckOut = true;

  /// Daftar nilai override status eksplisit dari Dynamic QR Officer.
  /// Nilai seperti 'auto', 'none', 'default', 'null', atau string kosong
  /// BUKAN override dan wajib divalidasi penuh berdasarkan jam jadwal & toleransi.
  static const Set<String> _explicitOverrideStatuses = {
    'present',
    'on_time',
    'ontime',
    'late',
    'early',
    'late_checkout',
    'overtime',
  };

  static const Set<String> _nonEventTokens = {
    'auto',
    'none',
    'default',
    'null',
    'daily',
    'present',
    'on_time',
    'ontime',
    'late',
    'early',
    'late_checkout',
    'overtime',
  };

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

  Future<void> refreshSessions() async {
    await _fetchTodaySessions();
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

  void _showResultDialog({
    required bool isSuccess,
    required String title,
    required String message,
    required VoidCallback onConfirm,
    String buttonText = "Tutup",
  }) {
    if (!context.mounted) return;

    final color = isSuccess ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final icon = isSuccess ? EvaIcons.checkmarkCircle2 : EvaIcons.closeCircleOutline;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        return PopScope(
          canPop: false,
          child: Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06),
              ),
            ),
            backgroundColor: Theme.of(dialogContext).cardColor,
            elevation: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: color, size: 32),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(dialogContext).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w400,
                        color: Theme.of(
                          dialogContext,
                        ).colorScheme.onSurface.withOpacity(0.65),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color.withOpacity(0.12),
                          foregroundColor: color,
                          elevation: 0,
                          padding: EdgeInsets.symmetric(vertical: 8),
                          shadowColor: Colors.transparent,
                          surfaceTintColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop();
                          }
                          onConfirm();
                        },
                        child: Text(
                          buttonText,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _getSuccessMessage(
    String mode,
    String rawStatus, {
    bool isOverridden = false,
  }) {
    if (mode == 'checkin') {
      if (rawStatus == 'late') {
        return AppHelper.translate("check_in_success_but_late");
      }
      if (isOverridden) {
        return "${AppHelper.translate("check_in_success_on_time")} (Mode Status Petugas)";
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
  // INITIALIZATION & FETCH DATA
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
        buttonText: AppHelper.translate("close"),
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
    CustomAttendanceSessionModel? preloadedEvent,
  }) async {
    final now = _trueSchoolTime;
    final formatter = DateFormat('HH:mm');

    try {
      if (!isDaily) {
        CustomAttendanceSessionModel? event = preloadedEvent;
        if (event == null) {
          final doc = await dbRefs.customAttendancesRef.doc(sessionId).get();
          if (!doc.exists) return {'in': '--:--', 'out': '--:--'};
          event = CustomAttendanceSessionModel.fromFirestore(doc);
        }

        final start = _parseTime(now, event.startTime);
        final end = _parseTime(now, event.endTime);

        final inStart = start.subtract(
          Duration(minutes: event.checkInEarlyTolerance ?? 15),
        );
        final inEnd = event.requireCheckOut ? start : end;

        final outStart = end;
        final outEnd = end.add(
          Duration(minutes: event.checkOutLateTolerance ?? 60),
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

        final effectiveStudentRule = rules?.getStudentRuleForClasses(myStudentClassIds) ?? AttendanceRule.fromMap(const {});
        final rule = effectiveStudentRule.getRuleForDate(now);

        DateTime startTime = _parseTime(now, rule?.startTime ?? '07:00');
        DateTime endTime = _parseTime(now, rule?.endTime ?? '15:00');

        if (applySpecial && specialCase?.startAt != null) {
          final st = specialCase!.startAt!.toDate();
          startTime = DateTime(now.year, now.month, now.day, st.hour, st.minute);
        }
        if (applySpecial && specialCase?.endAt != null) {
          final et = specialCase!.endAt!.toDate();
          endTime = DateTime(now.year, now.month, now.day, et.hour, et.minute);
        }

        int inEarly = applySpecial ? (specialCase?.checkInEarlyTolerance ?? effectiveStudentRule.checkInEarlyTolerance) : effectiveStudentRule.checkInEarlyTolerance;
        int outLate = applySpecial ? (specialCase?.checkOutLateTolerance ?? effectiveStudentRule.checkOutLateTolerance) : effectiveStudentRule.checkOutLateTolerance;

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

    try {
      if (!_isTimeCalibrated) {
        final internetTimeUtc = await AppService.getInternetTime(
          returnUtc: true,
        );
        if (internetTimeUtc != null) {
          _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
          _isTimeCalibrated = true;
        }
      }

      List<AttendanceSessionUI> sessions = [];
      _customSessionsMap.clear();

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
        dbRefs.customAttendancesRef.where('is_closed', isEqualTo: false).get(),
      ]);

      final specialSnap = results[0] as QuerySnapshot;
      final rulesSnap = results[1] as DocumentSnapshot;
      final customSnap = results[2] as QuerySnapshot;

      final rules = rulesSnap.exists ? InstitutionAttendanceModel.fromFirestore(rulesSnap) : null;

      final classOverride = rules?.getClassOverrideForClasses(
        myStudentClassIds,
      );
      final effectiveStudentRule = rules?.getStudentRuleForClasses(myStudentClassIds) ?? AttendanceRule.fromMap(const {});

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
      } else {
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
            category: 'daily',
            scheduleGroupBadge: scheduleBadge,
            requireCheckOut: true,
            allowsStudentScan: true,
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
            category: 'daily',
            scheduleGroupBadge: scheduleBadge,
            requireCheckOut: true,
            allowsStudentScan: true,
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

      // ── Proses Custom Attendance (Mendukung Single Date, Date Range, & Recurring)
      for (var doc in customSnap.docs) {
        final event = CustomAttendanceSessionModel.fromFirestore(doc);
        if (!event.isActiveOnDate(_trueSchoolTime)) continue;

        bool isParticipant = false;
        if (event.targetParticipants == 'all' || event.targetParticipants == 'student') {
          isParticipant = true;
        } else if (event.targetParticipants == 'selected_groups') {
          isParticipant = (event.targetGroupIds ?? []).any(
            (id) => myStudentClassIds.contains(id),
          );
        }

        if (isParticipant) {
          _customSessionsMap[event.id] = event;
          final ranges = await _getSessionTimeRanges(
            event.id,
            false,
            preloadedEvent: event,
          );

          final evtDoc = await event.getRecordsCollection(dbRefs, dateStr).doc(myStudentId).get();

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

          final String eventScheduleBadge = event.isRecurring ? AppHelper.translate('recurring_short') : (event.isDateRange ? AppHelper.translate('date_range') : AppHelper.translate('one_time_date'));

          sessions.add(
            AttendanceSessionUI(
              id: event.id,
              title: event.title,
              description: event.description.isNotEmpty ? event.description : event.formattedScheduleLabel,
              category: event.category,
              scheduleGroupBadge: eventScheduleBadge,
              requireCheckOut: event.requireCheckOut,
              allowsStudentScan: event.allowsStudentScan,
              isRecurring: event.isRecurring,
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
    } catch (e) {
      debugPrint("Gagal memuat sesi hari ini: $e");
    } finally {
      isInitializing.value = false;
    }
  }

  void startScan(
    String sessionId,
    String sessionTitle,
    String mode, {
    bool requireCheckOut = true,
  }) {
    selectedSessionId = sessionId;
    selectedSessionTitle = sessionTitle;
    selectedMode = mode;
    selectedSessionRequireCheckOut = requireCheckOut;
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
  // SCANNING LOGIC (MENDUKUNG FORMAT 2, 3, & 4 PARAMETER DENGAN VALIDASI PENUH)
  // ===========================================================================

  /// Mengekstrak `qrForcedStatus` dan `qrEventId` secara aman dari bagian payload QR:
  /// - Jika `parts[2]` bernilai `'auto'`, `'none'`, `'default'`, `'null'`, atau kosong,
  ///   maka `qrForcedStatus` = `null` (WAJIB dievaluasi berdasarkan jadwal & jam).
  /// - Hanya jika `parts[2]` adalah status eksplisit (`'present'`, `'on_time'`, `'late'`,
  ///   `'early'`, `'late_checkout'`), barulah `qrForcedStatus` dianggap sebagai override petugas.
  ({String? forcedStatus, String? eventId}) _parseQrStatusAndEventId(
    List<String> parts,
  ) {
    String? forcedStatus;
    String? eventId;

    if (parts.length >= 3) {
      final rawPart2 = parts[2].trim();
      final lowerPart2 = rawPart2.toLowerCase();

      if (_explicitOverrideStatuses.contains(lowerPart2)) {
        forcedStatus = lowerPart2;
      } else if (parts.length == 3 && rawPart2.isNotEmpty && !_nonEventTokens.contains(lowerPart2)) {
        // Mendukung kemungkinan format 3 parameter: schoolId|timestamp|eventId
        eventId = rawPart2;
      }
    }

    if (parts.length >= 4) {
      final rawPart3 = parts[3].trim();
      final lowerPart3 = rawPart3.toLowerCase();
      if (rawPart3.isNotEmpty && lowerPart3 != 'daily' && lowerPart3 != 'null' && lowerPart3 != 'none' && lowerPart3 != 'auto') {
        eventId = rawPart3;
      }
    }

    return (forcedStatus: forcedStatus, eventId: eventId);
  }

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
      if (parts.length < 2) {
        throw Exception("Format QR Code tidak dikenali.");
      }

      final qrSchoolId = parts[0];
      final int qrTimestamp = int.tryParse(parts[1]) ?? 0;

      final parsedMeta = _parseQrStatusAndEventId(parts);
      final String? qrForcedStatus = parsedMeta.forcedStatus;
      final String? qrEventId = parsedMeta.eventId;

      if (qrSchoolId != (dbRefs.schoolId.value ?? 'default')) {
        throw Exception("QR Code milik institusi lain.");
      }
      if (qrTimestamp == 0) {
        throw Exception("Format waktu pada QR tidak valid.");
      }

      if (qrEventId != null && qrEventId != selectedSessionId) {
        final targetEventName = _customSessionsMap[qrEventId]?.title;
        if (selectedSessionId == 'daily') {
          throw Exception(
            targetEventName != null ? "QR Code ini khusus untuk kegiatan '$targetEventName'. Silakan pilih kartu kegiatan tersebut atau scan QR Absensi Harian." : "QR Code ini khusus untuk sesi kegiatan. Silakan scan QR Absensi Harian.",
          );
        } else {
          throw Exception(
            targetEventName != null ? "QR Code ini milik kegiatan '$targetEventName', bukan '${selectedSessionTitle ?? ''}'." : "QR Code tidak sesuai dengan sesi '${selectedSessionTitle ?? ''}'. Pastikan Anda men-scan QR kegiatan yang benar.",
          );
        }
      }

      if (qrEventId == null && parts.length >= 3 && selectedSessionId != 'daily') {
        throw Exception(
          "QR Code ini adalah QR Absensi Harian, bukan untuk kegiatan '${selectedSessionTitle ?? ''}'.",
        );
      }

      final qrDateTimeUtc = DateTime.fromMillisecondsSinceEpoch(
        qrTimestamp,
        isUtc: true,
      );
      final trueScanTimeUtc = localScanTimeUtc.add(_timeOffset);

      if (trueScanTimeUtc.difference(qrDateTimeUtc).inSeconds.abs() > 20) {
        throw Exception("QR Code kedaluwarsa. Silakan scan ulang layar QR.");
      }

      final String rawStatus = await _resolveStatusAndValidateRules(
        trueSchoolTimeNow: _trueSchoolTime,
        session: selectedSessionId!,
        mode: selectedMode!,
        qrForcedStatus: qrForcedStatus,
      );

      await _validateAndExecuteAttendance(
        selectedSessionId!,
        selectedMode!,
        rawStatus,
        rawQrCode,
        trueScanTimeUtc,
        isStatusOverridden: qrForcedStatus != null,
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
    DateTime timestamp, {
    bool isStatusOverridden = false,
  }) async {
    bool requiresFaceVerif = false;

    if (sessionId != 'daily') {
      // Pada Custom Attendance, evaluasi aturan verifikasi wajah per sesi & per kelas kegiatan
      CustomAttendanceSessionModel? customEvent = _customSessionsMap[sessionId];
      if (customEvent == null) {
        final doc = await dbRefs.customAttendancesRef.doc(sessionId).get();
        if (doc.exists) {
          customEvent = CustomAttendanceSessionModel.fromFirestore(doc);
          _customSessionsMap[sessionId] = customEvent;
        }
      }
      if (customEvent != null) {
        requiresFaceVerif = customEvent.requiresFacialForClasses(
          myStudentClassIds,
        );
      }
    } else {
      // Pada Daily Attendance, evaluasi dari pengaturan perangkat global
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

    await _executeAttendance(
      sessionId,
      mode,
      rawStatus,
      rawPayload,
      timestamp,
      isStatusOverridden: isStatusOverridden,
    );
  }

  Future<void> _executeAttendance(
    String sessionId,
    String mode,
    String rawStatus,
    String rawPayload,
    DateTime timestamp, {
    bool isStatusOverridden = false,
  }) async {
    try {
      final dateStr = DateFormat('dd-MM-yyyy').format(_trueSchoolTime);

      await _saveAttendanceToDatabase(
        session: sessionId,
        dateStr: dateStr,
        mode: mode,
        rawStatus: rawStatus,
        rawPayload: rawPayload,
        timestamp: timestamp,
        isStatusOverridden: isStatusOverridden,
      );

      _playBeep(isSuccess: true);
      await _fetchTodaySessions();

      _showResultDialog(
        isSuccess: true,
        title: AppHelper.translate("attendance_successful"),
        message: _getSuccessMessage(
          mode,
          rawStatus,
          isOverridden: isStatusOverridden,
        ),
        buttonText: AppHelper.translate("done"),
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
  // HELPER METHODS & RULE VALIDATION
  // ===========================================================================

  DateTime _parseTime(DateTime referenceDate, String timeStr) {
    final parts = timeStr.split(':');
    return DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
      int.tryParse(parts[0]) ?? 0,
      parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
  }

  String _calculateGlobalStatus(
    String? inStatus,
    String? outStatus, {
    bool requireCheckOut = true,
  }) {
    if (inStatus == null) return 'absent';
    if (!requireCheckOut || outStatus == null) return inStatus;
    if (inStatus == 'late' && outStatus == 'early') return 'late_and_early';
    if (inStatus == 'late') return 'late';
    if (outStatus == 'early') return 'early';
    return 'present';
  }

  String _normalizeForcedStatusForMode(String forcedStatus, String mode) {
    final clean = forcedStatus.trim().toLowerCase();
    if (mode == 'checkin') {
      if (clean == 'late') return 'late';
      return 'present';
    } else {
      if (clean == 'early') return 'early';
      if (clean == 'late_checkout' || clean == 'overtime') {
        return 'late_checkout';
      }
      return 'present';
    }
  }

  Future<String> _resolveStatusAndValidateRules({
    required DateTime trueSchoolTimeNow,
    required String session,
    required String mode,
    String? qrForcedStatus,
  }) async {
    final fmt = DateFormat('HH:mm');

    if (session != 'daily') {
      final eventSnap = await dbRefs.customAttendancesRef.doc(session).get();
      if (!eventSnap.exists) {
        throw Exception("Sesi kegiatan tidak ditemukan.");
      }
      final event = CustomAttendanceSessionModel.fromFirestore(eventSnap);
      _customSessionsMap[session] = event;

      if (event.isClosed) {
        throw Exception("Sesi kegiatan '${event.title}' sudah ditutup.");
      }

      if (!event.isActiveOnDate(trueSchoolTimeNow)) {
        throw Exception(
          "Sesi kegiatan '${event.title}' tidak dijadwalkan pada hari ini.",
        );
      }

      if (!event.allowsStudentScan) {
        throw Exception(
          "Sesi kegiatan ini diatur khusus untuk di-scan oleh Guru/Petugas.",
        );
      }

      if (mode == 'checkout' && !event.requireCheckOut) {
        throw Exception(
          "Sesi kegiatan ini hanya memerlukan satu kali scan kehadiran (tanpa absen pulang).",
        );
      }

      bool isParticipant = false;
      if (event.targetParticipants == 'all' || event.targetParticipants == 'student') {
        isParticipant = true;
      } else if (event.targetParticipants == 'selected_groups') {
        isParticipant = (event.targetGroupIds ?? []).any(
          (id) => myStudentClassIds.contains(id),
        );
      }
      if (!isParticipant) {
        throw Exception("Kelas Anda tidak terdaftar pada sesi kegiatan ini.");
      }

      // Hanya gunakan qrForcedStatus jika benar-benar di-override oleh petugas (bukan 'auto')
      // dan sesi mengizinkan officer status override.
      if (qrForcedStatus != null && _explicitOverrideStatuses.contains(qrForcedStatus.toLowerCase()) && event.allowOfficerStatusOverride) {
        return _normalizeForcedStatusForMode(qrForcedStatus, mode);
      }

      final start = _parseTime(trueSchoolTimeNow, event.startTime);
      final end = _parseTime(trueSchoolTimeNow, event.endTime);

      if (mode == 'checkin') {
        final int earlyTol = event.checkInEarlyTolerance ?? 15;
        final DateTime openTime = start.subtract(Duration(minutes: earlyTol));

        // Jika checkInLateTolerance diisi eksplisit pada kegiatan, gunakan batas tersebut.
        // Jika dikosongkan (null):
        // - Untuk kegiatan 1x scan (!requireCheckOut), batas akhir check-in adalah jam selesai kegiatan (end).
        // - Untuk kegiatan 2x scan (requireCheckOut), gunakan toleransi 15 menit (atau maksimal sampai jam selesai).
        final DateTime closeTime;
        if (event.checkInLateTolerance != null) {
          closeTime = start.add(Duration(minutes: event.checkInLateTolerance!));
        } else if (!event.requireCheckOut) {
          closeTime = end.isAfter(start) ? end : start.add(const Duration(minutes: 30));
        } else {
          final fallbackClose = start.add(const Duration(minutes: 15));
          closeTime = (end.isAfter(start) && fallbackClose.isAfter(end)) ? end : fallbackClose;
        }

        if (trueSchoolTimeNow.isBefore(openTime)) {
          throw Exception(
            "Sesi absen belum dibuka (Buka pukul ${fmt.format(openTime)}).",
          );
        }
        if (trueSchoolTimeNow.isAfter(closeTime)) {
          throw Exception(
            "Batas waktu absen telah lewat (Tutup pukul ${fmt.format(closeTime)}).",
          );
        }
        if (trueSchoolTimeNow.isAfter(start)) return 'late';
        return 'present';
      } else {
        final int earlyTol = event.checkOutEarlyTolerance ?? 30;
        final int lateTol = event.checkOutLateTolerance ?? 60;

        final openTime = end.subtract(Duration(minutes: earlyTol));
        final closeTime = end.add(Duration(minutes: lateTol));

        if (trueSchoolTimeNow.isBefore(openTime)) {
          throw Exception(
            "Belum masuk jam absen pulang (Buka pukul ${fmt.format(openTime)}).",
          );
        }
        if (trueSchoolTimeNow.isAfter(closeTime)) {
          throw Exception(
            "Batas waktu absen pulang telah berakhir (Tutup pukul ${fmt.format(closeTime)}).",
          );
        }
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
      final InstitutionAttendanceModel? rules = rulesSnap.exists ? InstitutionAttendanceModel.fromFirestore(rulesSnap) : null;

      // Gunakan aturan kelas/siswa jika ada, atau fallback ke default AttendanceRule
      // agar validasi jam masuk/pulang tetap berjalan meskipun dokumen rule belum pernah disimpan.
      final AttendanceRule effectiveStudentRule = rules?.getStudentRuleForClasses(myStudentClassIds) ?? AttendanceRule.fromMap(const {});
      final rule = effectiveStudentRule.getRuleForDate(trueSchoolTimeNow);

      if ((rule == null || !rule.isActive) && !applySpecial) {
        throw Exception("Jadwal libur untuk kelas Anda hari ini.");
      }

      // Hanya gunakan qrForcedStatus jika benar-benar di-override eksplisit oleh petugas (bukan 'auto')
      if (qrForcedStatus != null && _explicitOverrideStatuses.contains(qrForcedStatus.toLowerCase())) {
        return _normalizeForcedStatusForMode(qrForcedStatus, mode);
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
        final st = specialCase!.startAt!.toDate();
        startTime = DateTime(
          trueSchoolTimeNow.year,
          trueSchoolTimeNow.month,
          trueSchoolTimeNow.day,
          st.hour,
          st.minute,
        );
      }
      if (applySpecial && specialCase?.endAt != null) {
        final et = specialCase!.endAt!.toDate();
        endTime = DateTime(
          trueSchoolTimeNow.year,
          trueSchoolTimeNow.month,
          trueSchoolTimeNow.day,
          et.hour,
          et.minute,
        );
      }

      if (mode == 'checkin') {
        final int earlyTol = applySpecial ? (specialCase!.checkInEarlyTolerance ?? effectiveStudentRule.checkInEarlyTolerance) : effectiveStudentRule.checkInEarlyTolerance;
        final int lateTol = applySpecial ? (specialCase!.checkInLateTolerance ?? effectiveStudentRule.checkInLateTolerance) : effectiveStudentRule.checkInLateTolerance;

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
        final int earlyTol = applySpecial ? (specialCase!.checkOutEarlyTolerance ?? effectiveStudentRule.checkOutEarlyTolerance) : effectiveStudentRule.checkOutEarlyTolerance;
        final int lateTol = applySpecial ? (specialCase!.checkOutLateTolerance ?? effectiveStudentRule.checkOutLateTolerance) : effectiveStudentRule.checkOutLateTolerance;

        final openTime = endTime.subtract(Duration(minutes: earlyTol));
        final closeTime = endTime.add(Duration(minutes: lateTol));

        if (trueSchoolTimeNow.isBefore(openTime)) {
          throw Exception(
            "Belum masuk jam absen pulang kelas Anda (Buka pukul ${fmt.format(openTime)}).",
          );
        }
        if (trueSchoolTimeNow.isAfter(closeTime)) {
          throw Exception(
            "Batas waktu absen pulang kelas Anda telah berakhir (Tutup pukul ${fmt.format(closeTime)}).",
          );
        }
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
    bool isStatusOverridden = false,
  }) async {
    final customEvent = _customSessionsMap[session];
    final bool requireCheckOut = customEvent?.requireCheckOut ?? true;

    final CollectionReference colRef = session == 'daily' ? dbRefs.dailyAttendanceRecordsRef(dateId: dateStr) : (customEvent != null ? customEvent.getRecordsCollection(dbRefs, dateStr) : dbRefs.customAttendanceRecordsRef(sessionId: session));

    final DocumentReference docRef = colRef.doc(myStudentId);
    String? previousInStatus;
    String? previousOutStatus;

    final docSnap = await docRef.get();
    final bool isNewCheckIn = !docSnap.exists;

    if (docSnap.exists) {
      final existingRecord = AttendanceRecordModel.fromFirestore(docSnap);
      if (mode == 'checkin' && existingRecord.checkInTime != null) {
        throw Exception("Anda sudah tercatat hadir pada sesi ini.");
      }
      if (mode == 'checkout') {
        if (existingRecord.checkInTime == null) {
          throw Exception(
            "Anda belum melakukan Absen Masuk pada sesi ini.",
          );
        }
        if (existingRecord.checkOutTime != null) {
          throw Exception("Anda sudah melakukan Absen Pulang.");
        }
      }
      previousInStatus = existingRecord.checkInStatus;
      previousOutStatus = existingRecord.checkOutStatus;
    } else if (mode == 'checkout') {
      throw Exception("Anda belum melakukan Absen Masuk pada sesi ini.");
    }

    String globalStatus = _calculateGlobalStatus(
      mode == 'checkin' ? rawStatus : previousInStatus,
      mode == 'checkout' ? rawStatus : previousOutStatus,
      requireCheckOut: requireCheckOut,
    );

    final updateData = <String, dynamic>{
      'student_name': myStudentName,
      'user_type': 'student',
      if (myStudentClassNames.isNotEmpty) 'class_name': myStudentClassNames.join(', '),
      'status': globalStatus,
      'scanned_by': isStatusOverridden ? 'Student App QR (Officer Status Mode)' : 'Student App QR',
      'scanned_payload': rawPayload,
      if (isStatusOverridden) 'is_status_overridden': true,
    };

    if (mode == 'checkout') {
      updateData['check_out_time'] = Timestamp.fromDate(timestamp);
      updateData['check_out_status'] = rawStatus;
    } else {
      updateData['check_in_time'] = Timestamp.fromDate(timestamp);
      updateData['check_in_status'] = rawStatus;
    }

    // Jika sesi menggunakan subcollection tanggal (`daily_records/{dateStr}/records`),
    // pastikan dokumen tanggal `daily_records/{dateStr}` tercatat agar dapat terdeteksi
    // saat penghapusan menyeluruh (cascade delete) di kemudian hari.
    if (session != 'daily' && customEvent != null && customEvent.usesDateSubcollection) {
      await dbRefs.customAttendancesRef.doc(session).collection('daily_records').doc(dateStr).set({
        'date_id': dateStr,
        'updated_at': Timestamp.fromDate(timestamp),
      }, SetOptions(merge: true));
    }

    await docRef.set(updateData, SetOptions(merge: true));

    // Sinkronisasi present_count untuk kegiatan 1 tanggal (single date)
    if (session != 'daily' && mode == 'checkin' && isNewCheckIn && customEvent != null && !customEvent.usesDateSubcollection) {
      try {
        await dbRefs.customAttendancesRef.doc(session).update({
          'present_count': FieldValue.increment(1),
        });
      } catch (_) {}
    }
  }
}
