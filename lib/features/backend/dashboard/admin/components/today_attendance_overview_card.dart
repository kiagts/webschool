import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

// Import untuk navigasi dan target screen
import 'package:skulhub/config/routes/app_routes.dart';
import '../../../institution_attendance/views/attendance_recap_screen.dart';

// Import model dan controller global
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

// ============================================================================
// 1. CONTROLLER
// ============================================================================
class TodayAttendanceOverviewController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  final isLoading = true.obs;

  // --- Data Status Hari Ini ---
  final todaySpecialCase = Rxn<AttendanceSpecialCaseModel>();
  final todayEvents = RxList<CustomAttendanceSessionModel>([]);

  // --- Statistik Harian ---
  final totalStudents = 0.obs;
  final presentCount = 0.obs;
  final lateCount = 0.obs;

  int get absentCount => totalStudents.value - (presentCount.value + lateCount.value);

  @override
  void onInit() {
    super.onInit();
    fetchTodayOverview();
  }

  Future<void> fetchTodayOverview() async {
    isLoading.value = true;
    try {
      final today = DateTime.now();
      final dateStr = DateFormat('dd-MM-yyyy').format(today);
      final startOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day));
      final endOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day, 23, 59, 59));
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      // 1. Cek Special Case (Libur / Pengecualian)
      final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();
      if (specialSnap.docs.isNotEmpty) {
        todaySpecialCase.value = AttendanceSpecialCaseModel.fromFirestore(specialSnap.docs.first);
      }

      // 2. Cek Event Custom Hari Ini
      final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();
      todayEvents.value = eventSnap.docs.map((doc) => CustomAttendanceSessionModel.fromFirestore(doc)).toList();

      // 3. Hitung Total Siswa Aktif dari Admission
      final admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
      int activeCount = 0;
      for (var doc in admissionSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        if (data['user_id'] != null && data['user_id'].toString().isNotEmpty) {
          activeCount++;
        }
      }
      totalStudents.value = activeCount;

      // 4. Hitung Record Kehadiran Hari Ini
      final recordsSnap = await dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).get();
      int tempPresent = 0;
      int tempLate = 0;
      for (var doc in recordsSnap.docs) {
        final record = AttendanceRecordModel.fromFirestore(doc);
        if (record.status == 'present') tempPresent++;
        if (record.status == 'late') tempLate++;
      }
      presentCount.value = tempPresent;
      lateCount.value = tempLate;
    } catch (e) {
      debugPrint("Error fetching today's overview: $e");
    } finally {
      isLoading.value = false;
    }
  }
}

// ============================================================================
// 2. UI WIDGET (CARD) DENGAN DESIGN MODERN COMPACT
// ============================================================================
class TodayAttendanceOverviewCard extends StatefulWidget {
  const TodayAttendanceOverviewCard({super.key});

  @override
  State<TodayAttendanceOverviewCard> createState() => _TodayAttendanceOverviewCardState();
}

class _TodayAttendanceOverviewCardState extends State<TodayAttendanceOverviewCard> {
  late TodayAttendanceOverviewController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(TodayAttendanceOverviewController());
  }

  @override
  void dispose() {
    Get.delete<TodayAttendanceOverviewController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Obx(() {
        if (controller.isLoading.value) {
          return const Padding(
            padding: EdgeInsets.all(32.0),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- HEADER DENGAN TOMBOL COMPACT DI KANAN ATAS ---
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Judul & Tanggal
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("Kehadiran Hari Ini", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(
                            DateFormat('dd MMM yyyy').format(DateTime.now()),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                          ),
                        ],
                      ),

                      // --- TOMBOL MODERN COMPACT (FLOAT KANAN ATAS) ---
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            AppRoutes.pushGlobalScreen(child: const AttendanceRecapScreen());
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "Kelola Absensi",
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                ),
                                const SizedBox(width: 4),
                                Icon(EvaIcons.arrowIosForwardOutline, size: 16, color: Theme.of(context).primaryColor),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildStatusBadges(),
                ],
              ),
            ),

            Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.1)),

            // --- BODY: STATISTIK ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  Expanded(child: _buildStatItem("Hadir", controller.presentCount.value, Colors.green)),
                  Container(height: 30, width: 1, color: Theme.of(context).dividerColor.withOpacity(0.2)),
                  Expanded(child: _buildStatItem("Terlambat", controller.lateCount.value, Colors.orange)),
                  Container(height: 30, width: 1, color: Theme.of(context).dividerColor.withOpacity(0.2)),
                  Expanded(child: _buildStatItem("Belum Absen", controller.absentCount, Colors.redAccent)),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildStatusBadges() {
    final specialCase = controller.todaySpecialCase.value;
    final events = controller.todayEvents;

    List<Widget> badges = [];

    // 1. Cek Libur Nasional
    if (specialCase != null && specialCase.isHoliday && !specialCase.allowDailyAttendance) {
      badges.add(_buildBadge("Libur: ${specialCase.title ?? 'Nasional'}", Colors.redAccent, EvaIcons.calendarOutline));
    } else {
      // 2. Jika tidak libur, tampilkan Harian Rutin
      badges.add(_buildBadge("Jadwal Normal Aktif", Colors.green, EvaIcons.checkmarkCircle2Outline));

      // 3. Tambahkan info jika ada peringatan khusus (Pulang cepat, dll)
      if (specialCase != null && !specialCase.isHoliday) {
        badges.add(_buildBadge("Pengecualian: ${specialCase.type.replaceAll('_', ' ')}", Colors.orange, EvaIcons.alertCircleOutline));
      }
    }

    // 4. Tambahkan info jika ada Acara / Event
    if (events.isNotEmpty) {
      badges.add(_buildBadge("${events.length} Event Berlangsung", Colors.blue, EvaIcons.starOutline));
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: badges,
    );
  }

  Widget _buildBadge(String text, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, int value, Color color) {
    return Column(
      children: [
        Text(
          value.toString(),
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
        ),
      ],
    );
  }
}
