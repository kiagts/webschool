import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
// Sesuaikan path import AttendanceRecordsScreen jika berbeda
import '../../../institution_attendance/views/attendance_records_screen.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

// --- MODEL INTERNAL UNTUK TAB SESI ---
class TeacherTodaySessionTab {
  final String? id;
  final String title;
  final Color color;
  final IconData icon;
  final CustomAttendanceSessionModel? eventModel;
  final AttendanceSpecialCaseModel? specialCaseModel;

  TeacherTodaySessionTab({
    this.id,
    required this.title,
    required this.color,
    required this.icon,
    this.eventModel,
    this.specialCaseModel,
  });
}

class TeacherTodayAttendanceOverviewController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  final isLoading = true.obs;
  final isSwitchingSession = false.obs;

  final availableSessions = RxList<TeacherTodaySessionTab>([]);
  final selectedSessionId = RxnString();

  List<StudentAdmissionModel> allActiveStudents = [];

  final totalTargetStudents = 0.obs;
  final presentCount = 0.obs;
  final lateCount = 0.obs;

  // --- Tambahkan variabel ini untuk menyimpan subscription Stream ---
  StreamSubscription<QuerySnapshot>? _recordsSubscription;

  int get absentCount {
    int count = totalTargetStudents.value - (presentCount.value + lateCount.value);
    return count < 0 ? 0 : count;
  }

  @override
  void onInit() {
    super.onInit();
    fetchTodayOverview();
  }

  @override
  void onClose() {
    // Batalkan listener saat widget/controller dihancurkan
    _recordsSubscription?.cancel();
    super.onClose();
  }

  Future<void> fetchTodayOverview() async {
    isLoading.value = true;
    try {
      final today = DateTime.now();
      final startOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day));
      final endOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day, 23, 59, 59));
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      final admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
      allActiveStudents = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

      List<TeacherTodaySessionTab> tabs = [];

      final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();
      AttendanceSpecialCaseModel? specialCase;
      if (specialSnap.docs.isNotEmpty) {
        specialCase = AttendanceSpecialCaseModel.fromFirestore(specialSnap.docs.first);
      }

      if (specialCase != null && specialCase.isHoliday && !specialCase.allowDailyAttendance) {
        tabs.add(
          TeacherTodaySessionTab(
            id: null,
            title: specialCase.title ?? 'Libur Nasional',
            color: Colors.redAccent,
            icon: EvaIcons.calendarOutline,
            specialCaseModel: specialCase,
          ),
        );
      } else {
        tabs.add(
          TeacherTodaySessionTab(
            id: null,
            title: specialCase != null ? (specialCase.title ?? 'Aturan Khusus') : "Jadwal Harian",
            color: Colors.green,
            icon: EvaIcons.checkmarkCircle2Outline,
            specialCaseModel: specialCase,
          ),
        );
      }

      final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();
      for (var doc in eventSnap.docs) {
        final event = CustomAttendanceSessionModel.fromFirestore(doc);
        if (event.targetParticipants == 'teacher') continue;

        tabs.add(
          TeacherTodaySessionTab(
            id: event.id,
            title: event.title,
            color: Colors.blue,
            icon: EvaIcons.starOutline,
            eventModel: event,
          ),
        );
      }

      availableSessions.assignAll(tabs);

      if (tabs.isNotEmpty) {
        await switchSession(tabs.first.id);
      }
    } catch (e) {
      debugPrint("Error fetching today's overview: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> switchSession(String? sessionId) async {
    if (selectedSessionId.value == sessionId && !isLoading.value) return;

    selectedSessionId.value = sessionId;
    isSwitchingSession.value = true;

    // Batalkan stream sebelumnya jika user berpindah tab
    await _recordsSubscription?.cancel();

    try {
      final selectedTab = availableSessions.firstWhereOrNull((tab) => tab.id == sessionId);
      if (selectedTab == null) {
        isSwitchingSession.value = false;
        return;
      }

      int targetCount = 0;

      if (sessionId == null) {
        final sc = selectedTab.specialCaseModel;
        if (sc != null && sc.isHoliday && !sc.allowDailyAttendance) {
          targetCount = 0;
        } else if (sc != null && sc.participantType == 'classroom' && sc.participantIds != null) {
          targetCount = allActiveStudents.where((s) => sc.participantIds!.contains(s.classroomId)).length;
        } else {
          targetCount = allActiveStudents.length;
        }
      } else {
        final ev = selectedTab.eventModel;
        if (ev != null) {
          if (ev.targetParticipants == 'selected_groups' && ev.targetGroupIds != null) {
            targetCount = allActiveStudents.where((s) => ev.targetGroupIds!.contains(s.classroomId)).length;
          } else {
            targetCount = allActiveStudents.length;
          }
        }
      }

      totalTargetStudents.value = targetCount;

      final dateStr = DateFormat('dd-MM-yyyy').format(DateTime.now());
      Query query;

      if (sessionId == null) {
        query = dbRefs.dailyAttendanceRecordsRef(dateId: dateStr);
      } else {
        query = dbRefs.customAttendanceRecordsRef(sessionId: sessionId);
      }

      // --- Gunakan snapshots().listen() untuk Real-time Updates ---
      _recordsSubscription = query.snapshots().listen(
        (recordsSnap) {
          int tempPresent = 0;
          int tempLate = 0;

          for (var doc in recordsSnap.docs) {
            final record = AttendanceRecordModel.fromFirestore(doc as DocumentSnapshot<Map<String, dynamic>>);
            if (record.status == 'present' || record.status == 'early' || record.status == 'late_checkout') {
              tempPresent++;
            } else if (record.status == 'late' || record.status == 'late_and_early') {
              tempLate++;
            }
          }

          presentCount.value = tempPresent;
          lateCount.value = tempLate;

          if (isSwitchingSession.value) {
            isSwitchingSession.value = false;
          }
        },
        onError: (error) {
          debugPrint("Error on real-time stream overview: $error");
          isSwitchingSession.value = false;
        },
      );
    } catch (e) {
      debugPrint("Error switching session stats: $e");
      isSwitchingSession.value = false;
    }
  }
}

// ============================================================================
// UBAH MENJADI STATEFUL WIDGET
// ============================================================================
class TeacherTodayAttendanceOverviewCard extends StatefulWidget {
  const TeacherTodayAttendanceOverviewCard({super.key});

  @override
  State<TeacherTodayAttendanceOverviewCard> createState() => _TeacherTodayAttendanceOverviewCardState();
}

class _TeacherTodayAttendanceOverviewCardState extends State<TeacherTodayAttendanceOverviewCard> {
  late TeacherTodayAttendanceOverviewController controller;

  @override
  void initState() {
    super.initState();
    // Inisialisasi controller
    controller = Get.put(TeacherTodayAttendanceOverviewController());
  }

  @override
  void dispose() {
    // Hapus controller dari memori untuk mencegah memory leak
    Get.delete<TeacherTodayAttendanceOverviewController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Obx(() {
        if (controller.isLoading.value) {
          return const Padding(
            padding: EdgeInsets.all(40.0),
            child: LoadingAnimationWidget(height: 25),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Kehadiran Hari Ini", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(
                          DateFormat('EEEE, dd MMM yyyy').format(DateTime.now()),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => AppRoutes.pushGlobalScreen(child: const AttendanceRecordsScreen()),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              "Records",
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
            ),

            if (controller.availableSessions.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SizedBox(
                  height: 36,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: controller.availableSessions.length,
                    separatorBuilder: (context, index) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final tab = controller.availableSessions[index];
                      final isSelected = controller.selectedSessionId.value == tab.id;

                      return GestureDetector(
                        onTap: () => controller.switchSession(tab.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected ? tab.color.withOpacity(0.15) : Theme.of(context).dividerColor.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? tab.color.withOpacity(0.5) : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(tab.icon, size: 14, color: isSelected ? tab.color : Theme.of(context).disabledColor),
                              const SizedBox(width: 6),
                              Text(
                                tab.title,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                  color: isSelected ? tab.color : Theme.of(context).disabledColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: controller.availableSessions.first.color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(controller.availableSessions.first.icon, size: 14, color: controller.availableSessions.first.color),
                      const SizedBox(width: 6),
                      Text(
                        controller.availableSessions.first.title,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: controller.availableSessions.first.color),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 12),

            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor.withOpacity(0.03),
                borderRadius: BorderRadius.circular(16),
              ),
              child: controller.isSwitchingSession.value
                  ? const SizedBox(
                      height: 50,
                      child: Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatItem(context, "Hadir", controller.presentCount.value, Colors.green),
                        _buildStatItem(context, "Terlambat", controller.lateCount.value, Colors.orange),
                        _buildStatItem(context, "Belum", controller.absentCount, Colors.redAccent),
                      ],
                    ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildStatItem(BuildContext context, String label, int value, Color color) {
    return Column(
      children: [
        Text(
          value.toString(),
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.onSurface),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
