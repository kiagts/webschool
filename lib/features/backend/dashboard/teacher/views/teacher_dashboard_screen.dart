import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import '../../announcement_tile_component.dart';
import 'package:intl/intl.dart';

import '../controllers/teacher_dashboard_controller.dart';
import 'package:skulhub/models/activity/activity.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final controller = Get.put(TeacherDashboardController());

  @override
  void dispose() {
    super.dispose();
    Get.delete<TeacherDashboardController>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).canvasColor : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _mobileBuilder(),
        tabletBuilder: (context, constraints) => _tabletBuilder(),
        desktopBuilder: (context, constraints) => _desktopBuilder(),
      ),
    );
  }

  // --- Layout Builders ---

  Widget _mobileBuilder() {
    return StickyHeader(
      child: CustomScrollView(
        slivers: [
          const MobileSliverAppbar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSummaryGrid(crossAxisCount: 2),
                  const SizedBox(height: kSpacing),
                  _buildActiveActivitiesSection(),
                  const SizedBox(height: kSpacing),
                  _buildTimelineSection(),
                  const SizedBox(height: kSpacing),
                  AnnouncementTilePage(),
                  const SizedBox(height: kSpacing),
                  _buildCalendarSection(),
                  const SafeArea(top: false, child: SizedBox.shrink()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabletBuilder() {
    return Column(
      children: [
        const MobileAppbar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSummaryGrid(crossAxisCount: 4),
                const SizedBox(height: kSpacing * 2),

                _buildActiveActivitiesSection(),
                const SizedBox(height: kSpacing * 2),

                // Row 2: Announcements
                AnnouncementTilePage(),
                const SizedBox(height: kSpacing * 2),

                // Row 1: Schedule + Calendar
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: _buildTimelineSection()),
                    const SizedBox(width: kSpacing * 2),
                    Expanded(flex: 3, child: _buildCalendarSection()),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _desktopBuilder() {
    return Column(
      children: [
        const DesktopAppBar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSummaryGrid(crossAxisCount: 4),
                const SizedBox(height: kSpacing * 2),

                _buildActiveActivitiesSection(),
                const SizedBox(height: kSpacing * 2),

                // Row 2: Announcements
                AnnouncementTilePage(),
                const SizedBox(height: kSpacing * 2),

                // Row 1: Schedule + Calendar
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: _buildTimelineSection()),
                    const SizedBox(width: kSpacing * 2),
                    Expanded(flex: 3, child: _buildCalendarSection()),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --- Components ---

  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final selectedDate = controller.selectedDate.value;
      final dayName = DateFormat('EEE', 'en_US').format(selectedDate);

      final stats = [
        _StatData(AppHelper.translate('teacher_dashboard.sessions_title', args: [dayName]), controller.totalClassesSelectedDay.value.toString(), EvaIcons.bellOutline, [const Color(0xFF6A82FB), const Color(0xFFFC5C7D)]),
        _StatData(AppHelper.translate('teacher_dashboard.remaining'), controller.pendingClassesSelectedDay.value.toString(), EvaIcons.clockOutline, [const Color(0xFF11998e), const Color(0xFF38ef7d)]),
        _StatData(AppHelper.translate('teacher_dashboard.my_subjects'), controller.totalSubjects.value.toString(), EvaIcons.bookOpenOutline, [const Color(0xFFFF9966), const Color(0xFFFF5E62)]),
        _StatData(AppHelper.translate('teacher_dashboard.classrooms'), controller.totalClassrooms.value.toString(), EvaIcons.gridOutline, [const Color(0xFF8360c3), const Color(0xFF2ebf91)]),
      ];

      return LayoutBuilder(
        builder: (context, constraints) {
          double width = (constraints.maxWidth - (kSpacing * (crossAxisCount - 1))) / crossAxisCount;
          double itemWidth = (width > 150) ? width : constraints.maxWidth;

          return Wrap(
            spacing: kSpacing,
            runSpacing: kSpacing,
            children: stats.map((stat) => _buildStatCard(stat, itemWidth)).toList(),
          );
        },
      );
    });
  }

  Widget _buildStatCard(_StatData stat, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: stat.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: stat.colors.last.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(stat.icon, color: Colors.white, size: 24),
          const SizedBox(height: 15),
          Text(
            stat.value,
            style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          Text(stat.title, style: const TextStyle(color: Colors.white70, fontSize: 14)),
        ],
      ),
    );
  }

  // --- Timeline Section ---
  Widget _buildTimelineSection() {
    return Container(
      height: 550,
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Date Picker
          Obx(() {
            final dateString = DateFormat('EEE, dd MMM yyyy').format(controller.selectedDate.value);
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(AppHelper.translate('teacher_dashboard.my_schedule'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                TextButton.icon(
                  icon: const Icon(EvaIcons.calendarOutline, size: 16),
                  label: Text(
                    dateString,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _pickDate(context),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            );
          }),

          const SizedBox(height: 15),

          // Scrollable Content
          Expanded(
            child: Obx(() {
              if ((controller.isLoading.value && controller.scheduleSlots.isEmpty) || controller.updatingDate.value) {
                return const LoadingAnimationWidget();
              }
              if (controller.scheduleSlots.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Symbols.coffee_rounded, size: 48, color: Colors.grey.shade300),
                      const SizedBox(height: 10),
                      Text(AppHelper.translate('teacher_dashboard.no_classes'), style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(top: 5, bottom: 20),
                itemCount: controller.scheduleSlots.length,
                itemBuilder: (context, index) {
                  final slot = controller.scheduleSlots[index];
                  final isLast = index == controller.scheduleSlots.length - 1;
                  return _buildTimelineItem(slot, isLast);
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      controller.updateSelectedDate(picked);
    }
  }

  Widget _buildTimelineItem(TeacherScheduleSlotData slot, bool isLast) {
    // 1. Determine Status Colors & Config (Clean Logic)
    Color accentColor;
    Color badgeBgColor;
    Color badgeTextColor;
    String statusText;
    IconData statusIcon;

    // Logic: Priority is "Current" -> then "Attendance Check" -> then "Standard Status"
    if (slot.status == ScheduleStatus.inProgress) {
      accentColor = const Color(0xFF00B4DB); // Bright Blue
      badgeBgColor = const Color(0xFFE1F5FE);
      badgeTextColor = const Color(0xFF0288D1);
      statusText = AppHelper.translate('teacher_dashboard.happening_now');
      statusIcon = EvaIcons.radioButtonOn;
    } else if (slot.isAttendanceTaken) {
      accentColor = const Color(0xFF00C853); // Green
      badgeBgColor = const Color(0xFFE8F5E9);
      badgeTextColor = const Color(0xFF2E7D32);
      statusText = AppHelper.translate('teacher_dashboard.attendance_submitted');
      statusIcon = EvaIcons.checkmarkCircle2;
    } else if (slot.status == ScheduleStatus.passed && !slot.isAttendanceTaken) {
      accentColor = const Color(0xFFFF9800); // Orange/Warning
      badgeBgColor = const Color(0xFFFFF3E0);
      badgeTextColor = const Color(0xFFEF6C00);
      statusText = AppHelper.translate('teacher_dashboard.attendance_missing');
      statusIcon = EvaIcons.alertTriangleOutline;
    } else {
      // Upcoming
      accentColor = const Color(0xFF9E9E9E); // Grey/Neutral
      badgeBgColor = const Color(0xFFF5F5F5);
      badgeTextColor = const Color(0xFF616161);
      statusText = AppHelper.translate('teacher_dashboard.upcoming');
      statusIcon = EvaIcons.clockOutline;
    }

    // Dim the card slightly if it's purely historical (passed & done)
    final double cardOpacity = (slot.status == ScheduleStatus.passed && slot.isAttendanceTaken) ? 0.8 : 1.0;

    return IntrinsicHeight(
      child: Opacity(
        opacity: cardOpacity,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch, // Stretch to match height
          children: [
            // --- 1. Time Column ---
            SizedBox(
              width: 70,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    slot.timeRange.startTime.format(context),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: slot.status == ScheduleStatus.inProgress ? accentColor : Theme.of(context).textTheme.bodyMedium?.color,
                    ),
                  ),
                  Text(
                    slot.timeRange.endTime.format(context),
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 12),

            // --- 2. Timeline Line & Dot ---
            Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 2),
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(
                      color: slot.status == ScheduleStatus.inProgress ? accentColor : Colors.grey.shade300,
                      width: slot.status == ScheduleStatus.inProgress ? 3 : 2,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: Colors.grey.shade200,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                    ),
                  ),
              ],
            ),

            const SizedBox(width: 12),

            // --- 3. Clean Modern Card ---
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20.0),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.withOpacity(0.15)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        // Accent Strip (Left Border)
                        Container(
                          width: 4,
                          color: accentColor,
                        ),

                        // Content
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Subject Title
                                Text(
                                  slot.subjectName,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),

                                // Classroom
                                Row(
                                  children: [
                                    Icon(EvaIcons.mapOutline, size: 14, color: Colors.grey.shade500),
                                    const SizedBox(width: 4),
                                    Text(
                                      slot.classroomName,
                                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 12),

                                // Status Badge / Chip
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: badgeBgColor,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(statusIcon, size: 14, color: badgeTextColor),
                                      const SizedBox(width: 6),
                                      Text(
                                        statusText.toUpperCase(),
                                        style: TextStyle(
                                          color: badgeTextColor,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveActivitiesSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('teacher_dashboard.active_quizzes_tasks'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Icon(EvaIcons.listOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          Obx(() {
            // Note: This only rebuilds when items are added/removed from the list
            if (controller.isLoading.value && controller.activeActivities.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(20.0),
                  child: LoadingAnimationWidget(),
                ),
              );
            }
            if (controller.activeActivities.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Text(
                    AppHelper.translate('teacher_dashboard.no_active_activities'),
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ),
              );
            }
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Row(
                spacing: kSpacing,
                children: controller.activeActivities.map((activity) => _buildActivityInsightCard(activity)).toList(),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildActivityInsightCard(TeacherActivityInsight activity) {
    // 1. Define Theme based on Activity Type
    final isQuiz = activity.type == ActivityType.quiz;
    final LinearGradient typeGradient = isQuiz ? const LinearGradient(colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)]) : const LinearGradient(colors: [Color(0xFF00B4DB), Color(0xFF0083B0)]);

    final Color typeColor = isQuiz ? const Color(0xFF4A00E0) : const Color(0xFF0083B0);
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    Color statusColor = Colors.grey.shade600;
    String statusText = AppHelper.translate('teacher_dashboard.due_date', args: [DateFormat('MMM dd').format(activity.dueDate)]);

    if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = const Color(0xFFFC5C7D);
      statusText = AppHelper.translate('teacher_dashboard.due_today', args: [DateFormat.Hm().format(activity.dueDate)]);
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = const Color(0xFFFF9966);
    }

    double cardWidth = ResponsiveBuilder.isDesktop(context) ? (MediaQuery.of(context).size.width * 0.9 - kSpacing * 10) / 4 : (ResponsiveBuilder.isTablet(context) ? (MediaQuery.of(context).size.width * 0.9 - kSpacing * 10) / 2 : MediaQuery.of(context).size.width * 0.9 - kSpacing * 6);

    return InkWell(
      splashColor: Colors.transparent,
      hoverColor: Colors.transparent,
      onTap: () => context.push('${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}'),
      child: Container(
        width: cardWidth,
        constraints: BoxConstraints(minWidth: 150, maxWidth: cardWidth),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: typeColor.withOpacity(0.1),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
          border: Border.all(color: Colors.grey.withOpacity(0.1)),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- Header ---
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: typeGradient,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [BoxShadow(color: typeColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
                      ),
                      child: Icon(typeIcon, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Activity.activityTypeString(activity.type)?.toUpperCase() ?? AppHelper.translate('teacher_dashboard.activity_fallback'),
                            style: TextStyle(color: typeColor, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            statusText,
                            style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // --- Title ---
                Text(
                  activity.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),

                // --- LAZY LOADED: Subject Name ---
                Row(
                  children: [
                    Icon(EvaIcons.bookOpenOutline, size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Obx(
                        () => Text(
                          '${activity.classroomName} • ${activity.subjectName.value}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // --- LAZY LOADED: Progress Section ---
                Obx(() {
                  final isLoadingCounts = !activity.isCountsLoaded;

                  // Progress Color Logic
                  final double percentage = activity.progress;
                  LinearGradient progressGradient;
                  if (percentage < 0.3) {
                    progressGradient = const LinearGradient(colors: [Color(0xFFFF5F6D), Color(0xFFFFC371)]);
                  } else if (percentage < 0.7) {
                    progressGradient = const LinearGradient(colors: [Color(0xFFF2994A), Color(0xFFF2C94C)]);
                  } else {
                    progressGradient = const LinearGradient(colors: [Color(0xFF11998e), Color(0xFF38ef7d)]);
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppHelper.translate('teacher_dashboard.submission_progress'),
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.w600),
                          ),

                          // Show Spinner if loading, else show counts
                          isLoadingCounts
                              ? SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.grey.shade300))
                              : RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: "${activity.submittedCount.value}",
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                                      ),
                                      TextSpan(
                                        text: "/${activity.totalStudents.value}",
                                        style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Progress Bar
                      Stack(
                        children: [
                          Container(
                            height: 8,
                            width: double.infinity,
                            decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
                          ),
                          if (!isLoadingCounts)
                            LayoutBuilder(
                              builder: (context, constraints) {
                                return Container(
                                  height: 8,
                                  width: constraints.maxWidth * percentage,
                                  decoration: BoxDecoration(
                                    gradient: progressGradient,
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [BoxShadow(color: progressGradient.colors.first.withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2))],
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  );
                }),
              ],
            ),

            // Decoration
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: activity.status == ActivityDueStatus.dueToday ? Colors.red : Colors.transparent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Calendar Section ---
  Widget _buildCalendarSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate('teacher_dashboard.academic_calendar'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Icon(EvaIcons.calendarOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          CalendarComponent(),
        ],
      ),
    );
  }

  // --- Helpers ---
  BoxDecoration _cardDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 5)),
      ],
      border: Border.all(color: Colors.grey.withOpacity(0.1)),
    );
  }
}

class _StatData {
  final String title;
  final String value;
  final IconData icon;
  final List<Color> colors;
  _StatData(this.title, this.value, this.icon, this.colors);
}
