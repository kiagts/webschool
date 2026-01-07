import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:loading_overlay/loading_overlay.dart'; // Ensure this package is added
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/student_report_view_controller.dart';

class StudentReportViewScreen extends StatefulWidget {
  final ClassroomModel classroom;
  final UserModel student;

  const StudentReportViewScreen({
    super.key,
    required this.classroom,
    required this.student,
  });

  @override
  State<StudentReportViewScreen> createState() => _StudentReportViewScreenState();
}

class _StudentReportViewScreenState extends State<StudentReportViewScreen> {
  late final StudentReportViewController controller;
  UserController userController = Get.find<UserController>();

  static const double desktopPadding = 120.0;

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentReportViewController());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.fetchStudentReport(widget.classroom.id!, widget.student.id ?? 'xxx');
    });
  }

  @override
  void dispose() {
    Get.delete<StudentReportViewController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).canvasColor,
      appBar: AppBar(
        title: Text(userController.userData.value?.role == 'student' ? "My Progress Report" : '${widget.student.name} Progress Report', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Theme.of(context).cardColor,
        elevation: 0.5,
        iconTheme: IconThemeData(color: Theme.of(context).textTheme.bodyLarge?.color),
        titleTextStyle: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color, fontSize: 18, fontWeight: FontWeight.bold),
        actions: [
          // --- AppBar Generate Button ---
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: IconButton(
              tooltip: "Regenerate Report",
              onPressed: () {
                controller.fetchStudentReport(widget.classroom.id!, widget.student.id ?? 'xxx');
              },
              icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).primaryColor),
            ),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        // --- Loading Overlay for "Generate" Action ---
        return LoadingOverlay(
          isLoading: controller.isGenerating.value,
          color: Colors.black.withOpacity(0.3),
          progressIndicator: const LoadingAnimationWidget(),
          child: controller.reportCards.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(EvaIcons.fileTextOutline, size: 64, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      Text("No academic data available.", style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () async => controller.fetchStudentReport(widget.classroom.id!, widget.student.id ?? 'xxx'),
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.symmetric(
                          horizontal: ResponsiveBuilder.isDesktop(context) ? desktopPadding : kSpacing,
                          vertical: kSpacing,
                        ),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                            // --- 1. Date Filter ---
                            _buildDateFilterHeader(),
                            const SizedBox(height: kSpacing),

                            // --- 2. Overall Statistics Card (NEW) ---
                            _buildOverallPerformanceCard(),
                            const SizedBox(height: kSpacing),
                          ]),
                        ),
                      ),

                      // --- 3. Individual Subject Cards ---
                      SliverPadding(
                        padding: EdgeInsets.symmetric(
                          horizontal: ResponsiveBuilder.isDesktop(context) ? desktopPadding : kSpacing,
                        ),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final report = controller.reportCards[index];
                              return _buildSubjectReportCard(report);
                            },
                            childCount: controller.reportCards.length,
                          ),
                        ),
                      ),

                      const SliverToBoxAdapter(child: SizedBox(height: kSpacing * 2)),
                    ],
                  ),
                ),
        );
      }),
    );
  }

  // --- NEW: Overall Performance Card ---
  Widget _buildOverallPerformanceCard() {
    final overallGrade = controller.overallGrade;
    final color = _getGradeColor(overallGrade);

    // Aggregate Counts
    final totalQuizzes = controller.reportCards.fold(0, (sum, item) => sum + item.quizzesAssigned);
    final totalTasks = controller.reportCards.fold(0, (sum, item) => sum + item.tasksAssigned);
    final totalSubjects = controller.reportCards.length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Theme.of(context).primaryColor, Theme.of(context).primaryColor.withOpacity(0.7)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Overall Performance",
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Icon(EvaIcons.awardOutline, color: Colors.white.withOpacity(0.8)),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Text("GPA Avg: ", style: TextStyle(color: Colors.white70, fontSize: 12)),
                    Text(
                      "${overallGrade.toStringAsFixed(1)}%",
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _buildOverallStatItem("$totalSubjects", "Subjects"),
                    _buildOverallStatItem("$totalQuizzes", "Quizzes"),
                    _buildOverallStatItem("$totalTasks", "Tasks"),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOverallStatItem(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
        ),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ],
    );
  }

  Widget _buildDateFilterHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
            child: const Icon(EvaIcons.calendarOutline, color: Colors.blue),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Reporting Period", style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                const SizedBox(height: 4),
                Obx(() {
                  final range = controller.selectedDateRange.value;
                  if (range == null) {
                    return const Text("All Time", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16));
                  }
                  return Text(
                    "${DateFormat('d MMM yyyy').format(range.start)} - ${DateFormat('d MMM yyyy').format(range.end)}",
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  );
                }),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () => _pickDateRange(context),
            icon: const Icon(EvaIcons.editOutline, size: 16),
            label: const Text("Change"),
            style: TextButton.styleFrom(
              backgroundColor: Theme.of(context).canvasColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  String _detectStudentBehavior(SubjectSummaryReportModel report) {
    // Defined locally as Equal Percentage (25%) since controller is unchanged
    const double wAtt = 25.0;
    const double wTask = 25.0;
    const double wQuiz = 25.0;
    const double wAct = 25.0;

    final lostAtt = (100 - report.attendancePercentage) * (wAtt / 100);
    final lostTask = (100 - report.averageTaskGrade) * (wTask / 100);
    final lostQuiz = (100 - report.averageQuizScore) * (wQuiz / 100);
    final lostAct = (100 - report.progressPercentage) * (wAct / 100);

    final losses = {'Attendance': lostAtt, 'Tasks': lostTask, 'Quizzes': lostQuiz, 'Activities': lostAct};

    // Safety check for empty losses to avoid reduce error (though unlikely with fixed keys)
    if (losses.isEmpty) return "Data insufficient for analysis.";

    final biggestDrag = losses.entries.reduce((a, b) => a.value > b.value ? a : b);
    final biggestDragKey = biggestDrag.key;
    final biggestDragValue = biggestDrag.value;

    if (report.finalGrade >= 85) {
      if (biggestDragValue < 2.0) return "Top Performer: Near-perfect scores across all weighted categories.";
      return "High Performer: Excellent overall, with minor room for improvement in $biggestDragKey.";
    }
    if (report.finalGrade < 50) return "At Risk: Grade is critically low. The biggest negative factor is $biggestDragKey, which is reducing the final grade by ${biggestDragValue.toStringAsFixed(1)} points.";
    if (biggestDragValue > 10.0) return "Inconsistent: Overall performance is being heavily impacted by $biggestDragKey. Improving this single area would significantly boost the final grade.";

    final maxWeight = [wAtt, wTask, wQuiz, wAct].reduce((a, b) => a > b ? a : b);
    if (maxWeight > 60 && losses.entries.firstWhere((e) => e.value == biggestDragValue).key == biggestDragKey) {
      return "Weight Sensitivity: This grade is highly sensitive to $biggestDragKey (weighted at ${maxWeight.toStringAsFixed(0)}%). Focus improvement efforts here.";
    }
    return "Stable Performance: The student shows average consistency. To improve, focus on $biggestDragKey (currently costing ${biggestDragValue.toStringAsFixed(1)} grade points).";
  }

  Color _getBehaviorColor(double grade) {
    if (grade >= 85) return const Color(0xFF2ebf91);
    if (grade < 50) return const Color(0xFFFF5E62);
    return Colors.blue;
  }

  Widget _buildSubjectReportCard(SubjectSummaryReportModel report) {
    final subjectName = report.subject.name ?? "Unknown Subject";
    final finalGrade = report.finalGrade;
    final color = _getGradeColor(finalGrade);

    // --- Metric Widgets ---
    final attWidget = _buildMetricItem("Attendance", report.attendancePercentage, EvaIcons.peopleOutline, Colors.blue);
    final quizWidget = _buildMetricItem("Quizzes", report.averageQuizScore, EvaIcons.questionMarkCircleOutline, Colors.orange);
    final taskWidget = _buildMetricItem("Tasks", report.averageTaskGrade, EvaIcons.edit2Outline, Colors.purple);
    final progWidget = _buildMetricItem("Progress", report.progressPercentage, EvaIcons.trendingUpOutline, Colors.teal);

    // --- Behavior Note ---
    // Applying the logic requested by user
    final behaviorNote = _detectStudentBehavior(report);
    final behaviorColor = _getBehaviorColor(finalGrade);

    return Container(
      margin: const EdgeInsets.only(bottom: kSpacing),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          // 1. Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(subjectName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text("Est. Average", style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                          const SizedBox(width: 4),
                          Tooltip(
                            message: "This grade is an estimate based on available data. Official grading by teachers may vary.",
                            triggerMode: TooltipTriggerMode.tap,
                            child: Icon(EvaIcons.infoOutline, size: 14, color: Colors.grey.shade400),
                          ),
                        ],
                      ),
                      Text(
                        "(May differ from official grading)",
                        style: TextStyle(fontSize: 10, color: Colors.grey.shade400, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withOpacity(0.2)),
                  ),
                  child: Text(
                    "${finalGrade.toStringAsFixed(1)}%",
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color),
                  ),
                ),
              ],
            ),
          ),

          // 2. Metrics Grid
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ResponsiveBuilder.isDesktop(context)
                ? Row(
                    children: [
                      Expanded(child: attWidget),
                      const SizedBox(width: 16),
                      Expanded(child: quizWidget),
                      const SizedBox(width: 16),
                      Expanded(child: taskWidget),
                      const SizedBox(width: 16),
                      Expanded(child: progWidget),
                    ],
                  )
                : Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: attWidget),
                          const SizedBox(width: 16),
                          Expanded(child: quizWidget),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: taskWidget),
                          const SizedBox(width: 16),
                          Expanded(child: progWidget),
                        ],
                      ),
                    ],
                  ),
          ),

          // 3. Insight / Behavior Note
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Container(
              padding: const EdgeInsets.all(12),
              width: double.infinity,
              decoration: BoxDecoration(
                color: behaviorColor.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: behaviorColor.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Icon(EvaIcons.bulbOutline, color: behaviorColor, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      behaviorNote,
                      style: TextStyle(fontSize: 12, color: Colors.black87, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 4. Footer
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).canvasColor.withOpacity(0.5),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${report.quizzesAssigned} Quizzes • ${report.tasksAssigned} Tasks Assigned",
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                ),
                InkWell(
                  onTap: () => _showStudyProgramFilter(report.subject.id!),
                  child: Row(
                    children: [
                      Icon(EvaIcons.options2Outline, size: 16, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 6),
                      Text(
                        "Filter Topics",
                        style: TextStyle(fontSize: 12, color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricItem(String label, double value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                "${value.toStringAsFixed(0)}%",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Date Range Picker ---
  Future<void> _pickDateRange(BuildContext context) async {
    final drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        print(selectedDateRange);
        return Row(
          children: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text(AppHelper.translate('close').toTitleCase()),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(selectedDateRange);
              },
              child: Text(AppHelper.translate('confirm').toTitleCase()),
            ),
          ],
        );
      },
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: controller.selectedDateRange.value != null ? drp.DateRange(controller.selectedDateRange.value!.start, controller.selectedDateRange.value!.end) : drp.DateRange(DateTime.now().subtract(const Duration(days: 7)), DateTime.now()),
        onDateRangeChanged: (drp.DateRange? newRange) {
          if (newRange != null) {
            onDateRangeChanged(newRange);
          }
        },
        quickDateRanges: !ResponsiveBuilder.isDesktop(context)
            ? []
            : [
                drp.QuickDateRange(dateRange: null, label: "Remove date range"),
                drp.QuickDateRange(label: 'Last 7 days', dateRange: drp.DateRange(DateTime.now().subtract(const Duration(days: 7)), DateTime.now())),
                drp.QuickDateRange(label: 'Last 30 days', dateRange: drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now())),
              ],
        maximumDateRangeLength: 365,
        minimumDateRangeLength: 1,
      ),
    );

    if (pickDateRange != null) {
      controller.setDateRange(DateTimeRange(start: pickDateRange.start, end: pickDateRange.end));
    }
  }

  void _showStudyProgramFilter(String subjectId) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.6,
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Filter Topics", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(EvaIcons.close)),
                ],
              ),
              const Text(
                "Grades will calculate only based on selected topics.",
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: Obx(() {
                  final allPrograms = controller.subjectStudyPrograms[subjectId] ?? [];
                  final selectedSet = controller.selectedProgramIds[subjectId] ?? {};

                  if (allPrograms.isEmpty) {
                    return const Center(child: Text("No topics found for this subject."));
                  }

                  return ListView.separated(
                    itemCount: allPrograms.length,
                    padding: EdgeInsets.zero,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final program = allPrograms[index];
                      final isSelected = selectedSet.contains(program.id);

                      return InkWell(
                        onTap: () => controller.toggleStudyProgram(subjectId, program.id!),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: isSelected ? Theme.of(context).primaryColor : Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(10),
                            color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.05) : Colors.transparent,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isSelected ? EvaIcons.checkmarkSquare2 : EvaIcons.squareOutline,
                                color: isSelected ? Theme.of(context).primaryColor : Colors.grey,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  program.name ?? "Unknown Topic",
                                  style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, color: isSelected ? Colors.black87 : Colors.grey.shade600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }

  Color _getGradeColor(double grade) {
    if (grade >= 85) return const Color(0xFF2ebf91);
    if (grade >= 70) return Colors.blue;
    if (grade >= 50) return Colors.orange;
    return const Color(0xFFFF5E62);
  }
}
