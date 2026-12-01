import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

// --- DATA CLASS UNTUK RIWAYAT PER SESI ---
class SessionAttendanceDetail {
  final DateTime date;
  final String title;
  final String type;
  final String finalStatus;
  final String? notes;
  final DateTime? inTime;
  final DateTime? outTime;
  final Map<String, SlotAttendanceDetail>? slots;
  final Map<String, ClassSlotMetadata>? slotMetadata;

  SessionAttendanceDetail({
    required this.date,
    required this.title,
    required this.type,
    required this.finalStatus,
    this.notes,
    this.inTime,
    this.outTime,
    this.slots,
    this.slotMetadata,
  });
}

class StudentAttendanceReportController extends GetxController {
  final BuildContext context;
  StudentAttendanceReportController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = true.obs;
  final selectedDateRange = Rxn<drp.DateRange>();

  // Data Riwayat Siswa & Filter Status
  final historyList = RxList<SessionAttendanceDetail>([]);
  final selectedStatusFilter = 'all'.obs;

  // Statistik Akumulasi Harian
  final totalPresent = 0.obs;
  final totalEarly = 0.obs;
  final totalLate = 0.obs;
  final totalLateAndEarly = 0.obs;
  final totalPermission = 0.obs;
  final totalSick = 0.obs;
  final totalAbsent = 0.obs;
  final totalSessions = 0.obs;

  // Statistik Akumulasi Per-Slot Jam Pelajaran
  final totalSlotPresent = 0.obs;
  final totalSlotPermission = 0.obs;
  final totalSlotSick = 0.obs;
  final totalSlotAbsent = 0.obs;

  double get attendancePercentage {
    if (totalSessions.value == 0) return 0.0;
    final int attended = totalPresent.value + totalEarly.value + totalLate.value + totalLateAndEarly.value;
    return (attended / totalSessions.value) * 100;
  }

  double get slotAttendancePercentage {
    final int totalSlots = totalSlotPresent.value + totalSlotPermission.value + totalSlotSick.value + totalSlotAbsent.value;
    if (totalSlots == 0) return 0.0;
    return (totalSlotPresent.value / totalSlots) * 100;
  }

  List<SessionAttendanceDetail> get filteredHistoryList {
    final filter = selectedStatusFilter.value;
    if (filter == 'all') return historyList;
    return historyList.where((item) {
      if (filter == 'late') {
        return item.finalStatus == 'late' || item.finalStatus == 'late_and_early';
      }
      if (filter == 'early') {
        return item.finalStatus == 'early' || item.finalStatus == 'late_and_early';
      }
      return item.finalStatus == filter;
    }).toList();
  }

  @override
  void onInit() {
    super.onInit();
    final today = DateTime.now();
    selectedDateRange.value = drp.DateRange(
      today.subtract(const Duration(days: 30)),
      today,
    );
    _fetchMyAttendance();
  }

  void updateDateRange(drp.DateRange range) {
    selectedDateRange.value = range;
    _fetchMyAttendance();
  }

  Future<void> _fetchMyAttendance() async {
    if (selectedDateRange.value == null) return;

    final String myUserId = userController.userData.value?.id ?? '';
    if (myUserId.isEmpty) return;

    isLoading.value = true;
    try {
      final DateTime start = selectedDateRange.value!.start;
      final DateTime end = selectedDateRange.value!.end;
      final startTs = Timestamp.fromDate(
        DateTime(start.year, start.month, start.day, 0, 0, 0),
      );
      final endTs = Timestamp.fromDate(
        DateTime(end.year, end.month, end.day, 23, 59, 59),
      );

      final snap = await dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startTs).where('date', isLessThanOrEqualTo: endTs).where('is_finalized', isEqualTo: true).get();

      final recaps = snap.docs.map((d) => InstitutionAttendanceRecapModel.fromFirestore(d)).toList()..sort((a, b) => b.date.compareTo(a.date));

      final List<SessionAttendanceDetail> tempHistory = [];
      int p = 0, e = 0, l = 0, le = 0, s = 0, perm = 0, a = 0, total = 0;
      int sp = 0, ss = 0, sperm = 0, sa = 0;

      for (var recap in recaps) {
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
              slots: detail.slots,
              slotMetadata: recap.slotMetadata,
            ),
          );

          if (detail.finalStatus == 'present') {
            p++;
          } else if (detail.finalStatus == 'early') {
            e++;
          } else if (detail.finalStatus == 'late') {
            l++;
          } else if (detail.finalStatus == 'late_and_early') {
            le++;
          } else if (detail.finalStatus == 'sick') {
            s++;
          } else if (detail.finalStatus == 'permission') {
            perm++;
          } else if (detail.finalStatus == 'absent') {
            a++;
          }

          if (detail.finalStatus != 'none' && detail.finalStatus != '-') {
            total++;
          }

          if (detail.slots.isNotEmpty) {
            for (final slot in detail.slots.values) {
              String eff = slot.status;
              if (eff == 'none' || eff == 'not_set' || eff.trim().isEmpty) {
                eff = detail.finalStatus;
              }
              if (eff == 'present' || eff == 'late' || eff == 'early' || eff == 'late_and_early') {
                sp++;
              } else if (eff == 'sick') {
                ss++;
              } else if (eff == 'permission') {
                sperm++;
              } else if (eff == 'absent') {
                sa++;
              }
            }
          }
        }
      }

      historyList.assignAll(tempHistory);
      totalPresent.value = p;
      totalEarly.value = e;
      totalLate.value = l;
      totalLateAndEarly.value = le;
      totalSick.value = s;
      totalPermission.value = perm;
      totalAbsent.value = a;
      totalSessions.value = total;

      totalSlotPresent.value = sp;
      totalSlotSick.value = ss;
      totalSlotPermission.value = sperm;
      totalSlotAbsent.value = sa;
    } catch (e) {
      debugPrint("Fetch My Attendance Error: $e");
    } finally {
      isLoading.value = false;
    }
  }
}
