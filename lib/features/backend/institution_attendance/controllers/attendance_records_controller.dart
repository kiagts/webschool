import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'package:skulhub/utils/services/academy_service.dart';

class AttendanceSessionItem {
  final String? id;
  final String title;
  final String type;

  AttendanceSessionItem({this.id, required this.title, required this.type});
}

class AttendanceRecordsController extends GetxController {
  final BuildContext context;
  AttendanceRecordsController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  final isLoading = true.obs;
  final isFetchingRecords = false.obs;

  final selectedDate = DateTime.now().obs;

  final availableSessions = RxList<AttendanceSessionItem>([]);
  final selectedSessionId = RxnString();

  final studentRecords = RxList<Map<String, dynamic>>([]);

  // --- STATE KHUSUS HARI LIBUR ---
  final isHolidayState = false.obs;
  final holidayMessageState = ''.obs;

  // --- FITUR FILTER & SEARCH ---
  String get allClassesLabel => AppHelper.translate("all_classes");

  final activeFilters = <String>{}.obs;
  final searchQuery = ''.obs;
  final selectedClassFilter = ''.obs;
  final availableClasses = RxList<String>([]);

  final totalStudents = 0.obs;

  // -- STATISTIK CHECK IN --
  final inPresentCount = 0.obs;
  final inLateCount = 0.obs;
  final inAbsentCount = 0.obs;

  // -- STATISTIK CHECK OUT --
  final outPresentCount = 0.obs;
  final outEarlyCount = 0.obs;
  final outAbsentCount = 0.obs;

  @override
  void onInit() {
    super.onInit();
    selectedClassFilter.value = allClassesLabel;
    availableClasses.assignAll([allClassesLabel]);

    _fetchClasses();
    _fetchSessionsAndRecords();
  }

  Future<void> _fetchClasses() async {
    try {
      final classModels = await AcademyService.getClassroom();
      List<String> classNames = classModels.map((c) => c.name ?? '-').toSet().toList();
      classNames.sort();

      availableClasses.assignAll([allClassesLabel, ...classNames]);
    } catch (e) {
      debugPrint("Error fetching classes: $e");
    }
  }

  void changeDate(DateTime newDate) {
    selectedDate.value = newDate;
    _fetchSessionsAndRecords();
  }

  void changeSession(String? sessionId) {
    if (selectedSessionId.value == sessionId) return;
    selectedSessionId.value = sessionId;
    activeFilters.clear();
    searchQuery.value = '';
    selectedClassFilter.value = allClassesLabel;
    _fetchRecordsOnly();
  }

  void toggleFilter(String mode) {
    if (mode == 'all') {
      activeFilters.clear();
    } else {
      if (activeFilters.contains(mode)) {
        activeFilters.remove(mode);
      } else {
        activeFilters.add(mode);
      }
    }
  }

  // --- GETTER UNTUK LIST YANG SUDAH DI-FILTER & DI-SEARCH ---
  List<Map<String, dynamic>> get filteredStudentRecords {
    var list = studentRecords.toList();

    // 1. Filter by 6 Kategori Card (Multiple Select)
    if (activeFilters.isNotEmpty) {
      // Pisahkan filter kategori masuk dan keluar
      final inFilters = activeFilters.where((f) => f.startsWith('in_')).toList();
      final outFilters = activeFilters.where((f) => f.startsWith('out_')).toList();

      list = list.where((r) {
        bool matchIn = inFilters.isEmpty; // Jika tidak ada filter 'in', otomatis true
        if (!matchIn) {
          for (var f in inFilters) {
            if (f == 'in_present' && r['check_in_time'] != null && r['check_in_status'] != 'late' && r['check_in_status'] != 'late_and_early') matchIn = true;
            if (f == 'in_late' && r['check_in_time'] != null && (r['check_in_status'] == 'late' || r['check_in_status'] == 'late_and_early')) matchIn = true;
            if (f == 'in_absent' && r['check_in_time'] == null) matchIn = true;
          }
        }

        bool matchOut = outFilters.isEmpty; // Jika tidak ada filter 'out', otomatis true
        if (!matchOut) {
          for (var f in outFilters) {
            if (f == 'out_present' && r['check_out_time'] != null && r['check_out_status'] != 'early' && r['check_out_status'] != 'late_and_early') matchOut = true;
            if (f == 'out_early' && r['check_out_time'] != null && (r['check_out_status'] == 'early' || r['check_out_status'] == 'late_and_early')) matchOut = true;
            if (f == 'out_absent' && r['check_out_time'] == null) matchOut = true;
          }
        }

        // Harus lolos kriteria grup In DAN grup Out
        return matchIn && matchOut;
      }).toList();
    }

    // 2. Filter by Kelas
    if (selectedClassFilter.value != allClassesLabel) {
      list = list.where((r) => r['class_name'] == selectedClassFilter.value).toList();
    }

    // 3. Filter by Pencarian Nama
    if (searchQuery.value.isNotEmpty) {
      list = list.where((r) => r['name'].toString().toLowerCase().contains(searchQuery.value.toLowerCase())).toList();
    }

    return list;
  }

  Future<void> _fetchSessionsAndRecords() async {
    isLoading.value = true;
    try {
      isHolidayState.value = false;
      holidayMessageState.value = '';

      final startOfDay = Timestamp.fromDate(DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day));
      final endOfDay = Timestamp.fromDate(DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day, 23, 59, 59));

      String dailyTitle = AppHelper.translate("routine_daily_attendance");

      final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

      AttendanceSpecialCaseModel? validSpecialCase;
      for (var doc in specialSnap.docs) {
        final sc = AttendanceSpecialCaseModel.fromFirestore(doc);
        if (sc.appliesGlobally || sc.isForAllStudents || sc.participantType == 'classroom') {
          validSpecialCase = sc;
          break;
        }
      }

      if (validSpecialCase != null) {
        if (!validSpecialCase.allowDailyAttendance) {
          isHolidayState.value = true;
          dailyTitle = validSpecialCase.title ?? AppHelper.translate("holiday_title");
          holidayMessageState.value = validSpecialCase.note ?? validSpecialCase.description ?? AppHelper.translate("today_is_free");
        } else {
          dailyTitle = '${AppHelper.translate("daily_prefix")}: ${validSpecialCase.title ?? AppHelper.translate("special_rules")}';
        }
      } else {
        final rulesSnap = await dbRefs.attendanceRuleRef.get();
        if (rulesSnap.exists) {
          final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);
          final dayName = DateFormat('EEEE', 'en_US').format(selectedDate.value).toLowerCase();

          final ruleForToday = rules.studentRule.dailyRules[dayName];

          if (ruleForToday == null || !ruleForToday.isActive) {
            isHolidayState.value = true;
            dailyTitle = AppHelper.translate("weekend_holiday");
            holidayMessageState.value = AppHelper.translate("regular_schedule_closed_on_holidays");
          }
        }
      }

      List<AttendanceSessionItem> sessions = [AttendanceSessionItem(id: null, title: dailyTitle, type: 'daily')];

      final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

      for (var doc in eventSnap.docs) {
        final event = CustomAttendanceSessionModel.fromFirestore(doc);
        if (event.isClosed) continue;
        if (event.targetParticipants == 'teacher') continue;
        sessions.add(AttendanceSessionItem(id: event.id, title: event.title, type: 'event'));
      }

      availableSessions.assignAll(sessions);
      selectedSessionId.value = null;
      activeFilters.clear();
      searchQuery.value = '';
      selectedClassFilter.value = allClassesLabel;

      await _fetchRecordsOnly();
    } catch (e) {
      debugPrint("Error fetching sessions: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchRecordsOnly() async {
    isFetchingRecords.value = true;
    try {
      final currentSession = availableSessions.firstWhereOrNull((s) => s.id == selectedSessionId.value);
      if (isHolidayState.value && currentSession?.type == 'daily') {
        studentRecords.clear();
        totalStudents.value = 0;
        inPresentCount.value = 0;
        inLateCount.value = 0;
        inAbsentCount.value = 0;
        outPresentCount.value = 0;
        outEarlyCount.value = 0;
        outAbsentCount.value = 0;
        return;
      }

      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final dateId = DateFormat('dd-MM-yyyy').format(selectedDate.value);

      QuerySnapshot admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();

      List<StudentAdmissionModel> activeStudents = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((student) => student.userId != null && student.userId!.isNotEmpty).toList();

      QuerySnapshot recordsSnap;
      if (selectedSessionId.value == null) {
        recordsSnap = await dbRefs.dailyAttendanceRecordsRef(dateId: dateId).get();
      } else {
        recordsSnap = await dbRefs.customAttendanceRecordsRef(sessionId: selectedSessionId.value!).get();
      }

      Map<String, AttendanceRecordModel> recordsMap = {};
      for (var doc in recordsSnap.docs) {
        final record = AttendanceRecordModel.fromFirestore(doc);
        recordsMap[record.id] = record;
      }

      List<Map<String, dynamic>> combinedList = [];
      int tempInPresent = 0, tempInLate = 0, tempInAbsent = 0;
      int tempOutPresent = 0, tempOutEarly = 0, tempOutAbsent = 0;

      for (var student in activeStudents) {
        final record = recordsMap[student.userId];
        String status = 'absent';
        Timestamp? checkInTime;
        Timestamp? checkOutTime;
        String? checkInStatus;
        String? checkOutStatus;
        String? scannedBy;

        if (record != null) {
          status = record.status ?? 'absent';
          checkInTime = record.checkInTime;
          checkOutTime = record.checkOutTime;
          checkInStatus = record.checkInStatus;
          checkOutStatus = record.checkOutStatus;
          scannedBy = record.scannedBy;

          // 1. Hitung Statistik CHECK IN
          if (checkInTime != null) {
            if (checkInStatus == 'late' || checkInStatus == 'late_and_early') {
              tempInLate++;
            } else {
              tempInPresent++;
            }
          } else {
            tempInAbsent++;
          }

          // 2. Hitung Statistik CHECK OUT
          if (checkOutTime != null) {
            if (checkOutStatus == 'early' || checkOutStatus == 'late_and_early') {
              tempOutEarly++;
            } else {
              tempOutPresent++;
            }
          } else {
            tempOutAbsent++;
          }
        } else {
          tempInAbsent++;
          tempOutAbsent++;
        }

        combinedList.add({
          'student_id': student.userId,
          'name': student.name ?? AppHelper.translate("unknown_label"),
          'class_name': student.className ?? '-',
          'status': status,
          'check_in_time': checkInTime,
          'check_out_time': checkOutTime,
          'check_in_status': checkInStatus,
          'check_out_status': checkOutStatus,
          'scanned_by': scannedBy,
        });
      }

      combinedList.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));

      studentRecords.assignAll(combinedList);
      totalStudents.value = activeStudents.length;

      inPresentCount.value = tempInPresent;
      inLateCount.value = tempInLate;
      inAbsentCount.value = tempInAbsent;
      outPresentCount.value = tempOutPresent;
      outEarlyCount.value = tempOutEarly;
      outAbsentCount.value = tempOutAbsent;
    } catch (e) {
      debugPrint("Error fetching records: $e");
    } finally {
      await Future.delayed(const Duration(milliseconds: 300));
      isFetchingRecords.value = false;
    }
  }
}
