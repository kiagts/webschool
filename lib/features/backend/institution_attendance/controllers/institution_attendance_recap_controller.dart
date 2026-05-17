import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class AttendanceSessionItem {
  final String? id;
  final String title;
  final String type;

  AttendanceSessionItem({this.id, required this.title, required this.type});
}

class InstitutionAttendanceRecapController extends GetxController {
  final BuildContext context;
  InstitutionAttendanceRecapController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  final isLoading = true.obs;
  final isProcessingRecap = false.obs;

  final selectedDate = DateTime.now().obs;

  final availableSessions = RxList<AttendanceSessionItem>([]);
  final selectedSessionId = RxnString();

  final currentRecap = Rxn<InstitutionAttendanceRecapModel>();
  final studentList = RxList<AttendanceStudentDetail>([]);

  final filterMode = 'all'.obs;
  final classrooms = RxList<ClassroomModel>([]);

  // BARU: Menggunakan ID bukan Title
  final selectedClassroomId = RxnString();

  final searchController = TextEditingController();
  final searchQuery = ''.obs;

  @override
  void onInit() {
    super.onInit();
    _fetchClassrooms();
    _fetchSessionsAndRecap();
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  void changeDate(DateTime newDate) {
    selectedDate.value = newDate;
    _fetchSessionsAndRecap();
  }

  void changeSession(String? sessionId) {
    if (selectedSessionId.value == sessionId) return;
    selectedSessionId.value = sessionId;
    filterMode.value = 'all';
    selectedClassroomId.value = null;
    searchQuery.value = '';
    searchController.clear();
    _fetchRecapDataOnly();
  }

  void changeFilter(String mode) => filterMode.value = mode;
  void changeClassroom(String? classId) => selectedClassroomId.value = classId;
  void searchStudent(String query) => searchQuery.value = query;

  List<AttendanceStudentDetail> get filteredStudents {
    List<AttendanceStudentDetail> list = studentList.toList();

    if (filterMode.value != 'all') {
      list = list.where((s) => s.finalStatus == filterMode.value).toList();
    }

    // Memfilter menggunakan classroomId
    if (selectedClassroomId.value != null && selectedClassroomId.value!.isNotEmpty) {
      list = list.where((s) => s.classroomId == selectedClassroomId.value).toList();
    }

    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();
      list = list.where((s) => s.name.toLowerCase().contains(query)).toList();
    }

    return list;
  }

  Future<void> _fetchClassrooms() async {
    try {
      final fetchedClasses = await AcademyService.getClassroom();
      classrooms.assignAll(fetchedClasses);
    } catch (e) {
      debugPrint("Error fetching classrooms: $e");
    }
  }

  Future<void> _fetchSessionsAndRecap() async {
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
      selectedClassroomId.value = null;
      searchQuery.value = '';
      searchController.clear();

      await _fetchRecapDataOnly();
    } catch (e) {
      debugPrint("Error fetching sessions: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchRecapDataOnly() async {
    isLoading.value = true;
    try {
      final dateId = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final docId = selectedSessionId.value ?? dateId;
      final docSnap = await dbRefs.institutionAttendanceRecapRef.doc(docId).get();

      if (docSnap.exists) {
        final recap = InstitutionAttendanceRecapModel.fromFirestore(docSnap);
        currentRecap.value = recap;
        final list = recap.attendanceData.values.toList();
        list.sort((a, b) => a.name.compareTo(b.name));
        studentList.assignAll(list);
      } else {
        currentRecap.value = null;
        studentList.clear();
      }
    } catch (e) {
      debugPrint("Error fetching recap: $e");
    } finally {
      await Future.delayed(const Duration(milliseconds: 300));
      isLoading.value = false;
    }
  }

  Future<void> compileAndRecapSession({bool isFinal = false}) async {
    isProcessingRecap.value = true;
    try {
      final dateId = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final sessionId = selectedSessionId.value;
      final docId = sessionId ?? dateId;

      QuerySnapshot liveRecords;
      if (sessionId == null) {
        liveRecords = await dbRefs.dailyAttendanceRecordsRef(dateId: dateId).get();
      } else {
        liveRecords = await dbRefs.customAttendanceRecordsRef(sessionId: sessionId).get();
      }

      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      QuerySnapshot admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();

      List<StudentAdmissionModel> activeStudents = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((student) => student.userId != null && student.userId!.isNotEmpty).toList();

      Map<String, AttendanceStudentDetail> compiledData = {};
      List<String> studentIds = [];
      int present = 0, late = 0, sick = 0, permit = 0, absent = 0;

      for (var student in activeStudents) {
        final studentId = student.userId!;
        studentIds.add(studentId);
        var liveDoc = liveRecords.docs.firstWhereOrNull((d) => d.id == studentId);
        var liveData = liveDoc?.data() as Map<String, dynamic>?;

        String finalStatus = liveData?['status'] ?? 'absent';
        if (finalStatus == 'present')
          present++;
        else if (finalStatus == 'late')
          late++;
        else if (finalStatus == 'sick')
          sick++;
        else if (finalStatus == 'permit')
          permit++;
        else
          absent++;

        compiledData[studentId] = AttendanceStudentDetail(
          name: student.name ?? 'Unknown',
          className: student.className ?? '-',
          classroomId: student.classroomId ?? '', // <--- BARU: Menyimpan classroom_id
          checkIn: CheckProcessDetail(
            time: liveData?['check_in_time'],
            status: liveData?['status'] ?? 'none',
            scanned: liveData?['scanned_by'] != null && liveData!['scanned_by'].toString().contains('Scanner'),
          ),
          checkOut: CheckProcessDetail(
            time: liveData?['check_out_time'],
            status: liveData?['check_out_time'] != null ? 'present' : 'none',
            scanned: liveData?['check_out_scanned_by'] != null,
          ),
          finalStatus: finalStatus,
          notes: liveData?['note'],
        );
      }

      final currentLogs = currentRecap.value?.recapLogs ?? [];
      currentLogs.add(
        RecapLog(
          action: isFinal ? 'final_recap' : 'initial_recap',
          userId: dbRefs.auth.currentUser?.uid ?? 'sys',
          userName: 'Admin / BK',
          timestamp: Timestamp.now(),
        ),
      );

      final recapModel = InstitutionAttendanceRecapModel(
        id: docId,
        title: sessionId == null ? "Rekap Harian" : "Rekap Event",
        date: Timestamp.fromDate(selectedDate.value),
        attendanceType: sessionId == null ? 'daily' : 'event',
        isFinalized: isFinal || (currentRecap.value?.isFinalized ?? false),
        totalStudents: activeStudents.length,
        presentCount: present,
        lateCount: late,
        sickCount: sick,
        permitCount: permit,
        absentCount: absent,
        attendanceData: compiledData,
        listStudentId: studentIds,
        recapLogs: currentLogs,
      );

      await dbRefs.institutionAttendanceRecapRef.doc(docId).set(recapModel.toFirestore(exceptNull: true));
      await _fetchRecapDataOnly();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Data berhasil direkap ke buku besar."), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal merekap: $e"), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      isProcessingRecap.value = false;
    }
  }
}
