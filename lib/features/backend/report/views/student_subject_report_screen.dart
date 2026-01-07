import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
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

// Date range picker import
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
  static const double desktopPadding = 120.0;

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentSubjectReportController(classroomId: widget.classroom.id!, context: context));

    final now = DateTime.now();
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
    final programs = controller.selectedPrograms;

    if (subject == null || programs.isEmpty || selectedDateRange == null) {
      AppSnackbar.error(context, "Please select Subject, at least one Program, and Date Range");
      return;
    }

    controller.generateReport(
      subjectId: subject.id!,
      dateRange: selectedDateRange!,
    );
  }

  Future<void> _pickDateRange(BuildContext context) async {
    drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppHelper.translate('close').toTitleCase()),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(selectedDateRange),
              child: Text(AppHelper.translate('confirm').toTitleCase()),
            ),
          ],
        );
      },
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: selectedDateRange != null ? drp.DateRange(selectedDateRange!.start, selectedDateRange!.end) : drp.DateRange(DateTime.now().subtract(const Duration(days: 7)), DateTime.now()),
        onDateRangeChanged: (drp.DateRange? newRange) {
          if (newRange != null) {
            onDateRangeChanged(newRange);
          }
        },
        quickDateRanges: !ResponsiveBuilder.isDesktop(context)
            ? []
            : [
                drp.QuickDateRange(dateRange: null, label: "Remove date range"),
                drp.QuickDateRange(
                  label: 'Last 30 days',
                  dateRange: drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now()),
                ),
              ],
        maximumDateRangeLength: 365,
        minimumDateRangeLength: 1,
      ),
    );

    if (pickDateRange != null) {
      setState(() {
        selectedDateRange = ReportDateRange(start: pickDateRange.start, end: pickDateRange.end);
      });
    }
  }

  void _showSelectionDialog<T>({
    required String title,
    required List<T> items,
    required T? selectedItem,
    required String Function(T) itemLabelBuilder,
    required void Function(T?) onItemSelected,
  }) {
    final selectedItemId = selectedItem != null ? (selectedItem as dynamic).id : null;

    AppModal.show(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          title.toTitleCase(),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: ResponsiveBuilder.isDesktop(context) ? 400 : double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final itemId = (item as dynamic).id;
              final isSelected = itemId == selectedItemId;

              return RadioListTile<String>(
                title: Text(
                  itemLabelBuilder(item),
                  style: TextStyle(fontSize: 14, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                ),
                activeColor: Theme.of(context).primaryColor,
                value: itemId,
                groupValue: selectedItemId,
                onChanged: (value) {
                  onItemSelected(item);
                  Navigator.pop(dialogContext);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppHelper.translate('cancel')),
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

  // Updated to Support Multi-Select via Checkboxes
  void _pickProgram() {
    if (controller.selectedSubject.value == null) {
      AppSnackbar.error(context, "Please select a subject first.");
      return;
    }
    if (controller.availablePrograms.isEmpty) {
      AppSnackbar.info(context, "No study programs found for this subject.");
      return;
    }

    AppModal.show(
      context: context,
      builder: (dialogContext) => Obx(
        () => AlertDialog(
          insetPadding: EdgeInsets.all(20),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate('select_programs').toTitleCase(), style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              TextButton(
                onPressed: () => controller.toggleAllPrograms(),
                child: Text(controller.selectedPrograms.length == controller.availablePrograms.length ? "Clear All" : "Select All"),
              ),
            ],
          ),
          content: SizedBox(
            width: ResponsiveBuilder.isDesktop(context) ? 400 : double.maxFinite,
            height: 300,
            child: ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: controller.availablePrograms.length,
              itemBuilder: (context, index) {
                final program = controller.availablePrograms[index];
                final isSelected = controller.selectedPrograms.contains(program);

                return CheckboxListTile(
                  title: Text(program.name, style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                  value: isSelected,
                  activeColor: Theme.of(context).primaryColor,
                  onChanged: (val) => controller.toggleProgram(program),
                );
              },
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(AppHelper.translate('done')),
            ),
          ],
        ),
      ),
    );
  }

  // --- UI Components ---

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDesktop = ResponsiveBuilder.isDesktop(context);
      final padding = EdgeInsets.symmetric(
        horizontal: isDesktop ? desktopPadding : kSpacing,
        vertical: kSpacing,
      );

      return Scaffold(
        backgroundColor: Theme.of(context).canvasColor,
        appBar: AppBar(
          title: const Text("Class Progress Report", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          backgroundColor: Theme.of(context).cardColor,
          elevation: 0.5,
          iconTheme: IconThemeData(color: Theme.of(context).textTheme.bodyLarge?.color),
          titleTextStyle: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color, fontSize: 18, fontWeight: FontWeight.bold),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: IconButton(
                tooltip: "Generate Report",
                onPressed: controller.isLoading.value ? null : _generate,
                icon: controller.isLoading.value ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(EvaIcons.syncOutline, color: Theme.of(context).primaryColor),
              ),
            ),
          ],
        ),
        body: LoadingOverlay(
          isLoading: controller.isLoading.value,
          color: Colors.black.withOpacity(0.3),
          progressIndicator: const LoadingAnimationWidget(),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: padding,
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // 1. Configuration Cards (Filters + Weights)
                    _buildConfigurationSection(context),
                    const SizedBox(height: kSpacing),

                    // 2. Performance Overview (Gradient Card)
                    if (controller.reportList.isNotEmpty) ...[
                      _buildOverallPerformanceCard(),
                      const SizedBox(height: kSpacing),
                    ],
                  ]),
                ),
              ),

              // 3. Student List Table
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: isDesktop ? desktopPadding : kSpacing),
                sliver: SliverToBoxAdapter(
                  child: controller.reportList.isEmpty && !controller.isLoading.value ? _buildEmptyState() : _buildReportTableContainer(context),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: kSpacing * 3)),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(EvaIcons.fileTextOutline, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            "Select Subject & Programs to generate report.",
            style: TextStyle(color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildConfigurationSection(BuildContext context) {
    return Column(
      children: [
        // Top Row: Filters
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
          ),
          child: Column(
            children: [
              // Row 1: Selectors
              Row(
                children: [
                  Expanded(
                    child: _buildFilterItem(label: "Subject", value: controller.selectedSubject.value?.name, placeholder: "Select Subject", icon: EvaIcons.bookOpenOutline, onTap: _pickSubject),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Obx(() {
                      final count = controller.selectedPrograms.length;
                      String? label;
                      if (count == 0)
                        label = null;
                      else if (count == controller.availablePrograms.length && count > 0)
                        label = "All Selected";
                      else if (count == 1)
                        label = controller.selectedPrograms.first.name;
                      else
                        label = "$count Selected";

                      return _buildFilterItem(label: "Programs", value: label, placeholder: "Select Programs", icon: EvaIcons.layersOutline, onTap: controller.selectedSubject.value != null ? _pickProgram : null);
                    }),
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.symmetric(vertical: 16.0),
                child: Divider(height: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
              ),
              // Row 2: Date & Generate
              Row(
                children: [
                  Expanded(
                    child: _buildFilterItem(
                      label: "Period",
                      value: selectedDateRange == null ? null : "${DateFormat('d MMM').format(selectedDateRange!.start)} - ${DateFormat('d MMM yyyy').format(selectedDateRange!.end)}",
                      placeholder: "Select Date Range",
                      icon: EvaIcons.calendarOutline,
                      onTap: () => _pickDateRange(context),
                    ),
                  ),
                  if (ResponsiveBuilder.isDesktop(context)) ...[
                    const Spacer(),

                    DynamicButton(
                      onTap: controller.isLoading.value ? null : _generate,
                      builder: (isHovered) {
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 4,
                          children: [
                            Text(
                              "Generate Report",
                              style: TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w600, letterSpacing: 1.2),
                            ),
                            Icon(Symbols.bar_chart, color: Colors.white),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: kSpacing),

        // ... (Keep existing Weights Expander logic same as previous file) ...
        // Weights Expander
        ExpansionTile(
          title: Text(
            "Grading Weights Configuration",
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
          ),
          tilePadding: EdgeInsets.zero,
          collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withOpacity(0.1)),
              ),
              child: Column(
                children: [
                  _buildWeightSliderRow("Attendance", controller.weightAttendance, Colors.blue),
                  _buildWeightSliderRow("Tasks", controller.weightTask, Colors.orange),
                  _buildWeightSliderRow("Quizzes", controller.weightQuiz, Colors.purple),
                  _buildWeightSliderRow("Activities", controller.weightActivity, Colors.teal),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Obx(() {
                      final total = controller.weightAttendance.value + controller.weightTask.value + controller.weightQuiz.value + controller.weightActivity.value;
                      final is100 = total == 100;
                      return Text(
                        "Total Weight: ${total.toStringAsFixed(0)}%",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: is100 ? Colors.green : Colors.red,
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ... (Keep existing _buildFilterItem, _buildWeightSliderRow) ...
  Widget _buildFilterItem({required String label, String? value, required String placeholder, required IconData icon, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.05), shape: BoxShape.circle),
              child: Icon(icon, color: Theme.of(context).primaryColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value ?? placeholder,
                    style: TextStyle(fontWeight: value != null ? FontWeight.bold : FontWeight.normal, color: value != null ? Theme.of(context).textTheme.bodyLarge?.color : Colors.grey.shade400, fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (onTap != null) Icon(EvaIcons.chevronDown, size: 16, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }

  Widget _buildWeightSliderRow(String label, RxDouble value, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: Obx(
            () => SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: color,
                thumbColor: color,
                inactiveTrackColor: color.withOpacity(0.1),
              ),
              child: Slider(
                value: value.value,
                min: 0,
                max: 100,
                divisions: 20,
                label: value.value.round().toString(),
                onChanged: (v) => value.value = v,
              ),
            ),
          ),
        ),
        SizedBox(
          width: 40,
          child: Obx(
            () => Text(
              "${value.value.toStringAsFixed(0)}%",
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              textAlign: TextAlign.end,
            ),
          ),
        ),
      ],
    );
  }

  // ... (Keep existing _buildOverallPerformanceCard and Table logic) ...
  // --- OVERALL PERFORMANCE CARD ---
  Widget _buildOverallPerformanceCard() {
    final attAvg = controller.overallAttAverage.value;
    final taskAvg = controller.overallTaskAverage.value;
    final quizAvg = controller.overallQuizAverage.value;
    final actAvg = controller.overallActivityAverage.value;

    // Counts
    final totalAtt = controller.reportList.isNotEmpty ? controller.reportList.first.totalSessions : 0;
    final totalTasks = controller.totalAssignedTasks.value;
    final totalQuizzes = controller.totalAssignedQuizzes.value;
    final totalActs = controller.totalAvailableActivities.value;

    final classScore = (attAvg + taskAvg + quizAvg + actAvg) / 4;

    return Container(
      padding: const EdgeInsets.all(24),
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
                "Class Performance Overview",
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Icon(Symbols.pie_chart, color: Colors.white.withOpacity(0.8)),
            ],
          ),
          const SizedBox(height: 24),

          ResponsiveBuilder.isDesktop(context)
              ? Row(
                  children: [
                    _buildClassScoreBadge(classScore),
                    const SizedBox(width: 32),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStatColumn("Attendance", attAvg, "$totalAtt Sessions", EvaIcons.peopleOutline),
                          _buildStatColumn("Tasks", taskAvg, "$totalTasks Assigned", EvaIcons.edit2Outline),
                          _buildStatColumn("Quizzes", quizAvg, "$totalQuizzes Assigned", EvaIcons.questionMarkCircleOutline),
                          _buildStatColumn("Activities", actAvg, "$totalActs Total", EvaIcons.activityOutline),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Row(children: [_buildClassScoreBadge(classScore)]),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildStatColumn("Attendance", attAvg, "$totalAtt Sessions", EvaIcons.peopleOutline),
                        _buildStatColumn("Tasks", taskAvg, "$totalTasks Assigned", EvaIcons.edit2Outline),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildStatColumn("Quizzes", quizAvg, "$totalQuizzes Assigned", EvaIcons.questionMarkCircleOutline),
                        _buildStatColumn("Activities", actAvg, "$totalActs Total", EvaIcons.activityOutline),
                      ],
                    ),
                  ],
                ),
        ],
      ),
    );
  }

  Widget _buildClassScoreBadge(double score) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Avg Class Score", style: TextStyle(color: Colors.white70, fontSize: 12)),
          Text(
            "${score.toStringAsFixed(1)}%",
            style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, double value, String subLabel, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 20),
        const SizedBox(height: 8),
        Text(
          "${value.toStringAsFixed(0)}%",
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20),
        ),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        // Added Count Sub-label
        const SizedBox(height: 2),
        Text(
          subLabel,
          style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 10, fontStyle: FontStyle.italic),
        ),
      ],
    );
  }

  Widget _buildReportTableContainer(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                const Icon(EvaIcons.listOutline, size: 20),
                const SizedBox(width: 8),
                Text("Student List (${controller.reportList.length})", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          _buildReportTable(context),
        ],
      ),
    );
  }

  Widget _buildReportTable(BuildContext context) {
    // Dynamic Header Labels with Total Counts
    final attLabel = "Att. [${controller.reportList.isNotEmpty ? controller.reportList.first.totalSessions : 0}]";
    final taskLabel = "Task [${controller.totalAssignedTasks.value}]";
    final quizLabel = "Quiz [${controller.totalAssignedQuizzes.value}]";
    final actLabel = "Act. [${controller.totalAvailableActivities.value}]";

    // Check screen size
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    // Define Table Widget
    Widget tableContent = Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: isDesktop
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
              0: FixedColumnWidth(40),
              1: FixedColumnWidth(150),
              2: FixedColumnWidth(80),
              3: FixedColumnWidth(70),
              4: FixedColumnWidth(70),
              5: FixedColumnWidth(70),
              6: FixedColumnWidth(60),
            },
      children: [
        // Header
        TableRow(
          decoration: BoxDecoration(
            color: Theme.of(context).canvasColor,
            borderRadius: BorderRadius.circular(8),
          ),
          children: [
            _th("No"),
            _th("Student"),
            _th(attLabel, alignCenter: true),
            _th(taskLabel, alignCenter: true),
            _th(quizLabel, alignCenter: true),
            _th(actLabel, alignCenter: true),
            _th("Final", alignCenter: true),
          ],
        ),
        // Spacer
        const TableRow(children: [SizedBox(height: 8), SizedBox(height: 8), SizedBox(height: 8), SizedBox(height: 8), SizedBox(height: 8), SizedBox(height: 8), SizedBox(height: 8)]),
        // Data
        ...controller.reportList.asMap().entries.map((entry) {
          final index = entry.key;
          final report = entry.value;

          return TableRow(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.grey.withOpacity(0.1))),
            ),
            children: [
              _td((index + 1).toString(), alignCenter: true, isMuted: true),
              InkWell(
                onTap: () => _showStudentDetailsModal(context, report),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
                  child: Text(
                    report.student.name ?? 'Unknown',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              _tdWithSub("${report.attendancePercentage.toStringAsFixed(0)}%", "(${report.presentCount}/${report.totalSessions})", alignCenter: true),
              _tdWithSub(report.averageTaskGrade.toStringAsFixed(0), "(${report.tasksSubmitted}/${report.tasksAssigned})", alignCenter: true),
              _tdWithSub(report.averageQuizScore.toStringAsFixed(0), "(${report.quizzesTaken}/${controller.totalAssignedQuizzes.value})", alignCenter: true),
              _tdWithSub("${report.progressPercentage.toStringAsFixed(0)}%", "(${report.activitiesCompleted}/${report.totalActivities})", alignCenter: true),

              // Final Grade
              Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getGradeColor(report.finalGrade).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    report.finalGrade.toStringAsFixed(0),
                    style: TextStyle(fontWeight: FontWeight.bold, color: _getGradeColor(report.finalGrade), fontSize: 12),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );

    if (isDesktop) return tableContent;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 600),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16.0),
          child: tableContent,
        ),
      ),
    );
  }

  // ... (Keep existing _th, _td, _tdWithSub, _getGradeColor, _getBehaviorColor, _detectStudentBehavior, _showStudentDetailsModal, _buildDetailSection logic same as previous file) ...
  // These helper methods remain identical to the previous version provided in the prompt's `student_subject_report_screen.dart`

  Widget _th(String text, {bool alignCenter = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
        textAlign: alignCenter ? TextAlign.center : TextAlign.left,
      ),
    );
  }

  Widget _td(String text, {bool alignCenter = false, bool isMuted = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Text(
        text,
        style: TextStyle(fontSize: 13, color: isMuted ? Colors.grey.shade400 : Theme.of(context).textTheme.bodyMedium?.color),
        textAlign: alignCenter ? TextAlign.center : TextAlign.left,
      ),
    );
  }

  Widget _tdWithSub(String mainText, String subText, {bool alignCenter = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Column(
        crossAxisAlignment: alignCenter ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(
            mainText,
            style: TextStyle(fontSize: 13, color: Theme.of(context).textTheme.bodyMedium?.color, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 2),
          Text(
            subText,
            style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Color _getGradeColor(double grade) {
    if (grade >= 85) return const Color(0xFF2ebf91);
    if (grade >= 70) return Colors.blue;
    if (grade >= 50) return Colors.orange;
    return const Color(0xFFFF5E62);
  }

  Color _getBehaviorColor(StudentSubjectReportModel report) {
    if (report.finalGrade >= 85) return const Color(0xFF2ebf91);
    if (report.finalGrade < 50) return const Color(0xFFFF5E62);
    final wAtt = controller.weightAttendance.value;
    final wTask = controller.weightTask.value;
    final wQuiz = controller.weightQuiz.value;
    final wAct = controller.weightActivity.value;
    final lostAtt = (100 - report.attendancePercentage) * (wAtt / 100);
    final lostTask = (100 - report.averageTaskGrade) * (wTask / 100);
    final lostQuiz = (100 - report.averageQuizScore) * (wQuiz / 100);
    final lostAct = (100 - report.progressPercentage) * (wAct / 100);
    final losses = [lostAtt, lostTask, lostQuiz, lostAct];
    final biggestDragValue = losses.reduce((a, b) => a > b ? a : b);
    final maxWeight = [wAtt, wTask, wQuiz, wAct].reduce((a, b) => a > b ? a : b);
    if (biggestDragValue > 10.0 || maxWeight > 60) return Colors.orange;
    return Colors.blue;
  }

  String _detectStudentBehavior(StudentSubjectReportModel report) {
    final wAtt = controller.weightAttendance.value;
    final wTask = controller.weightTask.value;
    final wQuiz = controller.weightQuiz.value;
    final wAct = controller.weightActivity.value;
    final lostAtt = (100 - report.attendancePercentage) * (wAtt / 100);
    final lostTask = (100 - report.averageTaskGrade) * (wTask / 100);
    final lostQuiz = (100 - report.averageQuizScore) * (wQuiz / 100);
    final lostAct = (100 - report.progressPercentage) * (wAct / 100);
    final losses = {'Attendance': lostAtt, 'Tasks': lostTask, 'Quizzes': lostQuiz, 'Activities': lostAct};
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
    if (maxWeight > 60 && losses.entries.firstWhere((e) => e.value == biggestDragValue).key == biggestDragKey) return "Weight Sensitivity: This grade is highly sensitive to $biggestDragKey (weighted at ${maxWeight.toStringAsFixed(0)}%). Focus improvement efforts here.";
    return "Stable Performance: The student shows average consistency. To improve, focus on $biggestDragKey (currently costing ${biggestDragValue.toStringAsFixed(1)} grade points).";
  }

  void _showStudentDetailsModal(BuildContext context, StudentSubjectReportModel report) {
    final studentId = report.student.id;
    final detailedData = controller.detailedStudentData[studentId];

    if (detailedData == null) {
      AppSnackbar.error(context, "No detailed data found.");
      return;
    }

    final taskDetails = detailedData['tasks'] as Map<String, double>? ?? {};
    final quizDetails = detailedData['quizzes'] as Map<String, List<double>>? ?? {};
    final behaviorText = _detectStudentBehavior(report);
    final behaviorColor = _getBehaviorColor(report);

    AppModal.show(
      context: context,
      builder: (context) {
        return Container(
          width: double.infinity,
          margin: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopPadding : kSpacing),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16)),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(report.student.name ?? "Student Details", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(EvaIcons.close)),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: behaviorColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: behaviorColor.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(EvaIcons.infoOutline, color: behaviorColor, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          behaviorText,
                          style: TextStyle(fontSize: 13, color: behaviorColor, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _buildDetailSection("Task Breakdown", taskDetails, (v) => "${v.toStringAsFixed(0)}%"),
                const SizedBox(height: 24),
                _buildDetailSection("Quiz Breakdown", quizDetails, (v) {
                  final list = v as List<double>;
                  if (list.isEmpty) return "N/A";
                  final best = list.reduce((a, b) => a > b ? a : b);
                  return "Best: ${best.toStringAsFixed(0)}% (${list.length} attempts)";
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailSection(String title, Map<String, dynamic> data, String Function(dynamic) valueFormatter) {
    if (data.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        ...data.entries.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 20,
              children: [
                Expanded(
                  child: Text(entry.key, style: TextStyle(color: Colors.grey.shade700)),
                ),
                Text(valueFormatter(entry.value), style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
