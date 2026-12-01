// today_attendance_overview_card.dart

import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../../../institution_attendance/views/attendance_records_screen.dart';

class TodaySessionTab {
  final String id;
  final String title;
  final Color color;
  final IconData icon;

  final bool isHoliday;
  final String? holidayMessage;

  final CustomAttendanceSessionModel? eventModel;
  final AttendanceSpecialCaseModel? specialCaseModel;

  TodaySessionTab({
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

class TodayAttendanceOverviewController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  final isLoading = true.obs;
  final isSwitchingSession = false.obs;

  final availableSessions = RxList<TodaySessionTab>([]);
  final selectedSessionId = RxString('');

  List<StudentAdmissionModel> allActiveStudents = [];

  final totalTargetStudents = 0.obs;
  final presentCount = 0.obs;
  final lateCount = 0.obs;

  final isHolidayState = false.obs;
  final holidayMessageState = ''.obs;

  StreamSubscription<QuerySnapshot>? _recordsSubscription;

  TodaySessionTab? get currentTab => availableSessions.firstWhereOrNull(
    (tab) => tab.id == selectedSessionId.value,
  );

  int get absentCount {
    int count = totalTargetStudents.value - (presentCount.value + lateCount.value);
    return count < 0 ? 0 : count;
  }

  double get attendanceRate {
    if (totalTargetStudents.value <= 0) return 0.0;
    final attended = presentCount.value + lateCount.value;
    return ((attended / totalTargetStudents.value) * 100).clamp(0.0, 100.0);
  }

  double get presentRatio {
    if (totalTargetStudents.value <= 0) return 0.0;
    return (presentCount.value / totalTargetStudents.value).clamp(0.0, 1.0);
  }

  double get lateRatio {
    if (totalTargetStudents.value <= 0) return 0.0;
    return (lateCount.value / totalTargetStudents.value).clamp(0.0, 1.0);
  }

  double get absentRatio {
    if (totalTargetStudents.value <= 0) return 0.0;
    return (absentCount / totalTargetStudents.value).clamp(0.0, 1.0);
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
        return Icons.nights_stay_outlined;
      case 'routine':
      case 'habit':
        return Icons.wb_sunny_outlined;
      case 'extracurricular':
        return Icons.emoji_events_outlined;
      default:
        return Icons.star_border;
    }
  }

  Future<void> fetchTodayOverview() async {
    isLoading.value = true;
    try {
      final today = DateTime.now();
      final startOfDay = Timestamp.fromDate(
        DateTime(today.year, today.month, today.day),
      );
      final endOfDay = Timestamp.fromDate(
        DateTime(today.year, today.month, today.day, 23, 59, 59),
      );
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      final results = await Future.wait([
        dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get(),
        dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get(),
        dbRefs.attendanceRuleRef.get(),
        dbRefs.customAttendancesRef.where('is_closed', isEqualTo: false).get(),
      ]);

      final admissionSnap = results[0] as QuerySnapshot;
      final specialSnap = results[1] as QuerySnapshot;
      final rulesSnap = results[2] as DocumentSnapshot;
      final eventSnap = results[3] as QuerySnapshot;

      allActiveStudents = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

      List<TodaySessionTab> tabs = [];

      bool isHoliday = false;
      String dailyTitle = AppHelper.translate("daily_attendance");
      String holidayMessage = AppHelper.translate("today_is_free");

      AttendanceSpecialCaseModel? validSpecialCase;
      for (var doc in specialSnap.docs) {
        final sc = AttendanceSpecialCaseModel.fromFirestore(doc);
        if (sc.appliesGlobally || sc.isForAllStudents || sc.participantType == 'classroom') {
          validSpecialCase = sc;
          break;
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
        final rules = InstitutionAttendanceModel.fromFirestore(rulesSnap);
        final dayName = DateFormat('EEEE', 'en_US').format(today).toLowerCase();

        final ruleForToday = rules.studentRule.dailyRules[dayName];

        if (ruleForToday == null || !ruleForToday.isActive) {
          isHoliday = true;
          dailyTitle = AppHelper.translate("weekend_holiday");
          holidayMessage = AppHelper.translate(
            "regular_schedule_closed_on_holidays",
          );
        }
      }

      if (isHoliday) {
        tabs.add(
          TodaySessionTab(
            id: 'daily',
            title: dailyTitle,
            color: const Color(0xFF51C790),
            icon: Icons.sentiment_satisfied_alt,
            isHoliday: true,
            holidayMessage: holidayMessage,
            specialCaseModel: validSpecialCase,
          ),
        );
      } else {
        tabs.add(
          TodaySessionTab(
            id: 'daily',
            title: dailyTitle,
            color: const Color(0xFF51C790),
            icon: Icons.check_circle_outline,
            specialCaseModel: validSpecialCase,
          ),
        );
      }

      // Mendukung Single Date, Date Range, & Recurring (diurutkan secara lokal)
      final List<CustomAttendanceSessionModel> activeEvents = [];
      for (var doc in eventSnap.docs) {
        final event = CustomAttendanceSessionModel.fromFirestore(doc);

        if (!event.isActiveOnDate(today)) continue;
        if (event.targetParticipants == 'teacher') continue;
        activeEvents.add(event);
      }
      activeEvents.sort((a, b) => a.startTime.compareTo(b.startTime));

      for (final event in activeEvents) {
        tabs.add(
          TodaySessionTab(
            id: event.id,
            title: event.title,
            color: _getEventColor(event.category),
            icon: _getEventIcon(event.category),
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
      final selectedTab = availableSessions.firstWhereOrNull(
        (tab) => tab.id == sessionId,
      );
      if (selectedTab == null) {
        isSwitchingSession.value = false;
        return;
      }

      isHolidayState.value = selectedTab.isHoliday;
      holidayMessageState.value = selectedTab.holidayMessage ?? '';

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
      final ev = selectedTab.eventModel;

      // Membaca dari subcollection tanggal jika kegiatan bertipe Rutin atau Date Range
      final Query query = sessionId == 'daily' ? dbRefs.dailyAttendanceRecordsRef(dateId: dateStr) : (ev != null ? ev.getRecordsCollection(dbRefs, dateStr) : dbRefs.customAttendanceRecordsRef(sessionId: sessionId));

      _recordsSubscription = query.snapshots().listen(
        (recordsSnap) {
          int tempPresent = 0;
          int tempLate = 0;

          for (var doc in recordsSnap.docs) {
            final record = AttendanceRecordModel.fromFirestore(
              doc as DocumentSnapshot<Map<String, dynamic>>,
            );
            final st = record.status.toLowerCase();
            final inSt = (record.checkInStatus ?? '').toLowerCase();

            if (st == 'late' || st == 'late_and_early' || inSt == 'late' || inSt == 'late_and_early') {
              tempLate++;
            } else if (st == 'present' || st == 'early' || st == 'late_checkout') {
              tempPresent++;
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
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.dividerColor.withOpacity(0.1),
          width: 1.0,
        ),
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
              border: Border(
                right: BorderSide(
                  color: Theme.of(context).dividerColor.withOpacity(0.04),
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
    const softAccent = Color(0xFF6C91F2);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("today_attendance_label"),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  DateFormat('dd MMM yyyy').format(DateTime.now()),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).disabledColor,
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                final activeEvent = controller.currentTab?.eventModel;
                if (activeEvent != null) {
                  // Jika sedang berada di tab Event / Custom Attendance, arahkan ke AttendanceRecordsScreen khusus mode Event
                  AppRoutes.pushGlobalScreen(
                    child: AttendanceRecordsScreen(
                      isEventMode: true,
                      initialSession: activeEvent,
                      initialSessionId: activeEvent.id,
                    ),
                  );
                } else {
                  // Jika sedang berada di tab Daily Attendance, arahkan ke AttendanceRecordsScreen khusus mode Daily
                  AppRoutes.pushGlobalScreen(
                    child: const AttendanceRecordsScreen(
                      isEventMode: false,
                    ),
                  );
                }
              },
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: softAccent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.receipt_long_outlined,
                      size: 12,
                      color: softAccent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      AppHelper.translate("records_label"),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: softAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
          decoration: BoxDecoration(
            color: controller.availableSessions.first.color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                controller.availableSessions.first.icon,
                size: 12,
                color: controller.availableSessions.first.color,
              ),
              const SizedBox(width: 6),
              Text(
                controller.availableSessions.first.title,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: controller.availableSessions.first.color,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: controller.availableSessions.map((tab) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _buildTabItem(context, tab),
            );
          }).toList(),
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

  Widget _buildTabItem(
    BuildContext context,
    TodaySessionTab tab, {
    bool isFullWidth = false,
  }) {
    final isSelected = controller.selectedSessionId.value == tab.id;
    final textWidget = Text(
      tab.title,
      style: TextStyle(
        fontSize: 10,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
        color: isSelected ? tab.color : Theme.of(context).disabledColor,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    return GestureDetector(
      onTap: () => controller.switchSession(tab.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? tab.color.withOpacity(0.08) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? tab.color.withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.05),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(
              tab.icon,
              size: 12,
              color: isSelected ? tab.color : Theme.of(context).disabledColor,
            ),
            const SizedBox(width: 6),
            if (isFullWidth) Expanded(child: textWidget) else textWidget,
          ],
        ),
      ),
    );
  }

  Widget _buildStatsContent(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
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
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.sentiment_satisfied_alt,
                  size: 26,
                  color: Color(0xFF51C790),
                ),
                const SizedBox(height: 8),
                Text(
                  AppHelper.translate("today_is_free"),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF51C790),
                  ),
                ),
                Text(
                  controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : AppHelper.translate("no_attendance_to_monitor"),
                  style: TextStyle(
                    fontSize: 10,
                    color: theme.disabledColor,
                  ),
                ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildStatItem(
                      context,
                      AppHelper.translate("present_status"),
                      controller.presentCount.value,
                      const Color(0xFF51C790),
                    ),
                    _buildStatItem(
                      context,
                      AppHelper.translate("late_status"),
                      controller.lateCount.value,
                      const Color(0xFFF9AC53),
                    ),
                    _buildStatItem(
                      context,
                      AppHelper.translate("absent_status"),
                      controller.absentCount,
                      const Color(0xFFFF7E84),
                    ),
                  ],
                ),
                if (controller.totalTargetStudents.value > 0) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 4,
                      width: double.infinity,
                      child: Row(
                        children: [
                          if (controller.presentCount.value > 0)
                            Expanded(
                              flex: math.max(
                                1,
                                (controller.presentRatio * 100).round(),
                              ),
                              child: Container(
                                color: const Color(0xFF51C790),
                              ),
                            ),
                          if (controller.lateCount.value > 0)
                            Expanded(
                              flex: math.max(
                                1,
                                (controller.lateRatio * 100).round(),
                              ),
                              child: Container(
                                color: const Color(0xFFF9AC53),
                              ),
                            ),
                          if (controller.absentCount > 0)
                            Expanded(
                              flex: math.max(
                                1,
                                (controller.absentRatio * 100).round(),
                              ),
                              child: Container(
                                color: const Color(0xFFFF7E84).withOpacity(0.28),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${controller.presentCount.value + controller.lateCount.value}/${controller.totalTargetStudents.value} ${AppHelper.translate("student_id")}',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                          color: theme.disabledColor,
                        ),
                      ),
                      Text(
                        '${controller.attendanceRate.toStringAsFixed(0)}% ${AppHelper.translate("present_status")}',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF51C790),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    String label,
    int value,
    Color color,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          value.toString(),
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w300,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 6),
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
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).disabledColor,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
