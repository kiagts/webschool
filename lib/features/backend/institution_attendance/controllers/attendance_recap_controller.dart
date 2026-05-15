import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class AttendanceSessionItem {
  final String? id;
  final String title;
  final String type;

  AttendanceSessionItem({this.id, required this.title, required this.type});
}

class AttendanceRecapController extends GetxController {
  final BuildContext context;
  AttendanceRecapController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  final isLoading = true.obs;
  final isFetchingRecords = false.obs; // STATE BARU UNTUK SILENT LOADING

  final selectedDate = DateTime.now().obs;

  final availableSessions = RxList<AttendanceSessionItem>([]);
  final selectedSessionId = RxnString();

  final studentRecords = RxList<Map<String, dynamic>>([]);
  final filterMode = 'all'.obs;

  final totalStudents = 0.obs;
  final presentCount = 0.obs;
  final lateCount = 0.obs;
  final absentCount = 0.obs;

  @override
  void onInit() {
    super.onInit();
    _fetchSessionsAndRecords();
  }

  void changeDate(DateTime newDate) {
    selectedDate.value = newDate;
    _fetchSessionsAndRecords();
  }

  void changeSession(String? sessionId) {
    if (selectedSessionId.value == sessionId) return; // Cegah reload jika tap sesi yang sama
    selectedSessionId.value = sessionId;
    filterMode.value = 'all';
    _fetchRecordsOnly();
  }

  void changeFilter(String mode) {
    filterMode.value = mode;
  }

  List<Map<String, dynamic>> get filteredStudentRecords {
    if (filterMode.value == 'attended') {
      return studentRecords.where((r) => r['status'] == 'present' || r['status'] == 'late').toList();
    } else if (filterMode.value == 'absent') {
      return studentRecords.where((r) => r['status'] == 'absent').toList();
    }
    return studentRecords;
  }

  Future<void> _fetchSessionsAndRecords() async {
    isLoading.value = true;
    try {
      final startOfDay = Timestamp.fromDate(DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day));
      final endOfDay = Timestamp.fromDate(DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day, 23, 59, 59));

      String dailyTitle = 'Absensi Harian Rutin';
      final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();

      if (specialSnap.docs.isNotEmpty) {
        final specialCase = AttendanceSpecialCaseModel.fromFirestore(specialSnap.docs.first);
        dailyTitle = 'Harian: ${specialCase.title ?? 'Aturan Khusus'}';
      }

      List<AttendanceSessionItem> sessions = [AttendanceSessionItem(id: null, title: dailyTitle, type: 'daily')];

      final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

      for (var doc in eventSnap.docs) {
        final event = CustomAttendanceSessionModel.fromFirestore(doc);
        sessions.add(AttendanceSessionItem(id: event.id, title: event.title, type: 'event'));
      }

      availableSessions.assignAll(sessions);
      selectedSessionId.value = null;
      filterMode.value = 'all';

      await _fetchRecordsOnly();
    } catch (e) {
      debugPrint("Error fetching sessions: $e");
    } finally {
      isLoading.value = false; // Matikan loading utama
    }
  }

  Future<void> _fetchRecordsOnly() async {
    // Hanya memicu loading list siswa secara silent
    isFetchingRecords.value = true;
    try {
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
      int tempPresent = 0;
      int tempLate = 0;
      int tempAbsent = 0;

      for (var student in activeStudents) {
        final record = recordsMap[student.userId];
        String status = 'absent';
        Timestamp? checkInTime;
        String? scannedBy;

        if (record != null) {
          status = record.status;
          checkInTime = record.checkInTime;
          scannedBy = record.scannedBy;

          if (status == 'present') tempPresent++;
          if (status == 'late') tempLate++;
        } else {
          tempAbsent++;
        }

        combinedList.add({
          'student_id': student.userId,
          'name': student.name ?? 'Unknown',
          'class_name': student.className ?? '-',
          'status': status,
          'check_in_time': checkInTime,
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
      // Tambahkan jeda visual agar transisinya terasa lebih natural
      await Future.delayed(const Duration(milliseconds: 300));
      isFetchingRecords.value = false;
    }
  }
}
