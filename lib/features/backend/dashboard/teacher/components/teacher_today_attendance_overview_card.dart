import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import '../../../institution_attendance/views/attendance_records_screen.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

// --- MODEL INTERNAL UNTUK TAB SESI ---
class TeacherTodaySessionTab {
  final String id;
  final String title;
  final Color color;
  final IconData icon;

  final bool isHoliday;
  final String? holidayMessage;

  final CustomAttendanceSessionModel? eventModel;
  final AttendanceSpecialCaseModel? specialCaseModel;

  TeacherTodaySessionTab({
    required this.id,
    required this.title,
    required this.color,
    required this.icon,
    this.isHoliday = false,
    this.holidayMessage,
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
  final selectedSessionId = RxString('');

  List<StudentAdmissionModel> allActiveStudents = [];

  final totalTargetStudents = 0.obs;
  final presentCount = 0.obs;
  final lateCount = 0.obs;

  // State Khusus Libur
  final isHolidayState = false.obs;
  final holidayMessageState = ''.obs;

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

      // Fetch semua murid yang aktif untuk populasi data
      final admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
      allActiveStudents = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

      List<TeacherTodaySessionTab> tabs = [];

      bool isHoliday = false;
      String dailyTitle = 'Absensi Harian';
      String holidayMessage = 'Today is Free!';

      // 1. CEK LIBUR NASIONAL / ACARA KHUSUS DARI SPECIAL CASES
      final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

      AttendanceSpecialCaseModel? validSpecialCase;
      for (var doc in specialSnap.docs) {
        final sc = AttendanceSpecialCaseModel.fromFirestore(doc);
        // Karena ini Dashboard Murid, kita cek yang menargetkan Murid
        if (sc.appliesGlobally || sc.isForAllStudents || sc.participantType == 'classroom') {
          validSpecialCase = sc;
          break;
        }
      }

      if (validSpecialCase != null) {
        if (!validSpecialCase.allowDailyAttendance) {
          isHoliday = true;
          dailyTitle = validSpecialCase.title ?? 'Holiday';
          holidayMessage = validSpecialCase.note ?? validSpecialCase.description ?? 'Today is Free!';
        } else {
          dailyTitle = validSpecialCase.title ?? 'Absensi Harian (Khusus)';
        }
      } else {
        // 2. JIKA TIDAK ADA SPECIAL CASE, CEK JADWAL RUTIN SEKOLAH (AKHIR PEKAN)
        final rulesSnap = await dbRefs.attendanceRuleRef.get();
        if (rulesSnap.exists) {
          final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);
          final dayName = DateFormat('EEEE').format(today).toLowerCase();

          // Mengecek jadwal RUTIN SISWA, karena kita memantau siswa
          final ruleForToday = rules.studentRule.dailyRules[dayName];

          if (ruleForToday == null || !ruleForToday.isActive) {
            isHoliday = true;
            dailyTitle = 'Libur Akhir Pekan';
            holidayMessage = 'Jadwal rutin sekolah tutup di hari libur.';
          }
        }
      }

      // 3. TAMBAHKAN TAB HARIAN (LIBUR / AKTIF)
      if (isHoliday) {
        tabs.add(
          TeacherTodaySessionTab(
            id: 'daily',
            title: dailyTitle,
            color: const Color(0xFF4CAF50),
            icon: EvaIcons.smilingFaceOutline,
            isHoliday: true,
            holidayMessage: holidayMessage,
            specialCaseModel: validSpecialCase,
          ),
        );
      } else {
        tabs.add(
          TeacherTodaySessionTab(
            id: 'daily',
            title: dailyTitle,
            color: Colors.green,
            icon: EvaIcons.clockOutline,
            specialCaseModel: validSpecialCase,
          ),
        );
      }

      // 4. CEK EVENT ATTENDANCE
      final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

      for (var doc in eventSnap.docs) {
        final event = CustomAttendanceSessionModel.fromFirestore(doc);

        // Lewati jika Event ditutup atau ini khusus event guru (kita memantau murid)
        if (event.isClosed) continue;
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

  Future<void> switchSession(String sessionId) async {
    if (selectedSessionId.value == sessionId && !isLoading.value) return;

    selectedSessionId.value = sessionId;
    isSwitchingSession.value = true;

    await _recordsSubscription?.cancel();

    try {
      final selectedTab = availableSessions.firstWhereOrNull((tab) => tab.id == sessionId);
      if (selectedTab == null) {
        isSwitchingSession.value = false;
        return;
      }

      // Menerapkan UI State
      isHolidayState.value = selectedTab.isHoliday;
      holidayMessageState.value = selectedTab.holidayMessage ?? '';

      // Jika Libur, Matikan Pencarian Database
      if (isHolidayState.value) {
        totalTargetStudents.value = 0;
        presentCount.value = 0;
        lateCount.value = 0;
        isSwitchingSession.value = false;
        return;
      }

      int targetCount = 0;

      if (sessionId == 'daily') {
        final sc = selectedTab.specialCaseModel;
        if (sc != null && sc.participantType == 'classroom' && sc.participantIds != null) {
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
      Query query = sessionId == 'daily' ? dbRefs.dailyAttendanceRecordsRef(dateId: dateStr) : dbRefs.customAttendanceRecordsRef(sessionId: sessionId);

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
// WIDGET UI UTAMA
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
    controller = Get.put(TeacherTodayAttendanceOverviewController());
  }

  @override
  void dispose() {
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
                        const Text("Pemantauan Absensi", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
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
            else if (controller.availableSessions.isNotEmpty)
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
                  // TAMPILAN JIKA SESI INI ADALAH HARI LIBUR
                  : controller.isHolidayState.value
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4CAF50).withOpacity(0.05),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF4CAF50).withOpacity(0.15)),
                      ),
                      child: Column(
                        children: [
                          const Icon(EvaIcons.smilingFaceOutline, size: 40, color: Color(0xFF4CAF50)),
                          const SizedBox(height: 12),
                          const Text(
                            "Today is Free!",
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF4CAF50)),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : "Tidak ada absensi murid yang perlu dipantau hari ini.",
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    )
                  // TAMPILAN NORMAL (STATISTIK ABSENSI)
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
