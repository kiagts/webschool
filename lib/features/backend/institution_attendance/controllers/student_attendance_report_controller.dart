import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import 'package:skulhub/controller/user_controller.dart';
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

class StudentAttendanceReportController extends GetxController {
  final BuildContext context;
  StudentAttendanceReportController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = true.obs;
  final selectedDateRange = Rxn<drp.DateRange>();

  // Data Riwayat Siswa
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
    // Default: Ambil data 30 hari terakhir untuk siswa
    selectedDateRange.value = drp.DateRange(today.subtract(const Duration(days: 30)), today);
    _fetchMyAttendance();
  }

  void updateDateRange(drp.DateRange range) {
    selectedDateRange.value = range;
    _fetchMyAttendance();
  }

  Future<void> _fetchMyAttendance() async {
    if (selectedDateRange.value == null) return;

    // Ambil ID User yang sedang login
    final String myUserId = userController.userData.value?.id ?? '';
    if (myUserId.isEmpty) return;

    isLoading.value = true;
    try {
      DateTime start = selectedDateRange.value!.start;
      DateTime end = selectedDateRange.value!.end;
      final startTs = Timestamp.fromDate(DateTime(start.year, start.month, start.day, 0, 0, 0));
      final endTs = Timestamp.fromDate(DateTime(end.year, end.month, end.day, 23, 59, 59));

      // Ambil data rekapitulasi yang sudah final di rentang tanggal
      final snap = await dbRefs.institutionAttendanceRecapRef
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThanOrEqualTo: endTs)
          .where('is_finalized', isEqualTo: true) // Hanya tampilkan yang sudah di-finalisasi sekolah
          .get();

      final recaps = snap.docs.map((d) => InstitutionAttendanceRecapModel.fromFirestore(d)).toList();
      recaps.sort((a, b) => b.date.compareTo(a.date)); // Urutkan dari yang terbaru (Descending)

      List<SessionAttendanceDetail> tempHistory = [];
      int p = 0, e = 0, l = 0, s = 0, perm = 0, a = 0, total = 0;

      for (var recap in recaps) {
        // Cek apakah data siswa ini ada di dalam rekap tersebut
        if (recap.attendanceData.containsKey(myUserId)) {
          final detail = recap.attendanceData[myUserId]!;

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
      debugPrint("Fetch My Attendance Error: $e");
    } finally {
      isLoading.value = false;
    }
  }
}
