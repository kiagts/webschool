import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/report/student_subject_report_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// 1. Add the new date range picker package import with an alias
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import '../controllers/student_subject_report_controller.dart';

class StudentSubjectReportScreen extends StatefulWidget {
  final ClassroomModel classroom;

  const StudentSubjectReportScreen({
    super.key,
    required this.classroom,
  });

  @override
  State<StudentSubjectReportScreen> createState() => _StudentSubjectReportScreenState();
}

class _StudentSubjectReportScreenState extends State<StudentSubjectReportScreen> {
  late StudentSubjectReportController controller;

  ReportDateRange? selectedDateRange;

  @override
  void initState() {
    super.initState();
    // Initialize the controller, passing required dependencies
    controller = Get.put(StudentSubjectReportController(classroomId: widget.classroom.id!, context: context));

    final now = DateTime.now();
    // Initialize date range to this month for convenience
    selectedDateRange = ReportDateRange(start: DateTime(now.year, now.month, 1), end: now);
  }

  @override
  void dispose() {
    Get.delete<StudentSubjectReportController>();
    super.dispose();
  }

  // --- Logic Helpers ---

  void _generate() {
    final subject = controller.selectedSubject.value;
    final program = controller.selectedProgram.value;

    if (subject == null || program == null || selectedDateRange == null) {
      AppSnackbar.error(context, "Please select Subject, Program, and Date Range");
      return;
    }

    controller.generateReport(
      subjectId: subject.id!,
      studyProgramId: program.id,
      dateRange: selectedDateRange!,
    );
  }

  Future<void> _pickDateRange(BuildContext context) async {
    drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: Text(AppHelper.translate('close').toTitleCase()),
        );
      },
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context), // Use double month on desktop
        initialDateRange: selectedDateRange != null ? drp.DateRange(selectedDateRange!.start, selectedDateRange!.end) : drp.DateRange(DateTime.now().subtract(const Duration(days: 7)), DateTime.now()),
        onDateRangeChanged: (drp.DateRange? newRange) {
          if (newRange != null) {
            setState(() {
              selectedDateRange = ReportDateRange(start: newRange.start, end: newRange.end);
            });
          }
        },
        quickDateRanges: !ResponsiveBuilder.isDesktop(context)
            ? []
            : [
                drp.QuickDateRange(dateRange: null, label: "Remove date range"),
                drp.QuickDateRange(
                  label: 'Last 3 days',
                  dateRange: drp.DateRange(
                    DateTime.now().subtract(const Duration(days: 3)),
                    DateTime.now(),
                  ),
                ),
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
                drp.QuickDateRange(
                  label: 'Last 90 days',
                  dateRange: drp.DateRange(
                    DateTime.now().subtract(const Duration(days: 90)),
                    DateTime.now(),
                  ),
                ),
                drp.QuickDateRange(
                  label: 'Last 180 days',
                  dateRange: drp.DateRange(
                    DateTime.now().subtract(const Duration(days: 180)),
                    DateTime.now(),
                  ),
                ),
              ],
        maximumDateRangeLength: 365, // Example maximum range
        minimumDateRangeLength: 1,
      ),
    );

    print(pickDateRange);

    if (pickDateRange != null) {
      // Update the state with the new date range
      setState(() {
        selectedDateRange = ReportDateRange(start: pickDateRange.start, end: pickDateRange.end);
      });
    }
  }

  // Generic Selection Dialog for Subject and Program
  void _showSelectionDialog<T>({
    required String title,
    required List<T> items,
    required T? selectedItem,
    required String Function(T) itemLabelBuilder,
    required void Function(T?) onItemSelected,
  }) {
    // Determine the ID of the currently selected item
    final selectedItemId = selectedItem != null ? (selectedItem as dynamic).id : null;

    AppModal.show(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          title.toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        content: SizedBox(
          width: ResponsiveBuilder.isDesktop(context) ? 400 : double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final itemId = (item as dynamic).id;
              return RadioListTile<String>(
                title: Text(
                  itemLabelBuilder(item),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                ),
                value: itemId,
                groupValue: selectedItemId,
                onChanged: (value) {
                  onItemSelected(item);
                  Navigator.pop(dialogContext);
                },
                dense: true,
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              AppHelper.translate('cancel'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  void _pickSubject() {
    if (controller.availableSubjects.isEmpty) {
      AppSnackbar.info(context, "No subjects found for this class/teacher.");
      return;
    }
    _showSelectionDialog<SubjectModel>(
      title: AppHelper.translate('select_subject'),
      items: controller.availableSubjects.toList(),
      selectedItem: controller.selectedSubject.value,
      itemLabelBuilder: (s) => s.name ?? 'Unknown Subject',
      onItemSelected: (s) => controller.onSubjectSelected(s),
    );
  }

  void _pickProgram() {
    if (controller.selectedSubject.value == null) {
      AppSnackbar.error(context, "Please select a subject first.");
      return;
    }
    if (controller.availablePrograms.isEmpty) {
      AppSnackbar.info(context, "No study programs found for this subject.");
      return;
    }

    _showSelectionDialog<StudyProgram>(
      title: AppHelper.translate('select_program'),
      items: controller.availablePrograms.toList(),
      selectedItem: controller.selectedProgram.value,
      itemLabelBuilder: (p) => p.name,
      onItemSelected: (p) => controller.onProgramSelected(p),
    );
  }

  // --- NEW: STATISTIC CARD WIDGETS ---

  Widget _buildStatCard(BuildContext context, String title, RxDouble average, IconData icon) {
    return Obx(() {
      final score = average.value;
      final colorUsed = _getGradeColor(score);
      return Container(
        padding: EdgeInsets.all(kSpacing),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(kSpacing),
          boxShadow: [BoxShadow(color: Theme.of(context).shadowColor.withOpacity(0.05), blurRadius: 4, offset: Offset(0, 2))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, size: 24, color: colorUsed),
                Text(
                  '${score.toStringAsFixed(0)}%',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorUsed,
                    fontSize: 24,
                  ),
                ),
              ],
            ),
            SizedBox(height: kSpacing / 2),
            Text(
              title,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12, color: Colors.grey),
            ),
            SizedBox(height: kSpacing / 4),
            LinearProgressIndicator(
              value: score / 100,
              backgroundColor: Colors.grey.withOpacity(0.2),
              color: colorUsed,
              minHeight: 4,
            ),
          ],
        ),
      );
    });
  }

  Widget _buildStatisticCards(BuildContext context) {
    return Obx(() {
      if (controller.reportList.isEmpty && !controller.isLoading.value) {
        return SizedBox.shrink();
      }

      return StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 4 : 2,
        crossAxisSpacing: kSpacing,
        mainAxisSpacing: kSpacing,
        children: [
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: _buildStatCard(
              context,
              'Attendance Average',
              controller.overallAttAverage,
              Symbols.person_check,
            ),
          ),

          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: _buildStatCard(
              context,
              'Task Average',
              controller.overallTaskAverage,
              Symbols.task,
            ),
          ),

          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: _buildStatCard(
              context,
              'Quiz Average',
              controller.overallQuizAverage,
              Symbols.quiz,
            ),
          ),

          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: _buildStatCard(
              context,
              'Activity Average',
              controller.overallActivityAverage,
              Symbols.directions_run,
            ),
          ),
        ],
      );
    });
  }

  // --- NEW: BEHAVIOR DETECTION LOGIC ---

  String _detectStudentBehavior(StudentSubjectReportModel report) {
    final att = report.attendancePercentage;
    final task = report.averageTaskGrade;
    final quiz = report.averageQuizScore;
    final activity = report.progressPercentage;

    const highThreshold = 85.0;
    const lowThreshold = 50.0;
    const inconsistentThreshold = 20.0;

    final scores = [att, task, quiz, activity];
    final minScore = scores.reduce((a, b) => a < b ? a : b);
    final maxScore = scores.reduce((a, b) => a > b ? a : b);
    final variance = maxScore - minScore;

    if (minScore >= highThreshold) {
      return "High Performer: Consistent excellence across all metrics. This student is a model learner.";
    }

    if (att >= highThreshold && activity >= highThreshold && (task < highThreshold || quiz < highThreshold)) {
      if (task >= 60 && quiz >= 60) {
        return "Engaged and Motivated: High participation and attendance, with moderate assessment scores. Focus on increasing average grades.";
      } else {
        return "Highly Engaged but Struggling: Excellent attendance and activity participation, but struggling significantly with assessments. Needs personalized intervention.";
      }
    }

    if (att < lowThreshold || activity < lowThreshold) {
      return "Disengaged/Absent: Low attendance or activity participation is severely impacting overall score. Investigate external factors.";
    }

    if (variance > inconsistentThreshold && maxScore >= 70) {
      return "Inconsistent Performance: Shows high capability in some areas but struggles significantly in others. Identify areas of strength (e.g., Task) vs weakness (e.g., Quiz).";
    }

    if (maxScore < 60) {
      return "Overall Low Achievement: Scores consistently below the passing threshold. A comprehensive academic review is recommended.";
    }

    return "Stable Performance: Scores are generally consistent and indicate an average level of achievement for the reporting period.";
  }

  // --- NEW: CHART PLACEHOLDER WIDGET (Replaces Syncfusion Chart) ---

  Widget _buildPerformanceChart(BuildContext context, StudentSubjectReportModel report) {
    final metrics = [
      {'label': 'Attendance', 'score': report.attendancePercentage},
      {'label': 'Tasks', 'score': report.averageTaskGrade},
      {'label': 'Quizzes', 'score': report.averageQuizScore},
      {'label': 'Activities', 'score': report.progressPercentage},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      height: 160,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(kBorderRadius),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: metrics.map((m) {
          final score = m['score'] as double;
          final label = m['label'] as String;

          final barHeight = 100.0 * (score / 100.0);

          return Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('${score.toStringAsFixed(0)}%', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Tooltip(
                message: '$label: ${score.toStringAsFixed(1)}%',
                child: Container(
                  width: 25,
                  height: barHeight.clamp(5, 120), // Ensure minimum height of 5, max 120
                  decoration: BoxDecoration(
                    color: _getGradeColor(score),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(4),
                      topRight: Radius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
            ],
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => LoadingOverlay(
        isLoading: controller.isLoading.value,
        color: Colors.white.withAlpha((255 * 0.5).round()),
        progressIndicator: SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const LoadingAnimationWidget(),
                const SizedBox(height: 10),
                Text(
                  'Generating Report...',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor),
                ),
              ],
            ),
          ),
        ),
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              AppHelper.translate('student_report').toTitleCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: DynamicButton(
                  onTap: controller.isLoading.value ? null : _generate,
                  builder: (isHovered) => Row(
                    children: [
                      Icon(Remix.file_chart_line, size: 16, color: Colors.white),
                      SizedBox(width: 5),
                      Text(
                        AppHelper.translate('generate').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          body: CustomScrollView(
            slivers: [
              // --- 1. Filter Section (Subject, Program, Date) ---
              SliverPadding(
                padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: EdgeInsets.all(kSpacing),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                      borderRadius: BorderRadius.circular(kSpacing),
                    ),
                    child: Column(
                      children: [
                        // Subject Selector
                        Obx(
                          () => headerData(
                            label: 'Subject',
                            data: controller.selectedSubject.value?.name ?? AppHelper.translate('select_subject').toTitleCase(),
                            onTap: _pickSubject,
                            isPlaceholder: controller.selectedSubject.value == null,
                          ),
                        ),

                        // Study Program Selector
                        Obx(
                          () => headerData(
                            label: 'Program',
                            data: controller.selectedProgram.value?.name ?? AppHelper.translate('select_program').toTitleCase(),
                            onTap: controller.selectedSubject.value != null ? _pickProgram : null,
                            isPlaceholder: controller.selectedProgram.value == null,
                          ),
                        ),

                        // Date Range Selector
                        headerData(
                          label: 'Date Range',
                          data: selectedDateRange == null ? 'Not Set' : '${AppHelper.dateFormat(timestamp: Timestamp.fromDate(selectedDateRange!.start), format: 'd MMM yyyy')} - ${AppHelper.dateFormat(timestamp: Timestamp.fromDate(selectedDateRange!.end), format: 'd MMM yyyy')}',
                          onTap: () => _pickDateRange(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // --- 2. Weight Configuration Section ---
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: EdgeInsets.all(kSpacing),
                    margin: EdgeInsets.only(bottom: kSpacing),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                      borderRadius: BorderRadius.circular(kSpacing),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('grading_weights').toTitleCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        SizedBox(height: kSpacing),
                        _buildWeightSlider(context, "Attendance", controller.weightAttendance, Colors.blueAccent),
                        _buildWeightSlider(context, "Tasks", controller.weightTask, Colors.orangeAccent),
                        _buildWeightSlider(context, "Quizzes", controller.weightQuiz, Colors.purpleAccent),
                        _buildWeightSlider(context, "Activities", controller.weightActivity, Colors.tealAccent),
                        SizedBox(height: 5),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Obx(
                            () => Text(
                              "Total: ${(controller.weightAttendance.value + controller.weightTask.value + controller.weightQuiz.value + controller.weightActivity.value).toStringAsFixed(0)}%",
                              style: Theme.of(
                                context,
                              ).textTheme.bodyMedium?.copyWith(fontSize: 12, fontWeight: FontWeight.bold, color: (controller.weightAttendance.value + controller.weightTask.value + controller.weightQuiz.value + controller.weightActivity.value) != 100 ? Colors.red : Colors.green),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // --- 3. Statistic Cards (NEW) ---
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing),
                sliver: SliverToBoxAdapter(child: !controller.isLoading.value ? _buildStatisticCards(context) : SizedBox.shrink()),
              ),

              // --- 4. Report Table Section ---
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                sliver: SliverToBoxAdapter(
                  child: controller.reportList.isEmpty && !controller.isLoading.value
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Text(
                              AppHelper.translate('no_data_generated').toSentenceCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey),
                            ),
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                            borderRadius: BorderRadius.circular(kSpacing),
                          ),
                          child: _buildReportTable(context),
                        ),
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: kSpacing * 2)), // Padding at the bottom
            ],
          ),
        ),
      ),
    );
  }

  // --- Widget Builders (Unchanged) ---

  Widget _buildWeightSlider(BuildContext context, String label, RxDouble value, Color color) {
    // ... (unchanged _buildWeightSlider implementation)
    return Row(
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(
          child: Obx(
            () => SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: color,
                thumbColor: color,
              ),
              child: Slider(
                value: value.value,
                min: 0,
                max: 100,
                divisions: 100,
                label: value.value.round().toString(),
                onChanged: (v) {
                  value.value = v;
                  // Re-generate report if filters and data are available
                  // if (controller.reportList.isNotEmpty && controller.selectedSubject.value != null && controller.selectedProgram.value != null && selectedDateRange != null) {
                  //   _generate(); // Re-run calculation with new weights
                  // }
                },
              ),
            ),
          ),
        ),
        SizedBox(
          width: 50,
          child: Text(
            "${value.value.toStringAsFixed(0)}%",
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  Widget _buildReportTable(BuildContext context) {
    // ... (unchanged _buildReportTable implementation)
    return Table(
      border: TableBorder.all(
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
        width: 1,
      ),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: ResponsiveBuilder.isDesktop(context)
          ? const {
              0: FixedColumnWidth(50),
              1: FlexColumnWidth(2),
              2: FlexColumnWidth(1),
              3: FlexColumnWidth(1),
              4: FlexColumnWidth(1),
              5: FlexColumnWidth(1),
              6: FlexColumnWidth(1),
            }
          : const {
              0: FixedColumnWidth(30),
              1: FlexColumnWidth(2),
              2: FixedColumnWidth(60),
              3: FixedColumnWidth(50),
              4: FixedColumnWidth(50),
              5: FixedColumnWidth(50),
              6: FixedColumnWidth(50),
            },
      children: [
        // --- Header Row ---
        TableRow(
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
          children: [
            _tableHeaderCell(context, "No"),
            _tableHeaderCell(context, AppHelper.translate('student').toTitleCase()),
            // Attendance Header: Att. [Total Sessions]
            Obx(() => _tableHeaderCell(context, "Att. [${controller.reportList.isNotEmpty ? controller.reportList.first.totalSessions : 0}]", alignCenter: true)),
            // Task Header: Task [Total Assigned Tasks]
            Obx(() => _tableHeaderCell(context, "Task [${controller.totalAssignedTasks.value}]", alignCenter: true)),
            // Quiz Header: Quiz [Total Assigned Quizzes]
            Obx(() => _tableHeaderCell(context, "Quiz [${controller.totalAssignedQuizzes.value}]", alignCenter: true)),
            // Activities Header: Act. [Total Available Activities]
            Obx(() => _tableHeaderCell(context, "Act. [${controller.totalAvailableActivities.value}]", alignCenter: true)),
            _tableHeaderCell(context, "Final", alignCenter: true),
          ],
        ),
        // --- Data Rows ---
        ...controller.reportList.asMap().entries.map((entry) {
          final index = entry.key;
          final report = entry.value;

          return TableRow(
            children: [
              _tableCell(context, (index + 1).toString(), alignCenter: true),
              _tableCell(context, report.student.name ?? '', maxLines: 2, report: report),
              // Attendance: Mark | (Present/Total)
              _tableCell(context, "${report.attendancePercentage.toStringAsFixed(0)}%", alignCenter: true, subText: "(${report.presentCount}/${report.totalSessions})"),
              // Tasks: Mark | (Submitted/Assigned)
              _tableCell(
                context,
                report.averageTaskGrade.toStringAsFixed(0),
                alignCenter: true,
                subText: "(${report.tasksSubmitted}/${report.tasksAssigned})",
              ),
              // Quizzes: Mark | (Attempts/Assigned)
              _tableCell(
                context,
                report.averageQuizScore.toStringAsFixed(0),
                alignCenter: true,
                subText: "(${report.quizzesTaken}/${controller.totalAssignedQuizzes.value})",
              ),
              // Activities: Mark | (Completed/Total Activities)
              _tableCell(
                context,
                "${report.progressPercentage.toStringAsFixed(0)}%",
                alignCenter: true,
                subText: "(${report.activitiesCompleted}/${report.totalActivities})",
              ),
              // Final Grade
              Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: _getGradeColor(report.finalGrade), borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    report.finalGrade.toStringAsFixed(1),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _tableHeaderCell(BuildContext context, String text, {bool alignCenter = false}) {
    // ... (unchanged _tableHeaderCell implementation)
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        textAlign: alignCenter ? TextAlign.center : TextAlign.left,
      ),
    );
  }

  Widget _tableCell(
    BuildContext context,
    String text, {
    bool alignCenter = false,
    int maxLines = 1,
    String? subText,
    StudentSubjectReportModel? report, // NEW: report parameter
  }) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: alignCenter ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              // Highlight clickable student name
              color: report != null ? Theme.of(context).primaryColor : null,
              fontWeight: report != null ? FontWeight.w600 : null,
              decoration: report != null ? TextDecoration.underline : null,
            ),
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
          if (subText != null)
            Text(
              subText,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Colors.grey[600]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );

    // If a report is passed (i.e., this is the student name cell), wrap the content in InkWell
    if (report != null) {
      return InkWell(
        onTap: () => _showStudentDetailsModal(context, report),
        child: content,
      );
    }

    return content;
  }

  Widget headerData({required String label, required String data, VoidCallback? onTap, bool isPlaceholder = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          Flexible(
            child: InkWell(
              onTap: onTap,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      ': $data',
                      style: (isPlaceholder || onTap == null)
                          ? Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey, fontStyle: FontStyle.italic)
                          : Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onTap != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(EvaIcons.editOutline, size: 14, color: Theme.of(context).primaryColor.withOpacity(0.5)),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getGradeColor(double grade) {
    if (grade >= 80) return Colors.green;
    if (grade >= 60) return Colors.orange;
    return Colors.redAccent;
  }

  // Helper function to show the modal with detailed report data
  void _showStudentDetailsModal(BuildContext context, StudentSubjectReportModel report) {
    final studentId = report.student.id;
    final detailedData = controller.detailedStudentData[studentId];

    if (detailedData == null) {
      AppSnackbar.error(context, AppHelper.translate('no_detailed_data_found_for_this_student'));
      return;
    }

    // Safely cast and extract detailed data
    final Map<String, double> taskDetails = detailedData['tasks'] as Map<String, double>? ?? {};
    final Map<String, List<double>> quizDetails = detailedData['quizzes'] as Map<String, List<double>>? ?? {};

    // Custom helper function to format quiz attempts for display
    String formatQuizAttempts(List<double> attempts) {
      if (attempts.isEmpty) return 'N/A';
      // Format each score to 0 decimal places and join them
      return attempts.map((score) => score.toStringAsFixed(0)).join(', ');
    }

    final behaviorText = _detectStudentBehavior(report);

    // Build the content of the modal
    Widget buildDetailList() {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- NEW: PERFORMANCE REPORT & BEHAVIOR ANALYSIS ---
            Text(
              AppHelper.translate('Performance Report').toTitleCase(),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),

            // Behavior Analysis
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 15),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(kBorderRadius),
                border: Border.all(color: Theme.of(context).colorScheme.primary.withOpacity(0.2)),
              ),
              child: Text(
                behaviorText,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
              ),
            ),

            // Performance Chart (Custom Bar Chart replacing Syncfusion Chart)
            _buildPerformanceChart(context, report),

            const SizedBox(height: 20),

            // --- TASK DETAILS ---
            Text(
              AppHelper.translate('Task Details').toTitleCase(),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
            if (taskDetails.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Text(AppHelper.translate('No tasks submitted or graded')),
              )
            else
              ...taskDetails.entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    children: [
                      Expanded(child: Text(entry.key)),
                      Text(
                        '${entry.value.toStringAsFixed(0)}%',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: _getGradeColor(entry.value),
                        ),
                      ),
                    ],
                  ),
                );
              }),

            const SizedBox(height: 20),

            // --- QUIZ DETAILS ---
            Text(
              AppHelper.translate('Quiz Details').toTitleCase(),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
            if (quizDetails.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Text(AppHelper.translate('No quizzes attempted or finished')),
              )
            else
              ...quizDetails.entries.map((entry) {
                final attemptsString = formatQuizAttempts(entry.value);
                final bestAttempt = entry.value.isNotEmpty ? entry.value.reduce((a, b) => a > b ? a : b) : 0.0;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(entry.key)),
                          Text(
                            'Best: ${bestAttempt.toStringAsFixed(0)}%',
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: _getGradeColor(bestAttempt),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0, top: 2.0),
                        child: Text(
                          'Attempts: ($attemptsString)', // e.g., Attempts: (45, 56, 78)
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      );
    }

    // Show the modal
    AppModal.show(
      context: context,
      builder: (context) {
        return Container(
          margin: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
          padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? kSpacing * 2 : kSpacing),
          decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),

          child: buildDetailList(),
        );
      },
    );
  }
}
