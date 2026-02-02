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
import '../../announcement_tile_component.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart'; // IMPORTED FOR CHARTS

// NEW: Date Range Picker Import
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import '../controllers/student_dashboard_controller.dart';
import 'package:skulhub/models/activity/activity.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final controller = Get.put(StudentDashboardController());

  @override
  void dispose() {
    super.dispose();
    Get.delete<StudentDashboardController>();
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
                  SizedBox(height: 230, child: _buildActiveActivitiesSection()),
                  const SizedBox(height: kSpacing),
                  AnnouncementTilePage(),
                  const SizedBox(height: kSpacing),
                  SizedBox(height: 400, child: _buildTimelineSection()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 1.3, child: _buildPerformanceSection()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 4 / 3, child: _buildAttendanceSection()),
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
                SizedBox(height: 250, child: _buildActiveActivitiesSection()),
                const SizedBox(height: kSpacing * 2),
                AnnouncementTilePage(),
                const SizedBox(height: kSpacing * 2),

                // Desktop: Performance Chart next to Activity List
                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 1,
                        child: _buildAttendanceSection(),
                      ),
                      const SizedBox(width: kSpacing * 2),
                      Expanded(flex: 1, child: _buildPerformanceSection()),
                    ],
                  ),
                ),

                const SizedBox(height: kSpacing * 2),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 1, child: SizedBox(height: 530, child: _buildTimelineSection())),
                    const SizedBox(width: kSpacing * 2),
                    Expanded(flex: 1, child: _buildCalendarSection()),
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
                SizedBox(height: 250, child: _buildActiveActivitiesSection()),
                const SizedBox(height: kSpacing),
                AnnouncementTilePage(),
                const SizedBox(height: kSpacing * 2),

                // Desktop: Performance Chart next to Activity List
                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 2,
                        child: _buildAttendanceSection(),
                      ),
                      const SizedBox(width: kSpacing * 2),
                      Expanded(flex: 1, child: _buildPerformanceSection()),
                    ],
                  ),
                ),

                const SizedBox(height: kSpacing * 2),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: SizedBox(height: 530, child: _buildTimelineSection())),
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

      // Student Specific Stats
      final stats = [
        _StatData("Classes ($dayName)", controller.totalClassesSelectedDay.value.toString(), EvaIcons.bellOutline, [const Color(0xFF6A82FB), const Color(0xFFFC5C7D)]),
        _StatData("Left Today", controller.pendingClassesSelectedDay.value.toString(), EvaIcons.clockOutline, [const Color(0xFF11998e), const Color(0xFF38ef7d)]),
        _StatData("Pending Tasks", controller.pendingTasks.value.toString(), EvaIcons.edit2Outline, [const Color(0xFFFF9966), const Color(0xFFFF5E62)]),
        _StatData("Pending Quizzes", controller.pendingQuizzes.value.toString(), EvaIcons.questionMarkCircleOutline, [const Color(0xFF8360c3), const Color(0xFF2ebf91)]),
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

  Widget _buildPerformanceSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Performance Overview", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Icon(EvaIcons.barChart2Outline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Obx(() {
              final metrics = controller.performanceMetrics;

              final attendance = metrics['Attendance'] ?? 0.0;
              final quiz = metrics['Quiz'] ?? 0.0;
              final task = metrics['Task'] ?? 0.0;

              // Simple Average for Scorecard
              final double overallScore = (attendance + quiz + task) / 3;

              return Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 100,
                          width: 100,
                          child: Stack(
                            children: [
                              Center(
                                child: SizedBox(
                                  height: 100,
                                  width: 100,
                                  child: CircularProgressIndicator(
                                    value: 1,
                                    strokeWidth: 10,
                                    color: Colors.grey.withOpacity(0.1),
                                  ),
                                ),
                              ),
                              Center(
                                child: SizedBox(
                                  height: 100,
                                  width: 100,
                                  child: CircularProgressIndicator(
                                    value: overallScore / 100,
                                    strokeWidth: 10,
                                    strokeCap: StrokeCap.round,
                                    color: _getScoreColor(overallScore),
                                  ),
                                ),
                              ),
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      overallScore.toStringAsFixed(0),
                                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _getScoreColor(overallScore)),
                                    ),
                                    const Text("Avg.", style: TextStyle(fontSize: 10, color: Colors.grey)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _getScoreColor(overallScore).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _getScoreLabel(overallScore),
                            style: TextStyle(color: _getScoreColor(overallScore), fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildMetricRow("Attendance", attendance, EvaIcons.personOutline, Colors.blue),
                        const SizedBox(height: 12),
                        _buildMetricRow("Quizzes", quiz, EvaIcons.questionMarkCircleOutline, Colors.orange),
                        const SizedBox(height: 12),
                        _buildMetricRow("Tasks", task, EvaIcons.edit2Outline, Colors.purple),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricRow(String label, double value, IconData icon, Color color) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: Colors.grey.shade600),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
            ),
            Text(
              "${value.toStringAsFixed(1)}%",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: value / 100,
          backgroundColor: color.withOpacity(0.1),
          color: color,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
      ],
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 85) return const Color(0xFF2ebf91);
    if (score >= 70) return Colors.blue;
    if (score >= 50) return Colors.orange;
    return const Color(0xFFFF5E62);
  }

  String _getScoreLabel(double score) {
    if (score >= 90) return "Excellent";
    if (score >= 80) return "Very Good";
    if (score >= 70) return "Good";
    if (score >= 50) return "Average";
    return "At Risk";
  }

  // --- Active Activities Section ---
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
                "My Due Work",
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Icon(EvaIcons.listOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value && controller.activeActivities.isEmpty) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.activeActivities.isEmpty) {
                return Center(
                  child: Text(
                    "You're all caught up! No due tasks.",
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: controller.activeActivities.length,
                separatorBuilder: (c, i) => const SizedBox(width: kSpacing),
                itemBuilder: (context, index) {
                  return _buildActivityInsightCard(controller.activeActivities[index]);
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityInsightCard(StudentActivityInsight activity) {
    final isQuiz = activity.type == ActivityType.quiz;
    final LinearGradient typeGradient = isQuiz ? const LinearGradient(colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)]) : const LinearGradient(colors: [Color(0xFF00B4DB), Color(0xFF0083B0)]);

    final Color typeColor = isQuiz ? const Color(0xFF4A00E0) : const Color(0xFF0083B0);
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    Color statusColor = Colors.grey.shade600;
    String statusText = 'Due ${DateFormat('MMM dd').format(activity.dueDate)}';

    if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = const Color(0xFFFC5C7D);
      statusText = 'Due Today, ${DateFormat.Hm().format(activity.dueDate)}';
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = const Color(0xFFFF9966);
    }

    double cardWidth = 300;

    return InkWell(
      onTap: () => context.push('${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}'),
      child: Container(
        width: cardWidth,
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
                            Activity.activityTypeString(activity.type)?.toUpperCase() ?? 'ACTIVITY',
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
                Text(
                  activity.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const Spacer(), // Pushes bottom content down
                Row(
                  children: [
                    Icon(EvaIcons.bookOpenOutline, size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Obx(
                        () => Text(
                          activity.subjectName.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Obx(() {
                  final isLoadingStatus = !activity.isStatusLoaded;
                  final status = activity.submissionStatus.value;

                  Color statusBadgeColor = Colors.grey.shade100;
                  Color statusTextColor = Colors.grey;
                  String statusLabel = "Checking...";
                  IconData statusIcon = EvaIcons.loaderOutline;

                  if (!isLoadingStatus) {
                    if (status == StudentSubmissionStatus.submitted) {
                      statusBadgeColor = const Color(0xFFE8F5E9);
                      statusTextColor = const Color(0xFF2E7D32);
                      statusLabel = "Submitted";
                      statusIcon = EvaIcons.checkmarkCircle2;
                    } else if (status == StudentSubmissionStatus.pending) {
                      statusBadgeColor = const Color(0xFFFFF3E0);
                      statusTextColor = const Color(0xFFEF6C00);
                      statusLabel = "Pending";
                      statusIcon = EvaIcons.alertTriangleOutline;
                    }
                  }

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: statusBadgeColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isLoadingStatus) const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)) else Icon(statusIcon, size: 14, color: statusTextColor),
                        const SizedBox(width: 6),
                        Text(
                          statusLabel.toUpperCase(),
                          style: TextStyle(color: statusTextColor, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
            if (activity.status == ActivityDueStatus.dueToday)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.red,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // --- MODIFIED: Attendance Section ---
  Widget _buildAttendanceSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Monthly Attendance", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Row(
                children: [
                  // NEW: Filter Button
                  IconButton(
                    icon: Icon(EvaIcons.options2Outline, color: Theme.of(context).primaryColor),
                    tooltip: "Filter Date Range",
                    onPressed: () => _showAttendanceDateFilter(context),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.bar_chart, color: Theme.of(context).primaryColor),
                ],
              ),
            ],
          ),
          const SizedBox(height: 5),
          // Show current range label
          Obx(
            () => Text(
              "${DateFormat('MMM yyyy').format(controller.selectedAttendanceRange.value.start)} - ${DateFormat('MMM yyyy').format(controller.selectedAttendanceRange.value.end)}",
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ),
          const SizedBox(height: kSpacing),
          Expanded(child: _AttendanceLineChart(controller: controller)),
          const SizedBox(height: 10),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ChartLegend(color: Color(0xFF2ebf91), text: "Present"),
              SizedBox(width: 10),
              _ChartLegend(color: Color(0xFFFF5E62), text: "Absent"),
              SizedBox(width: 10),
              _ChartLegend(color: Colors.orange, text: "Sick"),
              SizedBox(width: 10),
              _ChartLegend(color: Colors.blue, text: "Permit"),
            ],
          ),
        ],
      ),
    );
  }

  // --- NEW: Filter Logic using flutter_date_range_picker ---
  void _showAttendanceDateFilter(BuildContext context) async {
    final initialStart = controller.selectedAttendanceRange.value.start;
    final initialEnd = controller.selectedAttendanceRange.value.end;

    drp.DateRange? pickedRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            TextButton(
              onPressed: () {
                Navigator.of(context, rootNavigator: true).pop();
              },
              child: const Text("Close"),
            ),
            TextButton(
              onPressed: () {
                if (selectedDateRange != null) {
                  controller.updateAttendanceFilter(DateTimeRange(start: selectedDateRange.start, end: selectedDateRange.end));
                }
                Navigator.of(context, rootNavigator: true).pop();
              },
              child: const Text("Confirm"),
            ),
          ],
        );
      },
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: drp.DateRange(initialStart, initialEnd),
        onDateRangeChanged: onDateRangeChanged,
        quickDateRanges: !ResponsiveBuilder.isDesktop(context)
            ? []
            : [
                drp.QuickDateRange(dateRange: null, label: "All Time (Remove Filter)"),
                drp.QuickDateRange(
                  label: 'Last 7 days',
                  dateRange: drp.DateRange(
                    DateTime.now().subtract(const Duration(days: 7)),
                    DateTime.now(),
                  ),
                ),
                drp.QuickDateRange(
                  label: 'Last 30 days',
                  dateRange: drp.DateRange(
                    DateTime.now().subtract(const Duration(days: 30)),
                    DateTime.now(),
                  ),
                ),
              ],
        maximumDateRangeLength: 365,
      ),
    );
  }

  // --- Timeline Section ---
  Widget _buildTimelineSection() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                      Icon(Symbols.event_busy_rounded, size: 48, color: Colors.grey.shade300),
                      const SizedBox(height: 10),
                      Text("No classes scheduled.", style: TextStyle(color: Colors.grey.shade500)),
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

  Widget _buildTimelineItem(StudentScheduleSlotData slot, bool isLast) {
    Color accentColor;
    Color badgeBgColor;
    Color badgeTextColor;
    String statusText;
    IconData statusIcon;

    if (slot.status == ScheduleStatus.inProgress) {
      accentColor = const Color(0xFF00B4DB);
      badgeBgColor = const Color(0xFFE1F5FE);
      badgeTextColor = const Color(0xFF0288D1);
      statusText = "IN CLASS";
      statusIcon = EvaIcons.radioButtonOn;
    } else if (slot.status == ScheduleStatus.passed) {
      accentColor = Colors.grey;
      badgeBgColor = const Color(0xFFF5F5F5);
      badgeTextColor = Colors.grey.shade600;
      statusText = "Completed";
      statusIcon = EvaIcons.checkmarkCircle2;
    } else {
      accentColor = const Color(0xFF9E9E9E);
      badgeBgColor = const Color(0xFFFAFAFA);
      badgeTextColor = const Color(0xFF616161);
      statusText = "Upcoming";
      statusIcon = EvaIcons.clockOutline;
    }

    // --- UPDATED: Show Actual Attendance Status if Available ---
    if (slot.isAttendanceTaken && slot.status == ScheduleStatus.passed) {
      // Use the specific status if available, otherwise fallback
      final status = slot.attendanceStatus?.toLowerCase() ?? 'unknown';

      if (status == 'present') {
        badgeBgColor = const Color(0xFFE8F5E9);
        badgeTextColor = const Color(0xFF2E7D32);
        statusText = "Present";
        statusIcon = EvaIcons.checkmarkCircle2;
        accentColor = const Color(0xFF00C853);
      } else if (status == 'absent') {
        badgeBgColor = const Color(0xFFFFEBEE);
        badgeTextColor = const Color(0xFFC62828);
        statusText = "Absent";
        statusIcon = EvaIcons.closeCircleOutline;
        accentColor = const Color(0xFFD32F2F);
      } else if (status == 'sick') {
        badgeBgColor = const Color(0xFFFFF3E0);
        badgeTextColor = Colors.orange.shade800;
        statusText = "Sick";
        statusIcon = Icons.sick_outlined;
        accentColor = Colors.orange;
      } else if (status == 'permit' || status == 'permission') {
        badgeBgColor = const Color(0xFFE3F2FD);
        badgeTextColor = const Color(0xFF1565C0);
        statusText = "Permission";
        statusIcon = Icons.assignment_ind_outlined;
        accentColor = Colors.blue;
      } else {
        // Fallback for generic "taken"
        badgeBgColor = const Color(0xFFE8F5E9);
        badgeTextColor = const Color(0xFF2E7D32);
        statusText = "Attendance Taken";
        accentColor = const Color(0xFF00C853);
      }
    }

    final double cardOpacity = (slot.status == ScheduleStatus.passed) ? 0.7 : 1.0;

    return IntrinsicHeight(
      child: Opacity(
        opacity: cardOpacity,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 70,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    slot.timeRange.startTime.format(context),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: slot.status == ScheduleStatus.inProgress ? accentColor : null,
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
                      BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Container(width: 4, color: accentColor),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  slot.subjectName,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                // const SizedBox(height: 4),
                                // Row(
                                //   children: [
                                //     Icon(EvaIcons.mapOutline, size: 14, color: Colors.grey.shade500),
                                //     const SizedBox(width: 4),
                                //     Text(
                                //       slot.classroomName,
                                //       style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                                //     ),
                                //   ],
                                // ),
                                const SizedBox(height: 12),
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

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String text;
  const _ChartLegend({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

class _AttendanceLineChart extends StatelessWidget {
  final StudentDashboardController controller;

  const _AttendanceLineChart({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final statsMap = controller.filteredAttendanceStats;

      // Sort keys to ensure chronological order
      final sortedKeys = statsMap.keys.toList()..sort((a, b) => a.compareTo(b));

      if (sortedKeys.isEmpty) {
        return const Center(child: Text("No data for this range"));
      }

      return LineChart(
        LineChartData(
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: 1, // Draw every point (handled by logic below)
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index >= 0 && index < sortedKeys.length) {
                    final date = sortedKeys[index];
                    // Logic to avoid overcrowding labels if range is huge (e.g. > 10 months)
                    if (sortedKeys.length > 10 && index % 2 != 0) return const SizedBox.shrink();

                    return SideTitleWidget(
                      meta: meta,
                      child: Text(DateFormat('MMM\nyy').format(date), style: const TextStyle(fontSize: 9), textAlign: TextAlign.center),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  // Only integers
                  if (value % 1 == 0) {
                    return Text(value.toInt().toString(), style: const TextStyle(fontSize: 10));
                  }
                  return const SizedBox.shrink();
                },
                reservedSize: 28,
                interval: 1, // Adjust based on max value if needed
              ),
            ),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            _buildLine(sortedKeys, statsMap, 'present', const Color(0xFF2ebf91)),
            _buildLine(sortedKeys, statsMap, 'absent', const Color(0xFFFF5E62)),
            _buildLine(sortedKeys, statsMap, 'sick', Colors.orange),
            _buildLine(sortedKeys, statsMap, 'permission', Colors.blue),
          ],
          // X-Axis bounds are now based on list index (0 to length-1)
          minX: 0,
          maxX: (sortedKeys.length - 1).toDouble(),
          minY: 0,
        ),
      );
    });
  }

  LineChartBarData _buildLine(List<DateTime> sortedKeys, Map<DateTime, Map<String, int>> stats, String statusKey, Color color) {
    final List<FlSpot> spots = [];

    for (int i = 0; i < sortedKeys.length; i++) {
      final key = sortedKeys[i];
      double count = 0;
      if (stats.containsKey(key) && stats[key]!.containsKey(statusKey)) {
        count = stats[key]![statusKey]!.toDouble();
      }
      spots.add(FlSpot(i.toDouble(), count));
    }

    return LineChartBarData(
      spots: spots,
      isCurved: true,
      color: color,
      barWidth: 2,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(
        show: true,
        color: color.withOpacity(0.15),
      ),
    );
  }
}
