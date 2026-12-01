import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';

import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/report/student_subject_report_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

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
  static const double desktopPadding = 32.0;
  static const double mobilePadding = 16.0;

  // Futuristic Soft & Clean Palette
  final Color _primarySoft = const Color(0xFF7BAAF7);
  final Color _emeraldSoft = const Color(0xFF6EE7B7);
  final Color _roseSoft = const Color(0xFFE56A63);
  final Color _orangeSoft = const Color(0xFFFCD34D);
  final Color _purpleSoft = const Color(0xFFC4B5FD);
  final Color _cyanSoft = const Color(0xFF5EEAD4);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  bool _isDialogShowing = false;
  Worker? _loadingWorker;

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentSubjectReportController(classroomId: widget.classroom.id!, context: context));

    final now = DateTime.now();
    selectedDateRange = ReportDateRange(start: DateTime(now.year, now.month, 1), end: now);

    _loadingWorker = everAll([controller.isLoading, controller.isGenerating], (_) {
      final isBusy = controller.isLoading.value || controller.isGenerating.value;
      final text = controller.isGenerating.value ? AppHelper.translate('crunching_data') : AppHelper.translate('loading');

      if (isBusy && !_isDialogShowing) {
        _isDialogShowing = true;
        showDialog(
          context: context,
          useRootNavigator: true,
          useSafeArea: false,
          barrierDismissible: false,
          barrierColor: Colors.black.withOpacity(0.4),
          builder: (context) => Scaffold(
            backgroundColor: Colors.transparent,
            body: Center(
              child: Container(
                width: 200,
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, spreadRadius: 5)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LoadingAnimationWidget(height: 30),
                    const SizedBox(height: 16),
                    Text(
                      text,
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ).then((_) => _isDialogShowing = false);
      } else if (!isBusy && _isDialogShowing) {
        Navigator.of(context, rootNavigator: true).pop();
        _isDialogShowing = false;
      }
    });
  }

  @override
  void dispose() {
    _loadingWorker?.dispose();
    Get.delete<StudentSubjectReportController>();
    super.dispose();
  }

  // --- Logic Helpers ---

  void _generate() {
    final subject = controller.selectedSubject.value;
    final programs = controller.selectedPrograms;

    if (subject == null || programs.isEmpty || selectedDateRange == null) {
      AppSnackbar.error(context, AppHelper.translate('please_select_subject_program_date'));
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
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                AppHelper.translate('close').toTitleCase(),
                style: TextStyle(color: _textSub, fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(selectedDateRange),
              child: Text(
                AppHelper.translate('confirm').toTitleCase(),
                style: TextStyle(color: _primarySoft, fontSize: 12, fontWeight: FontWeight.w600),
              ),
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
                drp.QuickDateRange(dateRange: null, label: AppHelper.translate('remove_date_range')),
                drp.QuickDateRange(
                  label: AppHelper.translate('last_30_days'),
                  dateRange: drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now()),
                ),
                drp.QuickDateRange(
                  label: AppHelper.translate('last_7_days'),
                  dateRange: drp.DateRange(DateTime.now().subtract(const Duration(days: 7)), DateTime.now()),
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

  void _pickSubject() {
    if (controller.availableSubjects.isEmpty) {
      AppSnackbar.info(context, AppHelper.translate('no_subjects_found_for_class_teacher'));
      return;
    }

    SubjectSelectBottomSheet.show(
      context,
      subjects: controller.availableSubjects.toList(),
      selectedSubject: controller.selectedSubject.value,
      onSubjectSelected: (s) => controller.onSubjectSelected(s),
    );
  }

  void _pickProgram() {
    if (controller.selectedSubject.value == null) {
      AppSnackbar.error(context, AppHelper.translate('please_select_subject_program_date'));
      return;
    }
    if (controller.availablePrograms.isEmpty) {
      AppSnackbar.info(context, AppHelper.translate('no_study_programs_found'));
      return;
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _ProgramSelectBottomSheet(controller: controller),
    );
  }

  // --- Advanced Calculations for Averages & Trends ---

  double _getStudentMarksPercent(String uid) {
    final marks = controller.detailedStudentData[uid]?['marks'] as Map<String, String>? ?? {};
    if (marks.isEmpty) return 0.0;
    double totalPercent = 0.0;
    int validCount = 0;
    marks.forEach((key, val) {
      if (val != "-" && val.contains("/")) {
        final parts = val.split("/");
        if (parts.length == 2) {
          double score = double.tryParse(parts[0].trim()) ?? 0;
          double max = double.tryParse(parts[1].trim()) ?? 100;
          if (max > 0) {
            totalPercent += (score / max) * 100;
            validCount++;
          }
        }
      }
    });
    return validCount > 0 ? totalPercent / validCount : 0.0;
  }

  double _getStudentDailyAttPercent(String uid) {
    final logs = controller.detailedStudentData[uid]?['daily_attendance_logs'] as Map<String, String>? ?? {};
    if (logs.isEmpty) return 0.0;
    int present = 0;
    logs.forEach((key, val) {
      final status = val.toLowerCase();
      if (status.contains("present") || status.contains("late")) {
        present++;
      }
    });
    return (present / logs.length) * 100;
  }

  double _getClassMarksAverage() {
    if (controller.reportList.isEmpty) return 0.0;
    double total = 0.0;
    for (var report in controller.reportList) {
      total += _getStudentMarksPercent(report.student.id ?? '');
    }
    return total / controller.reportList.length;
  }

  double _getClassDailyAttAverage() {
    if (controller.reportList.isEmpty) return 0.0;
    double total = 0.0;
    for (var report in controller.reportList) {
      total += _getStudentDailyAttPercent(report.student.id ?? '');
    }
    return total / controller.reportList.length;
  }

  List<double> _getStudentTrendScores(String uid) {
    List<double> scores = [];
    final tasks = controller.detailedStudentData[uid]?['tasks'] as Map<String, dynamic>? ?? {};
    final quizzes = controller.detailedStudentData[uid]?['quizzes'] as Map<String, List<double>>? ?? {};

    // Only include graded tasks in trend
    for (final entry in tasks.values) {
      if (entry is Map && entry['status'] == 'graded' && entry['score'] != null) {
        scores.add((entry['score'] as num).toDouble());
      }
    }
    for (var quizAttempts in quizzes.values) {
      if (quizAttempts.isNotEmpty) scores.add(quizAttempts.last);
    }

    if (scores.isEmpty) return [0, 0, 0];
    if (scores.length == 1) return [0, scores.first, scores.first];
    return scores;
  }

  // --- UI Components ---

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isDesktop = ResponsiveBuilder.isDesktop(context);

      return Scaffold(
        backgroundColor: _scaffoldBg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: _textMain),
          centerTitle: true,
          leading: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Remix.arrow_left_s_line, size: 22),
          ),
          title: Text(
            AppHelper.translate('analytics_report').toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 1.5),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: IconButton(
                tooltip: AppHelper.translate('generate_report'),
                onPressed: controller.isLoading.value || controller.isGenerating.value ? null : _generate,
                icon: Icon(Remix.refresh_line, color: _textSub, size: 18),
                splashRadius: 20,
              ),
            ),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.04), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
                ],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // Header Title
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(isDesktop ? desktopPadding : mobilePadding, 24, isDesktop ? desktopPadding : mobilePadding, 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                              child: Icon(Remix.donut_chart_line, color: _primarySoft, size: 20),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppHelper.translate('performance_report'),
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _textMain, letterSpacing: -0.2),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.classroom.name ?? AppHelper.translate('classroom'),
                                    style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w400),
                                  ),
                                ],
                              ),
                            ),
                            DynamicButton(
                              onTap: controller.isLoading.value || controller.isGenerating.value ? null : _generate,
                              builder: (isHovered) {
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Remix.magic_line, color: Colors.white, size: 14),
                                    if (isDesktop) const SizedBox(width: 6),
                                    if (isDesktop)
                                      Text(
                                        AppHelper.translate('generate'),
                                        style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                                      ),
                                  ],
                                );
                              },
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              backgroundColor: _primarySoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Non-Sticky Configuration Header
                    SliverToBoxAdapter(
                      child: Container(
                        color: _cardBg,
                        padding: EdgeInsets.symmetric(horizontal: isDesktop ? desktopPadding : mobilePadding, vertical: 8).copyWith(bottom: 16),
                        child: _buildFilterBar(context, isDesktop),
                      ),
                    ),

                    // Body Content
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: isDesktop ? desktopPadding : mobilePadding).copyWith(bottom: 100),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          if (controller.reportList.isNotEmpty) ...[
                            _buildOverallPerformanceChart(context, isDesktop),
                            const SizedBox(height: 24),
                          ],
                          if (controller.reportList.isEmpty && !controller.isLoading.value && !controller.isGenerating.value) _buildEmptyState() else if (controller.reportList.isNotEmpty) _buildReportTableContainer(context, isDesktop),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildFilterBar(BuildContext context, bool isDesktop) {
    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            flex: 2,
            child: _buildFilterItem(
              label: AppHelper.translate('subject'),
              value: controller.selectedSubject.value?.name,
              placeholder: AppHelper.translate('select_subject'),
              icon: Remix.book_read_line,
              onTap: _pickSubject,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Obx(() {
              final count = controller.selectedPrograms.length;
              String? label;
              if (count == 0)
                label = null;
              else if (count == controller.availablePrograms.length && count > 0)
                label = AppHelper.translate('all_selected');
              else if (count == 1)
                label = controller.selectedPrograms.first.name;
              else
                label = AppHelper.translate('selected_count', args: [count.toString()]);
              return _buildFilterItem(
                label: AppHelper.translate('programs'),
                value: label,
                placeholder: AppHelper.translate('select_programs'),
                icon: Remix.stack_line,
                onTap: controller.selectedSubject.value != null ? _pickProgram : null,
              );
            }),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: _buildFilterItem(
              label: AppHelper.translate('period'),
              value: selectedDateRange == null ? null : "${DateFormat('d MMM').format(selectedDateRange!.start)} - ${DateFormat('d MMM yyyy').format(selectedDateRange!.end)}",
              placeholder: AppHelper.translate('date_range'),
              icon: Remix.calendar_event_line,
              onTap: () => _pickDateRange(context),
            ),
          ),
        ],
      );
    } else {
      return Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildFilterItem(
                  label: AppHelper.translate('subject'),
                  value: controller.selectedSubject.value?.name,
                  placeholder: AppHelper.translate('select_subject'),
                  icon: Remix.book_read_line,
                  onTap: _pickSubject,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Obx(() {
                  final count = controller.selectedPrograms.length;
                  String? label;
                  if (count == 0)
                    label = null;
                  else if (count == controller.availablePrograms.length && count > 0)
                    label = AppHelper.translate('all_selected');
                  else if (count == 1)
                    label = controller.selectedPrograms.first.name;
                  else
                    label = AppHelper.translate('selected_count', args: [count.toString()]);
                  return _buildFilterItem(
                    label: AppHelper.translate('programs'),
                    value: label,
                    placeholder: AppHelper.translate('select_programs'),
                    icon: Remix.stack_line,
                    onTap: controller.selectedSubject.value != null ? _pickProgram : null,
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildFilterItem(
                  label: AppHelper.translate('period'),
                  value: selectedDateRange == null ? null : "${DateFormat('d MMM').format(selectedDateRange!.start)} - ${DateFormat('d MMM yyyy').format(selectedDateRange!.end)}",
                  placeholder: AppHelper.translate('date_range'),
                  icon: Remix.calendar_event_line,
                  onTap: () => _pickDateRange(context),
                ),
              ),
            ],
          ),
        ],
      );
    }
  }

  Widget _buildFilterItem({required String label, String? value, required String placeholder, required IconData icon, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Icon(icon, color: _textSub, size: 14),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: TextStyle(fontSize: 8, color: _textSub, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value ?? placeholder,
                    style: TextStyle(fontWeight: value != null ? FontWeight.w500 : FontWeight.w400, color: value != null ? _textMain : _textSub.withOpacity(0.5), fontSize: 10),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (onTap != null) Icon(Remix.arrow_down_s_line, size: 14, color: _textSub),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(shape: BoxShape.circle, color: _borderColor),
              child: Icon(Remix.bubble_chart_line, size: 36, color: _textSub.withOpacity(0.5)),
            ),
            const SizedBox(height: 16),
            Text(
              AppHelper.translate('select_subject_programs_to_generate_analytics'),
              style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w400),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverallPerformanceChart(BuildContext context, bool isDesktop) {
    final attAvg = controller.overallAttAverage.value;
    final taskAvg = controller.overallTaskAverage.value;
    final quizAvg = controller.overallQuizAverage.value;
    final actAvg = controller.overallActivityAverage.value;
    final marksAvg = _getClassMarksAverage();
    final dailyAvg = _getClassDailyAttAverage();

    Widget chartWidget = SizedBox(
      height: 180,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: 100,
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (group) => _cardBg,
              tooltipBorder: BorderSide(color: _borderColor),
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                String label;
                switch (group.x) {
                  case 0:
                    label = AppHelper.translate('s_att');
                    break;
                  case 1:
                    label = AppHelper.translate('d_att');
                    break;
                  case 2:
                    label = AppHelper.translate('task');
                    break;
                  case 3:
                    label = AppHelper.translate('quiz');
                    break;
                  case 4:
                    label = AppHelper.translate('act');
                    break;
                  case 5:
                    label = AppHelper.translate('marks');
                    break;
                  default:
                    label = '';
                }
                return BarTooltipItem(
                  '$label\n',
                  TextStyle(color: _textSub, fontWeight: FontWeight.bold, fontSize: 10),
                  children: [
                    TextSpan(
                      text: '${rod.toY.toStringAsFixed(1)}%',
                      style: TextStyle(color: rod.color, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ],
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (double value, TitleMeta meta) {
                  const style = TextStyle(fontSize: 8, fontWeight: FontWeight.w500);
                  String text;
                  switch (value.toInt()) {
                    case 0:
                      text = AppHelper.translate('s_att');
                      break;
                    case 1:
                      text = AppHelper.translate('d_att');
                      break;
                    case 2:
                      text = AppHelper.translate('task');
                      break;
                    case 3:
                      text = AppHelper.translate('quiz');
                      break;
                    case 4:
                      text = AppHelper.translate('act');
                      break;
                    case 5:
                      text = AppHelper.translate('marks');
                      break;
                    default:
                      text = '';
                      break;
                  }
                  return SideTitleWidget(
                    meta: meta,
                    space: 6,
                    child: Text(text, style: style.copyWith(color: _textSub)),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (double value, TitleMeta meta) {
                  if (value % 25 != 0) return const SizedBox.shrink();
                  return Text('${value.toInt()}', style: TextStyle(color: _textSub.withOpacity(0.5), fontSize: 8));
                },
              ),
            ),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 25,
            getDrawingHorizontalLine: (value) => FlLine(color: _borderColor, strokeWidth: 1, dashArray: [4, 4]),
          ),
          borderData: FlBorderData(show: false),
          barGroups: [
            _buildBarGroup(0, attAvg, _primarySoft),
            _buildBarGroup(1, dailyAvg, _cyanSoft),
            _buildBarGroup(2, taskAvg, _purpleSoft),
            _buildBarGroup(3, quizAvg, _orangeSoft),
            _buildBarGroup(4, actAvg, _emeraldSoft),
            _buildBarGroup(5, marksAvg, _roseSoft),
          ],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.bar_chart_fill, size: 16, color: _textSub),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate('class_averages_overview'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
              ),
            ],
          ),
          const SizedBox(height: 24),
          chartWidget,
        ],
      ),
    );
  }

  BarChartGroupData _buildBarGroup(int x, double y, Color color) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: color,
          width: 14,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          backDrawRodData: BackgroundBarChartRodData(
            show: true,
            toY: 100,
            color: _borderColor,
          ),
        ),
      ],
    );
  }

  Widget _buildReportTableContainer(BuildContext context, bool isDesktop) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: _primarySoft.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
              child: Icon(Remix.group_line, size: 14, color: _primarySoft),
            ),
            const SizedBox(width: 10),
            Text(
              AppHelper.translate('students_directory_count', args: [controller.reportList.length.toString()]),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (isDesktop)
          Container(
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor),
            ),
            child: _buildReportTable(context, isDesktop),
          )
        else
          _buildMobileReportCards(context),
      ],
    );
  }

  Widget _buildMobileReportCards(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: controller.reportList.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final report = controller.reportList[index];
        final marksPercent = _getStudentMarksPercent(report.student.id ?? '');
        final dailyAttPercent = _getStudentDailyAttPercent(report.student.id ?? '');

        final rawAvg = (report.attendancePercentage + dailyAttPercent + report.averageTaskGrade + report.averageQuizScore + report.progressPercentage + marksPercent) / 6;

        return InkWell(
          onTap: () => _showStudentDetailsModal(context, report, rawAvg, marksPercent, dailyAttPercent),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _borderColor),
              boxShadow: [
                BoxShadow(
                  color: _primarySoft.withOpacity(0.05),
                  blurRadius: 15,
                  spreadRadius: 0,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          "${index + 1}",
                          style: TextStyle(color: _primarySoft, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.student.name ?? AppHelper.translate('unknown'),
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _textMain),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text("${AppHelper.translate('avg')}: ", style: TextStyle(color: _textSub, fontSize: 11)),
                              Text(
                                "${rawAvg.toStringAsFixed(1)}%",
                                style: TextStyle(color: _getGradeColor(rawAvg), fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Icon(Remix.arrow_right_s_line, color: _textSub, size: 18),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildMobileMetricBadge(AppHelper.translate('s_att'), report.attendancePercentage, _primarySoft),
                    _buildMobileMetricBadge(AppHelper.translate('d_att'), dailyAttPercent, _cyanSoft),
                    _buildMobileMetricBadge(AppHelper.translate('task'), report.averageTaskGrade, _purpleSoft),
                    _buildMobileMetricBadge(AppHelper.translate('quiz'), report.averageQuizScore, _orangeSoft),
                    _buildMobileMetricBadge(AppHelper.translate('act'), report.progressPercentage, _emeraldSoft),
                    _buildMobileMetricBadge(AppHelper.translate('marks'), marksPercent, _roseSoft),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileMetricBadge(String label, double value, Color color) {
    final gradeColor = _getGradeColor(value);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: gradeColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: gradeColor.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "$label: ",
            style: TextStyle(color: _textSub, fontSize: 10, fontWeight: FontWeight.w500),
          ),
          Text(
            "${value.toStringAsFixed(0)}%",
            style: TextStyle(color: gradeColor, fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _buildReportTable(BuildContext context, bool isDesktop) {
    Widget tableContent = Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: FixedColumnWidth(40),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(1),
        3: FlexColumnWidth(1),
        4: FlexColumnWidth(1),
        5: FlexColumnWidth(1),
        6: FlexColumnWidth(1),
        7: FlexColumnWidth(1),
        8: FixedColumnWidth(80),
        9: FlexColumnWidth(1),
      },
      children: [
        // Header
        TableRow(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          children: [
            _th(AppHelper.translate('no'), alignCenter: true),
            _th(AppHelper.translate('student')),
            _th(AppHelper.translate('s_att'), alignCenter: true),
            _th(AppHelper.translate('d_att'), alignCenter: true),
            _th(AppHelper.translate('task'), alignCenter: true),
            _th(AppHelper.translate('quiz'), alignCenter: true),
            _th(AppHelper.translate('act'), alignCenter: true),
            _th(AppHelper.translate('marks'), alignCenter: true),
            _th(AppHelper.translate('trend'), alignCenter: true),
            _th(AppHelper.translate('avg'), alignCenter: true),
          ],
        ),
        // Data
        ...controller.reportList.asMap().entries.map((entry) {
          final index = entry.key;
          final report = entry.value;
          final isLast = index == controller.reportList.length - 1;

          final marksPercent = _getStudentMarksPercent(report.student.id ?? '');
          final dailyAttPercent = _getStudentDailyAttPercent(report.student.id ?? '');

          final rawAvg = (report.attendancePercentage + dailyAttPercent + report.averageTaskGrade + report.averageQuizScore + report.progressPercentage + marksPercent) / 6;

          return TableRow(
            decoration: BoxDecoration(
              border: isLast ? null : Border(bottom: BorderSide(color: _borderColor)),
            ),
            children: [
              _td((index + 1).toString(), alignCenter: true, isMuted: true),
              InkWell(
                onTap: () => _showStudentDetailsModal(context, report, rawAvg, marksPercent, dailyAttPercent),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
                  child: Text(
                    report.student.name ?? AppHelper.translate('unknown'),
                    style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11, color: _primarySoft),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              _tdMetric(report.attendancePercentage, _primarySoft),
              _tdMetric(dailyAttPercent, _cyanSoft),
              _tdMetric(report.averageTaskGrade, _purpleSoft),
              _tdMetric(report.averageQuizScore, _orangeSoft),
              _tdMetric(report.progressPercentage, _emeraldSoft),
              _tdMetric(marksPercent, _roseSoft),

              // Trend
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
                child: Builder(
                  builder: (context) {
                    final trendScores = _getStudentTrendScores(report.student.id ?? '');
                    final trendColor = _getGradeColor(rawAvg);
                    return SizedBox(
                      height: 28,
                      width: 60,
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          LineChart(
                            LineChartData(
                              gridData: FlGridData(show: false),
                              titlesData: FlTitlesData(show: false),
                              borderData: FlBorderData(show: false),
                              lineTouchData: LineTouchData(enabled: false),
                              minY: 0,
                              maxY: 100,
                              lineBarsData: [
                                LineChartBarData(
                                  spots: List.generate(trendScores.length, (i) => FlSpot(i.toDouble(), trendScores[i])),
                                  isCurved: true,
                                  color: trendColor,
                                  barWidth: 1.5,
                                  isStrokeCapRound: true,
                                  dotData: FlDotData(show: false),
                                  belowBarData: BarAreaData(show: true, color: trendColor.withOpacity(0.08)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getGradeColor(rawAvg).withOpacity(0.08),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _getGradeColor(rawAvg).withOpacity(0.2)),
                  ),
                  child: Text(
                    rawAvg.toStringAsFixed(0),
                    style: TextStyle(fontWeight: FontWeight.w600, color: _getGradeColor(rawAvg), fontSize: 10),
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
        constraints: const BoxConstraints(minWidth: 650),
        child: tableContent,
      ),
    );
  }

  Widget _th(String text, {bool alignCenter = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14.0, horizontal: 8.0),
      child: Text(
        text,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: _textSub),
        textAlign: alignCenter ? TextAlign.center : TextAlign.left,
      ),
    );
  }

  Widget _td(String text, {bool alignCenter = false, bool isMuted = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w400, color: isMuted ? _textSub : _textMain),
        textAlign: alignCenter ? TextAlign.center : TextAlign.left,
      ),
    );
  }

  Widget _tdMetric(double value, Color color) {
    final gradeColor = _getGradeColor(value);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Container(
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: gradeColor.withOpacity(0.10),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            "${value.toStringAsFixed(0)}%",
            style: TextStyle(fontSize: 10, color: gradeColor, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Color _getGradeColor(double grade) {
    if (grade >= 85) return _emeraldSoft;
    if (grade >= 70) return _primarySoft;
    if (grade >= 50) return _orangeSoft;
    return _roseSoft;
  }

  // --- STUDENT DETAILS MODAL ---
  void _showStudentDetailsModal(BuildContext context, StudentSubjectReportModel report, double rawAvg, double marksPercent, double dailyAttPercent) {
    final studentId = report.student.id;
    final detailedData = controller.detailedStudentData[studentId];

    if (detailedData == null) {
      AppSnackbar.error(context, AppHelper.translate('no_records_found'));
      return;
    }

    showMaterialModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _IndividualAnalyticsBottomSheet(
        report: report,
        detailedData: detailedData,
        rawAvg: rawAvg,
        marksPercent: marksPercent,
        dailyAttPercent: dailyAttPercent,
        controller: controller,
      ),
    );
  }
}

// =======================================================================
// WIDGET INTERNAL UNTUK INDIVIDUAL ANALYTICS BOTTOM SHEET (STATEFUL)
// =======================================================================
class _IndividualAnalyticsBottomSheet extends StatefulWidget {
  final StudentSubjectReportModel report;
  final Map<String, dynamic> detailedData;
  final double rawAvg;
  final double marksPercent;
  final double dailyAttPercent;
  final StudentSubjectReportController controller;

  const _IndividualAnalyticsBottomSheet({
    required this.report,
    required this.detailedData,
    required this.rawAvg,
    required this.marksPercent,
    required this.dailyAttPercent,
    required this.controller,
  });

  @override
  State<_IndividualAnalyticsBottomSheet> createState() => _IndividualAnalyticsBottomSheetState();
}

class _IndividualAnalyticsBottomSheetState extends State<_IndividualAnalyticsBottomSheet> {
  int touchedRadarIndex = -1;

  double _getClassMarksAverage() {
    if (widget.controller.reportList.isEmpty) return 0.0;
    double total = 0.0;
    for (var report in widget.controller.reportList) {
      final marks = widget.controller.detailedStudentData[report.student.id]?['marks'] as Map<String, String>? ?? {};
      double totalPercent = 0.0;
      int validCount = 0;
      marks.forEach((key, val) {
        if (val != "-" && val.contains("/")) {
          final parts = val.split("/");
          if (parts.length == 2) {
            double score = double.tryParse(parts[0].trim()) ?? 0;
            double max = double.tryParse(parts[1].trim()) ?? 100;
            if (max > 0) {
              totalPercent += (score / max) * 100;
              validCount++;
            }
          }
        }
      });
      total += (validCount > 0 ? totalPercent / validCount : 0.0);
    }
    return total / widget.controller.reportList.length;
  }

  double _getClassDailyAttAverage() {
    if (widget.controller.reportList.isEmpty) return 0.0;
    double total = 0.0;
    for (var report in widget.controller.reportList) {
      final logs = widget.controller.detailedStudentData[report.student.id]?['daily_attendance_logs'] as Map<String, String>? ?? {};
      int present = 0;
      logs.forEach((key, val) {
        if (val.toLowerCase().contains("present") || val.toLowerCase().contains("late")) present++;
      });
      total += logs.isEmpty ? 0.0 : (present / logs.length) * 100;
    }
    return total / widget.controller.reportList.length;
  }

  List<FlSpot> _getTrendSpots() {
    List<double> scores = [];
    final tasks = widget.detailedData['tasks'] as Map<String, dynamic>? ?? {};
    final quizzes = widget.detailedData['quizzes'] as Map<String, List<double>>? ?? {};

    // Only graded tasks contribute to trend line
    for (final entry in tasks.values) {
      if (entry is Map && entry['status'] == 'graded' && entry['score'] != null) {
        scores.add((entry['score'] as num).toDouble());
      }
    }
    for (var quizAttempts in quizzes.values) {
      if (quizAttempts.isNotEmpty) scores.add(quizAttempts.last);
    }
    if (scores.isEmpty) scores = [0, 0, 0];
    if (scores.length == 1) scores = [0, scores.first, scores.first];
    return List.generate(scores.length, (index) => FlSpot(index.toDouble(), scores[index]));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardBg = theme.cardColor;
    final textMain = theme.colorScheme.onSurface;
    final textSub = theme.colorScheme.onSurface.withOpacity(0.5);
    final borderColor = theme.brightness == Brightness.dark ? Colors.white.withOpacity(0.05) : theme.dividerColor.withOpacity(0.08);

    final taskDetails = widget.detailedData['tasks'] as Map<String, dynamic>? ?? {};
    final quizDetails = widget.detailedData['quizzes'] as Map<String, List<double>>? ?? {};
    final marksDetails = widget.detailedData['marks'] as Map<String, String>? ?? {};
    final subjectAttendanceLogs = widget.detailedData['subject_attendance_logs'] as Map<String, String>? ?? {};
    final dailyAttendanceLogs = widget.detailedData['daily_attendance_logs'] as Map<String, String>? ?? {};

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.9,
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 4),
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.report.student.name ?? AppHelper.translate('student'),
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textMain, letterSpacing: -0.2),
                            ),
                            const SizedBox(height: 2),
                            Text(AppHelper.translate('individual_analytics'), style: TextStyle(fontSize: 11, color: textSub)),
                          ],
                        ),
                      ),
                      // Overall score badge
                      Builder(
                        builder: (context) {
                          final avg = widget.rawAvg;
                          final scoreColor = avg >= 85
                              ? const Color(0xFF6EE7B7)
                              : avg >= 70
                              ? const Color(0xFF7BAAF7)
                              : avg >= 50
                              ? const Color(0xFFFCD34D)
                              : const Color(0xFFE56A63);
                          final label = avg >= 85
                              ? 'Excellent'
                              : avg >= 70
                              ? 'Good'
                              : avg >= 50
                              ? 'Fair'
                              : 'Need Help';
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: scoreColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: scoreColor.withOpacity(0.35)),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  "${avg.toStringAsFixed(0)}%",
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: scoreColor),
                                ),
                                Text(
                                  label,
                                  style: TextStyle(fontSize: 9, color: scoreColor.withOpacity(0.8), fontWeight: FontWeight.w600, letterSpacing: 0.5),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(Remix.close_line, color: textSub, size: 20),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: borderColor),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // --- Score Legend ---
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildLegendDot('≥85%', const Color(0xFF6EE7B7), textSub),
                              _buildLegendDot('70–85%', const Color(0xFF7BAAF7), textSub),
                              _buildLegendDot('50–70%', const Color(0xFFFCD34D), textSub),
                              _buildLegendDot('<50%', const Color(0xFFE56A63), textSub),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // --- Interactive Radar Chart ---
                        Text(
                          AppHelper.translate('performance_vs_class_avg'),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textSub, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 16),
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              height: 220,
                              child: RadarChart(
                                RadarChartData(
                                  radarShape: RadarShape.polygon,
                                  tickCount: 4,
                                  ticksTextStyle: const TextStyle(fontSize: 8, color: Colors.transparent),
                                  tickBorderData: const BorderSide(color: Colors.transparent),
                                  gridBorderData: BorderSide(color: borderColor, width: 1),
                                  titlePositionPercentageOffset: 0.15,
                                  radarTouchData: RadarTouchData(
                                    touchCallback: (FlTouchEvent event, RadarTouchResponse? response) {
                                      if (!event.isInterestedForInteractions || response == null || response.touchedSpot == null) {
                                        setState(() => touchedRadarIndex = -1);
                                        return;
                                      }
                                      setState(() {
                                        touchedRadarIndex = response.touchedSpot!.touchedDataSetIndex;
                                      });
                                    },
                                  ),
                                  getTitle: (index, angle) {
                                    final isTouched = index == touchedRadarIndex;
                                    String baseLabel = "";
                                    switch (index) {
                                      case 0:
                                        baseLabel = AppHelper.translate('s_att');
                                        break;
                                      case 1:
                                        baseLabel = AppHelper.translate('d_att');
                                        break;
                                      case 2:
                                        baseLabel = AppHelper.translate('task');
                                        break;
                                      case 3:
                                        baseLabel = AppHelper.translate('quiz');
                                        break;
                                      case 4:
                                        baseLabel = AppHelper.translate('act');
                                        break;
                                      case 5:
                                        baseLabel = AppHelper.translate('marks');
                                        break;
                                    }
                                    return RadarChartTitle(
                                      text: isTouched ? '$baseLabel\n${_getValueForIndex(index).toStringAsFixed(0)}%' : baseLabel,
                                      positionPercentageOffset: 0.05,
                                    );
                                  },
                                  titleTextStyle: TextStyle(
                                    color: touchedRadarIndex == -1 ? textSub : textMain,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  dataSets: [
                                    RadarDataSet(
                                      fillColor: textSub.withOpacity(0.05),
                                      borderColor: textSub.withOpacity(0.3),
                                      entryRadius: 0,
                                      borderWidth: 1,
                                      dataEntries: [
                                        RadarEntry(value: widget.controller.overallAttAverage.value),
                                        RadarEntry(value: _getClassDailyAttAverage()),
                                        RadarEntry(value: widget.controller.overallTaskAverage.value),
                                        RadarEntry(value: widget.controller.overallQuizAverage.value),
                                        RadarEntry(value: widget.controller.overallActivityAverage.value),
                                        RadarEntry(value: _getClassMarksAverage()),
                                      ],
                                    ),
                                    RadarDataSet(
                                      fillColor: const Color(0xFF7BAAF7).withOpacity(0.2),
                                      borderColor: const Color(0xFF7BAAF7),
                                      entryRadius: 2,
                                      borderWidth: 1.5,
                                      dataEntries: [
                                        RadarEntry(value: widget.report.attendancePercentage),
                                        RadarEntry(value: widget.dailyAttPercent),
                                        RadarEntry(value: widget.report.averageTaskGrade),
                                        RadarEntry(value: widget.report.averageQuizScore),
                                        RadarEntry(value: widget.report.progressPercentage),
                                        RadarEntry(value: widget.marksPercent),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (touchedRadarIndex != -1)
                              IgnorePointer(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: cardBg.withOpacity(0.9),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Text(
                                    "${_getValueForIndex(touchedRadarIndex).toStringAsFixed(1)}%",
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF7BAAF7)),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 32),

                        // --- Trend Chart ---
                        Text(
                          AppHelper.translate('performance_trend'),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textSub, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          height: 140,
                          padding: const EdgeInsets.only(top: 10, right: 10, left: 10),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: LineChart(
                            LineChartData(
                              lineTouchData: LineTouchData(
                                enabled: true,
                                touchTooltipData: LineTouchTooltipData(
                                  getTooltipColor: (spot) => cardBg,
                                  getTooltipItems: (touchedSpots) => touchedSpots.map((spot) => LineTooltipItem('${spot.y.toStringAsFixed(1)}%', const TextStyle(color: Color(0xFF7BAAF7), fontWeight: FontWeight.bold, fontSize: 10))).toList(),
                                ),
                              ),
                              gridData: FlGridData(show: false),
                              titlesData: FlTitlesData(show: false),
                              borderData: FlBorderData(show: false),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: _getTrendSpots(),
                                  isCurved: true,
                                  color: widget.rawAvg >= 85
                                      ? const Color(0xFF6EE7B7)
                                      : widget.rawAvg >= 70
                                      ? const Color(0xFF7BAAF7)
                                      : widget.rawAvg >= 50
                                      ? const Color(0xFFFCD34D)
                                      : const Color(0xFFE56A63),
                                  barWidth: 2,
                                  isStrokeCapRound: true,
                                  dotData: FlDotData(show: false),
                                  belowBarData: BarAreaData(
                                    show: true,
                                    color:
                                        (widget.rawAvg >= 85
                                                ? const Color(0xFF6EE7B7)
                                                : widget.rawAvg >= 70
                                                ? const Color(0xFF7BAAF7)
                                                : widget.rawAvg >= 50
                                                ? const Color(0xFFFCD34D)
                                                : const Color(0xFFE56A63))
                                            .withOpacity(0.1),
                                  ),
                                ),
                              ],
                              minY: 0,
                              maxY: 100,
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),

                        // --- Modern List Records ---
                        _buildTaskAccordion(AppHelper.translate('tasks_count', args: [taskDetails.length.toString()]), taskDetails),
                        _buildQuizAccordion(AppHelper.translate('quizzes_count', args: [quizDetails.length.toString()]), quizDetails),
                        _buildMarksAccordion(AppHelper.translate('teacher_marks_count', args: [marksDetails.length.toString()]), marksDetails),
                        _buildAttendanceAccordion(AppHelper.translate('class_attendance_count', args: [subjectAttendanceLogs.length.toString()]), subjectAttendanceLogs, Remix.calendar_check_line, const Color(0xFF7BAAF7)),
                        _buildAttendanceAccordion(AppHelper.translate('daily_gate_attendance_count', args: [dailyAttendanceLogs.length.toString()]), dailyAttendanceLogs, Remix.building_4_line, const Color(0xFF5EEAD4)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegendDot(String label, Color color, Color textSub) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 9, color: textSub, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  double _getValueForIndex(int index) {
    switch (index) {
      case 0:
        return widget.report.attendancePercentage;
      case 1:
        return widget.dailyAttPercent;
      case 2:
        return widget.report.averageTaskGrade;
      case 3:
        return widget.report.averageQuizScore;
      case 4:
        return widget.report.progressPercentage;
      case 5:
        return widget.marksPercent;
      default:
        return 0.0;
    }
  }

  Widget _buildModernAccordion(String title, Map<String, dynamic> data, String Function(dynamic) valueFormatter, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: color),
          ),
          title: Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Theme.of(context).colorScheme.onSurface),
          ),
          iconColor: color,
          collapsedIconColor: color.withOpacity(0.6),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            if (data.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  AppHelper.translate('no_records_found'),
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontStyle: FontStyle.italic),
                ),
              )
            else
              ...data.entries.map(
                (entry) => Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(entry.key, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 11)),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        valueFormatter(entry.value),
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: color),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // -----------------------------------------------------------------------
  // TASK ACCORDION — warna sesuai score (≥60 hijau, <60 merah)
  // -----------------------------------------------------------------------
  Widget _miniChip(String label, Color color, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(4)),
      child: Text(
        label,
        style: TextStyle(fontSize: 8, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildTaskAccordion(String title, Map<String, dynamic> data) {
    const color = Color(0xFFC4B5FD); // purple accent
    final theme = Theme.of(context);

    // Summarise counts for subtitle display
    final graded = data.values.where((v) => v is Map && v['status'] == 'graded').length;
    final submitted = data.values.where((v) => v is Map && v['status'] == 'submitted').length;
    final notSubmitted = data.values.where((v) => v is Map && v['status'] == 'not_submitted').length;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle),
            child: const Icon(Remix.book_read_line, size: 16, color: color),
          ),
          title: Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: theme.colorScheme.onSurface),
          ),
          subtitle: data.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Wrap(
                    spacing: 6,
                    children: [
                      if (graded > 0) _miniChip('$graded dinilai', const Color(0xFF6EE7B7), theme),
                      if (submitted > 0) _miniChip('$submitted menunggu nilai', const Color(0xFFFCD34D), theme),
                      if (notSubmitted > 0) _miniChip('$notSubmitted belum kumpul', const Color(0xFFE56A63), theme),
                    ],
                  ),
                )
              : null,
          iconColor: color,
          collapsedIconColor: color.withOpacity(0.6),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            if (data.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  AppHelper.translate('no_records_found'),
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5), fontStyle: FontStyle.italic),
                ),
              )
            else
              ...data.entries.map((entry) {
                final info = entry.value as Map<String, dynamic>;
                final status = info['status'] as String? ?? 'not_submitted';
                final score = info['score'] as num?;

                Color scoreColor;
                IconData statusIcon;
                String statusLabel;
                String scoreText;

                switch (status) {
                  case 'graded':
                    final s = score!.toDouble();
                    final isPassed = s >= 60;
                    scoreColor = isPassed ? const Color(0xFF6EE7B7) : const Color(0xFFE56A63);
                    statusIcon = isPassed ? Remix.checkbox_circle_fill : Remix.close_circle_fill;
                    statusLabel = isPassed ? 'PASS' : 'FAIL';
                    scoreText = '${s.toStringAsFixed(0)}%';
                    break;
                  case 'submitted':
                    scoreColor = const Color(0xFFFCD34D);
                    statusIcon = Remix.time_fill;
                    statusLabel = 'MENUNGGU';
                    scoreText = 'Belum dinilai';
                    break;
                  case 'not_submitted':
                  default:
                    scoreColor = theme.colorScheme.onSurface.withOpacity(0.35);
                    statusIcon = Remix.close_circle_line;
                    statusLabel = 'TIDAK KUMPUL';
                    scoreText = '—';
                    break;
                }

                return Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: scoreColor.withOpacity(0.18)),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
                  ),
                  child: Row(
                    children: [
                      Icon(statusIcon, size: 14, color: scoreColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(entry.key, style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.7), fontSize: 11)),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: scoreColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: scoreColor.withOpacity(0.3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              scoreText,
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: scoreColor),
                            ),
                            Text(
                              statusLabel,
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 8, color: scoreColor.withOpacity(0.75), letterSpacing: 0.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  // -----------------------------------------------------------------------
  // QUIZ ACCORDION — best score berwarna, jumlah percobaan terlihat jelas
  // -----------------------------------------------------------------------
  Widget _buildQuizAccordion(String title, Map<String, List<double>> data) {
    const color = Color(0xFFFCD34D); // yellow accent
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle),
            child: const Icon(Remix.questionnaire_line, size: 16, color: color),
          ),
          title: Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: theme.colorScheme.onSurface),
          ),
          iconColor: color,
          collapsedIconColor: color.withOpacity(0.6),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            if (data.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  AppHelper.translate('no_records_found'),
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5), fontStyle: FontStyle.italic),
                ),
              )
            else
              ...data.entries.map((entry) {
                final list = entry.value;
                final notAttempted = list.isEmpty;
                final best = notAttempted ? 0.0 : list.reduce((a, b) => a > b ? a : b);
                final isPassed = !notAttempted && best >= 60;
                final scoreColor = notAttempted
                    ? theme.colorScheme.onSurface.withOpacity(0.4)
                    : isPassed
                    ? const Color(0xFF6EE7B7)
                    : const Color(0xFFE56A63);
                final statusLabel = notAttempted
                    ? 'N/A'
                    : isPassed
                    ? 'PASS'
                    : 'FAIL';

                return Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: scoreColor.withOpacity(0.15)),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            notAttempted
                                ? Remix.subtract_fill
                                : isPassed
                                ? Remix.checkbox_circle_fill
                                : Remix.close_circle_fill,
                            size: 14,
                            color: scoreColor,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(entry.key, style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.7), fontSize: 11)),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: scoreColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: scoreColor.withOpacity(0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  notAttempted ? '—' : "${best.toStringAsFixed(0)}%",
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: scoreColor),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  statusLabel,
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 9, color: scoreColor.withOpacity(0.8), letterSpacing: 0.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (!notAttempted && list.length > 1) ...[
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.only(left: 22),
                          child: Wrap(
                            spacing: 6,
                            children: list.asMap().entries.map((e) {
                              final attempt = e.value;
                              final attColor = attempt >= 60 ? const Color(0xFF6EE7B7) : const Color(0xFFE56A63);
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: attColor.withOpacity(0.10), borderRadius: BorderRadius.circular(4)),
                                child: Text(
                                  "#${e.key + 1}: ${attempt.toStringAsFixed(0)}%",
                                  style: TextStyle(fontSize: 9, color: attColor, fontWeight: FontWeight.w500),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  // -----------------------------------------------------------------------
  // TEACHER MARKS ACCORDION — warna sesuai persen nilai
  // -----------------------------------------------------------------------
  Widget _buildMarksAccordion(String title, Map<String, String> data) {
    const color = Color(0xFFE56A63); // rose accent
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle),
            child: const Icon(Remix.award_line, size: 16, color: color),
          ),
          title: Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: theme.colorScheme.onSurface),
          ),
          iconColor: color,
          collapsedIconColor: color.withOpacity(0.6),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            if (data.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  AppHelper.translate('no_records_found'),
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5), fontStyle: FontStyle.italic),
                ),
              )
            else
              ...data.entries.map((entry) {
                final rawValue = entry.value;
                final percent = _parseMarksToPercent(rawValue);
                final hasScore = percent >= 0;
                final scoreColor = hasScore
                    ? (percent >= 85
                          ? const Color(0xFF6EE7B7)
                          : percent >= 70
                          ? const Color(0xFF7BAAF7)
                          : percent >= 50
                          ? const Color(0xFFFCD34D)
                          : const Color(0xFFE56A63))
                    : theme.colorScheme.onSurface.withOpacity(0.4);

                return Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: scoreColor.withOpacity(0.15)),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
                  ),
                  child: Row(
                    children: [
                      Icon(Remix.price_tag_3_line, size: 13, color: scoreColor.withOpacity(0.7)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(entry.key, style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.7), fontSize: 11)),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: scoreColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: scoreColor.withOpacity(0.3)),
                        ),
                        child: Text(
                          rawValue,
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: scoreColor),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  // -----------------------------------------------------------------------
  // ATTENDANCE ACCORDION — warna per status (present=hijau, absent=merah, dll)
  // -----------------------------------------------------------------------
  Widget _buildAttendanceAccordion(String title, Map<String, String> data, IconData icon, Color accentColor) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: accentColor.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withOpacity(0.15)),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: accentColor.withOpacity(0.15), shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: accentColor),
          ),
          title: Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: theme.colorScheme.onSurface),
          ),
          iconColor: accentColor,
          collapsedIconColor: accentColor.withOpacity(0.6),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            if (data.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  AppHelper.translate('no_records_found'),
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5), fontStyle: FontStyle.italic),
                ),
              )
            else
              ...data.entries.map((entry) {
                final rawStatus = entry.value;
                final style = _getAttendanceStyleFromString(rawStatus);
                return Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: style.color.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(color: style.color.withOpacity(0.12), shape: BoxShape.circle),
                        child: Icon(style.icon, size: 12, color: style.color),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(entry.key, style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.65), fontSize: 11)),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: style.color.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: style.color.withOpacity(0.3)),
                        ),
                        child: Text(
                          rawStatus,
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 10, color: style.color),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  ({Color color, IconData icon}) _getAttendanceStyleFromString(String status) {
    final s = status.toLowerCase();
    if (s.contains('present')) return (color: const Color(0xFF6EE7B7), icon: Remix.checkbox_circle_fill);
    if (s.contains('late')) return (color: const Color(0xFFFCD34D), icon: Remix.time_fill);
    if (s.contains('sick') || s.contains('sakit')) return (color: const Color(0xFFC4B5FD), icon: Remix.heart_pulse_fill);
    if (s.contains('permission') || s.contains('izin')) return (color: const Color(0xFF5EEAD4), icon: Remix.mail_fill);
    if (s.contains('absent') || s.contains('alpha')) return (color: const Color(0xFFE56A63), icon: Remix.close_circle_fill);
    return (color: const Color(0xFF7BAAF7), icon: Remix.question_fill);
  }

  double _parseMarksToPercent(String value) {
    if (value == '-' || !value.contains('/')) return -1;
    final parts = value.split('/');
    if (parts.length != 2) return -1;
    final score = double.tryParse(parts[0].trim()) ?? 0;
    final max = double.tryParse(parts[1].trim()) ?? 100;
    if (max <= 0) return -1;
    return (score / max) * 100;
  }
}

// =======================================================================
// WIDGET INTERNAL UNTUK PROGRAM SELECT BOTTOM SHEET
// =======================================================================
class _ProgramSelectBottomSheet extends StatefulWidget {
  final StudentSubjectReportController controller;

  const _ProgramSelectBottomSheet({required this.controller});

  @override
  State<_ProgramSelectBottomSheet> createState() => _ProgramSelectBottomSheetState();
}

class _ProgramSelectBottomSheetState extends State<_ProgramSelectBottomSheet> {
  List<StudyProgram> _filteredPrograms = [];
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredPrograms = widget.controller.availablePrograms.toList();
  }

  void _filterPrograms(String query) {
    setState(() {
      _filteredPrograms = widget.controller.availablePrograms.where((p) => (p.name ?? '').toLowerCase().contains(query.toLowerCase())).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7, minHeight: 300),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 16),
              width: 38,
              height: 4,
              decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    AppHelper.translate('select_programs').toTitleCase(),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                  ),
                ),
                Obx(
                  () => TextButton(
                    onPressed: () => widget.controller.toggleAllPrograms(),
                    child: Text(
                      widget.controller.selectedPrograms.length == widget.controller.availablePrograms.length ? AppHelper.translate('clear_all') : AppHelper.translate('select_all'),
                      style: const TextStyle(color: Color(0xFF7BAAF7), fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(EvaIcons.close, size: 18, color: theme.disabledColor),
                  style: IconButton.styleFrom(backgroundColor: theme.scaffoldBackgroundColor),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: TextField(
              controller: _searchController,
              onChanged: _filterPrograms,
              decoration: InputDecoration(
                hintText: AppHelper.translate('search_programs'),
                prefixIcon: const Icon(EvaIcons.searchOutline, size: 18),
                isDense: true,
                filled: true,
                fillColor: theme.scaffoldBackgroundColor,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: _filteredPrograms.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Text(AppHelper.translate('no_programs_available'), style: TextStyle(color: theme.disabledColor)),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: _filteredPrograms.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      return Obx(
                        () {
                          final program = _filteredPrograms[index];
                          final isSelected = widget.controller.selectedPrograms.contains(program);
                          return InkWell(
                            onTap: () => widget.controller.toggleProgram(program),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isSelected ? theme.primaryColor.withOpacity(0.04) : theme.scaffoldBackgroundColor,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: isSelected ? theme.primaryColor.withOpacity(0.2) : theme.dividerColor.withOpacity(0.06)),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(color: isSelected ? theme.primaryColor.withOpacity(0.1) : theme.cardColor, borderRadius: BorderRadius.circular(8)),
                                    child: Icon(EvaIcons.layersOutline, size: 18, color: isSelected ? theme.primaryColor : theme.disabledColor),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      program.name ?? AppHelper.translate('unknown'),
                                      style: TextStyle(fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, fontSize: 13, color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface),
                                    ),
                                  ),
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isSelected ? theme.primaryColor : Colors.transparent,
                                      border: Border.all(color: isSelected ? theme.primaryColor : theme.disabledColor.withOpacity(0.5), width: 1.5),
                                    ),
                                    child: isSelected ? const Icon(EvaIcons.checkmark, size: 14, color: Colors.white) : null,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
