// student_today_attendance_card.dart

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class StudentTodaySessionTab {
  final String id;
  final String title;
  final Color color;
  final IconData icon;
  final bool isHoliday;
  final String? holidayMessage;
  final bool requireCheckOut;
  final CustomAttendanceSessionModel? eventModel;

  StudentTodaySessionTab({
    required this.id,
    required this.title,
    required this.color,
    required this.icon,
    this.isHoliday = false,
    this.holidayMessage,
    this.requireCheckOut = true,
    this.eventModel,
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
  final activeSessionRequireCheckOut = true.obs;
  final todayAttendanceStatus = AppHelper.translate("not_yet_attended").obs;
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

  Color _getEventColor(String category) {
    switch (category) {
      case 'prayer':
        return const Color(0xFF10B981);
      case 'routine':
      case 'habit':
        return const Color(0xFF0EA5E9);
      case 'extracurricular':
        return const Color(0xFF8B5CF6);
      default:
        return const Color(0xFF6C91F2);
    }
  }

  IconData _getEventIcon(String category) {
    switch (category) {
      case 'prayer':
        return EvaIcons.moonOutline;
      case 'routine':
      case 'habit':
        return EvaIcons.sunOutline;
      case 'extracurricular':
        return EvaIcons.awardOutline;
      default:
        return EvaIcons.starOutline;
    }
  }

  Future<void> fetchTodaySessions() async {
    isLoading.value = true;
    try {
      final studentId = userController.userData.value?.id;
      if (studentId == null) return;

      final today = DateTime.now();
      final startOfDay = Timestamp.fromDate(
        DateTime(today.year, today.month, today.day),
      );
      final endOfDay = Timestamp.fromDate(
        DateTime(today.year, today.month, today.day, 23, 59, 59),
      );

      // Jalankan query ke Firestore secara paralel (Mengambil seluruh event aktif
      // agar mendukung Satu Tanggal, Rentang Tanggal / Date Range, dan Jadwal Rutin / Recurring)
      final results = await Future.wait<dynamic>([
        AcademyService.getStudentClassroom(studentId),
        dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get(),
        dbRefs.attendanceRuleRef.get(),
        dbRefs.customAttendancesRef.where('is_closed', isEqualTo: false).get(),
      ]);

      final classrooms = results[0] as List<ClassroomModel>;
      final specialSnap = results[1] as QuerySnapshot;
      final rulesSnap = results[2] as DocumentSnapshot;
      final eventSnap = results[3] as QuerySnapshot;

      final myClassIds = classrooms.map((c) => c.id).whereType<String>().toList();

      List<StudentTodaySessionTab> tabs = [];

      bool isHoliday = false;
      String dailyTitle = AppHelper.translate("daily_attendance");
      String holidayMessage = AppHelper.translate("today_is_free");

      AttendanceSpecialCaseModel? validSpecialCase;
      for (var doc in specialSnap.docs) {
        final sc = AttendanceSpecialCaseModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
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
          dailyTitle = validSpecialCase.title ?? AppHelper.translate("holiday_title");
          holidayMessage = validSpecialCase.note ?? validSpecialCase.description ?? AppHelper.translate("today_is_free");
        } else {
          dailyTitle = validSpecialCase.title ?? AppHelper.translate("special_daily_attendance");
        }
      } else if (rulesSnap.exists) {
        final rules = InstitutionAttendanceModel.fromFirestore(
          rulesSnap as DocumentSnapshot<Map<String, dynamic>>,
        );
        final effectiveStudentRule = rules.getStudentRuleForClasses(myClassIds);
        final dayName = DateFormat('EEEE', 'en_US').format(today).toLowerCase();
        final ruleForToday = effectiveStudentRule.dailyRules[dayName];

        if (ruleForToday == null || !ruleForToday.isActive) {
          isHoliday = true;
          dailyTitle = AppHelper.translate("weekend_holiday");
          holidayMessage = AppHelper.translate(
            "regular_schedule_closed_on_holidays",
          );
        }
      }

      tabs.add(
        StudentTodaySessionTab(
          id: 'daily',
          title: dailyTitle,
          color: const Color(0xFF51C790),
          icon: isHoliday ? EvaIcons.smilingFaceOutline : EvaIcons.clockOutline,
          isHoliday: isHoliday,
          holidayMessage: isHoliday ? holidayMessage : null,
          requireCheckOut: true,
        ),
      );

      for (var doc in eventSnap.docs) {
        final ev = CustomAttendanceSessionModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        if (!ev.isActiveOnDate(today)) continue;

        bool isParticipant = false;
        if (ev.targetParticipants == 'all' || ev.targetParticipants == 'student') {
          isParticipant = true;
        } else if (ev.targetParticipants == 'selected_groups') {
          isParticipant = (ev.targetGroupIds ?? []).any(
            (id) => myClassIds.contains(id),
          );
        }

        if (isParticipant) {
          tabs.add(
            StudentTodaySessionTab(
              id: ev.id,
              title: ev.title,
              color: _getEventColor(ev.category),
              icon: _getEventIcon(ev.category),
              isHoliday: false,
              requireCheckOut: ev.requireCheckOut,
              eventModel: ev,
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

      final selectedTab = availableSessions.firstWhereOrNull(
        (tab) => tab.id == sessionId,
      );
      if (selectedTab != null) {
        activeSessionTitle.value = selectedTab.title;
        activeSessionRequireCheckOut.value = selectedTab.requireCheckOut;
        isHolidayState.value = selectedTab.isHoliday;
        holidayMessageState.value = selectedTab.holidayMessage ?? '';
      }

      if (isHolidayState.value) {
        todayAttendanceStatus.value = AppHelper.translate("holiday_title");
        todayAttendanceColor.value = const Color(0xFF51C790);
        todayCheckInTime.value = null;
        todayCheckOutTime.value = null;
        isSwitchingSession.value = false;
        return;
      }

      final today = DateTime.now();
      final dateStr = DateFormat('dd-MM-yyyy').format(today);
      final ev = selectedTab?.eventModel;

      // Membaca dari subcollection tanggal jika kegiatan bertipe Rutin atau Date Range (`ev.getRecordsCollection`)
      final DocumentReference docRef = sessionId == 'daily' ? dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).doc(studentId) : (ev != null ? ev.getRecordsCollection(dbRefs, dateStr).doc(studentId) : dbRefs.customAttendanceRecordsRef(sessionId: sessionId).doc(studentId));

      _attendanceSubscription = docRef.snapshots().listen(
        (doc) {
          if (doc.exists) {
            final record = AttendanceRecordModel.fromFirestore(
              doc as DocumentSnapshot<Map<String, dynamic>>,
            );
            final st = record.status.toLowerCase();
            final inSt = (record.checkInStatus ?? '').toLowerCase();

            if (st == 'late' || st == 'late_and_early' || inSt == 'late' || inSt == 'late_and_early') {
              todayAttendanceStatus.value = AppHelper.translate("late_status");
              todayAttendanceColor.value = const Color(0xFFF9AC53);
            } else if (st == 'present') {
              todayAttendanceStatus.value = AppHelper.translate("on_time");
              todayAttendanceColor.value = const Color(0xFF51C790);
            } else if (st == 'absent') {
              todayAttendanceStatus.value = AppHelper.translate(
                "absent_not_attended",
              );
              todayAttendanceColor.value = const Color(0xFFFF7E84);
            } else if (st == 'early') {
              todayAttendanceStatus.value = AppHelper.translate("early_leave");
              todayAttendanceColor.value = const Color(0xFFF9AC53);
            } else if (st == 'late_checkout') {
              todayAttendanceStatus.value = AppHelper.translate("overtime");
              todayAttendanceColor.value = const Color(0xFFA17AF2);
            } else if (st == 'sick') {
              todayAttendanceStatus.value = 'Sakit';
              todayAttendanceColor.value = const Color(0xFFF9AC53);
            } else if (st == 'permission') {
              todayAttendanceStatus.value = 'Izin';
              todayAttendanceColor.value = const Color(0xFF6C91F2);
            } else {
              todayAttendanceStatus.value = record.status.toUpperCase();
              todayAttendanceColor.value = const Color(0xFF6C91F2);
            }

            todayCheckInTime.value = record.checkInTime != null ? DateFormat('HH:mm').format(record.checkInTime!.toDate()) : null;
            todayCheckOutTime.value = record.checkOutTime != null ? DateFormat('HH:mm').format(record.checkOutTime!.toDate()) : null;
          } else {
            todayAttendanceStatus.value = AppHelper.translate(
              "not_yet_attended",
            );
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
        border: Border.all(
          color: theme.dividerColor.withOpacity(0.08),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.015),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Obx(() {
        if (controller.isLoading.value) {
          return const Padding(
            padding: EdgeInsets.all(36.0),
            child: Center(child: LoadingAnimationWidget(height: 22)),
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
              border: Border(
                right: BorderSide(
                  color: Theme.of(context).dividerColor.withOpacity(0.05),
                  width: 1.0,
                ),
              ),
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
            padding: const EdgeInsets.all(14.0),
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
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
          child: _buildStatsContent(context),
        ),
      ],
    );
  }

  Widget _buildCardHeader(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate("today_attendance_label"),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            DateFormat('EEEE, dd MMM yyyy').format(DateTime.now()),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w400,
              color: theme.disabledColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalTabs(BuildContext context) {
    if (controller.availableSessions.isEmpty) return const SizedBox.shrink();
    if (controller.availableSessions.length == 1) {
      final first = controller.availableSessions.first;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: first.color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(first.icon, size: 11, color: first.color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  first.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: first.color,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        height: 30,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: controller.availableSessions.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (context, index) => _buildTabItem(
            context,
            controller.availableSessions[index],
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalTabs(BuildContext context) {
    if (controller.availableSessions.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: controller.availableSessions.map((tab) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 6.0),
            child: _buildTabItem(context, tab, isFullWidth: true),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTabItem(
    BuildContext context,
    StudentTodaySessionTab tab, {
    bool isFullWidth = false,
  }) {
    final isSelected = controller.selectedSessionId.value == tab.id;
    return GestureDetector(
      onTap: () => controller.switchSession(tab.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? tab.color.withOpacity(0.08) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.45),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? tab.color.withOpacity(0.28) : Theme.of(context).dividerColor.withOpacity(0.05),
          ),
        ),
        child: Row(
          mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(
              tab.icon,
              size: 11,
              color: isSelected ? tab.color : Theme.of(context).disabledColor,
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: isFullWidth ? 1 : 0,
              child: Text(
                tab.title,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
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
    final theme = Theme.of(context);
    final bool requireOut = controller.activeSessionRequireCheckOut.value;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.dividerColor.withOpacity(0.04),
          width: 1,
        ),
      ),
      child: controller.isSwitchingSession.value
          ? const Center(
              child: SizedBox(
                height: 18,
                width: 18,
                child: LoadingAnimationWidget(),
              ),
            )
          : controller.isHolidayState.value
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  EvaIcons.smilingFaceOutline,
                  size: 24,
                  color: Color(0xFF51C790),
                ),
                const SizedBox(height: 6),
                Text(
                  AppHelper.translate("today_is_free"),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF51C790),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : AppHelper.translate("no_attendance_schedule"),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: theme.disabledColor),
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _buildStatItem(
                    context,
                    AppHelper.translate("check_in_time"),
                    controller.todayCheckInTime.value ?? '--:--',
                    const Color(0xFF51C790),
                  ),
                ),
                Expanded(
                  child: _buildStatItem(
                    context,
                    AppHelper.translate("status_label_short"),
                    controller.todayAttendanceStatus.value,
                    controller.todayAttendanceColor.value,
                    isStatus: true,
                  ),
                ),
                if (requireOut)
                  Expanded(
                    child: _buildStatItem(
                      context,
                      AppHelper.translate("check_out_time"),
                      controller.todayCheckOutTime.value ?? '--:--',
                      const Color(0xFFF9AC53),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    String label,
    String value,
    Color color, {
    bool isStatus = false,
  }) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isStatus)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          )
        else
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w400,
              color: theme.colorScheme.onSurface,
            ),
          ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!isStatus)
              Container(
                width: 5.5,
                height: 5.5,
                margin: const EdgeInsets.only(right: 5),
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w400,
                  color: theme.disabledColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
