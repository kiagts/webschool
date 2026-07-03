import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/constans/app_constants.dart';

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class StudentTodaySessionTab {
  final String id;
  final String title;
  final Color color;
  final IconData icon;
  final bool isHoliday;
  final String? holidayMessage;

  StudentTodaySessionTab({
    required this.id,
    required this.title,
    required this.color,
    required this.icon,
    this.isHoliday = false,
    this.holidayMessage,
  });
}

class StudentTodayAttendanceController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isSwitchingSession = false.obs;

  final availableSessions = RxList<StudentTodaySessionTab>([]);
  final selectedSessionId = RxString('');

  final activeSessionTitle = ''.obs;
  final todayAttendanceStatus = 'Belum Absen'.obs;
  final todayCheckInTime = RxnString();
  final todayCheckOutTime = RxnString();

  // PERBAIKAN: Deklarasi tipe eksplisit Rx<Color> agar warna custom Hex diterima
  final todayAttendanceColor = Rx<Color>(Colors.grey);

  // State Khusus Libur
  final isHolidayState = false.obs;
  final holidayMessageState = ''.obs;

  StreamSubscription<DocumentSnapshot>? _attendanceSubscription;

  @override
  void onInit() {
    super.onInit();
    fetchTodaySessions();
  }

  @override
  void onClose() {
    _attendanceSubscription?.cancel();
    super.onClose();
  }

  Future<void> fetchTodaySessions() async {
    isLoading.value = true;
    try {
      final studentId = userController.userData.value?.id;
      if (studentId == null) return;

      final today = DateTime.now();
      final startOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day));
      final endOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day, 23, 59, 59));

      final classrooms = await AcademyService.getStudentClassroom(studentId);
      final myClassIds = classrooms.map((c) => c.id).whereType<String>().toList();

      List<StudentTodaySessionTab> tabs = [];

      bool isHoliday = false;
      String dailyTitle = 'Absensi Harian';
      String holidayMessage = 'Today is Free!';

      // 1. CEK LIBUR NASIONAL / ACARA KHUSUS
      final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

      AttendanceSpecialCaseModel? validSpecialCase;
      for (var doc in specialSnap.docs) {
        final sc = AttendanceSpecialCaseModel.fromFirestore(doc);
        if (sc.appliesGlobally || sc.isForAllStudents) {
          validSpecialCase = sc;
          break;
        } else if (sc.participantType == 'classroom') {
          if ((sc.participantIds ?? []).any((id) => myClassIds.contains(id))) {
            validSpecialCase = sc;
            break;
          }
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
        // 2. CEK JADWAL RUTIN (AKHIR PEKAN)
        final rulesSnap = await dbRefs.attendanceRuleRef.get();
        if (rulesSnap.exists) {
          final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);
          final dayName = DateFormat('EEEE').format(today).toLowerCase();
          final ruleForToday = rules.studentRule.dailyRules[dayName];

          if (ruleForToday == null || !ruleForToday.isActive) {
            isHoliday = true;
            dailyTitle = 'Libur Akhir Pekan';
            holidayMessage = 'Jadwal rutin sekolah tutup di hari libur.';
          }
        }
      }

      // 3. PUSH TAB HARIAN
      if (isHoliday) {
        tabs.add(
          StudentTodaySessionTab(
            id: 'daily',
            title: dailyTitle,
            color: const Color(0xFF4CAF50),
            icon: EvaIcons.smilingFaceOutline,
            isHoliday: true,
            holidayMessage: holidayMessage,
          ),
        );
      } else {
        tabs.add(
          StudentTodaySessionTab(
            id: 'daily',
            title: dailyTitle,
            color: Colors.green,
            icon: EvaIcons.clockOutline,
            isHoliday: false,
          ),
        );
      }

      // 4. CEK EVENT ATTENDANCE
      final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

      for (var doc in eventSnap.docs) {
        final ev = CustomAttendanceSessionModel.fromFirestore(doc);
        if (ev.isClosed) continue; // Abaikan event tertutup

        bool isParticipant = false;
        if (ev.targetParticipants == 'all' || ev.targetParticipants == 'student') {
          isParticipant = true;
        } else if (ev.targetParticipants == 'selected_groups') {
          isParticipant = (ev.targetGroupIds ?? []).any((id) => myClassIds.contains(id));
        }

        if (isParticipant) {
          tabs.add(
            StudentTodaySessionTab(
              id: ev.id,
              title: ev.title,
              color: Colors.blue,
              icon: EvaIcons.starOutline,
              isHoliday: false,
            ),
          );
        }
      }

      availableSessions.assignAll(tabs);

      if (tabs.isNotEmpty) {
        await switchSession(tabs.first.id);
      }
    } catch (e) {
      debugPrint("Error fetching student today sessions: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> switchSession(String sessionId) async {
    if (selectedSessionId.value == sessionId && !isLoading.value) return;

    selectedSessionId.value = sessionId;
    isSwitchingSession.value = true;

    await _attendanceSubscription?.cancel();

    try {
      final studentId = userController.userData.value?.id;
      if (studentId == null) {
        isSwitchingSession.value = false;
        return;
      }

      final selectedTab = availableSessions.firstWhereOrNull((tab) => tab.id == sessionId);
      if (selectedTab != null) {
        activeSessionTitle.value = selectedTab.title;
        isHolidayState.value = selectedTab.isHoliday;
        holidayMessageState.value = selectedTab.holidayMessage ?? '';
      }

      // Jika tab yang diklik adalah Libur, tidak perlu memantau database real-time.
      if (isHolidayState.value) {
        todayAttendanceStatus.value = 'Libur';
        todayAttendanceColor.value = const Color(0xFF4CAF50);
        todayCheckInTime.value = null;
        todayCheckOutTime.value = null;
        isSwitchingSession.value = false;
        return;
      }

      final today = DateTime.now();
      final dateStr = DateFormat('dd-MM-yyyy').format(today);

      DocumentReference docRef = sessionId == 'daily' ? dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).doc(studentId) : dbRefs.customAttendanceRecordsRef(sessionId: sessionId).doc(studentId);

      _attendanceSubscription = docRef.snapshots().listen(
        (doc) {
          if (doc.exists) {
            final record = AttendanceRecordModel.fromFirestore(doc as DocumentSnapshot<Map<String, dynamic>>);

            if (record.status == 'present') {
              todayAttendanceStatus.value = 'Tepat Waktu';
              todayAttendanceColor.value = Colors.green;
            } else if (record.status == 'late' || record.status == 'late_and_early') {
              todayAttendanceStatus.value = 'Terlambat';
              todayAttendanceColor.value = Colors.orange;
            } else if (record.status == 'absent') {
              todayAttendanceStatus.value = 'Alpa (Belum Hadir)';
              todayAttendanceColor.value = Colors.red;
            } else if (record.status == 'early') {
              todayAttendanceStatus.value = 'Pulang Cepat';
              todayAttendanceColor.value = Colors.orange;
            } else if (record.status == 'late_checkout') {
              todayAttendanceStatus.value = 'Lembur';
              todayAttendanceColor.value = Colors.purple;
            } else {
              todayAttendanceStatus.value = record.status.toUpperCase();
              todayAttendanceColor.value = Colors.blue;
            }

            todayCheckInTime.value = record.checkInTime != null ? DateFormat('HH:mm').format(record.checkInTime!.toDate()) : null;
            todayCheckOutTime.value = record.checkOutTime != null ? DateFormat('HH:mm').format(record.checkOutTime!.toDate()) : null;
          } else {
            todayAttendanceStatus.value = 'Belum Absen';
            todayAttendanceColor.value = Colors.grey;
            todayCheckInTime.value = null;
            todayCheckOutTime.value = null;
          }

          if (isSwitchingSession.value) {
            isSwitchingSession.value = false;
          }
        },
        onError: (error) {
          debugPrint("Error on real-time stream: $error");
          isSwitchingSession.value = false;
        },
      );
    } catch (e) {
      debugPrint("Error switching session stats: $e");
      isSwitchingSession.value = false;
    }
  }
}

class StudentTodayAttendanceCard extends StatelessWidget {
  const StudentTodayAttendanceCard({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(StudentTodayAttendanceController());

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(kBorderRadius),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 4)),
        ],
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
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
              padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? 16 : 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Kehadiran Anda Hari Ini", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(
                        DateFormat('EEEE, dd MMM yyyy').format(DateTime.now()),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: controller.todayAttendanceColor.value.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      controller.todayAttendanceStatus.value,
                      style: TextStyle(color: controller.todayAttendanceColor.value, fontWeight: FontWeight.w500, fontSize: 9),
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
                    padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? 20 : 10),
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
                padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? 16 : 10, vertical: 4),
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
            Container(
              margin: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? 16 : 10).copyWith(top: 8),
              child: controller.isSwitchingSession.value
                  ? const SizedBox(
                      height: 60,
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
                            controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : "Tidak ada absensi yang perlu dilakukan.",
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    )
                  // TAMPILAN NORMAL JIKA BUKAN HARI LIBUR (JAM MASUK & PULANG)
                  : Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Jam Masuk",
                                  style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(EvaIcons.logInOutline, size: 16, color: controller.todayCheckInTime.value != null ? Colors.green : Colors.grey),
                                    const SizedBox(width: 6),
                                    Text(
                                      controller.todayCheckInTime.value ?? '--:--',
                                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Jam Pulang",
                                  style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(EvaIcons.logOutOutline, size: 16, color: controller.todayCheckOutTime.value != null ? Colors.orange : Colors.grey),
                                    const SizedBox(width: 6),
                                    Text(
                                      controller.todayCheckOutTime.value ?? '--:--',
                                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      }),
    );
  }
}
