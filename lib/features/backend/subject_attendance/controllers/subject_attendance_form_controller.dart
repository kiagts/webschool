import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../models/permission/student_permission_model.dart';

class SubjectAttendanceFormController extends GetxController {
  final ClassroomModel classroom;
  final SubjectModel subject;
  final SubjectAttendanceModel? attendance;
  final String teacherId;
  final BuildContext context;

  /// Optional preloaded data dari Admin View Controller untuk memangkas pembacaan Firestore berulang (0 extra reads)
  final List<UserModel>? initialStudents;
  final List<DayConfig>? initialDayConfigs;
  final List<ScheduleSlot>? initialTeacherSlots;
  final List<SubjectAttendanceModel>? existingSubjectAttendances;

  SubjectAttendanceFormController({
    required this.classroom,
    required this.subject,
    this.attendance,
    required this.context,
    required this.teacherId,
    this.initialStudents,
    this.initialDayConfigs,
    this.initialTeacherSlots,
    this.existingSubjectAttendances,
  });

  final firestoreRefs = FirestoreReferences.instance;
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  String? runningYear;
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  final listStudent = RxList<UserModel>();
  final titleTX = TextEditingController();
  final attNoteTX = TextEditingController();
  final singleNoteTX = TextEditingController();
  final bulkStatus = RxString('present');

  final studentAttendanceStatus = RxMap<String, Map<String, String>>();

  final isLoading = RxBool(false);
  final saving = RxBool(false);
  final firstLoading = RxBool(true);
  final dateTime = Rxn<Timestamp>();
  final teacherSlots = RxList<ScheduleSlot>();
  final dayConfigs = RxList<DayConfig>();
  final canEditAttendance = RxBool(false);
  final isAdmin = RxBool(false);
  final hasExistingAttendance = RxBool(false);
  final availableSlots = RxList<Map<String, dynamic>>([]);
  final selectedSlotNumbers = RxList<int>([]);
  final noSlotsScheduled = RxBool(false);
  final slotsExhausted = RxBool(false);
  final hasInvalidSlots = RxBool(false);

  // --- Interactive Form UI State ---
  final studentSearchQuery = ''.obs;
  final studentStatusFilter = 'all'.obs; // 'all' | 'warning' | 'present' | 'absent' | 'sick' | 'permission'

  // --- In-Memory Cache for Instant Slot Toggling & Permission Modal ---
  String? _cachedValidationDateStr;
  Map<String, AttendanceRecordModel> _cachedRecordsMap = {};
  bool _cachedIsMachineWorking = false;
  Map<String, List<StudentPermissionModel>> _cachedPermissionsByStudent = {};

  /// Mengambil daftar izin siswa dari cache memori (0 pembacaan Firestore saat membuka modal detail izin)
  List<StudentPermissionModel> getCachedPermissionsForStudent(String? studentId) {
    if (studentId == null || studentId.isEmpty) return const [];
    return _cachedPermissionsByStudent[studentId] ?? const [];
  }

  bool get hasPermissionCacheForCurrentDate {
    if (dateTime.value == null) return false;
    final dateStr = DateFormat('dd-MM-yyyy').format(dateTime.value!.toDate());
    return _cachedValidationDateStr == dateStr;
  }

  Map<String, int> get liveStats {
    int p = 0, a = 0, s = 0, perm = 0, warn = 0;
    for (final student in listStudent) {
      final map = studentAttendanceStatus[student.id];
      final st = (map?['status'] ?? 'present').toLowerCase();
      if (st == 'present') {
        p++;
      } else if (st == 'absent' || st == 'alpha') {
        a++;
      } else if (st == 'sick') {
        s++;
      } else if (st == 'permission') {
        perm++;
      }
      if (map?['needs_warning'] == 'true') {
        warn++;
      }
    }
    return {
      'present': p,
      'absent': a,
      'sick': s,
      'permission': perm,
      'warning': warn,
    };
  }

  List<UserModel> get filteredStudents {
    final q = studentSearchQuery.value.trim().toLowerCase();
    final f = studentStatusFilter.value;

    return listStudent.where((student) {
      final sid = student.id ?? '';
      final attData = studentAttendanceStatus[sid] ?? const {};
      final status = (attData['status'] ?? 'present').toLowerCase();
      final note = (attData['note'] ?? '').toLowerCase();
      final warnReason = (attData['warning_reason'] ?? '').toLowerCase();
      final needsWarn = attData['needs_warning'] == 'true';

      if (q.isNotEmpty) {
        final nameMatch = (student.name ?? '').toLowerCase().contains(q);
        if (!nameMatch && !note.contains(q) && !warnReason.contains(q)) {
          return false;
        }
      }

      if (f == 'warning') return needsWarn;
      if (f != 'all') return status == f;
      return true;
    }).toList();
  }

  String _formatPermDateSpan(StudentPermissionModel perm) {
    final s = perm.startDate.toDate();
    final e = perm.endDate.toDate();
    if (s.year == e.year && s.month == e.month && s.day == e.day) {
      return '';
    }
    if (s.year == e.year && s.month == e.month) {
      return '${DateFormat('dd').format(s)}–${DateFormat('dd MMM').format(e)}';
    }
    return '${DateFormat('dd MMM').format(s)}–${DateFormat('dd MMM').format(e)}';
  }

  void toggleSlotSelection(int slotNumber, bool isAvailable) {
    if (!isAvailable && attendance == null) return;
    if (selectedSlotNumbers.contains(slotNumber)) {
      selectedSlotNumbers.remove(slotNumber);
    } else {
      selectedSlotNumbers.add(slotNumber);
      selectedSlotNumbers.sort();
    }
    applyAttendanceValidation(forceRefreshNetwork: false);
  }

  Future<void> fetchDayConfigs() async {
    if (initialDayConfigs != null && initialDayConfigs!.isNotEmpty) {
      dayConfigs.assignAll(initialDayConfigs!);
      return;
    }
    if (runningYear == null || runningYear!.isEmpty) return;
    try {
      final DocumentSnapshot settingsDoc = await firestoreRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          final List<dynamic> configs = data['dayConfigs'];
          dayConfigs.value = configs.map((json) => DayConfig.fromJson(json)).toList();
          for (var config in dayConfigs) {
            config.ensureTimeRanges();
          }
        }
      }
      if (dayConfigs.isEmpty) {
        dayConfigs.value = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'].map((day) => DayConfig(day: day)).toList();
        for (var config in dayConfigs) {
          config.ensureTimeRanges();
        }
      }
    } catch (e) {
      debugPrint('Error fetching day configs: $e');
    }
  }

  Future<void> fetchTeacherSchedule() async {
    if (initialTeacherSlots != null && initialTeacherSlots!.isNotEmpty) {
      final filtered = initialTeacherSlots!.where((s) => s.teacherId == null || s.teacherId!.isEmpty || s.teacherId == teacherId).toList();
      if (filtered.isNotEmpty) {
        teacherSlots.assignAll(filtered);
        return;
      }
    }
    if (runningYear == null || runningYear!.isEmpty) return;
    try {
      final QuerySnapshot scheduleSnapshot = await firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').where('teacherId', isEqualTo: teacherId).get();
      teacherSlots.value = scheduleSnapshot.docs.map((doc) {
        final mapData = doc.data() as Map<String, dynamic>;
        final s = ScheduleSlot.fromJson(mapData);
        s.slotNumber = mapData['slotNumber'] is int ? mapData['slotNumber'] as int : int.tryParse(mapData['slotNumber']?.toString() ?? '');
        return s;
      }).toList();
    } catch (e) {
      debugPrint('Error fetching teacher schedule: $e');
    }
  }

  Future<void> fetchAvailableSlots(
    String currentDay,
    DateTime attendanceDate, {
    List<SubjectAttendanceModel>? preloadedAttendances,
  }) async {
    try {
      availableSlots.clear();
      noSlotsScheduled.value = false;
      slotsExhausted.value = false;

      final dayConfig = dayConfigs.firstWhereOrNull((config) => config.day == currentDay && config.isActive);
      if (dayConfig == null) {
        noSlotsScheduled.value = true;
        return;
      }

      final attendanceDateOnly = DateTime(attendanceDate.year, attendanceDate.month, attendanceDate.day);
      final nextDayOnly = attendanceDateOnly.add(const Duration(days: 1));

      final List<int> usedSlots = [];

      // Gunakan daftar sesi yang sudah ada di memori jika tersedia (hemat 1 query Firestore)
      if (preloadedAttendances != null) {
        for (final att in preloadedAttendances) {
          if (attendance != null && att.id == attendance!.id) continue;
          if (att.teacherId != teacherId || att.classroomId != classroom.id || att.subjectId != subject.id) {
            continue;
          }
          final dt = att.dateTime?.toDate();
          if (dt != null && !dt.isBefore(attendanceDateOnly) && dt.isBefore(nextDayOnly)) {
            if (att.slotNumbers != null) {
              usedSlots.addAll(att.slotNumbers!);
            }
          }
        }
      } else {
        final startOfDay = Timestamp.fromDate(attendanceDateOnly);
        final endOfDay = Timestamp.fromDate(nextDayOnly);

        final Query query = firestoreRefs.subjectAttendanceRef
            .where('teacher_id', isEqualTo: teacherId)
            .where('classroom_id', isEqualTo: classroom.id)
            .where('subject_id', isEqualTo: subject.id)
            .where('running_year', isEqualTo: runningYear)
            .where('date_time', isGreaterThanOrEqualTo: startOfDay)
            .where('date_time', isLessThan: endOfDay);

        final QuerySnapshot existingAttendance = await query.get();
        for (var doc in existingAttendance.docs) {
          if (attendance != null && doc.id == attendance!.id) continue;
          final data = doc.data() as Map<String, dynamic>?;
          if (data != null && data['slot_numbers'] is List) {
            for (final s in (data['slot_numbers'] as List)) {
              final parsed = s is int ? s : int.tryParse('$s');
              if (parsed != null) usedSlots.add(parsed);
            }
          }
        }
      }

      final validSlots = teacherSlots.where((slot) => slot.day == currentDay && slot.classroomId == classroom.id && slot.subjectId == subject.id && slot.slotNumber != null).toList();

      validSlots.sort((a, b) => a.slotNumber!.compareTo(b.slotNumber!));

      if (validSlots.isEmpty) {
        noSlotsScheduled.value = true;
        return;
      }

      availableSlots.value = validSlots.map((slot) {
        final slotIndex = slot.slotNumber! - 1;
        final timeRange = slotIndex >= 0 && slotIndex < dayConfig.timeRanges.length
            ? dayConfig.timeRanges[slotIndex]
            : TimeRange(
                startTime: TimeOfDay(hour: 7 + slotIndex, minute: 0),
                endTime: TimeOfDay(hour: 8 + slotIndex, minute: 0),
              );
        return {
          'slotNumber': slot.slotNumber,
          'timeRange': timeRange,
          'isAvailable': !usedSlots.contains(slot.slotNumber),
        };
      }).toList();

      if (attendance == null && selectedSlotNumbers.isEmpty) {
        final freeSlotNums = availableSlots.where((s) => (s['isAvailable'] as bool? ?? false) == true).map((s) => s['slotNumber'] as int).toList();
        if (freeSlotNums.isNotEmpty) {
          selectedSlotNumbers.assignAll(freeSlotNums);
        }
      }

      if (attendance != null && attendance!.slotNumbers != null) {
        hasInvalidSlots.value = attendance!.slotNumbers!.any(
          (slotNumber) => !validSlots.any((slot) => slot.slotNumber == slotNumber),
        );
      }

      if (availableSlots.every((s) => (s['isAvailable'] as bool? ?? false) == false) && attendance == null) {
        slotsExhausted.value = true;
      }
    } catch (e) {
      debugPrint('Error fetching available slots: $e');
    }
  }

  // ===========================================================================
  // 🔹 VALIDASI ABSENSI GURU (MENDUKUNG RENTANG TANGGAL PADA PER-SLOT & FULL-DAY)
  // ===========================================================================
  Future<void> applyAttendanceValidation({
    bool forceRefreshNetwork = true,
    bool manageLoadingState = true,
  }) async {
    if (dateTime.value == null) return;

    final dateOnly = dateTime.value!.toDate();
    final dateStr = DateFormat('dd-MM-yyyy').format(dateOnly);
    final attendanceDateOnly = DateTime(dateOnly.year, dateOnly.month, dateOnly.day);
    final startOfDay = Timestamp.fromDate(attendanceDateOnly);

    final bool needNetworkFetch = forceRefreshNetwork || _cachedValidationDateStr != dateStr;

    if (needNetworkFetch && manageLoadingState) {
      isLoading.value = true;
    }

    try {
      if (needNetworkFetch) {
        final validationResults = await Future.wait<QuerySnapshot>([
          firestoreRefs.dailyAttendanceRecordsRef(dateId: dateStr).get(),
          firestoreRefs.studentPermissionRef.where('classroom_id', isEqualTo: classroom.id).where('end_date', isGreaterThanOrEqualTo: startOfDay).get(),
        ]);

        final recordsSnap = validationResults[0];
        final permissionSnap = validationResults[1];

        _cachedRecordsMap = {
          for (var doc in recordsSnap.docs) doc.id: AttendanceRecordModel.fromFirestore(doc),
        };
        _cachedIsMachineWorking = recordsSnap.docs.isNotEmpty;

        final Map<String, List<StudentPermissionModel>> permsMap = {};
        for (var doc in permissionSnap.docs) {
          final perm = StudentPermissionModel.fromFirestore(doc);
          if (perm.appliesToDate(attendanceDateOnly)) {
            permsMap.putIfAbsent(perm.studentId, () => []).add(perm);
          }
        }
        _cachedPermissionsByStudent = permsMap;
        _cachedValidationDateStr = dateStr;
      }

      final List<int> currentFormSlots = selectedSlotNumbers.isNotEmpty ? selectedSlotNumbers.toList() : availableSlots.map((s) => s['slotNumber'] as int).toList();
      if (attendance != null && attendance!.slotNumbers != null) {
        for (var sn in attendance!.slotNumbers!) {
          if (!currentFormSlots.contains(sn)) currentFormSlots.add(sn);
        }
      }
      currentFormSlots.sort();

      final Map<String, Map<String, String>> nextStatusMap = {};

      for (var student in listStudent) {
        String computedStatus = 'present';
        String computedNote = '';
        String systemStatus = 'not_set';
        bool needsWarning = false;
        String warningReason = '';

        final List<StudentPermissionModel> studentPerms = _cachedPermissionsByStudent[student.id] ?? const [];

        final Map<int, ({PermissionSlotDetail detail, StudentPermissionModel perm})> slotMatches = {};

        for (final perm in studentPerms) {
          if (!perm.isFullDay) {
            for (final sn in currentFormSlots) {
              final resolved = perm.resolveForSlot(sn);
              if (resolved != null) {
                slotMatches[sn] = (detail: resolved, perm: perm);
              }
            }
          }
        }

        final StudentPermissionModel? fullDayPerm = studentPerms.firstWhereOrNull((p) => p.isFullDay);

        if (slotMatches.isNotEmpty) {
          final List<String> slotSummaries = [];
          final Map<String, int> statusCounts = {};
          String? firstStatus;
          bool hasInternalMismatch = false;

          for (final sn in currentFormSlots) {
            final match = slotMatches[sn];
            if (match != null) {
              final st = match.detail.status;
              final stLabel = AppHelper.translate(st);
              slotSummaries.add("Jam $sn ($stLabel)");
              statusCounts[st] = (statusCounts[st] ?? 0) + 1;
              firstStatus ??= st;
              if (firstStatus != st) {
                hasInternalMismatch = true;
              }
            } else if (fullDayPerm != null) {
              final st = fullDayPerm.attendanceStatus;
              final stLabel = AppHelper.translate(st);
              slotSummaries.add("Jam $sn ($stLabel)");
              statusCounts[st] = (statusCounts[st] ?? 0) + 1;
              firstStatus ??= st;
              if (firstStatus != st) {
                hasInternalMismatch = true;
              }
            } else {
              hasInternalMismatch = true;
              slotSummaries.add("Jam $sn (Hadir)");
              statusCounts['present'] = (statusCounts['present'] ?? 0) + 1;
            }
          }

          final primaryMatch = slotMatches.values.first;
          String majorityStatus = primaryMatch.detail.status;
          int maxCount = 0;
          statusCounts.forEach((st, count) {
            if (count > maxCount) {
              maxCount = count;
              majorityStatus = st;
            }
          });

          computedNote = primaryMatch.detail.note ?? primaryMatch.perm.reason;
          final String spanStr = _formatPermDateSpan(primaryMatch.perm);
          final String spanSuffix = spanStr.isNotEmpty ? " ($spanStr)" : "";

          if (hasInternalMismatch && currentFormSlots.length > 1) {
            systemStatus = 'conflict';
            computedStatus = majorityStatus;
            needsWarning = true;
            warningReason = "${primaryMatch.perm.categoryLabel}$spanSuffix: ${slotSummaries.join(', ')}";
          } else {
            systemStatus = primaryMatch.detail.status;
            computedStatus = systemStatus;
            needsWarning = true;
            final matchedNums = slotMatches.keys.toList()..sort();
            warningReason = "${primaryMatch.perm.categoryLabel} • Jam ${matchedNums.join(', ')}$spanSuffix";
          }
        } else if (fullDayPerm != null) {
          systemStatus = fullDayPerm.attendanceStatus;
          computedNote = fullDayPerm.reason;
          computedStatus = systemStatus;
          needsWarning = true;
          final String spanStr = _formatPermDateSpan(fullDayPerm);
          final String spanSuffix = spanStr.isNotEmpty ? " ($spanStr)" : "";
          warningReason = "${fullDayPerm.categoryLabel} • Sehari Penuh$spanSuffix";
        } else {
          if (_cachedIsMachineWorking) {
            final record = _cachedRecordsMap[student.id];
            if (record != null) {
              systemStatus = record.status;
              if (systemStatus == 'sick' || systemStatus == 'permission') {
                computedStatus = systemStatus;
                needsWarning = true;
                warningReason = systemStatus == 'sick' ? AppHelper.translate('recorded_sick_in_machine') : AppHelper.translate('recorded_permission_in_machine');
              } else if (systemStatus == 'absent') {
                computedStatus = 'absent';
                needsWarning = true;
                warningReason = AppHelper.translate('indicated_absent_in_machine');
              }
            } else {
              systemStatus = 'absent';
              computedStatus = 'absent';
              needsWarning = true;
              warningReason = AppHelper.translate('indicated_absent_no_tap');
            }
          } else {
            computedStatus = 'present';
            systemStatus = 'present';
            needsWarning = false;
          }
        }

        if (attendance != null && attendance!.attendanceData != null && attendance!.attendanceData![student.id] != null) {
          final parsedOld = SubjectAttendanceModel.parseStudentEntry(attendance!.attendanceData![student.id]);
          computedStatus = parsedOld.status;
          if (parsedOld.note.isNotEmpty) {
            computedNote = parsedOld.note;
          }
        }

        nextStatusMap[student.id!] = {
          'status': computedStatus,
          'note': computedNote,
          'system_status': systemStatus,
          'needs_warning': needsWarning ? 'true' : 'false',
          'warning_reason': warningReason,
        };
      }
      studentAttendanceStatus.assignAll(nextStatusMap);
    } catch (e) {
      debugPrint("Gagal menerapkan validasi absen: $e");
    } finally {
      if (needNetworkFetch && manageLoadingState) {
        isLoading.value = false;
      }
    }
  }

  Future<void> checkCurrentSlot(
    BuildContext context, {
    DateTime? currentServerTime,
    List<SubjectAttendanceModel>? preloadedAttendances,
  }) async {
    final serverTime = currentServerTime ?? DateTime.now();
    final now = serverTime;
    final currentDay = DateFormat('EEEE', 'en_US').format(now);

    if (attendance != null) {
      final attendanceDate = attendance!.dateTime!.toDate();
      final attendanceDay = DateFormat('EEEE', 'en_US').format(attendanceDate);

      if (attendance!.slotNumbers != null && attendance!.slotNumbers!.isNotEmpty && !isAdmin.value) {
        final currentSlotNumbers = attendance!.slotNumbers!;
        final validSlots = teacherSlots.where((slot) => slot.day == attendanceDay && slot.classroomId == classroom.id && slot.subjectId == subject.id && slot.slotNumber != null && currentSlotNumbers.contains(slot.slotNumber)).map((slot) => slot.slotNumber!).toSet();

        if (currentSlotNumbers.any((slotNumber) => !validSlots.contains(slotNumber))) {
          hasInvalidSlots.value = true;
          canEditAttendance.value = false;
          AppSnackbar.error(context, AppHelper.translate('invalid_slots_detected'));
          return;
        }
      }
      await fetchAvailableSlots(
        attendanceDay,
        attendanceDate,
        preloadedAttendances: preloadedAttendances,
      );
      canEditAttendance.value = true;
      return;
    }

    await fetchAvailableSlots(
      currentDay,
      now,
      preloadedAttendances: preloadedAttendances,
    );
    dateTime.value = Timestamp.fromDate(serverTime);
    canEditAttendance.value = true;
  }

  Future<void> deleteAttendance(BuildContext context) async {
    if (attendance == null || saving.value) return;
    try {
      saving.value = true;
      await firestoreRefs.subjectAttendanceRef.doc(attendance!.id).delete();
      AppSnackbar.success(context, AppHelper.translate('attendance_deleted'));
      Navigator.pop(context, 'deleted');
    } catch (e) {
      debugPrint('Error deleting attendance: $e');
      AppSnackbar.error(context, AppHelper.translate('error_deleting_attendance'));
    } finally {
      saving.value = false;
    }
  }

  void editTitle(BuildContext context) {
    AppModal.show(
      context: context,
      builder: (p0) => inputSheet(
        title: AppHelper.translate('attendance_title'),
        controller: titleTX,
        onSubmit: () => Navigator.pop(context),
      ),
    );
  }

  void editNote(BuildContext context) {
    AppModal.show(
      context: context,
      builder: (p0) => inputSheet(
        title: AppHelper.translate('attendance_note'),
        controller: attNoteTX,
        onSubmit: () => Navigator.pop(context),
      ),
    );
  }

  Future<void> selectDateTime(BuildContext context) async {
    final now = dateTime.value?.toDate() ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null) return;

    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(now));
    if (time == null) return;

    final newDateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    dateTime.value = Timestamp.fromDate(newDateTime);
    final currentDay = DateFormat('EEEE', 'en_US').format(newDateTime);

    selectedSlotNumbers.clear();
    isLoading.value = true;
    try {
      await Future.wait<dynamic>([
        fetchAvailableSlots(
          currentDay,
          newDateTime,
          preloadedAttendances: existingSubjectAttendances,
        ),
        applyAttendanceValidation(
          forceRefreshNetwork: true,
          manageLoadingState: false,
        ),
      ]);
    } finally {
      isLoading.value = false;
    }
  }

  void changeStatusAll(String status) {
    bool hasWarning = false;

    for (var student in listStudent) {
      if (studentAttendanceStatus[student.id]?['needs_warning'] == 'true' && status != studentAttendanceStatus[student.id]?['system_status']) {
        hasWarning = true;
        break;
      }
    }

    if (hasWarning) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppHelper.translate('authority_warning'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: Text(
              "${AppHelper.translate('bulk_override_warning_desc')} ${AppHelper.translate(status).toUpperCase()}?",
              style: const TextStyle(fontSize: 13),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppHelper.translate('cancel'), style: const TextStyle(color: Colors.grey)),
            ),
            DynamicButton(
              onTap: () {
                Navigator.pop(ctx);
                _applyBulkStatus(status);
              },
              backgroundColor: Colors.orange,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              builder: (_) => Text(
                AppHelper.translate('yes_override_all'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ),
          ],
        ),
      );
    } else {
      _applyBulkStatus(status);
    }
  }

  void _applyBulkStatus(String status) {
    for (var student in listStudent) {
      final sid = student.id ?? '';
      if (studentAttendanceStatus.containsKey(sid)) {
        studentAttendanceStatus[sid]!['status'] = status;
      }
    }
    studentAttendanceStatus.refresh();
  }

  void changeAttendanceStatus(String? studentId, String status) {
    if (studentId == null) return;
    final currentData = studentAttendanceStatus[studentId];

    final sysStatus = currentData?['system_status'];
    final needsWarn = currentData?['needs_warning'] == 'true';
    final reason = currentData?['warning_reason'] ?? AppHelper.translate('system_info');

    if (needsWarn && status != sysStatus && currentData?['status'] != status) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppHelper.translate('teacher_authority_confirmation'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: Text(
              "$reason.\n\n${AppHelper.translate('single_override_warning_desc')} ${AppHelper.translate(status).toUpperCase()}?",
              style: const TextStyle(fontSize: 13),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppHelper.translate('cancel'), style: const TextStyle(color: Colors.grey)),
            ),
            DynamicButton(
              onTap: () {
                Navigator.pop(ctx);
                _applyStatus(studentId, status);
              },
              backgroundColor: Colors.orange,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              builder: (_) => Text(
                AppHelper.translate('yes_change_status'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ),
          ],
        ),
      );
      return;
    }

    _applyStatus(studentId, status);
  }

  void _applyStatus(String studentId, String status) {
    if (studentAttendanceStatus[studentId]?['status'] == status) return;
    studentAttendanceStatus[studentId]!['status'] = status;
    studentAttendanceStatus.refresh();
  }

  void changeAttendanceNotes(
    BuildContext parentContext,
    String? studentId,
    String note,
  ) {
    if (studentId == null) return;
    if (studentAttendanceStatus[studentId]?['status'] == null) {
      AppSnackbar.error(parentContext, AppHelper.translate('attendance_for_this_student_not_set'));
      return;
    }

    studentAttendanceStatus[studentId]!['note'] = note.trim();
    studentAttendanceStatus.refresh();
  }

  Future<void> saveAttendance(BuildContext context) async {
    if (!canEditAttendance.value || saving.value) return;

    if (titleTX.text.trim().isEmpty) {
      final dt = dateTime.value?.toDate() ?? DateTime.now();
      titleTX.text = 'Pertemuan ${subject.name ?? ""} - ${DateFormat('d MMM yyyy').format(dt)}';
    }
    if (studentAttendanceStatus.values.length < listStudent.length) {
      AppSnackbar.error(context, AppHelper.translate('select_student_attendance_status'));
      return;
    }
    if (selectedSlotNumbers.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('select_at_least_one_slot'));
      return;
    }

    try {
      saving.value = true;

      // Bangun map penuh untuk model di memori aplikasi (agar layar sebelumnya langsung ter-update),
      // sedangkan `data.toFirestore()` secara otomatis mengompresi payload yang dikirim ke Firestore!
      final Map<String, dynamic> inMemoryAttendanceData = {};
      studentAttendanceStatus.forEach((key, value) {
        inMemoryAttendanceData[key] = <String, String>{
          'status': SubjectAttendanceModel.normalizeStatus(value['status']),
          'note': (value['note'] ?? '').trim(),
        };
      });

      final DocumentReference ref = firestoreRefs.subjectAttendanceRef.doc(attendance?.id);
      final SubjectAttendanceModel data = SubjectAttendanceModel(
        id: ref.id,
        title: titleTX.text.trim(),
        listStudentId: listStudent.map((element) => element.id!).toSet().toList(),
        classroomId: classroom.id,
        attendanceData: inMemoryAttendanceData,
        subjectId: subject.id ?? '',
        lessonId: attendance?.lessonId,
        note: attNoteTX.text.trim(),
        teacherId: teacherId,
        dateTime: dateTime.value,
        runningYear: institutionSettingController.schoolSetting.value?.runningYear ?? runningYear ?? '',
        slotNumbers: selectedSlotNumbers.toList(),
      );

      // Tulis dokumen penuh secara atomik tanpa SetOptions(merge: true)
      // agar map `attendance_data` yang sudah dikompresi menggantikan map lama secara bersih & cepat.
      await ref.set(data.toFirestore(exceptNull: true, compactStorage: true));
      if (context.mounted) {
        Navigator.pop(context, data);
      }
    } catch (e) {
      debugPrint('Error saving attendance: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_saving_attendance'));
      }
    } finally {
      saving.value = false;
    }
  }

  /// Mengambil daftar siswa menggunakan field denormalisasi pada `StudentAdmissionModel`
  /// sehingga tidak perlu membaca puluhan dokumen `UserModel` di koleksi `users`.
  Future<void> getStudent() async {
    try {
      if (initialStudents != null && initialStudents!.isNotEmpty) {
        listStudent.assignAll(initialStudents!);
      } else {
        final String classId = classroom.id ?? '';
        if (classId.isEmpty) return;

        final QuerySnapshot admissionSnap = await firestoreRefs.studentAdmissionRef.where('classroom_id', isEqualTo: classId).where('admission_status', isEqualTo: 'active').get();

        if (admissionSnap.docs.isNotEmpty) {
          final List<StudentAdmissionModel> admissions = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((adm) => runningYear == null || runningYear!.isEmpty || adm.runningYear == null || adm.runningYear!.isEmpty || adm.runningYear == runningYear).toList();

          // Gunakan data denormalisasi langsung jika semua siswa sudah memiliki nama di StudentAdmissionModel
          if (admissions.isNotEmpty && admissions.every((a) => a.hasDenormalizedProfile)) {
            final Map<String, UserModel> uniqueStudents = {};
            for (final adm in admissions) {
              uniqueStudents[adm.userId!] = UserModel.fromStudentAdmission(adm);
            }
            final sorted = uniqueStudents.values.toList()..sort((a, b) => (a.name?.toLowerCase() ?? '').compareTo(b.name?.toLowerCase() ?? ''));
            listStudent.assignAll(sorted);
          } else {
            final fetched = await UserService.getStudentByClass(classId);
            fetched.sort((a, b) => (a.name?.toLowerCase() ?? '').compareTo(b.name?.toLowerCase() ?? ''));
            listStudent.assignAll(fetched);
          }
        } else {
          final fetched = await UserService.getStudentByClass(classId);
          fetched.sort((a, b) => (a.name?.toLowerCase() ?? '').compareTo(b.name?.toLowerCase() ?? ''));
          listStudent.assignAll(fetched);
        }
      }

      if (attendance == null) {
        final Map<String, Map<String, String>> initialMap = {};
        for (var student in listStudent) {
          initialMap[student.id ?? ''] = {
            'status': 'present',
            'note': '',
            'system_status': 'not_set',
            'needs_warning': 'false',
            'warning_reason': '',
          };
        }
        studentAttendanceStatus.assignAll(initialMap);
      }
    } catch (e) {
      debugPrint('Error fetching students: $e');
    }
  }

  void initData() async {
    try {
      isLoading.value = true;
      runningYear = institutionSettingController.schoolSetting.value?.runningYear;
      final role = user.value?.role ?? '';
      isAdmin.value = role == 'admin' || role == 'principal';

      // Gunakan waktu perangkat secara instan atau batasi getInternetTime maksimal 1.2 detik
      // agar form tidak pernah tertahan oleh timeout HTTP eksternal.
      final DateTime targetDateTime = attendance?.dateTime?.toDate() ?? DateTime.now();

      if (attendance != null) {
        titleTX.text = attendance!.title ?? '';
        attNoteTX.text = attendance!.note ?? '';
        dateTime.value = attendance!.dateTime;

        selectedSlotNumbers.assignAll(attendance!.slotNumbers ?? []);
        selectedSlotNumbers.sort();

        if (attendance!.attendanceData != null) {
          studentAttendanceStatus.value = Map<String, Map<String, String>>.from(
            attendance!.attendanceData!.map(
              (key, value) {
                final parsed = SubjectAttendanceModel.parseStudentEntry(value);
                return MapEntry(
                  key,
                  {
                    'status': parsed.status,
                    'note': parsed.note,
                    'system_status': 'not_set',
                    'needs_warning': 'false',
                    'warning_reason': '',
                  },
                );
              },
            ),
          );
        }
      } else {
        dateTime.value = Timestamp.fromDate(targetDateTime);
        if (titleTX.text.isEmpty) {
          titleTX.text = 'Pertemuan ${subject.name ?? ""} - ${DateFormat('d MMM yyyy').format(targetDateTime)}';
        }
      }

      final dateStr = DateFormat('dd-MM-yyyy').format(targetDateTime);
      final attendanceDateOnly = DateTime(targetDateTime.year, targetDateTime.month, targetDateTime.day);
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);

      // Siapkan Future bertipe kuat (strongly-typed) lalu jalankan secara paralel dalam 1 gelombang
      final Future<QuerySnapshot> recordsFuture = firestoreRefs.dailyAttendanceRecordsRef(dateId: dateStr).get();
      final Future<QuerySnapshot> permissionFuture = firestoreRefs.studentPermissionRef.where('classroom_id', isEqualTo: classroom.id).where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
      final Future<DateTime?>? serverTimeFuture = attendance == null
          ? AppService.getInternetTime()
                .timeout(
                  const Duration(milliseconds: 1200),
                  onTimeout: () => targetDateTime,
                )
                .catchError((_) => targetDateTime)
          : null;

      await Future.wait<dynamic>([
        getStudent(),
        fetchDayConfigs(),
        fetchTeacherSchedule(),
        recordsFuture,
        permissionFuture,
        if (serverTimeFuture != null) serverTimeFuture,
      ]);

      // Simpan hasil query validasi yang sudah selesai ke dalam cache
      final QuerySnapshot recordsSnap = await recordsFuture;
      final QuerySnapshot permissionSnap = await permissionFuture;

      _cachedRecordsMap = {
        for (var doc in recordsSnap.docs) doc.id: AttendanceRecordModel.fromFirestore(doc),
      };
      _cachedIsMachineWorking = recordsSnap.docs.isNotEmpty;

      final Map<String, List<StudentPermissionModel>> permsMap = {};
      for (var doc in permissionSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (perm.appliesToDate(attendanceDateOnly)) {
          permsMap.putIfAbsent(perm.studentId, () => []).add(perm);
        }
      }
      _cachedPermissionsByStudent = permsMap;
      _cachedValidationDateStr = dateStr;

      final DateTime resolvedNow = (serverTimeFuture != null ? await serverTimeFuture : null) ?? targetDateTime;

      await checkCurrentSlot(
        context,
        currentServerTime: resolvedNow,
        preloadedAttendances: existingSubjectAttendances,
      );

      // Karena data validasi sudah di-cache di atas, evaluasi status siswa berjalan instan di memori (0ms)
      await applyAttendanceValidation(
        forceRefreshNetwork: false,
        manageLoadingState: false,
      );
    } catch (e) {
      debugPrint('Error in initData: $e');
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  String timestampToString(Timestamp? timestamp) {
    return AppHelper.dateFormat(
      timestamp: timestamp ?? Timestamp.now(),
      format: 'yyyy-MM-dd hh:mm a',
    );
  }

  Widget inputSheet({
    VoidCallback? onSubmit,
    required TextEditingController controller,
    required String title,
  }) => Container(
    constraints: const BoxConstraints(maxWidth: 500),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(kBorderRadius),
    ),
    margin: const EdgeInsets.all(kSpacing),
    padding: const EdgeInsets.all(kSpacing),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: kSpacing * 1.5,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        TextField(
          style: AppDecoration.inputTextStyle(context),
          decoration: AppDecoration.customInputDecoration(
            context,
            hintText: AppHelper.translate('type_here'),
          ),
          controller: controller,
          maxLines: 3,
        ),
        Align(
          alignment: Alignment.topRight,
          child: DynamicButton(
            onTap: () async {
              isLoading.value = true;
              if (onSubmit == null) return;
              onSubmit();
              isLoading.value = false;
            },
            isLoading: isLoading.value,
            builder: (isHovered) {
              return Text(
                AppHelper.translate('save'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}
