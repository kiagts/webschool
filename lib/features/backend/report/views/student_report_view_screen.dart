import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/report/student_subject_report_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

// 1. Add the date range picker package import with an alias
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

// For ReportDateRange model
import '../controllers/student_report_view_controller.dart'; // The new controller

class StudentReportViewScreen extends StatefulWidget {
  final ClassroomModel classroom;
  final String studentId;

  const StudentReportViewScreen({
    super.key,
    required this.classroom,
    required this.studentId,
  });

  @override
  State<StudentReportViewScreen> createState() => _StudentReportViewScreenState();
}

class _StudentReportViewScreenState extends State<StudentReportViewScreen> {
  late StudentReportViewController controller;

  @override
  void initState() {
    super.initState();
    // Initialize the controller, passing required dependencies
    controller = Get.put(
      StudentReportViewController(
        classroomId: widget.classroom.id!,
        studentId: widget.studentId,
        context: context,
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<StudentReportViewController>();
    super.dispose();
  }

  // --- Logic Helpers ---

  Future<void> _pickDateRange(BuildContext context) async {
    final drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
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
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: controller.selectedDateRange.value != null ? drp.DateRange(controller.selectedDateRange.value!.start, controller.selectedDateRange.value!.end) : drp.DateRange(DateTime.now().subtract(const Duration(days: 7)), DateTime.now()),
        onDateRangeChanged: (drp.DateRange? newRange) {
          if (newRange != null) {
            controller.selectedDateRange.value = ReportDateRange(start: newRange.start, end: newRange.end);
            // Don't pop yet, wait for the main dialog to close
          }
        },
        // Using a subset of quick ranges for simplicity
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
      // Update the controller's date range and regenerate report
      controller.selectedDateRange.value = ReportDateRange(start: pickDateRange.start, end: pickDateRange.end);
      controller.generateOverallReport();
    }
  }

  Color _getGradeColor(double grade) {
    if (grade >= 80) return Colors.green;
    if (grade >= 60) return Colors.orange;
    return Colors.redAccent;
  }

  // --- Widget Builders ---

  Widget _buildReportTable(BuildContext context) {
    return Obx(() {
      if (controller.subjectReports.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Text(
              controller.isLoading.value ? "Calculating report..." : AppHelper.translate('no_subject_data_found_for_this_period').toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey),
            ),
          ),
        );
      }

      // Calculate Overall GPA
      final totalSubjects = controller.subjectReports.length;
      final overallGradeSum = controller.subjectReports.map((r) => r.finalGrade).reduce((a, b) => a + b);
      final overallAverage = totalSubjects > 0 ? overallGradeSum / totalSubjects : 0.0;

      return Column(
        children: [
          // Overall Average GPA Card
          Container(
            padding: EdgeInsets.all(kSpacing),
            margin: EdgeInsets.only(bottom: kSpacing),
            decoration: BoxDecoration(
              color: _getGradeColor(overallAverage).withOpacity(0.1),
              borderRadius: BorderRadius.circular(kSpacing),
              border: Border.all(color: _getGradeColor(overallAverage).withOpacity(0.5)),
            ),
            child: Row(
              children: [
                Icon(Symbols.grade, size: 30, color: _getGradeColor(overallAverage)),
                SizedBox(width: kSpacing),
                Text(
                  'Overall GPA:',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                Spacer(),
                Text(
                  overallAverage.toStringAsFixed(2),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 30,
                    color: _getGradeColor(overallAverage),
                  ),
                ),
              ],
            ),
          ),

          // Subject-by-Subject Table
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              borderRadius: BorderRadius.circular(kSpacing),
            ),
            child: Table(
              border: TableBorder.all(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                width: 1,
              ),
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              columnWidths: ResponsiveBuilder.isDesktop(context)
                  ? const {
                      0: FixedColumnWidth(50),
                      1: FlexColumnWidth(3), // Subject Name
                      2: FlexColumnWidth(1), // Att.
                      3: FlexColumnWidth(1), // Task
                      4: FlexColumnWidth(1), // Quiz
                      5: FlexColumnWidth(1), // Act.
                      6: FlexColumnWidth(1), // Final
                    }
                  : const {
                      0: FixedColumnWidth(30),
                      1: FlexColumnWidth(3),
                      2: FixedColumnWidth(50),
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
                    _tableHeaderCell(context, AppHelper.translate('Subject').toTitleCase()),
                    _tableHeaderCell(context, "Att.", alignCenter: true),
                    _tableHeaderCell(context, "Task", alignCenter: true),
                    _tableHeaderCell(context, "Quiz", alignCenter: true),
                    _tableHeaderCell(context, "Act.", alignCenter: true),
                    _tableHeaderCell(context, "Final", alignCenter: true),
                  ],
                ),
                // --- Data Rows ---
                ...controller.subjectReports.asMap().entries.map((entry) {
                  final index = entry.key;
                  final report = entry.value;

                  return TableRow(
                    children: [
                      _tableCell(context, (index + 1).toString(), alignCenter: true),
                      _tableCell(context, report.subject.name ?? '', maxLines: 2),
                      _tableCell(context, "${report.attendancePercentage.toStringAsFixed(0)}%", alignCenter: true, subText: "(${report.totalSessions})"),
                      _tableCell(context, report.averageTaskGrade.toStringAsFixed(0), alignCenter: true, subText: "(${report.tasksAssigned})"),
                      _tableCell(context, report.averageQuizScore.toStringAsFixed(0), alignCenter: true, subText: "(${report.quizzesAssigned})"),
                      _tableCell(context, "${report.progressPercentage.toStringAsFixed(0)}%", alignCenter: true, subText: "(${report.activitiesTotal})"),
                      // Final Grade Cell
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
                }).toList(),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _tableHeaderCell(BuildContext context, String text, {bool alignCenter = false}) {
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
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: alignCenter ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: subText == null ? FontWeight.w500 : null,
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
  }

  Widget headerData({required String label, required String data, VoidCallback? onTap}) {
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
                      style: (onTap == null) ? Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey, fontStyle: FontStyle.italic) : Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w500),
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
                  'Generating Report for ${controller.subjectReports.length} subjects...',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor),
                ),
              ],
            ),
          ),
        ),
        child: Scaffold(
          appBar: AppBar(
            title: Obx(
              () => Text(
                (controller.student.value?.name ?? 'Student').toTitleCase() + ' - Overall Report',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: DynamicButton(
                  onTap: controller.isLoading.value ? null : controller.generateOverallReport,
                  builder: (isHovered) => Row(
                    children: [
                      Icon(Remix.refresh_line, size: 16, color: Colors.white),
                      SizedBox(width: 5),
                      Text(
                        AppHelper.translate('refresh').toSentenceCase(),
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
              // --- 1. Filter Section (Date Range) ---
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
                    child: Obx(
                      () => headerData(
                        label: 'Date Range',
                        data: controller.selectedDateRange.value == null
                            ? 'Not Set'
                            : '${AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.selectedDateRange.value!.start), format: 'd MMM yyyy')} - ${AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.selectedDateRange.value!.end), format: 'd MMM yyyy')}',
                        onTap: () => _pickDateRange(context),
                      ),
                    ),
                  ),
                ),
              ),

              // --- 2. Report Table Section ---
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                sliver: SliverToBoxAdapter(
                  child: _buildReportTable(context),
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: kSpacing * 2)), // Padding at the bottom
            ],
          ),
        ),
      ),
    );
  }
}
