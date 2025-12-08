import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/report/student_subject_report_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// Import the controller and the renamed custom date range class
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

  // Use the custom ReportDateRange class for local storage
  SubjectModel? selectedSubject;
  String? selectedProgramId;
  ReportDateRange? selectedDateRange; // <-- FIX: Use ReportDateRange

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentSubjectReportController());

    final now = DateTime.now();
    selectedDateRange = ReportDateRange(
      // <-- FIX: Use ReportDateRange constructor
      start: DateTime(now.year, now.month, 1),
      end: now,
    );
  }

  @override
  void dispose() {
    Get.delete<StudentSubjectReportController>();
    super.dispose();
  }

  // --- Logic Helpers ---

  Future<void> _pickDateRange(BuildContext context) async {
    // NOTE: showDateRangePicker returns Flutter's built-in DateTimeRange
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      // To initialize, convert custom ReportDateRange back to built-in DateTimeRange
      initialDateRange: selectedDateRange != null ? DateTimeRange(start: selectedDateRange!.start, end: selectedDateRange!.end) : null,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        // CONVERT the built-in DateTimeRange back to the custom ReportDateRange
        selectedDateRange = ReportDateRange(start: picked.start, end: picked.end);
      });
    }
  }

  void _generate() {
    if (selectedSubject == null || selectedProgramId == null || selectedDateRange == null) {
      AppSnackbar.error(context, "Please select Subject, Program, and Date Range");
      return;
    }

    controller.generateReport(
      classroomId: widget.classroom.id!,
      subjectId: selectedSubject!.id!,
      studyProgramId: selectedProgramId!,
      dateRange: selectedDateRange!, // <-- Pass the custom ReportDateRange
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
                  onTap: _generate,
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
                        // Subject Selector (Mocked Logic)
                        headerData(
                          label: 'Subject',
                          data: selectedSubject?.name ?? AppHelper.translate('select_subject').toTitleCase(),
                          onTap: () {
                            AppSnackbar.info(context, "Open Subject Selector Dialog");
                            setState(() {
                              selectedSubject = SubjectModel(id: 'sub_1', name: 'Mathematics');
                            });
                          },
                          isPlaceholder: selectedSubject == null,
                        ),

                        // Study Program Selector (Mocked Logic)
                        headerData(
                          label: 'Program',
                          data: selectedProgramId ?? AppHelper.translate('select_program').toTitleCase(),
                          onTap: () {
                            AppSnackbar.info(context, "Open Program Selector Dialog");
                            setState(() {
                              selectedProgramId = 'prog_123'; // Logic to get name needed
                            });
                          },
                          isPlaceholder: selectedProgramId == null,
                        ),

                        // Date Range Selector
                        headerData(
                          label: 'Date Range',
                          data: selectedDateRange == null ? 'Not Set' : '${AppHelper.dateFormat(timestamp: Timestamp.fromDate(selectedDateRange!.start), format: 'd MMM')} - ${AppHelper.dateFormat(timestamp: Timestamp.fromDate(selectedDateRange!.end), format: 'd MMM yyyy')}',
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
                          child: Text(
                            "Total: ${(controller.weightAttendance.value + controller.weightTask.value + controller.weightQuiz.value + controller.weightActivity.value).toStringAsFixed(0)}%",
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, fontWeight: FontWeight.bold, color: (controller.weightAttendance.value + controller.weightTask.value + controller.weightQuiz.value + controller.weightActivity.value) != 100 ? Colors.red : Colors.green),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // --- 3. Report Table Section ---
              SliverPadding(
                padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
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
            ],
          ),
        ),
      ),
    );
  }

  // --- Widget Builders ---

  Widget _buildWeightSlider(BuildContext context, String label, RxDouble value, Color color) {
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
          child: SliderTheme(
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
                // Only re-generate if we have valid filters already set
                if (controller.reportList.isNotEmpty && selectedSubject != null && selectedProgramId != null && selectedDateRange != null) {
                  controller.generateReport(classroomId: widget.classroom.id!, subjectId: selectedSubject!.id!, studyProgramId: selectedProgramId!, dateRange: selectedDateRange!);
                }
              },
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
            _tableHeaderCell(context, "Att.", alignCenter: true),
            _tableHeaderCell(context, "Task", alignCenter: true),
            _tableHeaderCell(context, "Quiz", alignCenter: true),
            _tableHeaderCell(context, "Act.", alignCenter: true),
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
              _tableCell(context, report.student.name ?? '', maxLines: 2),
              // Attendance
              _tableCell(context, "${report.attendancePercentage.toStringAsFixed(0)}%", alignCenter: true, subText: "(${report.presentCount}/${report.totalSessions})"),
              // Tasks
              _tableCell(context, report.averageTaskGrade.toStringAsFixed(0), alignCenter: true),
              // Quizzes
              _tableCell(context, report.averageQuizScore.toStringAsFixed(0), alignCenter: true),
              // Activities
              _tableCell(context, "${report.progressPercentage.toStringAsFixed(0)}%", alignCenter: true),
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

  Widget _tableCell(BuildContext context, String text, {bool alignCenter = false, int maxLines = 1, String? subText}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
      child: Column(
        crossAxisAlignment: alignCenter ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            textAlign: alignCenter ? TextAlign.center : TextAlign.left,
          ),
          if (subText != null)
            Text(
              subText,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Colors.grey),
              textAlign: alignCenter ? TextAlign.center : TextAlign.left,
            ),
        ],
      ),
    );
  }

  Widget headerData({required String label, required String data, VoidCallback? onTap, bool isPlaceholder = false}) => Padding(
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
                    style: isPlaceholder ? Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey, fontStyle: FontStyle.italic) : Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w500),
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

  Color _getGradeColor(double grade) {
    if (grade >= 80) return Colors.green;
    if (grade >= 60) return Colors.orange;
    return Colors.redAccent;
  }
}
