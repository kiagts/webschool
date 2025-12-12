import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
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
      final dayName = DateFormat('EEE').format(selectedDate);

      final stats = [
        _StatData("Classes ($dayName)", controller.totalClassesSelectedDay.value.toString(), EvaIcons.bellOutline, [const Color(0xFF6A82FB), const Color(0xFFFC5C7D)]),
        _StatData("Remaining", controller.pendingClassesSelectedDay.value.toString(), EvaIcons.clockOutline, [const Color(0xFF11998e), const Color(0xFF38ef7d)]),
        _StatData("My Subjects", controller.totalSubjects.value.toString(), EvaIcons.bookOpenOutline, [const Color(0xFFFF9966), const Color(0xFFFF5E62)]),
        _StatData("Classrooms", controller.totalClassrooms.value.toString(), EvaIcons.gridOutline, [const Color(0xFF8360c3), const Color(0xFF2ebf91)]),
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
                Text("My Schedule", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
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
              if (controller.isLoading.value && controller.scheduleSlots.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              if (controller.scheduleSlots.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Symbols.coffee_rounded, size: 48, color: Colors.grey.shade300),
                      const SizedBox(height: 10),
                      Text("No classes scheduled for this day.", style: TextStyle(color: Colors.grey.shade500)),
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
    // Define Gradients based on Status and Attendance
    LinearGradient cardGradient;
    Color shadowColor;
    IconData statusIcon;
    Color iconColor = Colors.white;

    if (slot.isAttendanceTaken) {
      // Green Gradient for Completed Attendance
      cardGradient = const LinearGradient(
        colors: [Color(0xFF11998e), Color(0xFF38ef7d)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
      shadowColor = const Color(0xFF38ef7d);
      statusIcon = EvaIcons.checkmarkCircle2;
    } else {
      switch (slot.status) {
        case ScheduleStatus.inProgress:
          // Blue/Cyan for Now
          cardGradient = const LinearGradient(
            colors: [Color(0xFF00B4DB), Color(0xFF0083B0)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );
          shadowColor = const Color(0xFF00B4DB);
          statusIcon = EvaIcons.radioButtonOn;
          break;
        case ScheduleStatus.upcoming:
          // Soft Blue/Purple for Upcoming
          cardGradient = const LinearGradient(
            colors: [Color(0xFF6A82FB), Color(0xFFFC5C7D)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );
          shadowColor = const Color(0xFF6A82FB);
          statusIcon = EvaIcons.clockOutline;
          break;
        case ScheduleStatus.passed:
        default:
          // Grey for passed without attendance
          cardGradient = LinearGradient(
            colors: [Colors.grey.shade400, Colors.grey.shade500],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );
          shadowColor = Colors.grey;
          statusIcon = EvaIcons.alertTriangleOutline; // Alert teacher they missed it?
          break;
      }
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Time Column
          SizedBox(
            width: 80,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  slot.timeRange.startTime.format(context),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87),
                ),
                Text(
                  slot.timeRange.endTime.format(context),
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),

          // Timeline Line & Dot
          Container(
            width: 40,
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: shadowColor.withOpacity(0.4), blurRadius: 6, spreadRadius: 1)],
                  ),
                  child: CircleAvatar(
                    radius: 8,
                    backgroundColor: Colors.white,
                    child: Icon(statusIcon, size: 12, color: cardGradient.colors.first),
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
          ),

          // Colorful Gradient Card
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20.0),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: cardGradient,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: shadowColor.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            slot.subjectName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (slot.isAttendanceTaken)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: const [
                                Icon(Icons.check, size: 12, color: Colors.white),
                                SizedBox(width: 4),
                                Text(
                                  "ATTENDANCE SET",
                                  style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          )
                        else if (slot.status == ScheduleStatus.inProgress)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              "HAPPENING NOW",
                              style: TextStyle(fontSize: 10, color: cardGradient.colors.first, fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Location Row
                    Row(
                      children: [
                        const Icon(EvaIcons.mapOutline, size: 16, color: Colors.white70),
                        const SizedBox(width: 6),
                        Text(
                          slot.classroomName,
                          style: const TextStyle(fontSize: 14, color: Colors.white),
                        ),
                      ],
                    ),

                    // Footer / Warning for missed attendance
                    if (slot.status == ScheduleStatus.passed && !slot.isAttendanceTaken)
                      Padding(
                        padding: const EdgeInsets.only(top: 12.0),
                        child: Row(
                          children: const [
                            Icon(EvaIcons.alertTriangle, size: 14, color: Colors.white70),
                            SizedBox(width: 6),
                            Text(
                              "Attendance not set yet",
                              style: TextStyle(color: Colors.white70, fontSize: 12, fontStyle: FontStyle.italic),
                            ),
                          ],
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

  // --- Active Activities Section (Updated with Progress) ---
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
                "Active Quizzes & Tasks",
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Icon(EvaIcons.listOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          Obx(() {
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
                    "No Quizzes or Tasks due in the next 7 days.",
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
    // 1. Define Theme based on Activity Type (Quiz vs Task)
    final isQuiz = activity.type == ActivityType.quiz;

    // Gradients for the Card Accent
    final LinearGradient typeGradient = isQuiz
        ? const LinearGradient(colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)]) // Purple for Quiz
        : const LinearGradient(colors: [Color(0xFF00B4DB), Color(0xFF0083B0)]); // Blue for Task

    final Color typeColor = isQuiz ? const Color(0xFF4A00E0) : const Color(0xFF0083B0);
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    // 2. Define Progress Color based on Percentage
    final double percentage = activity.progress; // 0.0 to 1.0
    LinearGradient progressGradient;

    if (percentage < 0.3) {
      progressGradient = const LinearGradient(colors: [Color(0xFFFF5F6D), Color(0xFFFFC371)]); // Red/Orange (Low)
    } else if (percentage < 0.7) {
      progressGradient = const LinearGradient(colors: [Color(0xFFF2994A), Color(0xFFF2C94C)]); // Orange/Yellow (Medium)
    } else {
      progressGradient = const LinearGradient(colors: [Color(0xFF11998e), Color(0xFF38ef7d)]); // Green (High)
    }

    // 3. Status Text Logic (Keep urgency red if due today)
    Color statusColor = Colors.grey.shade600;
    String statusText = 'Due ${DateFormat('MMM dd').format(activity.dueDate)}';

    if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = const Color(0xFFFC5C7D); // Red for urgency
      statusText = 'Due Today, ${DateFormat.Hm().format(activity.dueDate)}';
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = const Color(0xFFFF9966);
    }

    // Layout Calculation
    double cardWidth = ResponsiveBuilder.isDesktop(context) ? (MediaQuery.of(context).size.width * 0.9 - kSpacing * 10) / 4 : (ResponsiveBuilder.isTablet(context) ? (MediaQuery.of(context).size.width * 0.9 - kSpacing * 10) / 2 : MediaQuery.of(context).size.width * 0.9 - kSpacing * 6);

    return Container(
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
        // Subtle Gradient Border effect using a background container would be complex,
        // so we use a clean border with a left colored strip
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- Header: Icon & Status ---
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: typeGradient,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: typeColor.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(typeIcon, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Activity.activityTypeString(activity.type)?.toUpperCase() ?? 'ACTIVITY',
                          style: TextStyle(
                            color: typeColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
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

              // --- Content: Title & Class ---
              Text(
                activity.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                // style: const TextStyle(
                //   fontSize: 16,
                //   fontWeight: FontWeight.bold,
                //   color: Colors.black87,
                // ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(EvaIcons.bookOpenOutline, size: 14, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${activity.classroomName} • ${activity.subjectName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // --- Beautiful Progress Bar ---
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Submission Progress",
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.w600),
                      ),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: "${activity.submittedCount}",
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                              // style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            TextSpan(
                              text: "/${activity.totalStudents}",
                              style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Custom Gradient Progress Bar
                  Stack(
                    children: [
                      // Background Track
                      Container(
                        height: 8,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      // Foreground Gradient
                      LayoutBuilder(
                        builder: (context, constraints) {
                          return Container(
                            height: 8,
                            width: constraints.maxWidth * activity.progress,
                            decoration: BoxDecoration(
                              gradient: progressGradient,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: progressGradient.colors.first.withOpacity(0.4),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),

          // Decorative Top Right Dot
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
              Text("Academic Calendar", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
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
