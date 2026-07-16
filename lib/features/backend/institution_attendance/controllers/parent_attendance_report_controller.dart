// parent_attendance_report_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';

// --- DATA CLASS UNTUK RIWAYAT PER SESI ---
class SessionAttendanceDetail {
  final DateTime date;
  final String title;
  final String type;
  final String finalStatus;
  final String? notes;
  final DateTime? inTime;
  final DateTime? outTime;

  SessionAttendanceDetail({
    required this.date,
    required this.title,
    required this.type,
    required this.finalStatus,
    this.notes,
    this.inTime,
    this.outTime,
  });
}

class ParentAttendanceReportController extends GetxController {
  final BuildContext context;
  ParentAttendanceReportController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isFetchingAttendance = false.obs;

  final selectedDateRange = Rxn<drp.DateRange>();

  // Relasi Anak (Bisa lebih dari 1)
  final linkedStudents = RxList<StudentAdmissionModel>([]);
  final selectedStudent = Rxn<StudentAdmissionModel>();

  // Data Riwayat Anak yang Dipilih
  final historyList = RxList<SessionAttendanceDetail>([]);

  // Statistik Akumulasi
  final totalPresent = 0.obs;
  final totalEarly = 0.obs;
  final totalLate = 0.obs;
  final totalPermission = 0.obs;
  final totalSick = 0.obs;
  final totalAbsent = 0.obs;
  final totalSessions = 0.obs;

  double get attendancePercentage {
    if (totalSessions.value == 0) return 0.0;
    int attended = totalPresent.value + totalEarly.value + totalLate.value;
    return (attended / totalSessions.value) * 100;
  }

  @override
  void onInit() {
    super.onInit();
    final today = DateTime.now();
    // Default: Ambil data 30 hari terakhir
    selectedDateRange.value = drp.DateRange(today.subtract(const Duration(days: 30)), today);
    _initializeData();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    try {
      await _fetchLinkedStudents();
      if (linkedStudents.isNotEmpty) {
        selectedStudent.value = linkedStudents.first;
        await _fetchAttendanceForSelectedStudent();
      }
    } catch (e) {
      debugPrint("Init Parent Attendance Error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchLinkedStudents() async {
    final parentId = userController.userData.value?.id;
    if (parentId == null) return;

    try {
      // 1. Ambil dokumen relasi parent-student berdasarkan parentId
      final parentSnap = await dbRefs.studentParentRef.where('parent_id', isEqualTo: parentId).get();
      if (parentSnap.docs.isEmpty) return;

      // 2. Ekstrak dan kumpulkan semua studentId ke dalam sebuah List
      List<String> childIds = [];
      for (var doc in parentSnap.docs) {
        final parentData = StudentParentModel.fromFirestore(doc);
        if (parentData.studentId != null && parentData.studentId!.isNotEmpty) {
          childIds.add(parentData.studentId!);
        }
      }

      if (childIds.isEmpty) return;

      // 3. CHUNKING LOGIC: Pecah array menjadi potongan maksimal 10 elemen
      List<StudentAdmissionModel> allLinkedStudents = [];

      for (var i = 0; i < childIds.length; i += 10) {
        int end = (i + 10 < childIds.length) ? i + 10 : childIds.length;
        List<String> chunk = childIds.sublist(i, end);

        // PERBAIKAN: Gunakan field 'user_id', bukan FieldPath.documentId
        final studentSnap = await dbRefs.studentAdmissionRef.where('user_id', whereIn: chunk).where('admission_status', isEqualTo: 'active').get();

        // Tambahkan hasilnya ke list utama
        allLinkedStudents.addAll(studentSnap.docs.map((d) => StudentAdmissionModel.fromFirestore(d)));
      }

      // Masukkan semua data yang berhasil diambil dan digabungkan ke state RxList
      linkedStudents.assignAll(allLinkedStudents);
    } catch (e) {
      debugPrint("Fetch Linked Students Error: $e");
    }
  }

  void changeSelectedStudent(StudentAdmissionModel student) {
    if (selectedStudent.value?.id == student.id) return;
    selectedStudent.value = student;
    _fetchAttendanceForSelectedStudent();
  }

  void updateDateRange(drp.DateRange range) {
    selectedDateRange.value = range;
    _fetchAttendanceForSelectedStudent();
  }

  Future<void> _fetchAttendanceForSelectedStudent() async {
    if (selectedDateRange.value == null || selectedStudent.value == null) return;

    final targetStudentId = selectedStudent.value!.userId;
    if (targetStudentId == null || targetStudentId.isEmpty) return;

    isFetchingAttendance.value = true;
    try {
      DateTime start = selectedDateRange.value!.start;
      DateTime end = selectedDateRange.value!.end;
      final startTs = Timestamp.fromDate(DateTime(start.year, start.month, start.day, 0, 0, 0));
      final endTs = Timestamp.fromDate(DateTime(end.year, end.month, end.day, 23, 59, 59));

      // Orang tua HANYA boleh melihat data yang sudah di-finalisasi oleh sekolah
      final snap = await dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startTs).where('date', isLessThanOrEqualTo: endTs).where('is_finalized', isEqualTo: true).get();

      final recaps = snap.docs.map((d) => InstitutionAttendanceRecapModel.fromFirestore(d)).toList();
      recaps.sort((a, b) => b.date.compareTo(a.date)); // Terbaru di atas

      List<SessionAttendanceDetail> tempHistory = [];
      int p = 0, e = 0, l = 0, s = 0, perm = 0, a = 0, total = 0;

      for (var recap in recaps) {
        if (recap.attendanceData.containsKey(targetStudentId)) {
          final detail = recap.attendanceData[targetStudentId]!;

          tempHistory.add(
            SessionAttendanceDetail(
              date: recap.date.toDate(),
              title: recap.title,
              type: recap.attendanceType,
              finalStatus: detail.finalStatus,
              notes: detail.notes,
              inTime: detail.checkIn.time?.toDate(),
              outTime: detail.checkOut.time?.toDate(),
            ),
          );

          if (detail.finalStatus == 'present')
            p++;
          else if (detail.finalStatus == 'early')
            e++;
          else if (detail.finalStatus == 'late')
            l++;
          else if (detail.finalStatus == 'sick')
            s++;
          else if (detail.finalStatus == 'permission')
            perm++;
          else if (detail.finalStatus == 'absent')
            a++;

          if (detail.finalStatus != 'none' && detail.finalStatus != '-') total++;
        }
      }

      historyList.assignAll(tempHistory);
      totalPresent.value = p;
      totalEarly.value = e;
      totalLate.value = l;
      totalSick.value = s;
      totalPermission.value = perm;
      totalAbsent.value = a;
      totalSessions.value = total;
    } catch (e) {
      debugPrint("Fetch Child Attendance Error: $e");
    } finally {
      isFetchingAttendance.value = false;
    }
  }
}
