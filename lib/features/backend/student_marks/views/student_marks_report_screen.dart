// student_marks_report_screen.dart
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/shared_components/backend/widget/classroom_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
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
  final TextEditingController _searchController = TextEditingController();

  final Color _primarySoft = const Color(0xFF3B82F6);
  final Color _successSoft = const Color(0xFF10B981);
  final Color _warningSoft = const Color(0xFFF59E0B);
  final Color _dangerSoft = const Color(0xFFF43F5E);
  final Color _violetSoft = const Color(0xFF8B5CF6);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).hintColor;

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentMarksReportController());
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (Get.isRegistered<StudentMarksReportController>()) {
      Get.delete<StudentMarksReportController>();
    }
    super.dispose();
  }

  Color _getPercentColor(double percent) {
    if (percent >= 80) return _successSoft;
    if (percent >= 60) return _warningSoft;
    return _dangerSoft;
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now());
    final drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            if (controller.selectedDateRange.value != null)
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop(null);
                  controller.selectedDateRange.value = null;
                  controller.fetchData();
                },
                child: const Text('Reset Tanggal', style: TextStyle(color: Colors.redAccent)),
              ),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppHelper.translate('close')),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(selectedDateRange),
              child: Text(
                AppHelper.translate('confirm'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final role = controller.user.value?.role;
    final isAuthorized = role == 'student' || role == 'parent' || role == 'admin' || role == 'principal';

    if (!isAuthorized) {
      return Scaffold(
        backgroundColor: isMobile ? theme.scaffoldBackgroundColor : theme.cardColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Remix.lock_password_line, size: 54, color: theme.colorScheme.error.withOpacity(0.5)),
              const SizedBox(height: 14),
              Text(
                AppHelper.translate('access_denied'),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                AppHelper.translate('no_permission_to_view_marks'),
                textAlign: TextAlign.center,
                style: TextStyle(color: _textSub, fontSize: 12.5),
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
          border: isMobile ? null : Border.all(color: _borderColor),
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: isMobile ? _buildMobileView(theme) : _buildDesktopView(theme),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // HEADER & FILTERS
  // ===========================================================================
  Widget _buildHeaderAndFilters(ThemeData theme, {required bool isDesktop}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate('my_marks_report').toTitleCase(),
                    style: TextStyle(
                      fontSize: isDesktop ? 16 : 14.5,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    AppHelper.translate('view_your_academic_performance'),
                    style: TextStyle(fontSize: 11, color: _textSub),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (isDesktop) ...[
              const SizedBox(width: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Obx(
                    () => _buildFilterChip(
                      hint: controller.selectedClassroom.value?.name ?? AppHelper.translate('class').toSentenceCase(),
                      icon: Remix.building_2_line,
                      isActive: controller.selectedClassroom.value != null,
                      onTap: _openClassroomSelection,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Obx(
                    () => _buildFilterChip(
                      hint: controller.selectedSubject.value?.name ?? AppHelper.translate('all_subjects').toTitleCase(),
                      icon: Remix.book_3_line,
                      isActive: controller.selectedSubject.value != null,
                      onTap: _openSubjectSelection,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Obx(
                    () => _buildFilterChip(
                      hint: _getDateRangeText(),
                      icon: Remix.calendar_line,
                      isActive: controller.selectedDateRange.value != null,
                      onTap: () => _pickDateRange(context),
                      hideChevron: true,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        if (!isDesktop) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                Obx(
                  () => _buildFilterChip(
                    hint: controller.selectedClassroom.value?.name ?? AppHelper.translate('class').toSentenceCase(),
                    icon: Remix.building_2_line,
                    isActive: controller.selectedClassroom.value != null,
                    onTap: _openClassroomSelection,
                  ),
                ),
                const SizedBox(width: 6),
                Obx(
                  () => _buildFilterChip(
                    hint: controller.selectedSubject.value?.name ?? AppHelper.translate('all_subjects').toTitleCase(),
                    icon: Remix.book_3_line,
                    isActive: controller.selectedSubject.value != null,
                    onTap: _openSubjectSelection,
                  ),
                ),
                const SizedBox(width: 6),
                Obx(
                  () => _buildFilterChip(
                    hint: _getDateRangeText(),
                    icon: Remix.calendar_line,
                    isActive: controller.selectedDateRange.value != null,
                    onTap: () => _pickDateRange(context),
                    hideChevron: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFilterChip({
    required String hint,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
    bool hideChevron = false,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 31,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isActive ? _primarySoft.withOpacity(0.1) : theme.scaffoldBackgroundColor.withOpacity(0.55),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? _primarySoft.withOpacity(0.3) : _borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.5, color: isActive ? _primarySoft : _textSub),
            const SizedBox(width: 5),
            Text(
              hint,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: isActive ? _primarySoft : _textMain,
              ),
            ),
            if (!hideChevron) ...[
              const SizedBox(width: 3),
              Icon(Remix.arrow_down_s_line, size: 13, color: _textSub),
            ],
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // INTERACTIVE ANALYTICS SECTION (Ultra-Compact Mobile + Rich Desktop)
  // ===========================================================================
  Widget _buildStatisticsSection(bool isMobile) {
    return Obx(() {
      final summaries = controller.allSubjectSummaries;
      int safe = 0, warning = 0, critical = 0;
      double sumAvg = 0;
      double highest = 0;
      double lowest = 100;
      int validSubjects = 0;

      for (final s in summaries) {
        if (s.totalWeightAttempted > 0) {
          final avg = s.averagePercent;
          sumAvg += avg;
          validSubjects++;
          if (avg > highest) highest = avg;
          if (avg < lowest) lowest = avg;

          if (avg >= 80) {
            safe++;
          } else if (avg >= 60) {
            warning++;
          } else {
            critical++;
          }
        }
      }

      if (validSubjects == 0) lowest = 0;
      final double finalOverallAvg = validSubjects > 0 ? (sumAvg / validSubjects) : 0;
      final int chartMode = controller.selectedChartMode.value;

      return Container(
        padding: EdgeInsets.all(isMobile ? 11 : 18),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Single-line compact Header + Mode Switcher
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMobile ? 'Ringkasan Performa' : 'Ringkasan Performa Akademik',
                        style: TextStyle(
                          fontSize: isMobile ? 12.5 : 13.5,
                          fontWeight: FontWeight.w600,
                          color: _textMain,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '$validSubjects mapel dinilai • Rata-rata ${finalOverallAvg.toStringAsFixed(1)}%',
                        style: TextStyle(fontSize: 10.5, color: _textSub),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildChartTabBtn(
                        label: isMobile ? 'Grafik' : 'Grafik Mapel',
                        icon: Remix.bar_chart_grouped_line,
                        isSelected: chartMode == 0,
                        onTap: () => controller.selectedChartMode.value = 0,
                      ),
                      const SizedBox(width: 2),
                      _buildChartTabBtn(
                        label: 'Proporsi',
                        icon: Remix.pie_chart_2_line,
                        isSelected: chartMode == 1,
                        onTap: () => controller.selectedChartMode.value = 1,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: isMobile ? 8 : 14),

            // KPI Metrics: 4-Column Inline Strip on Mobile vs 4 Cards on Desktop
            if (isMobile)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildMobileInlineMetric(
                        'Rata-rata',
                        validSubjects > 0 ? '${finalOverallAvg.toStringAsFixed(1)}%' : '-',
                        _violetSoft,
                      ),
                    ),
                    Container(width: 1, height: 24, color: _borderColor),
                    Expanded(
                      child: _buildMobileInlineMetric(
                        'Mapel',
                        '$validSubjects',
                        _primarySoft,
                      ),
                    ),
                    Container(width: 1, height: 24, color: _borderColor),
                    Expanded(
                      child: _buildMobileInlineMetric(
                        'Tertinggi',
                        validSubjects > 0 ? '${highest.toStringAsFixed(0)}%' : '-',
                        _successSoft,
                      ),
                    ),
                    Container(width: 1, height: 24, color: _borderColor),
                    Expanded(
                      child: _buildMobileInlineMetric(
                        'Terendah',
                        validSubjects > 0 ? '${lowest.toStringAsFixed(0)}%' : '-',
                        _dangerSoft,
                      ),
                    ),
                  ],
                ),
              )
            else
              LayoutBuilder(
                builder: (context, kpiConstraints) {
                  final int cols = kpiConstraints.maxWidth >= 600 ? 4 : 2;
                  const double spacing = 10.0;
                  final double itemW = (kpiConstraints.maxWidth - (spacing * (cols - 1))) / cols;

                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      SizedBox(
                        width: itemW,
                        child: _buildModernStatCard(
                          "Rata-rata Total",
                          validSubjects > 0 ? '${finalOverallAvg.toStringAsFixed(1)}%' : '-',
                          Remix.award_line,
                          _violetSoft,
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _buildModernStatCard(
                          "Mapel Dinilai",
                          validSubjects.toString(),
                          Remix.book_3_line,
                          _primarySoft,
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _buildModernStatCard(
                          "Mapel Tertinggi",
                          validSubjects > 0 ? '${highest.toStringAsFixed(1)}%' : '-',
                          Remix.arrow_up_circle_line,
                          _successSoft,
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _buildModernStatCard(
                          "Mapel Terendah",
                          validSubjects > 0 ? '${lowest.toStringAsFixed(1)}%' : '-',
                          Remix.arrow_down_circle_line,
                          _dangerSoft,
                        ),
                      ),
                    ],
                  );
                },
              ),

            if (summaries.isNotEmpty) ...[
              SizedBox(height: isMobile ? 8 : 14),
              if (chartMode == 0)
                _buildInteractiveSubjectBarChart(summaries, isMobile: isMobile)
              else
                _buildInteractiveDonutDistribution(
                  finalOverallAvg,
                  safe,
                  warning,
                  critical,
                  isMobile: isMobile,
                ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildMobileInlineMetric(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(fontSize: 9.5, color: _textSub, fontWeight: FontWeight.w500),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildChartTabBtn({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: isSelected ? _primarySoft : _textSub),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? _primarySoft : _textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractiveSubjectBarChart(
    List<SubjectPerformanceSummary> summaries, {
    required bool isMobile,
  }) {
    final display = summaries.length > 10 ? summaries.sublist(0, 10) : summaries;

    return Container(
      padding: EdgeInsets.fromLTRB(12, isMobile ? 8 : 14, 12, isMobile ? 6 : 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.information_line, size: 12, color: _primarySoft),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Ketuk batang mapel untuk rincian nilai & grafik perkembangan',
                  style: TextStyle(fontSize: 10, color: _textSub),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 8 : 14),
          SizedBox(
            height: isMobile ? 105 : 155,
            child: BarChart(
              BarChartData(
                maxY: 100,
                alignment: BarChartAlignment.spaceAround,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchCallback: (event, response) {
                    if (event is FlTapUpEvent && response != null && response.spot != null) {
                      final idx = response.spot!.touchedBarGroupIndex;
                      if (idx >= 0 && idx < display.length) {
                        _showSubjectDetailsModal(display[idx]);
                      }
                    }
                  },
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final item = display[group.x];
                      return BarTooltipItem(
                        '${item.subject.name ?? "Mapel"}\n',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                        children: [
                          TextSpan(
                            text: 'Rata-rata: ${item.averagePercent.toStringAsFixed(1)}%\n${item.marks.length} Penilaian',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w400,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      getTitlesWidget: (val, meta) {
                        if (val == 0 || val == 50 || val == 100) {
                          return Text(
                            '${val.toInt()}%',
                            style: TextStyle(fontSize: 8.5, color: _textSub),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 20,
                      getTitlesWidget: (val, meta) {
                        final idx = val.toInt();
                        if (idx < 0 || idx >= display.length) return const SizedBox.shrink();
                        final name = display[idx].subject.name ?? '-';
                        final maxLen = isMobile ? 6 : 9;
                        final shortName = name.length > maxLen ? '${name.substring(0, maxLen - 1)}…' : name;
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            shortName,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                              color: _textSub,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(color: _borderColor, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(display.length, (i) {
                  final item = display[i];
                  final barColor = _getPercentColor(item.averagePercent);
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: item.averagePercent.clamp(0.0, 100.0),
                        width: isMobile ? (display.length > 6 ? 11 : 15) : (display.length > 7 ? 14 : 20),
                        color: barColor,
                        borderRadius: BorderRadius.circular(4),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: 100,
                          color: _borderColor.withOpacity(0.35),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveDonutDistribution(
    double finalOverallAvg,
    int safe,
    int warning,
    int critical, {
    required bool isMobile,
  }) {
    final items = [
      (label: 'Sangat Baik (≥80%)', count: safe, color: _successSoft, filterKey: 'safe'),
      (label: 'Cukup (60–79%)', count: warning, color: _warningSoft, filterKey: 'warning'),
      (label: 'Remedial (<60%)', count: critical, color: _dangerSoft, filterKey: 'critical'),
    ];
    final activeSlices = items.where((e) => e.count > 0).toList();
    final double donutSize = isMobile ? 64 : 88;
    final double centerRad = isMobile ? 20 : 28;

    return Container(
      padding: EdgeInsets.all(isMobile ? 10 : 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          SizedBox(
            width: donutSize,
            height: donutSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        if (!event.isInterestedForInteractions || response == null || response.touchedSection == null) {
                          controller.touchedPieIndex.value = -1;
                          return;
                        }
                        controller.touchedPieIndex.value = response.touchedSection!.touchedSectionIndex;
                      },
                    ),
                    borderData: FlBorderData(show: false),
                    sectionsSpace: 2,
                    centerSpaceRadius: centerRad,
                    sections: activeSlices.isEmpty
                        ? [
                            PieChartSectionData(
                              value: 1,
                              color: _borderColor,
                              radius: isMobile ? 9 : 12,
                              showTitle: false,
                            ),
                          ]
                        : List.generate(activeSlices.length, (i) {
                            final isTouched = controller.touchedPieIndex.value == i;
                            return PieChartSectionData(
                              value: activeSlices[i].count.toDouble(),
                              color: activeSlices[i].color,
                              radius: isTouched ? (isMobile ? 12 : 15) : (isMobile ? 9 : 12),
                              showTitle: false,
                            );
                          }),
                  ),
                ),
                Text(
                  "${finalOverallAvg.toStringAsFixed(0)}%",
                  style: TextStyle(
                    fontSize: isMobile ? 11.5 : 13.5,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: isMobile ? 12 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ketuk predikat untuk memfilter daftar mapel:',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: _textSub),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: items.map((item) {
                    final isSelected = controller.subjectFilterMode.value == item.filterKey;
                    return InkWell(
                      onTap: () {
                        if (isSelected) {
                          controller.subjectFilterMode.value = 'all';
                        } else {
                          controller.subjectFilterMode.value = item.filterKey;
                        }
                      },
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: isSelected ? item.color.withOpacity(0.15) : item.color.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: isSelected ? item.color.withOpacity(0.5) : item.color.withOpacity(0.18),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(color: item.color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${item.label}: ${item.count}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                color: isSelected ? item.color : _textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _textMain),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: _textSub),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SUBJECT SEARCH, FILTER & SORT BAR
  // ===========================================================================
  Widget _buildSubjectFilterAndSearchBar() {
    return Obx(() {
      final f = controller.subjectFilterMode.value;
      final sort = controller.subjectSortMode.value;
      final query = controller.subjectSearchQuery.value;
      final sortLabel = sort == 'highest' ? 'Nilai Tertinggi' : (sort == 'lowest' ? 'Nilai Terendah' : 'Nama Mapel');

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => controller.subjectSearchQuery.value = v,
                    style: TextStyle(fontSize: 12, color: _textMain),
                    decoration: InputDecoration(
                      hintText: 'Cari mata pelajaran...',
                      hintStyle: TextStyle(fontSize: 11.5, color: _textSub),
                      prefixIcon: Icon(Remix.search_line, size: 14, color: _textSub),
                      suffixIcon: query.isNotEmpty
                          ? IconButton(
                              icon: Icon(Remix.close_circle_fill, size: 14, color: _textSub),
                              onPressed: () {
                                _searchController.clear();
                                controller.subjectSearchQuery.value = '';
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.55),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: _borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: _borderColor),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              InkWell(
                onTap: () {
                  if (sort == 'name') {
                    controller.subjectSortMode.value = 'highest';
                  } else if (sort == 'highest') {
                    controller.subjectSortMode.value = 'lowest';
                  } else {
                    controller.subjectSortMode.value = 'name';
                  }
                },
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.sort_desc, size: 13.5, color: _primarySoft),
                      const SizedBox(width: 4),
                      Text(
                        sortLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: _textMain,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildModeChip('all', 'Semua Mapel', f == 'all', _primarySoft),
                const SizedBox(width: 6),
                _buildModeChip('safe', 'Sangat Baik (≥80%)', f == 'safe', _successSoft),
                const SizedBox(width: 6),
                _buildModeChip('warning', 'Cukup (60–79%)', f == 'warning', _warningSoft),
                const SizedBox(width: 6),
                _buildModeChip('critical', 'Remedial (<60%)', f == 'critical', _dangerSoft),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _buildModeChip(String key, String label, bool isSelected, Color color) {
    return InkWell(
      onTap: () => controller.subjectFilterMode.value = key,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.45),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSelected ? color.withOpacity(0.4) : _borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? color : _textSub,
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // DESKTOP LAYOUT
  // ===========================================================================
  Widget _buildDesktopView(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      children: [
        _buildHeaderAndFilters(theme, isDesktop: true),
        const SizedBox(height: 16),
        _buildStatisticsSection(false),
        const SizedBox(height: 16),
        _buildSubjectFilterAndSearchBar(),
        const SizedBox(height: 12),
        _buildDesktopDataGrid(theme),
      ],
    );
  }

  Widget _buildDesktopDataGrid(ThemeData theme) {
    return Obx(() {
      final _ = controller.subjectSearchQuery.value;
      final __ = controller.subjectFilterMode.value;
      final ___ = controller.subjectSortMode.value;

      if (controller.firstLoading.value || controller.isLoading.value) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 60),
          child: Center(child: LoadingAnimationWidget()),
        );
      }
      if (controller.selectedClassroom.value == null) {
        return _buildEmptyState(
          AppHelper.translate('please_select_class_first').toSentenceCase(),
          Remix.building_2_line,
        );
      }
      final summaries = controller.filteredSubjectSummaries;
      if (summaries.isEmpty) {
        return _buildEmptyState("Belum ada data nilai mata pelajaran", Remix.inbox_line);
      }

      return Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                  border: Border(bottom: BorderSide(color: _borderColor)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 40,
                      child: Center(
                        child: Text(
                          '#',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSub),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: Text(
                        AppHelper.translate("subject_caps"),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: _textSub,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Center(
                        child: Text(
                          AppHelper.translate("average_caps"),
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSub),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Center(
                        child: Text(
                          AppHelper.translate("total_marks_caps"),
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSub),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Center(
                        child: Text(
                          AppHelper.translate("performance_trend_caps"),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _textSub,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 115,
                      child: Center(
                        child: Text(
                          AppHelper.translate("action_caps"),
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSub),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: summaries.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
                itemBuilder: (context, index) {
                  final summary = summaries[index];
                  final subject = summary.subject;
                  final trendColor = _getPercentColor(summary.averagePercent);

                  return InkWell(
                    onTap: () => _showSubjectDetailsModal(summary),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 40,
                            child: Center(
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(fontSize: 11, color: _textSub),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 3,
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: _primarySoft.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: subject.image != null && subject.image!.isNotEmpty ? ImageWidget(imageUrl: subject.image!) : Icon(Remix.book_3_line, color: _primarySoft, size: 16),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        subject.name ?? '-',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '${summary.marks.length} Penilaian Tercatat',
                                        style: TextStyle(fontSize: 10.5, color: _textSub),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 1,
                            child: Center(
                              child: _CompactPercentageBadge(
                                percent: summary.averagePercent,
                                color: trendColor,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 1,
                            child: Center(
                              child: Text(
                                summary.totalWeightAttempted > 0 ? summary.totalWeightedScore.toStringAsFixed(1) : '-',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _primarySoft,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: SizedBox(
                                height: 26,
                                child: CustomPaint(
                                  painter: _ScoreTrendLinePainter(
                                    dataPoints: summary.trendPoints.isNotEmpty ? summary.trendPoints : [0.0],
                                    color: trendColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 115,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _primarySoft.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  AppHelper.translate("view_details"),
                                  style: TextStyle(
                                    color: _primarySoft,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    });
  }

  // ===========================================================================
  // MOBILE VIEW (Compact, High-Density, Scannable)
  // ===========================================================================
  Widget _buildMobileView(ThemeData theme) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeaderAndFilters(theme, isDesktop: false),
                const SizedBox(height: 10),
                _buildStatisticsSection(true),
                const SizedBox(height: 10),
                _buildSubjectFilterAndSearchBar(),
              ],
            ),
          ),
        ),
        _buildMobileSubjectCardList(),
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }

  Widget _buildMobileSubjectCardList() {
    return Obx(() {
      final _ = controller.subjectSearchQuery.value;
      final __ = controller.subjectFilterMode.value;
      final ___ = controller.subjectSortMode.value;

      if (controller.isLoading.value) {
        return const SliverToBoxAdapter(
          child: Center(
            child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
          ),
        );
      }
      if (controller.selectedClassroom.value == null) {
        return SliverToBoxAdapter(
          child: _buildEmptyState(
            AppHelper.translate('please_select_class_first').toSentenceCase(),
            Remix.building_2_line,
          ),
        );
      }

      final summaries = controller.filteredSubjectSummaries;
      if (summaries.isEmpty) {
        return SliverToBoxAdapter(
          child: _buildEmptyState("Belum ada mata pelajaran yang sesuai", Remix.inbox_line),
        );
      }

      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        sliver: SliverList.separated(
          itemCount: summaries.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final summary = summaries[i];
            final subject = summary.subject;
            final trendColor = _getPercentColor(summary.averagePercent);

            return InkWell(
              onTap: () => _showSubjectDetailsModal(summary),
              borderRadius: BorderRadius.circular(13),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: subject.image != null && subject.image!.isNotEmpty ? ImageWidget(imageUrl: subject.image!) : Icon(Remix.book_3_line, color: _primarySoft, size: 17),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subject.name ?? '-',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Text(
                                '${summary.marks.length} Penilaian • Poin ${summary.totalWeightedScore.toStringAsFixed(1)}',
                                style: TextStyle(fontSize: 10.5, color: _textSub),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 38,
                                height: 11,
                                child: CustomPaint(
                                  painter: _ScoreTrendLinePainter(
                                    dataPoints: summary.trendPoints.isNotEmpty ? summary.trendPoints : [0.0],
                                    color: trendColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _CompactPercentageBadge(percent: summary.averagePercent, color: trendColor),
                    const SizedBox(width: 4),
                    Icon(Remix.arrow_right_s_line, size: 16, color: _textSub),
                  ],
                ),
              ),
            );
          },
        ),
      );
    });
  }

  // ===========================================================================
  // RICH SUBJECT DETAILS MODAL (Includes Interactive Progression LineChart!)
  // ===========================================================================
  void _showSubjectDetailsModal(SubjectPerformanceSummary summary) {
    final theme = Theme.of(context);
    final subject = summary.subject;
    final marks = summary.marks;
    final totalWeightedScore = summary.totalWeightedScore;
    final totalWeightAttempted = summary.totalWeightAttempted;
    final averagePercent = summary.averagePercent;
    final trendColor = _getPercentColor(averagePercent);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.86,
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
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: subject.image != null && subject.image!.isNotEmpty ? ImageWidget(imageUrl: subject.image!) : Icon(Remix.book_3_line, color: _primarySoft, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subject.name ?? AppHelper.translate('subject'),
                            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${marks.length} penilaian tercatat • Bobot terkumpul ${totalWeightAttempted.toInt()}%',
                            style: TextStyle(fontSize: 11, color: _textSub),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Summary Row
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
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
                              style: TextStyle(fontSize: 10.5, color: _textSub),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: _primarySoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 32, color: _borderColor),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('average_performance'),
                              style: TextStyle(fontSize: 10.5, color: _textSub),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: totalWeightAttempted > 0 ? trendColor : _textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Interactive Progression LineChart if >= 2 marks
                if (summary.trendPoints.length >= 2) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 14, 8),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Grafik Perkembangan Nilai per Penilaian (%)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _textMain,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 96,
                          child: LineChart(
                            LineChartData(
                              minY: 0,
                              maxY: 100,
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
                                getDrawingHorizontalLine: (_) => FlLine(color: _borderColor, strokeWidth: 1),
                              ),
                              titlesData: FlTitlesData(
                                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 26,
                                    getTitlesWidget: (val, meta) {
                                      if (val == 0 || val == 50 || val == 100) {
                                        return Text(
                                          '${val.toInt()}',
                                          style: TextStyle(fontSize: 8.5, color: _textSub),
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    },
                                  ),
                                ),
                              ),
                              borderData: FlBorderData(show: false),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: List.generate(
                                    summary.trendPoints.length,
                                    (i) => FlSpot(i.toDouble(), summary.trendPoints[i]),
                                  ),
                                  isCurved: true,
                                  color: trendColor,
                                  barWidth: 2.5,
                                  dotData: const FlDotData(show: true),
                                  belowBarData: BarAreaData(
                                    show: true,
                                    color: trendColor.withOpacity(0.14),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                // List of Records for the Subject
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: marks.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final mark = marks[index];
                      final studentId = controller.user.value?.id;
                      final markData = mark.marksData?[studentId];
                      final score = markData?['score'];
                      final note = markData?['note'];

                      final Color markColor = score != null ? _getPercentColor(((score as num).toDouble() / mark.maxScore) * 100) : _textSub;

                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: BorderRadius.circular(13),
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
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _primarySoft.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          AppHelper.translate(
                                            StudentMarksModel.markTypeString(mark.markType) ?? 'mark',
                                          ).toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w600,
                                            color: _primarySoft,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        mark.title ?? '-',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-',
                                        style: TextStyle(fontSize: 10.5, color: _textSub),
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
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w600,
                                              color: markColor,
                                              height: 1,
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.only(bottom: 1, left: 2),
                                            child: Text(
                                              "/ ${mark.maxScore.toInt()}",
                                              style: TextStyle(fontSize: 11, color: _textSub),
                                            ),
                                          ),
                                        ],
                                      )
                                    else
                                      Text(
                                        "-",
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: _textSub,
                                        ),
                                      ),
                                    const SizedBox(height: 3),
                                    Text(
                                      "${AppHelper.translate('weight')}: ${mark.weight.toInt()}%",
                                      style: TextStyle(fontSize: 9.5, color: _textSub),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (note != null && note.toString().trim().isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: theme.scaffoldBackgroundColor,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    note.toString(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _textMain,
                                      fontStyle: FontStyle.italic,
                                    ),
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
          const SizedBox(height: 36),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _primarySoft.withOpacity(0.06),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 30, color: _primarySoft.withOpacity(0.6)),
          ),
          const SizedBox(height: 10),
          Text(
            msg,
            style: TextStyle(color: _textSub, fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

class _CompactPercentageBadge extends StatelessWidget {
  final double percent;
  final Color color;
  const _CompactPercentageBadge({required this.percent, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        "${percent.toStringAsFixed(0)}%",
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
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
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withOpacity(0.22), color.withOpacity(0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
