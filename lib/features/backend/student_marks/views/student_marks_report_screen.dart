// student_marks_report_screen.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/shared_components/backend/widget/classroom_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/student_marks_report_controller.dart';

class StudentMarksReportScreen extends StatefulWidget {
  const StudentMarksReportScreen({super.key});

  @override
  State<StudentMarksReportScreen> createState() => _StudentMarksReportScreenState();
}

class _StudentMarksReportScreenState extends State<StudentMarksReportScreen> {
  late final StudentMarksReportController controller;

  // Modern Soft Color Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _borderColor = const Color(0xFFE8EEF5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentMarksReportController());
  }

  @override
  void dispose() {
    Get.delete<StudentMarksReportController>();
    super.dispose();
  }

  Color _getPercentColor(double percent) {
    if (percent >= 80) return _successSoft;
    if (percent >= 60) return _warningSoft;
    return _dangerSoft;
  }

  List<BoxShadow> get _softShadow => [
    BoxShadow(
      color: Colors.black.withOpacity(Theme.of(context).brightness == Brightness.dark ? 0.25 : 0.04),
      blurRadius: 20,
      spreadRadius: 0,
      offset: const Offset(0, 4),
    ),
  ];

  // ==========================================
  // FILTERS & SELECTION MANAGEMENT (MODULAR)
  // ==========================================
  Future<void> _pickDateRange(BuildContext context) async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now());
    drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initial,
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );
    if (pickDateRange != null) {
      controller.selectedDateRange.value = pickDateRange;
      controller.fetchData();
    }
  }

  void _openClassroomSelection() {
    ClassroomSelectBottomSheet.show(
      context,
      classrooms: controller.listClassroom,
      selectedClassroom: controller.selectedClassroom.value,
      onClassroomSelected: (classroom) => controller.onClassroomChanged(classroom),
    );
  }

  void _openSubjectSelection() {
    if (controller.selectedClassroom.value == null) return;
    SubjectSelectBottomSheet.show(
      context,
      subjects: controller.listSubject,
      selectedSubject: controller.selectedSubject.value,
      onSubjectSelected: (subject) => controller.onSubjectChanged(subject),
    );
  }

  String _getDateRangeText() {
    final range = controller.selectedDateRange.value;
    if (range == null) return AppHelper.translate('all_time').toTitleCase();
    return "${DateFormat('dd MMM').format(range.start)} - ${DateFormat('dd MMM yyyy').format(range.end)}";
  }

  // ==========================================
  // MAIN BUILDER & LAYOUT
  // ==========================================
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final role = controller.user.value?.role;
    final isAuthorized = role == 'student' || role == 'admin';

    if (!isAuthorized) {
      return Scaffold(
        backgroundColor: isMobile ? theme.scaffoldBackgroundColor : theme.cardColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Remix.lock_password_line, size: 64, color: theme.colorScheme.error.withOpacity(0.5)),
              const SizedBox(height: 16),
              Text(AppHelper.translate('access_denied'), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Text(
                AppHelper.translate('no_permission_to_view_marks'),
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.6)),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: isMobile ? _buildMobileView(theme) : _buildDesktopView(theme, BoxConstraints(maxWidth: MediaQuery.of(context).size.width)),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // HEADERS & FILTERS
  // ==========================================
  Widget _buildDesktopHeader(ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('my_marks_report').toTitleCase(),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 2),
              Text(AppHelper.translate('view_your_academic_performance'), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Row(
          children: [
            Obx(() => _buildFilterChip(hint: controller.selectedClassroom.value?.name ?? AppHelper.translate('class').toSentenceCase(), icon: Remix.building_2_line, isActive: controller.selectedClassroom.value != null, onTap: _openClassroomSelection)),
            const SizedBox(width: 8),
            Obx(() => _buildFilterChip(hint: controller.selectedSubject.value?.name ?? AppHelper.translate('all_subjects').toTitleCase(), icon: Remix.book_3_line, isActive: controller.selectedSubject.value != null, onTap: _openSubjectSelection)),
            const SizedBox(width: 8),
            Obx(() => _buildFilterChip(hint: _getDateRangeText(), icon: Remix.calendar_line, isActive: true, onTap: () => _pickDateRange(context), hideChevron: true)),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileHeader(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('my_marks_report').toTitleCase(),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 2),
        Text(AppHelper.translate('view_your_academic_performance'), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              Obx(() => _buildFilterChip(hint: controller.selectedClassroom.value?.name ?? AppHelper.translate('class').toSentenceCase(), icon: Remix.building_2_line, isActive: controller.selectedClassroom.value != null, onTap: _openClassroomSelection)),
              const SizedBox(width: 8),
              Obx(() => _buildFilterChip(hint: controller.selectedSubject.value?.name ?? AppHelper.translate('all_subjects').toTitleCase(), icon: Remix.book_3_line, isActive: controller.selectedSubject.value != null, onTap: _openSubjectSelection)),
              const SizedBox(width: 8),
              Obx(() => _buildFilterChip(hint: _getDateRangeText(), icon: Remix.calendar_line, isActive: true, onTap: () => _pickDateRange(context), hideChevron: true)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip({required String hint, required IconData icon, required bool isActive, required VoidCallback onTap, bool hideChevron = false}) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isActive ? _primarySoft.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isActive ? _primarySoft.withOpacity(0.2) : theme.dividerColor.withOpacity(0.06)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: isActive ? _primarySoft : theme.disabledColor),
            const SizedBox(width: 6),
            Text(hint, style: TextStyle(fontSize: 11, color: isActive ? _primarySoft : theme.colorScheme.onSurface)),
            if (!hideChevron) ...[const SizedBox(width: 4), Icon(Remix.arrow_down_s_line, size: 12, color: theme.disabledColor)],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // STATISTICS SECTION
  // ==========================================
  List<SubjectModel> get _displayedSubjects {
    if (controller.selectedSubject.value != null) return [controller.selectedSubject.value!];
    return controller.listSubject.where((subject) => controller.listData.any((mark) => mark.subjectId == subject.id)).toList();
  }

  Widget _buildStatisticsSection(bool isMobile) {
    return Obx(() {
      int safe = 0, warning = 0, critical = 0;
      double sumAvg = 0;
      double highest = 0;
      double lowest = 100;
      int validSubjects = 0;
      final studentId = controller.user.value?.id;

      if (controller.listData.isNotEmpty && studentId != null) {
        for (var subject in _displayedSubjects) {
          final subjectMarks = controller.listData.where((m) => m.subjectId == subject.id).toList();
          double tScore = 0.0;
          double tWeight = 0.0;

          for (var mark in subjectMarks) {
            final score = mark.marksData?[studentId]?['score'];
            if (score != null) {
              double s = (score as num).toDouble();
              double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
              tScore += (s / max) * mark.weight;
              tWeight += mark.weight;
            }
          }

          if (tWeight > 0) {
            double avg = (tScore / tWeight) * 100;
            sumAvg += avg;
            validSubjects++;
            if (avg > highest) highest = avg;
            if (avg < lowest) lowest = avg;

            if (avg >= 80)
              safe++;
            else if (avg >= 60)
              warning++;
            else
              critical++;
          }
        }
      }

      if (validSubjects == 0) lowest = 0;
      double finalOverallAvg = validSubjects > 0 ? (sumAvg / validSubjects) : 0;

      final donutChartWidget = Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 70,
                  height: 70,
                  child: CustomPaint(
                    painter: _SimpleDistributionPainter(safe: safe, warning: warning, critical: critical, cSafe: _successSoft, cWarning: _warningSoft, cCritical: _dangerSoft),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      finalOverallAvg.toStringAsFixed(0),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: _primarySoft),
                    ),
                    Text(AppHelper.translate("overall_percentage"), style: TextStyle(fontSize: 8, color: Theme.of(context).disabledColor)),
                  ],
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(AppHelper.translate("subjects_performance"), style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _buildChartLegend("Excellent ($safe)", _successSoft),
                      _buildChartLegend("Average ($warning)", _warningSoft),
                      _buildChartLegend("Poor ($critical)", _dangerSoft),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );

      final statsGrid = StaggeredGrid.count(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: [
          _buildModernStatCard("Subjects Taken", validSubjects.toString(), Remix.book_3_line, _primarySoft, isMobile),
          _buildModernStatCard("Highest Subject", validSubjects > 0 ? highest.toStringAsFixed(1) : '-', Remix.arrow_up_circle_line, _successSoft, isMobile),
          _buildModernStatCard("Lowest Subject", validSubjects > 0 ? lowest.toStringAsFixed(1) : '-', Remix.arrow_down_circle_line, _dangerSoft, isMobile),
        ],
      );

      if (isMobile) return Column(children: [donutChartWidget, const SizedBox(height: 12), statsGrid]);

      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 4, child: donutChartWidget),
            const SizedBox(width: 16),
            Expanded(flex: 6, child: statsGrid),
          ],
        ),
      );
    });
  }

  Widget _buildChartLegend(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 10)),
      ],
    );
  }

  Widget _buildModernStatCard(String label, String value, IconData icon, Color color, bool isMobile) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 15),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14, color: color),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9, color: theme.disabledColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // DESKTOP LAYOUT (TABLE GRID)
  // ==========================================
  Widget _buildDesktopView(ThemeData theme, BoxConstraints constraints) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(24, 16, 24, 0), child: _buildDesktopHeader(theme)),
        Padding(padding: const EdgeInsets.fromLTRB(24, 16, 24, 12), child: _buildStatisticsSection(false)),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: _buildDesktopDataGrid(theme),
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopDataGrid(ThemeData theme) {
    return Obx(() {
      if (controller.firstLoading.value || controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
      if (controller.selectedClassroom.value == null) return _buildEmptyState(AppHelper.translate('please_select_class_first').toSentenceCase(), Remix.building_2_line);
      final subjects = _displayedSubjects;
      if (subjects.isEmpty) return _buildEmptyState("No Subjects Available", Remix.inbox_line);

      return Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Column(
            children: [
              // HEADER ROW (Menggunakan Flex untuk distribusi proporsional)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                  border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.08))),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 40,
                      child: Center(
                        child: Text(
                          '#',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: Text(
                        AppHelper.translate("subject_caps"),
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor, letterSpacing: 0.8),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Center(
                        child: Text(
                          AppHelper.translate("average_caps"),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Center(
                        child: Text(
                          AppHelper.translate("total_marks_caps"),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Center(
                        child: Text(
                          AppHelper.translate("performance_trend_caps"),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor, letterSpacing: 0.8),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 110,
                      child: Center(
                        child: Text(
                          AppHelper.translate("action_caps"),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // BODY ROWS
              Expanded(
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  physics: const BouncingScrollPhysics(),
                  itemCount: subjects.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
                  itemBuilder: (context, index) {
                    final subject = subjects[index];
                    final studentId = controller.user.value?.id;
                    final subjectMarks = controller.listData.where((m) => m.subjectId == subject.id).toList();

                    double totalWeightedScore = 0.0;
                    double totalWeightAttempted = 0.0;
                    List<double> trendPoints = [];

                    for (var mark in subjectMarks) {
                      final score = mark.marksData?[studentId]?['score'];
                      if (score != null) {
                        double s = (score as num).toDouble();
                        double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
                        totalWeightedScore += (s / max) * mark.weight;
                        totalWeightAttempted += mark.weight;
                      }
                      if (totalWeightAttempted > 0) {
                        trendPoints.add((totalWeightedScore / totalWeightAttempted) * 100);
                      }
                    }

                    double averagePercent = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100 : 0.0;
                    final trendColor = _getPercentColor(averagePercent);

                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 40,
                            child: Center(
                              child: Text('${index + 1}', style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 3,
                            child: Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                                  clipBehavior: Clip.antiAlias,
                                  child: subject.image != null && subject.image!.isNotEmpty ? ImageWidget(imageUrl: subject.image!) : Icon(Remix.book_3_line, color: _primarySoft, size: 16),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    subject.name ?? '-',
                                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 1,
                            child: Center(
                              child: _CompactPercentageBadge(percent: averagePercent, color: trendColor),
                            ),
                          ),
                          Expanded(
                            flex: 1,
                            child: Center(
                              child: Text(
                                totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: _primarySoft),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: SizedBox(
                                height: 28,
                                child: CustomPaint(
                                  painter: _ScoreTrendLinePainter(dataPoints: trendPoints.isNotEmpty ? trendPoints : [0.0], color: trendColor),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 110,
                            child: Center(
                              child: InkWell(
                                onTap: () => _showSubjectDetailsModal(subject, subjectMarks, totalWeightedScore, totalWeightAttempted, averagePercent),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                                  child: Text(
                                    AppHelper.translate("view_details"),
                                    style: TextStyle(color: _primarySoft, fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  // ==========================================
  // MOBILE VIEW (ALL SCROLLABLE)
  // ==========================================
  Widget _buildMobileView(ThemeData theme) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildMobileHeader(theme),
                const SizedBox(height: 20),
                _buildStatisticsSection(true),
              ],
            ),
          ),
        ),
        _buildMobileSubjectCardList(),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }

  Widget _buildMobileSubjectCardList() {
    return Obx(() {
      if (controller.isLoading.value)
        return const SliverToBoxAdapter(
          child: Center(
            child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
          ),
        );
      if (controller.selectedClassroom.value == null) return SliverToBoxAdapter(child: _buildEmptyState(AppHelper.translate('please_select_class_first').toSentenceCase(), Remix.building_2_line));

      final subjects = _displayedSubjects;
      if (subjects.isEmpty) return SliverToBoxAdapter(child: _buildEmptyState("No Subjects Found", Remix.inbox_line));

      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        sliver: SliverList.separated(
          itemCount: subjects.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final subject = subjects[i];
            final studentId = controller.user.value?.id;
            final subjectMarks = controller.listData.where((m) => m.subjectId == subject.id).toList();

            double totalWeightedScore = 0.0;
            double totalWeightAttempted = 0.0;
            List<double> trendPoints = [];

            for (var mark in subjectMarks) {
              final score = mark.marksData?[studentId]?['score'];
              if (score != null) {
                double s = (score as num).toDouble();
                double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
                totalWeightedScore += (s / max) * mark.weight;
                totalWeightAttempted += mark.weight;
              }
              if (totalWeightAttempted > 0) trendPoints.add((totalWeightedScore / totalWeightAttempted) * 100);
            }

            double averagePercent = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100 : 0.0;
            final trendColor = _getPercentColor(averagePercent);

            return InkWell(
              onTap: () => _showSubjectDetailsModal(subject, subjectMarks, totalWeightedScore, totalWeightAttempted, averagePercent),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                      clipBehavior: Clip.antiAlias,
                      child: subject.image != null && subject.image!.isNotEmpty ? ImageWidget(imageUrl: subject.image!) : Icon(Remix.book_3_line, color: _primarySoft, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subject.name ?? '-',
                            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(AppHelper.translate("trend_label"), style: TextStyle(fontSize: 8, color: Theme.of(context).disabledColor)),
                              const SizedBox(width: 6),
                              SizedBox(
                                width: 44,
                                height: 12,
                                child: CustomPaint(
                                  painter: _ScoreTrendLinePainter(dataPoints: trendPoints.isNotEmpty ? trendPoints : [0.0], color: trendColor),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    _CompactPercentageBadge(percent: averagePercent, color: trendColor),
                  ],
                ),
              ),
            );
          },
        ),
      );
    });
  }

  // ==========================================
  // DETAILS MODAL
  // ==========================================
  void _showSubjectDetailsModal(SubjectModel subject, List<StudentMarksModel> marks, double totalWeightedScore, double totalWeightAttempted, double averagePercent) {
    final theme = Theme.of(context);
    final trendColor = _getPercentColor(averagePercent);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(4)),
                  ),
                ),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), shape: BoxShape.circle),
                      clipBehavior: Clip.antiAlias,
                      child: subject.image != null && subject.image!.isNotEmpty ? ImageWidget(imageUrl: subject.image!) : Icon(Remix.book_3_line, color: _primarySoft, size: 24),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subject.name ?? AppHelper.translate('subject'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppHelper.translate('subject_records_details'),
                            style: TextStyle(fontSize: 12, color: theme.disabledColor, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('total_marks'),
                              style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: _primarySoft),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 40, color: theme.dividerColor.withOpacity(0.2)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('average_performance'),
                              style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: totalWeightAttempted > 0 ? trendColor : theme.disabledColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // List of Records for the Subject
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: marks.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final mark = marks[index];
                      final studentId = controller.user.value?.id;
                      final markData = mark.marksData?[studentId];
                      final score = markData?['score'];
                      final note = markData?['note'];

                      Color markColor = score != null ? _getPercentColor(((score as num).toDouble() / mark.maxScore) * 100) : theme.disabledColor;

                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(color: _primarySoft.withOpacity(0.12), borderRadius: BorderRadius.circular(4)),
                                        child: Text(
                                          AppHelper.translate(StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toUpperCase(),
                                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: _primarySoft, letterSpacing: 0.5),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(mark.title ?? '-', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                      const SizedBox(height: 4),
                                      Text(
                                        mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-',
                                        style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w500),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    if (score != null)
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            score.toString(),
                                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: markColor, height: 1),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.only(bottom: 2, left: 2),
                                            child: Text(
                                              "/ ${mark.maxScore.toInt()}",
                                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: theme.disabledColor),
                                            ),
                                          ),
                                        ],
                                      )
                                    else
                                      Text(
                                        "-",
                                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: theme.disabledColor),
                                      ),

                                    const SizedBox(height: 6),
                                    Text(
                                      "${AppHelper.translate('weight')}: ${mark.weight.toInt()}%",
                                      style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (note != null && note.toString().trim().isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.secondary.withOpacity(0.05),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    note.toString(),
                                    style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface, fontStyle: FontStyle.italic),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(String msg, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: _primarySoft.withOpacity(0.05), shape: BoxShape.circle),
            child: Icon(icon, size: 36, color: _primarySoft.withOpacity(0.5)),
          ),
          const SizedBox(height: 12),
          Text(
            msg,
            style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// PAINTERS & SUPPORT OBJECTS (OUTSIDE STATE)
// ==========================================
class _CompactPercentageBadge extends StatelessWidget {
  final double percent;
  final Color color;
  const _CompactPercentageBadge({required this.percent, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(
        "${percent.toStringAsFixed(0)}%",
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: color),
      ),
    );
  }
}

class _SimpleDistributionPainter extends CustomPainter {
  final int safe, warning, critical;
  final Color cSafe, cWarning, cCritical;
  _SimpleDistributionPainter({required this.safe, required this.warning, required this.critical, required this.cSafe, required this.cWarning, required this.cCritical});

  @override
  void paint(Canvas canvas, Size size) {
    double total = (safe + warning + critical).toDouble();
    Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0
      ..strokeCap = StrokeCap.round;
    Rect rect = Rect.fromLTWH(0, 0, size.width, size.height);

    if (total == 0) {
      paint.color = Colors.grey.withOpacity(0.1);
      canvas.drawArc(rect, 0, 2 * math.pi, false, paint);
      return;
    }
    double startAngle = -math.pi / 2;
    const double gap = 0.08;

    void drawSegment(int value, Color color) {
      if (value > 0) {
        paint.color = color;
        double sweepAngle = (value / total) * (2 * math.pi) - (gap * 2);
        if (sweepAngle < 0.1) sweepAngle = 0.1;
        canvas.drawArc(rect, startAngle + gap, sweepAngle, false, paint);
        startAngle += sweepAngle + (gap * 2);
      }
    }

    drawSegment(safe, cSafe);
    drawSegment(warning, cWarning);
    drawSegment(critical, cCritical);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _ScoreTrendLinePainter extends CustomPainter {
  final List<double> dataPoints;
  final Color color;
  _ScoreTrendLinePainter({required this.dataPoints, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (dataPoints.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path();
    final dx = size.width / (dataPoints.length > 1 ? dataPoints.length - 1 : 1);

    for (int i = 0; i < dataPoints.length; i++) {
      final x = i * dx;
      final y = size.height - ((dataPoints[i] / 100.0).clamp(0.0, 1.0) * size.height);
      if (i == 0)
        path.moveTo(x, y);
      else
        path.lineTo(x, y);
    }
    canvas.drawPath(path, paint);

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withOpacity(0.2), color.withOpacity(0.0)]).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
