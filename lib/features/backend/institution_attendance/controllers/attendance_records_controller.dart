import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart'; // Import ini untuk membaca aturan jadwal sekolah rutin
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

// Import AcademyService untuk mengambil daftar kelas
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
  final filterMode = 'all'.obs;
  final searchQuery = ''.obs;
  final selectedClassFilter = 'Semua Kelas'.obs;
  final availableClasses = RxList<String>(['Semua Kelas']);

  final totalStudents = 0.obs;
  final presentCount = 0.obs;
  final lateCount = 0.obs;
  final absentCount = 0.obs;

  @override
  void onInit() {
    super.onInit();
    _fetchClasses();
    _fetchSessionsAndRecords();
  }

  // --- AMBIL MASTER DATA KELAS DARI ACADEMY SERVICE ---
  Future<void> _fetchClasses() async {
    try {
      final classModels = await AcademyService.getClassroom();
      List<String> classNames = classModels.map((c) => c.name ?? '-').toSet().toList();
      classNames.sort();

      availableClasses.assignAll(['Semua Kelas', ...classNames]);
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
    filterMode.value = 'all';
    searchQuery.value = '';
    selectedClassFilter.value = 'Semua Kelas';
    _fetchRecordsOnly();
  }

  void changeFilter(String mode) {
    filterMode.value = mode;
  }

  // --- GETTER UNTUK LIST YANG SUDAH DI-FILTER & DI-SEARCH ---
  List<Map<String, dynamic>> get filteredStudentRecords {
    var list = studentRecords.toList();

    // 1. Filter by Status Kehadiran
    if (filterMode.value == 'attended') {
      list = list.where((r) => r['status'] != 'absent').toList();
    } else if (filterMode.value == 'absent') {
      list = list.where((r) => r['status'] == 'absent').toList();
    }

    // 2. Filter by Kelas
    if (selectedClassFilter.value != 'Semua Kelas') {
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
      // Reset State Libur
      isHolidayState.value = false;
      holidayMessageState.value = '';

      final startOfDay = Timestamp.fromDate(DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day));
      final endOfDay = Timestamp.fromDate(DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day, 23, 59, 59));

      String dailyTitle = 'Absensi Harian Rutin';

      // 1. CEK LIBUR NASIONAL / ACARA KHUSUS DARI SPECIAL CASES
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
          dailyTitle = validSpecialCase.title ?? 'Libur Nasional';
          holidayMessageState.value = validSpecialCase.note ?? validSpecialCase.description ?? 'Today is Free!';
        } else {
          dailyTitle = 'Harian: ${validSpecialCase.title ?? 'Aturan Khusus'}';
        }
      } else {
        // 2. JIKA TIDAK ADA SPECIAL CASE, CEK JADWAL RUTIN SEKOLAH (AKHIR PEKAN)
        final rulesSnap = await dbRefs.attendanceRuleRef.get();
        if (rulesSnap.exists) {
          final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);
          final dayName = DateFormat('EEEE', 'en_US').format(selectedDate.value).toLowerCase();

          final ruleForToday = rules.studentRule.dailyRules[dayName];

          if (ruleForToday == null || !ruleForToday.isActive) {
            isHolidayState.value = true;
            dailyTitle = 'Libur Akhir Pekan';
            holidayMessageState.value = 'Jadwal rutin sekolah tutup di hari libur.';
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
      filterMode.value = 'all';
      searchQuery.value = '';
      selectedClassFilter.value = 'Semua Kelas';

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
      // JIKA HARI LIBUR & Memilih Sesi Harian -> Langsung kosongkan statistik
      final currentSession = availableSessions.firstWhereOrNull((s) => s.id == selectedSessionId.value);
      if (isHolidayState.value && currentSession?.type == 'daily') {
        studentRecords.clear();
        totalStudents.value = 0;
        presentCount.value = 0;
        lateCount.value = 0;
        absentCount.value = 0;
        return; // Hentikan Fetch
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
        recordsMap[record.id] = record; // Tetap menggunakan record.id sesuai data awal Anda
      }

      List<Map<String, dynamic>> combinedList = [];
      int tempPresent = 0;
      int tempLate = 0;
      int tempAbsent = 0;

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

          // Perhitungan statistik (Mengikuti global status)
          if (status == 'present' || status == 'early' || status == 'late_checkout') {
            tempPresent++;
          } else if (status == 'late' || status == 'late_and_early') {
            tempLate++;
          } else if (status == 'absent') {
            tempAbsent++;
          }
        } else {
          tempAbsent++;
        }

        combinedList.add({
          'student_id': student.userId,
          'name': student.name ?? 'Unknown',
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
      presentCount.value = tempPresent;
      lateCount.value = tempLate;
      absentCount.value = tempAbsent;
    } catch (e) {
      debugPrint("Error fetching records: $e");
    } finally {
      await Future.delayed(const Duration(milliseconds: 300));
      isFetchingRecords.value = false;
    }
  }
}
