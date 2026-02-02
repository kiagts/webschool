import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../../announcement_tile_component.dart';
import '../controllers/parent_dashboard_controller.dart';

class ParentDashboardScreen extends StatefulWidget {
  const ParentDashboardScreen({super.key});

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  final controller = Get.put(ParentDashboardController());

  @override
  void dispose() {
    Get.delete<ParentDashboardController>();
    super.dispose();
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

  Widget _mobileBuilder() {
    return StickyHeader(
      child: CustomScrollView(
        slivers: [
          const MobileSliverAppbar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: Obx(() {
                if (controller.isLoadingChildren.value) {
                  return SizedBox(height: 350, child: const Center(child: LoadingAnimationWidget()));
                }
                if (controller.myChildren.isEmpty) {
                  return SizedBox(height: 350, child: const Center(child: Text("No Students Linked")));
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildChildSelector(),
                    const SizedBox(height: kSpacing),
                    if (controller.isLoadingDashboard.value)
                      const SizedBox(height: 300, child: Center(child: LoadingAnimationWidget()))
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSummaryGrid(crossAxisCount: 2),
                          const SizedBox(height: kSpacing),
                          SizedBox(height: 230, child: _buildActiveActivitiesSection()),
                          const SizedBox(height: kSpacing),
                          AnnouncementTilePage(),
                          const SizedBox(height: kSpacing),
                          _buildTimelineSection(),
                          const SizedBox(height: kSpacing),
                          // NEW: Scorecard instead of BarChart
                          AspectRatio(aspectRatio: 1.3, child: _buildPerformanceSection()),
                          const SizedBox(height: kSpacing),
                          _buildAttendanceSection(),
                          const SizedBox(height: kSpacing),
                          _buildCalendarSection(),
                        ],
                      ),
                    const SafeArea(top: false, child: SizedBox.shrink()),
                  ],
                );
              }),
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
            child: Obx(() {
              if (controller.isLoadingChildren.value) {
                return SizedBox(height: 350, child: const Center(child: LoadingAnimationWidget()));
              }
              if (controller.myChildren.isEmpty) {
                return SizedBox(height: 350, child: const Center(child: Text("No Students Linked")));
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildChildSelector(),
                  const SizedBox(height: kSpacing * 2),
                  _buildSummaryGrid(crossAxisCount: 4),
                  const SizedBox(height: kSpacing * 2),
                  SizedBox(height: 250, child: _buildActiveActivitiesSection()),
                  const SizedBox(height: kSpacing),
                  AnnouncementTilePage(),
                  const SizedBox(height: kSpacing * 2),
                  SizedBox(
                    height: 400,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 2, child: _buildAttendanceSection()),
                        const SizedBox(width: kSpacing * 2),
                        // NEW: Scorecard instead of BarChart
                        Expanded(flex: 1, child: _buildPerformanceSection()),
                      ],
                    ),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 4,
                        child: SizedBox(height: 530, child: SingleChildScrollView(child: _buildTimelineSection())),
                      ),
                      const SizedBox(width: kSpacing * 2),
                      Expanded(flex: 3, child: _buildCalendarSection()),
                    ],
                  ),
                ],
              );
            }),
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
            child: Obx(() {
              if (controller.isLoadingChildren.value) {
                return SizedBox(height: 350, child: const Center(child: LoadingAnimationWidget()));
              }
              if (controller.myChildren.isEmpty) {
                return SizedBox(height: 350, child: const Center(child: Text("No Students Linked")));
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildChildSelector(),
                  const SizedBox(height: kSpacing * 2),
                  _buildSummaryGrid(crossAxisCount: 4),
                  const SizedBox(height: kSpacing * 2),
                  SizedBox(height: 250, child: _buildActiveActivitiesSection()),
                  const SizedBox(height: kSpacing),
                  AnnouncementTilePage(),
                  const SizedBox(height: kSpacing * 2),
                  SizedBox(
                    height: 400,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 2, child: _buildAttendanceSection()),
                        const SizedBox(width: kSpacing * 2),
                        // NEW: Scorecard instead of BarChart
                        Expanded(flex: 1, child: _buildPerformanceSection()),
                      ],
                    ),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 4,
                        child: SizedBox(height: 530, child: SingleChildScrollView(child: _buildTimelineSection())),
                      ),
                      const SizedBox(width: kSpacing * 2),
                      Expanded(flex: 3, child: _buildCalendarSection()),
                    ],
                  ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }

  // --- Helper to get Icon based on Status ---
  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'present':
        return EvaIcons.checkmarkCircle2;
      case 'absent':
        return EvaIcons.closeCircle;
      case 'sick':
        return EvaIcons.thermometerOutline;
      case 'permission':
        return EvaIcons.fileTextOutline;
      default:
        return EvaIcons.questionMarkCircleOutline;
    }
  }

  // --- 1. ACTIVITY DETAILS MODAL ---
  void _showActivityDetails(StudentActivityInsight activity) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(activity.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        content: FutureBuilder<ActivityDetailResult>(
          future: controller.getActivityScore(activity),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()));
            }

            final data = snapshot.data ?? ActivityDetailResult(statusText: "Error", statusColor: Colors.grey);

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Subject: ${activity.subjectName}", style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.grey.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Status:", style: TextStyle(fontWeight: FontWeight.bold)),
                      Text(
                        data.statusText.toUpperCase(),
                        style: TextStyle(color: data.statusColor, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),

                if (data.scoreText != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.grey.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Score:", style: TextStyle(fontWeight: FontWeight.bold)),
                        Text(data.scoreText!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ],
                    ),
                  ),
                ],

                if (data.feedback != null && data.feedback!.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text(
                    "Teacher Feedback:",
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.withOpacity(0.1)),
                    ),
                    child: Text(
                      data.feedback!,
                      style: TextStyle(color: Colors.grey.shade800, fontStyle: FontStyle.italic, fontSize: 13),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Close")),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              context.push('${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}');
            },
            child: const Text("Open Full Activity"),
          ),
        ],
      ),
    );
  }

  // --- 2. ATTENDANCE DETAILS MODAL (PILLS) ---
  void _showAttendanceDetails(DailyAttendanceEvent event, DateTime date) {
    final List<String> slots = event.slotInfo.split(',');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(EvaIcons.calendarOutline, size: 20, color: Colors.grey.shade600),
            const SizedBox(width: 8),
            Text(DateFormat('EEE, dd MMM yyyy').format(date), style: const TextStyle(fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              event.subjectName,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
            ),
            const SizedBox(height: 16),

            if (slots.isNotEmpty) ...[
              Row(
                children: [
                  Icon(EvaIcons.gridOutline, size: 16, color: Colors.grey.shade500),
                  const SizedBox(width: 8),
                  Text("Slots:", style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: slots.map((slot) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.grey.withOpacity(0.2)),
                    ),
                    child: Text(
                      slot.trim(),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey.shade800),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],

            _buildDetailRow(EvaIcons.infoOutline, "Status", event.status.toUpperCase(), color: event.color),

            if (event.classNote != null && event.classNote!.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text("Class Note:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 4),
              Text(
                event.classNote!,
                style: TextStyle(color: Colors.grey.shade700, fontStyle: FontStyle.italic),
              ),
            ],

            if (event.studentNote != null && event.studentNote!.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text("Student Note:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 4),
              Text(event.studentNote!, style: TextStyle(color: Colors.grey.shade700)),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Close")),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, {Color? color}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade500),
        const SizedBox(width: 8),
        Text("$label: ", style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
        Expanded(
          child: Text(
            value,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color ?? Colors.black87),
          ),
        ),
      ],
    );
  }

  // --- 3. ATTENDANCE SECTION (LIST WITH PILLS) ---
  Widget _buildAttendanceSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      height: 400,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Attendance Log", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Container(
                decoration: BoxDecoration(color: Colors.grey.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(EvaIcons.chevronLeft, size: 20),
                      onPressed: () => controller.changeAttendanceWeek(-1),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                    Obx(() {
                      final start = controller.selectedWeekStart.value;
                      final end = start.add(const Duration(days: 6));
                      final text = "${DateFormat('MMM d').format(start)} - ${DateFormat('MMM d').format(end)}";
                      return Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold));
                    }),
                    IconButton(
                      icon: const Icon(EvaIcons.chevronRight, size: 20),
                      onPressed: () => controller.changeAttendanceWeek(1),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Obx(() {
              if (controller.isLoadingAttendanceLog.value) {
                return const Center(child: LoadingAnimationWidget());
              }

              if (controller.weeklyAttendanceEvents.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(EvaIcons.fileTextOutline, size: 40, color: Colors.grey.shade300),
                      const SizedBox(height: 8),
                      Text("No records this week", style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                );
              }

              final sortedDates = controller.weeklyAttendanceEvents.keys.toList()..sort((a, b) => a.compareTo(b));

              return ListView.builder(
                itemCount: sortedDates.length,
                itemBuilder: (context, index) {
                  final date = sortedDates[index];
                  final events = controller.weeklyAttendanceEvents[date]!;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 50,
                          child: Column(
                            children: [
                              Text(DateFormat('d').format(date), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              Text(
                                DateFormat('EEE', 'en_US').format(date).toUpperCase(),
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Theme.of(context).primaryColor.withOpacity(0.2),
                                shape: BoxShape.circle,
                                border: Border.all(color: Theme.of(context).primaryColor, width: 2),
                              ),
                            ),
                            Container(width: 2, height: events.length * 62.0, color: Colors.grey.withOpacity(0.2)),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: events.map((event) {
                              final slots = event.slotInfo.split(',');

                              return InkWell(
                                onTap: () => _showAttendanceDetails(event, date),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).canvasColor,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.grey.withOpacity(0.1)),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      // Icon Status Indicator
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: event.color.withOpacity(0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(_getStatusIcon(event.status), color: event.color, size: 16),
                                      ),
                                      const SizedBox(width: 12),

                                      // Content (Name + Pills)
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(event.subjectName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                            const SizedBox(height: 4),
                                            Wrap(
                                              spacing: 4,
                                              runSpacing: 4,
                                              children: slots.map((slot) {
                                                return Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.grey.withOpacity(0.08),
                                                    borderRadius: BorderRadius.circular(4),
                                                    border: Border.all(color: Colors.grey.withOpacity(0.15)),
                                                  ),
                                                  child: Text(
                                                    slot.trim(),
                                                    style: TextStyle(fontSize: 9, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                                                  ),
                                                );
                                              }).toList(),
                                            ),
                                          ],
                                        ),
                                      ),

                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(color: event.color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                                        child: Text(
                                          event.status.toUpperCase(),
                                          style: TextStyle(color: event.color, fontSize: 10, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  // --- 4. PERFORMANCE SCORECARD ---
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

  // ... (Keep existing _buildChildSelector, _buildSummaryGrid, _buildStatCard, _buildTimelineSection, _buildActiveActivitiesSection, _buildActivityInsightCard, _buildCalendarSection, etc. if not mentioned above) ...

  // Re-pasting standard blocks for completeness if needed by context

  Widget _buildChildSelector() {
    return Obx(() {
      final selectedChild = controller.selectedChild.value;

      // Fallback if no child is selected (though controller handles init)
      if (selectedChild == null) return const SizedBox.shrink();

      return InkWell(
        onTap: () => _showStudentSwitchModal(context),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.withOpacity(0.1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              // 1. Current Student Avatar
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2), width: 2),
                ),
                child: CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.grey.shade100,
                  backgroundImage: selectedChild.image != null && selectedChild.image!.isNotEmpty ? NetworkImage(selectedChild.image!) : null,
                  child: (selectedChild.image == null || selectedChild.image!.isEmpty) ? Icon(EvaIcons.person, color: Colors.grey.shade400) : null,
                ),
              ),
              const SizedBox(width: 16),

              // 2. Student Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Viewing Dashboard for",
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      selectedChild.name ?? "Unknown Student",
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // 3. Switch Button/Icon
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Text(
                      "Switch",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                    ),
                    const SizedBox(width: 4),
                    Icon(EvaIcons.swapOutline, size: 16, color: Theme.of(context).primaryColor),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  // Add this new method to handle the Modal Sheet
  void _showStudentSwitchModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Modal Header
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                "Select Student",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),

              // Student List
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: controller.myChildren.length,
                  itemBuilder: (context, index) {
                    final child = controller.myChildren[index];
                    final isSelected = child.id == controller.selectedChild.value?.id;

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onTap: () {
                        controller.selectChild(child);
                        Navigator.pop(context); // Close modal
                      },
                      leading: CircleAvatar(
                        radius: 24,
                        backgroundColor: isSelected ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.grey.shade100,
                        backgroundImage: child.image != null && child.image!.isNotEmpty ? NetworkImage(child.image!) : null,
                        child: (child.image == null || child.image!.isEmpty) ? Icon(EvaIcons.person, color: isSelected ? Theme.of(context).primaryColor : Colors.grey.shade400) : null,
                      ),
                      title: Text(
                        child.name ?? "No Name",
                        style: TextStyle(
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected ? Theme.of(context).primaryColor : null,
                        ),
                      ),
                      subtitle: Text(
                        "Student ID: ${child.regId ?? 'N/A'}", // Adjust field name based on your UserModel
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                      trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).primaryColor) : null,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final childName = controller.selectedChild.value?.name?.split(' ')[0] ?? 'Child';
      final stats = [
        _StatData("$childName's Classes", controller.totalClassesSelectedDay.value.toString(), EvaIcons.bellOutline, [const Color(0xFF6A82FB), const Color(0xFFFC5C7D)]),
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
                Text("Daily Schedule", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                TextButton.icon(
                  icon: const Icon(EvaIcons.calendarOutline, size: 16),
                  label: Text(dateString, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
          const SizedBox(height: 20),
          Obx(() {
            if ((controller.isLoadingDashboard.value && controller.scheduleSlots.isEmpty) || controller.updatingDate.value) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: LoadingAnimationWidget()),
              );
            }
            if (controller.scheduleSlots.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text("No classes scheduled.", style: TextStyle(color: Colors.grey.shade500)),
                ),
              );
            }

            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.scheduleSlots.length,
              itemBuilder: (context, index) {
                final slot = controller.scheduleSlots[index];
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 70,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(slot.timeRange.startTime.format(context), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            Text(slot.timeRange.endTime.format(context), style: TextStyle(color: Colors.grey.shade600, fontSize: 10)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Theme.of(context).cardColor, width: 2),
                            ),
                          ),
                          if (index != controller.scheduleSlots.length - 1) Expanded(child: Container(width: 2, color: Colors.grey.withOpacity(0.2))),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 20),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.withOpacity(0.1)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(slot.subjectName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                  _buildAttendanceBadge(slot.attendanceStatus),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(EvaIcons.homeOutline, size: 14, color: Colors.grey.shade600),
                                  const SizedBox(width: 4),
                                  Text(slot.classroomName, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          }),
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
    if (picked != null) controller.updateSelectedDate(picked);
  }

  Widget _buildAttendanceBadge(String? status) {
    if (status == null || status.isEmpty) return const SizedBox.shrink();
    Color color = Colors.grey;
    if (status == 'present') color = Colors.green;
    if (status == 'absent') color = Colors.red;
    if (status == 'sick') color = Colors.orange;
    if (status == 'permission') color = Colors.blue;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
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
              Text("Due Work", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Icon(EvaIcons.listOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Obx(() {
              if (controller.activeActivities.isEmpty) {
                return Center(
                  child: Text("No due tasks.", style: TextStyle(color: Colors.grey.shade500)),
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
      onTap: () => _showActivityDetails(activity),
      child: Container(
        width: cardWidth,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: typeColor.withOpacity(0.1), blurRadius: 15, offset: const Offset(0, 8)),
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
                const Spacer(),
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
                    decoration: BoxDecoration(color: statusBadgeColor, borderRadius: BorderRadius.circular(20)),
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
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.red),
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
              Text("Calendar", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Icon(EvaIcons.calendarOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          const CalendarComponent(),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.grey.withOpacity(0.1)),
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 2))],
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
