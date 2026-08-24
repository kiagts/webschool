import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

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

  final todayAttendanceColor = Rx<Color>(Colors.grey);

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
        final rulesSnap = await dbRefs.attendanceRuleRef.get();
        if (rulesSnap.exists) {
          final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);
          final dayName = DateFormat('EEEE', 'en_US').format(today).toLowerCase();
          final ruleForToday = rules.studentRule.dailyRules[dayName];

          if (ruleForToday == null || !ruleForToday.isActive) {
            isHoliday = true;
            dailyTitle = 'Libur Akhir Pekan';
            holidayMessage = 'Jadwal rutin sekolah tutup di hari libur.';
          }
        }
      }

      if (isHoliday) {
        tabs.add(
          StudentTodaySessionTab(
            id: 'daily',
            title: dailyTitle,
            color: const Color(0xFF51C790),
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
            color: const Color(0xFF51C790),
            icon: EvaIcons.clockOutline,
            isHoliday: false,
          ),
        );
      }

      final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

      for (var doc in eventSnap.docs) {
        final ev = CustomAttendanceSessionModel.fromFirestore(doc);
        if (ev.isClosed) continue;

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
              color: const Color(0xFF6C91F2),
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

      if (isHolidayState.value) {
        todayAttendanceStatus.value = 'Libur';
        todayAttendanceColor.value = const Color(0xFF51C790);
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
              todayAttendanceColor.value = const Color(0xFF51C790);
            } else if (record.status == 'late' || record.status == 'late_and_early') {
              todayAttendanceStatus.value = 'Terlambat';
              todayAttendanceColor.value = const Color(0xFFF9AC53);
            } else if (record.status == 'absent') {
              todayAttendanceStatus.value = 'Alpa (Belum Hadir)';
              todayAttendanceColor.value = const Color(0xFFFF7E84);
            } else if (record.status == 'early') {
              todayAttendanceStatus.value = 'Pulang Cepat';
              todayAttendanceColor.value = const Color(0xFFF9AC53);
            } else if (record.status == 'late_checkout') {
              todayAttendanceStatus.value = 'Lembur';
              todayAttendanceColor.value = const Color(0xFFA17AF2);
            } else {
              todayAttendanceStatus.value = record.status.toUpperCase();
              todayAttendanceColor.value = const Color(0xFF6C91F2);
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

class StudentTodayAttendanceCard extends StatefulWidget {
  const StudentTodayAttendanceCard({super.key});

  @override
  State<StudentTodayAttendanceCard> createState() => _StudentTodayAttendanceCardState();
}

class _StudentTodayAttendanceCardState extends State<StudentTodayAttendanceCard> {
  late StudentTodayAttendanceController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentTodayAttendanceController());
  }

  @override
  void dispose() {
    Get.delete<StudentTodayAttendanceController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.1), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.03),
            blurRadius: 16,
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

        if (isDesktop) {
          return _buildDesktopLayout(context);
        } else {
          return _buildMobileLayout(context);
        }
      }),
    );
  }

  Widget _buildDesktopLayout(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 4,
          child: Container(
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.04), width: 1.0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCardHeader(context),
                Expanded(child: _buildVerticalTabs(context)),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 5,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: _buildStatsContent(context),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCardHeader(context),
        _buildHorizontalTabs(context),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: _buildStatsContent(context),
        ),
      ],
    );
  }

  Widget _buildCardHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Kehadiran Hari Ini",
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 4),
          Text(
            DateFormat('EEEE, dd MMM yyyy').format(DateTime.now()),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: Theme.of(context).disabledColor),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalTabs(BuildContext context) {
    if (controller.availableSessions.isEmpty) return const SizedBox.shrink();
    if (controller.availableSessions.length == 1) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: controller.availableSessions.first.color.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(controller.availableSessions.first.icon, size: 12, color: controller.availableSessions.first.color),
              const SizedBox(width: 6),
              Text(
                controller.availableSessions.first.title,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: controller.availableSessions.first.color),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        height: 32,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: controller.availableSessions.length,
          separatorBuilder: (context, index) => const SizedBox(width: 8),
          itemBuilder: (context, index) => _buildTabItem(context, controller.availableSessions[index]),
        ),
      ),
    );
  }

  Widget _buildVerticalTabs(BuildContext context) {
    if (controller.availableSessions.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: controller.availableSessions.map((tab) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: _buildTabItem(context, tab, isFullWidth: true),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTabItem(BuildContext context, StudentTodaySessionTab tab, {bool isFullWidth = false}) {
    final isSelected = controller.selectedSessionId.value == tab.id;
    return GestureDetector(
      onTap: () => controller.switchSession(tab.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? tab.color.withOpacity(0.08) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: isSelected ? tab.color.withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.05), width: 1),
        ),
        child: Row(
          mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(tab.icon, size: 12, color: isSelected ? tab.color : Theme.of(context).disabledColor),
            const SizedBox(width: 6),
            Expanded(
              flex: isFullWidth ? 1 : 0,
              child: Text(
                tab.title,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: isSelected ? tab.color : Theme.of(context).disabledColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsContent(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04), width: 1),
      ),
      child: controller.isSwitchingSession.value
          ? const Center(child: SizedBox(height: 18, width: 18, child: LoadingAnimationWidget()))
          : controller.isHolidayState.value
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(EvaIcons.smilingFaceOutline, size: 26, color: Color(0xFF51C790)),
                const SizedBox(height: 8),
                const Text(
                  "Today is Free!",
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF51C790)),
                ),
                Text(controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : "Tidak ada jadwal absensi.", style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildStatItem(context, "Jam Masuk", controller.todayCheckInTime.value ?? '--:--', Colors.green),
                _buildStatItem(context, "Status", controller.todayAttendanceStatus.value, controller.todayAttendanceColor.value, isStatus: true),
                _buildStatItem(context, "Jam Pulang", controller.todayCheckOutTime.value ?? '--:--', Colors.orange),
              ],
            ),
    );
  }

  Widget _buildStatItem(BuildContext context, String label, String value, Color color, {bool isStatus = false}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isStatus)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              value,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
            ),
          )
        else
          Text(
            value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w300, color: Theme.of(context).colorScheme.onSurface),
          ),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isStatus)
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            Text(
              label,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
            ),
          ],
        ),
      ],
    );
  }
}
