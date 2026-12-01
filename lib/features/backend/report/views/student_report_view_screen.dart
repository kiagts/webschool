import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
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
  final UserController _userController = Get.find<UserController>();

  // ── Palette ───────────────────────────────────────────────────────────────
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

  static const double _desktopPad = 32.0;
  static const double _mobilePad = 16.0;

  bool _isDialogShowing = false;
  Worker? _loadingWorker;

  // ── Lifecycle ──────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentReportViewController());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.fetchStudentReport(
        widget.classroom.id!,
        widget.student.id ?? '',
      );
    });

    _loadingWorker = ever(controller.isGenerating, (_) {
      final isBusy = controller.isGenerating.value;
      if (isBusy && !_isDialogShowing) {
        _isDialogShowing = true;
        showDialog(
          context: context,
          useRootNavigator: true,
          useSafeArea: false,
          barrierDismissible: false,
          barrierColor: Colors.black.withOpacity(0.4),
          builder: (_) => Scaffold(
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
                      AppHelper.translate('loading'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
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
    Get.delete<StudentReportViewController>();
    super.dispose();
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final isStudent = _userController.userData.value?.role == 'student';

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
          isStudent ? AppHelper.translate('my_progress_report').toUpperCase() : '${widget.student.name ?? ''} — Report'.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textSub,
            letterSpacing: 1.5,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Obx(
              () => IconButton(
                tooltip: AppHelper.translate('refresh'),
                onPressed: controller.isLoading.value || controller.isGenerating.value
                    ? null
                    : () => controller.fetchStudentReport(
                        widget.classroom.id!,
                        widget.student.id ?? '',
                      ),
                icon: Icon(Remix.refresh_line, color: _textSub, size: 18),
                splashRadius: 20,
              ),
            ),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: _borderColor),
                boxShadow: [
                  if (isDesktop && !_isDark)
                    BoxShadow(
                      color: _primarySoft.withOpacity(0.04),
                      blurRadius: 40,
                      spreadRadius: -5,
                      offset: const Offset(0, 10),
                    ),
                ],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: controller.reportCards.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        onRefresh: () => controller.fetchStudentReport(
                          widget.classroom.id!,
                          widget.student.id ?? '',
                        ),
                        color: _primarySoft,
                        backgroundColor: _cardBg,
                        child: CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                          slivers: [
                            // ── Page Header ────────────────────────────────
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  isDesktop ? _desktopPad : _mobilePad,
                                  24,
                                  isDesktop ? _desktopPad : _mobilePad,
                                  16,
                                ),
                                child: _buildPageHeader(isStudent),
                              ),
                            ),

                            // ── Date-range filter (sticky) ─────────────────
                            SliverPersistentHeader(
                              pinned: true,
                              delegate: _StickyHeaderDelegate(
                                minHeight: 72,
                                maxHeight: 72,
                                child: Container(
                                  color: _cardBg,
                                  padding: EdgeInsets.fromLTRB(
                                    isDesktop ? _desktopPad : _mobilePad,
                                    8,
                                    isDesktop ? _desktopPad : _mobilePad,
                                    12,
                                  ),
                                  child: _buildDateFilterBar(),
                                ),
                              ),
                            ),

                            // ── Overall spider chart summary ───────────────
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: isDesktop ? _desktopPad : _mobilePad,
                                ).copyWith(bottom: 24),
                                child: _buildOverallSummaryChart(),
                              ),
                            ),

                            // ── Subject cards ─────────────────────────────
                            SliverPadding(
                              padding: EdgeInsets.symmetric(
                                horizontal: isDesktop ? _desktopPad : _mobilePad,
                              ).copyWith(bottom: 100),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (_, i) => _buildSubjectCard(
                                    controller.reportCards[i],
                                    isDesktop,
                                  ),
                                  childCount: controller.reportCards.length,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // ── Empty state ────────────────────────────────────────────────────────────
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(shape: BoxShape.circle, color: _borderColor),
            child: Icon(Remix.file_chart_line, size: 36, color: _textSub.withOpacity(0.5)),
          ),
          const SizedBox(height: 16),
          Text(
            AppHelper.translate('no_academic_data_available'),
            style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }

  // ── Page header ───────────────────────────────────────────────────────────
  Widget _buildPageHeader(bool isStudent) {
    return Obx(() {
      final overall = controller.overallGrade;
      final dailyAtt = controller.overallDailyAttendance.value;

      final gradeColor = _getGradeColor(overall);
      final gradeLabel = overall >= 85
          ? 'Excellent'
          : overall >= 70
          ? 'Good'
          : overall >= 50
          ? 'Fair'
          : 'Need Help';

      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _primarySoft.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Remix.donut_chart_line, color: _primarySoft, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isStudent ? AppHelper.translate('my_performance_report') : (widget.student.name ?? ''),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.classroom.name ?? AppHelper.translate('classroom'),
                  style: TextStyle(fontSize: 11, color: _textSub),
                ),
              ],
            ),
          ),
          if (controller.reportCards.isNotEmpty) ...[
            // Daily Attendance Info dipindah kesini (Paling Atas)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _cyanSoft.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _cyanSoft.withOpacity(0.3)),
              ),
              child: Column(
                children: [
                  Text(
                    '${dailyAtt.toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: _cyanSoft,
                    ),
                  ),
                  Text(
                    AppHelper.translate('d_att'),
                    style: TextStyle(
                      fontSize: 9,
                      color: _cyanSoft.withOpacity(0.8),
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: gradeColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: gradeColor.withOpacity(0.3)),
              ),
              child: Column(
                children: [
                  Text(
                    '${overall.toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: gradeColor,
                    ),
                  ),
                  Text(
                    gradeLabel,
                    style: TextStyle(
                      fontSize: 9,
                      color: gradeColor.withOpacity(0.8),
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    });
  }

  // ── Date filter bar ────────────────────────────────────────────────────────
  Widget _buildDateFilterBar() {
    return InkWell(
      onTap: () => _pickDateRange(context),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Icon(Remix.calendar_event_line, color: _textSub, size: 14),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    AppHelper.translate('period').toUpperCase(),
                    style: TextStyle(
                      fontSize: 8,
                      color: _textSub,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Obx(() {
                    final range = controller.selectedDateRange.value;
                    return Text(
                      range == null ? AppHelper.translate('all_time') : '${DateFormat('d MMM').format(range.start)} — ${DateFormat('d MMM yyyy').format(range.end)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: range != null ? FontWeight.w500 : FontWeight.w400,
                        color: range != null ? _textMain : _textSub.withOpacity(0.5),
                      ),
                    );
                  }),
                ],
              ),
            ),
            Icon(Remix.arrow_down_s_line, size: 14, color: _textSub),
          ],
        ),
      ),
    );
  }

  // ── Overall bar-chart summary ──────────────────────────────────────────────
  Widget _buildOverallSummaryChart() {
    return Obx(() {
      if (controller.reportCards.isEmpty) return const SizedBox.shrink();

      final attAvg = controller.reportCards.fold(0.0, (s, r) => s + r.attendancePercentage) / controller.reportCards.length;
      final taskAvg = controller.reportCards.fold(0.0, (s, r) => s + r.averageTaskGrade) / controller.reportCards.length;
      final quizAvg = controller.reportCards.fold(0.0, (s, r) => s + r.averageQuizScore) / controller.reportCards.length;
      final progAvg = controller.reportCards.fold(0.0, (s, r) => s + r.progressPercentage) / controller.reportCards.length;
      final marksAvg = controller.reportCards.fold(0.0, (s, r) => s + r.marksAverage) / controller.reportCards.length;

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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Remix.bar_chart_fill, size: 16, color: _textSub),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('class_averages_overview'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _legendDot('≥85%', _emeraldSoft),
                          _legendDot('70–85%', _primarySoft),
                          _legendDot('50–70%', _orangeSoft),
                          _legendDot('<50%', _roseSoft),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 160,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: 100,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => _cardBg,
                      tooltipBorder: BorderSide(color: _borderColor),
                      getTooltipItem: (group, _, rod, __) {
                        final labels = [
                          AppHelper.translate('s_att'),
                          AppHelper.translate('task'),
                          AppHelper.translate('quiz'),
                          AppHelper.translate('act'),
                          AppHelper.translate('marks'),
                        ];
                        return BarTooltipItem(
                          '${labels[group.x]}\n',
                          TextStyle(color: _textSub, fontWeight: FontWeight.bold, fontSize: 10),
                          children: [
                            TextSpan(
                              text: '${rod.toY.toStringAsFixed(1)}%',
                              style: TextStyle(
                                color: rod.color,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, meta) {
                          final labels = [
                            AppHelper.translate('s_att'),
                            AppHelper.translate('task'),
                            AppHelper.translate('quiz'),
                            AppHelper.translate('act'),
                            AppHelper.translate('marks'),
                          ];
                          if (v.toInt() >= labels.length) return const SizedBox.shrink();
                          return SideTitleWidget(
                            meta: meta,
                            space: 6,
                            child: Text(
                              labels[v.toInt()],
                              style: TextStyle(fontSize: 8, fontWeight: FontWeight.w500, color: _textSub),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (v, _) {
                          if (v % 25 != 0) return const SizedBox.shrink();
                          return Text(
                            '${v.toInt()}',
                            style: TextStyle(color: _textSub.withOpacity(0.5), fontSize: 8),
                          );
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
                    getDrawingHorizontalLine: (_) => FlLine(color: _borderColor, strokeWidth: 1, dashArray: [4, 4]),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    _barGroup(0, attAvg, _primarySoft),
                    _barGroup(1, taskAvg, _purpleSoft),
                    _barGroup(2, quizAvg, _orangeSoft),
                    _barGroup(3, progAvg, _emeraldSoft),
                    _barGroup(4, marksAvg, _roseSoft),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  BarChartGroupData _barGroup(int x, double y, [Color? barColor]) {
    final color = barColor ?? _getGradeColor(y);
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: color,
          width: 16,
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

  Widget _legendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(fontSize: 8, color: _textSub, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  // ── Individual subject card ────────────────────────────────────────────────
  Widget _buildSubjectCard(SubjectSummaryReportModel report, bool isDesktop) {
    final gradeColor = _getGradeColor(report.finalGrade);
    final insight = _buildInsight(report);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ─────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.subject.name ?? AppHelper.translate('unknown'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _textMain,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            AppHelper.translate('estimated_average'),
                            style: TextStyle(fontSize: 10, color: _textSub),
                          ),
                          const SizedBox(width: 4),
                          Tooltip(
                            message: AppHelper.translate('estimated_grade_tooltip'),
                            triggerMode: TooltipTriggerMode.tap,
                            child: Icon(Remix.information_line, size: 11, color: _textSub),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: gradeColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: gradeColor.withOpacity(0.3)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${report.finalGrade.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: gradeColor,
                        ),
                      ),
                      Text(
                        _gradeLabel(report.finalGrade),
                        style: TextStyle(
                          fontSize: 9,
                          color: gradeColor.withOpacity(0.8),
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Metric tiles (tanpa daily attendance) ─────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: isDesktop
                ? Row(
                    children: [
                      Expanded(child: _metricTile(AppHelper.translate('s_att'), report.attendancePercentage, Remix.group_line, _primarySoft)),
                      const SizedBox(width: 10),
                      Expanded(child: _metricTile(AppHelper.translate('tasks'), report.averageTaskGrade, Remix.draft_line, _purpleSoft)),
                      const SizedBox(width: 10),
                      Expanded(child: _metricTile(AppHelper.translate('quizzes'), report.averageQuizScore, Remix.questionnaire_line, _orangeSoft)),
                      const SizedBox(width: 10),
                      Expanded(child: _metricTile(AppHelper.translate('progress'), report.progressPercentage, Remix.line_chart_line, _emeraldSoft)),
                      const SizedBox(width: 10),
                      Expanded(child: _metricTile(AppHelper.translate('marks'), report.marksAverage, Remix.award_line, _roseSoft)),
                    ],
                  )
                : Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: _metricTile(AppHelper.translate('s_att'), report.attendancePercentage, Remix.group_line, _primarySoft)),
                          const SizedBox(width: 10),
                          Expanded(child: _metricTile(AppHelper.translate('tasks'), report.averageTaskGrade, Remix.draft_line, _purpleSoft)),
                          const SizedBox(width: 10),
                          Expanded(child: _metricTile(AppHelper.translate('quizzes'), report.averageQuizScore, Remix.questionnaire_line, _orangeSoft)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _metricTile(AppHelper.translate('progress'), report.progressPercentage, Remix.line_chart_line, _emeraldSoft)),
                          const SizedBox(width: 10),
                          Expanded(child: _metricTile(AppHelper.translate('marks'), report.marksAverage, Remix.award_line, _roseSoft)),
                          const SizedBox(width: 10),
                          const Expanded(child: SizedBox()), // Kosong untuk spacing yang rapi di row
                        ],
                      ),
                    ],
                  ),
          ),

          // ── Graded/sessions sub-info ───────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _infoChip(
                  Remix.calendar_check_line,
                  '${report.totalSessions} ${AppHelper.translate("sessions")}',
                  _primarySoft,
                ),
                _infoChip(
                  Remix.draft_line,
                  '${report.tasksGraded}/${report.tasksAssigned} ${AppHelper.translate("tasks_graded")}',
                  report.tasksGraded == report.tasksAssigned && report.tasksAssigned > 0 ? _emeraldSoft : _purpleSoft,
                ),
                _infoChip(
                  Remix.questionnaire_line,
                  '${report.quizzesAssigned} ${AppHelper.translate("quizzes")}',
                  _orangeSoft,
                ),
                _infoChip(
                  Remix.stack_line,
                  '${report.activitiesCompleted}/${report.activitiesTotal} ${AppHelper.translate("modules")}',
                  _cyanSoft,
                ),
              ],
            ),
          ),

          // ── Insight banner ─────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(20),
            child: Container(
              padding: const EdgeInsets.all(14),
              width: double.infinity,
              decoration: BoxDecoration(
                color: insight.color.withOpacity(0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: insight.color.withOpacity(0.2)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(insight.icon, color: insight.color, size: 16),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      insight.message,
                      style: TextStyle(
                        fontSize: 11,
                        color: _textMain,
                        fontWeight: FontWeight.w500,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Footer ─────────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
              border: Border(top: BorderSide(color: _borderColor)),
            ),
            child: Row(
              children: [
                // Analytics detail button
                Expanded(
                  child: InkWell(
                    onTap: () => _showSubjectAnalytics(report),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        children: [
                          Icon(Remix.radar_line, size: 12, color: _emeraldSoft),
                          const SizedBox(width: 4),
                          Text(
                            AppHelper.translate('view_analytics'),
                            style: TextStyle(fontSize: 11, color: _emeraldSoft, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Text(
                  '${report.quizzesAssigned} ${AppHelper.translate("quizzes")} • ${report.tasksAssigned} ${AppHelper.translate("tasks")}',
                  style: TextStyle(fontSize: 10, color: _textSub, fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 12),
                InkWell(
                  onTap: () => _showProgramFilter(report.subject.id!),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        Icon(Remix.equalizer_line, size: 12, color: _primarySoft),
                        const SizedBox(width: 4),
                        Text(
                          AppHelper.translate('filter_topics'),
                          style: TextStyle(fontSize: 11, color: _primarySoft, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Metric tile ────────────────────────────────────────────────────────────
  Widget _metricTile(String label, double value, IconData icon, Color accentColor) {
    final gradeColor = _getGradeColor(value);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon, size: 12, color: accentColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 10, color: _textSub, fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: gradeColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${value.toStringAsFixed(0)}%',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: gradeColor,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 9, color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  // ── Date range picker ──────────────────────────────────────────────────────
  Future<void> _pickDateRange(BuildContext context) async {
    final picked = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              AppHelper.translate('close').toTitleCase(),
              style: TextStyle(color: _textSub, fontSize: 12),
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
      ),
      builder: (context, onChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: controller.selectedDateRange.value != null
            ? drp.DateRange(
                controller.selectedDateRange.value!.start,
                controller.selectedDateRange.value!.end,
              )
            : drp.DateRange(
                DateTime.now().subtract(const Duration(days: 30)),
                DateTime.now(),
              ),
        onDateRangeChanged: (r) {
          if (r != null) onChanged(r);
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

    if (picked != null) {
      controller.setDateRange(DateTimeRange(start: picked.start, end: picked.end));
    }
  }

  // ── Study-program filter bottom sheet ─────────────────────────────────────
  void _showProgramFilter(String subjectId) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _ProgramFilterSheet(
        subjectId: subjectId,
        controller: controller,
      ),
    );
  }

  // ── Subject analytics bottom sheet ────────────────────────────────────────
  void _showSubjectAnalytics(SubjectSummaryReportModel report) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _SubjectAnalyticsSheet(
        report: report,
        allReports: controller.reportCards.toList(),
      ),
    );
  }

  // ── Grade helpers ──────────────────────────────────────────────────────────
  Color _getGradeColor(double v) {
    if (v >= 85) return _emeraldSoft;
    if (v >= 70) return _primarySoft;
    if (v >= 50) return _orangeSoft;
    return _roseSoft;
  }

  String _gradeLabel(double v) {
    if (v >= 85) return 'Excellent';
    if (v >= 70) return 'Good';
    if (v >= 50) return 'Fair';
    return 'Need Help';
  }

  // ── Insight generator ──────────────────────────────────────────────────────
  ({String message, Color color, IconData icon}) _buildInsight(SubjectSummaryReportModel r) {
    final losses = {
      AppHelper.translate('attendance'): 100 - r.attendancePercentage,
      AppHelper.translate('tasks'): 100 - r.averageTaskGrade,
      AppHelper.translate('quizzes'): 100 - r.averageQuizScore,
      AppHelper.translate('progress'): 100 - r.progressPercentage,
    };

    final biggest = losses.entries.reduce((a, b) => a.value > b.value ? a : b);

    if (r.finalGrade >= 85) {
      return (
        message: biggest.value < 3.0 ? AppHelper.translate('insight_top_performer') : AppHelper.translate('insight_high_performer') + ' (${biggest.key})',
        color: _emeraldSoft,
        icon: Remix.medal_line,
      );
    }
    if (r.finalGrade < 50) {
      return (
        message: AppHelper.translate('insight_at_risk') + ' — ${biggest.key}: −${biggest.value.toStringAsFixed(1)} pts',
        color: _roseSoft,
        icon: Remix.alarm_warning_line,
      );
    }
    if (biggest.value > 20) {
      return (
        message: AppHelper.translate('insight_inconsistent') + ' — ${biggest.key}',
        color: _orangeSoft,
        icon: Remix.error_warning_line,
      );
    }
    return (
      message: AppHelper.translate('insight_stable') + ' — ${biggest.key}: −${biggest.value.toStringAsFixed(1)} pts',
      color: _primarySoft,
      icon: Remix.lightbulb_flash_line,
    );
  }
}

// =============================================================================
// SUBJECT ANALYTICS BOTTOM SHEET
// Radar chart + trend line + task/quiz/marks/attendance accordions
// =============================================================================
class _SubjectAnalyticsSheet extends StatefulWidget {
  final SubjectSummaryReportModel report;
  final List<SubjectSummaryReportModel> allReports;

  const _SubjectAnalyticsSheet({
    required this.report,
    required this.allReports,
  });

  @override
  State<_SubjectAnalyticsSheet> createState() => _SubjectAnalyticsSheetState();
}

class _SubjectAnalyticsSheetState extends State<_SubjectAnalyticsSheet> {
  int _touchedRadarIndex = -1;

  // Palette (mirrors main screen)
  static const Color _primarySoft = Color(0xFF7BAAF7);
  static const Color _emeraldSoft = Color(0xFF6EE7B7);
  static const Color _roseSoft = Color(0xFFE56A63);
  static const Color _orangeSoft = Color(0xFFFCD34D);
  static const Color _purpleSoft = Color(0xFFC4B5FD);
  static const Color _cyanSoft = Color(0xFF5EEAD4);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  // --- Cross-subject averages (used for radar class-avg baseline) -----------
  double get _avgAttendance => _avg((r) => r.attendancePercentage);
  double get _avgTask => _avg((r) => r.averageTaskGrade);
  double get _avgQuiz => _avg((r) => r.averageQuizScore);
  double get _avgProgress => _avg((r) => r.progressPercentage);
  double get _avgMarks => _avg((r) => r.marksAverage);

  double _avg(double Function(SubjectSummaryReportModel) fn) {
    if (widget.allReports.isEmpty) return 0;
    return widget.allReports.fold(0.0, (s, r) => s + fn(r)) / widget.allReports.length;
  }

  // --- Trend spots from task grades + quiz best scores ---------------------
  List<FlSpot> _getTrendSpots() {
    final List<double> scores = [];
    for (final entry in widget.report.taskDetails.values) {
      if (entry['status'] == 'graded' && entry['score'] != null) {
        scores.add((entry['score'] as num).toDouble());
      }
    }
    for (final attempts in widget.report.quizDetails.values) {
      if (attempts.isNotEmpty) scores.add(attempts.reduce((a, b) => a > b ? a : b));
    }
    if (scores.isEmpty) return [const FlSpot(0, 0), const FlSpot(1, 0)];
    if (scores.length == 1) return [FlSpot(0, 0), FlSpot(1, scores.first)];
    return List.generate(scores.length, (i) => FlSpot(i.toDouble(), scores[i]));
  }

  double _radarValueForIndex(int index) {
    switch (index) {
      case 0:
        return widget.report.attendancePercentage;
      case 1:
        return widget.report.averageTaskGrade;
      case 2:
        return widget.report.averageQuizScore;
      case 3:
        return widget.report.progressPercentage;
      case 4:
        return widget.report.marksAverage;
      default:
        return 0;
    }
  }

  Color _gradeColor(double v) {
    if (v >= 85) return _emeraldSoft;
    if (v >= 70) return _primarySoft;
    if (v >= 50) return _orangeSoft;
    return _roseSoft;
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final finalGrade = report.finalGrade;
    final scoreColor = _gradeColor(finalGrade);
    final gradeLabel = finalGrade >= 85
        ? 'Excellent'
        : finalGrade >= 70
        ? 'Good'
        : finalGrade >= 50
        ? 'Fair'
        : 'Need Help';

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.92,
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                // ── Drag handle ──────────────────────────────────────────────
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 4),
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                // ── Header row ───────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              report.subject.name ?? AppHelper.translate('unknown'),
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _textMain, letterSpacing: -0.2),
                            ),
                            const SizedBox(height: 2),
                            Text(AppHelper.translate('individual_analytics'), style: TextStyle(fontSize: 11, color: _textSub)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: scoreColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: scoreColor.withOpacity(0.35)),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${finalGrade.toStringAsFixed(0)}%',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: scoreColor),
                            ),
                            Text(
                              gradeLabel,
                              style: TextStyle(fontSize: 9, color: scoreColor.withOpacity(0.8), fontWeight: FontWeight.w600, letterSpacing: 0.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(Remix.close_line, color: _textSub, size: 20),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: _borderColor),

                // ── Scrollable body ──────────────────────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Score legend ─────────────────────────────────────
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _legendDot('≥85%', _emeraldSoft),
                              _legendDot('70–85%', _primarySoft),
                              _legendDot('50–70%', _orangeSoft),
                              _legendDot('<50%', _roseSoft),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // ── Radar chart (Tanpa Daily Attendance) ─────────────
                        Text(
                          AppHelper.translate('performance_vs_class_avg'),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 0.5),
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
                                  gridBorderData: BorderSide(color: _borderColor, width: 1),
                                  titlePositionPercentageOffset: 0.15,
                                  radarTouchData: RadarTouchData(
                                    touchCallback: (FlTouchEvent event, RadarTouchResponse? response) {
                                      if (!event.isInterestedForInteractions || response == null || response.touchedSpot == null) {
                                        setState(() => _touchedRadarIndex = -1);
                                        return;
                                      }
                                      setState(() => _touchedRadarIndex = response.touchedSpot!.touchedDataSetIndex);
                                    },
                                  ),
                                  getTitle: (index, angle) {
                                    final isTouched = index == _touchedRadarIndex;
                                    final labels = [
                                      AppHelper.translate('s_att'),
                                      AppHelper.translate('task'),
                                      AppHelper.translate('quiz'),
                                      AppHelper.translate('act'),
                                      AppHelper.translate('marks'),
                                    ];
                                    final label = index < labels.length ? labels[index] : '';
                                    return RadarChartTitle(
                                      text: isTouched ? '$label\n${_radarValueForIndex(index).toStringAsFixed(0)}%' : label,
                                      positionPercentageOffset: 0.05,
                                    );
                                  },
                                  titleTextStyle: TextStyle(
                                    color: _touchedRadarIndex == -1 ? _textSub : _textMain,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  dataSets: [
                                    // Class averages baseline (grey)
                                    RadarDataSet(
                                      fillColor: _textSub.withOpacity(0.05),
                                      borderColor: _textSub.withOpacity(0.3),
                                      entryRadius: 0,
                                      borderWidth: 1,
                                      dataEntries: [
                                        RadarEntry(value: _avgAttendance),
                                        RadarEntry(value: _avgTask),
                                        RadarEntry(value: _avgQuiz),
                                        RadarEntry(value: _avgProgress),
                                        RadarEntry(value: _avgMarks),
                                      ],
                                    ),
                                    // This subject (blue)
                                    RadarDataSet(
                                      fillColor: _primarySoft.withOpacity(0.2),
                                      borderColor: _primarySoft,
                                      entryRadius: 2,
                                      borderWidth: 1.5,
                                      dataEntries: [
                                        RadarEntry(value: report.attendancePercentage),
                                        RadarEntry(value: report.averageTaskGrade),
                                        RadarEntry(value: report.averageQuizScore),
                                        RadarEntry(value: report.progressPercentage),
                                        RadarEntry(value: report.marksAverage),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // Tooltip on touch
                            if (_touchedRadarIndex != -1)
                              IgnorePointer(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _cardBg.withOpacity(0.9),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: _borderColor),
                                  ),
                                  child: Text(
                                    '${_radarValueForIndex(_touchedRadarIndex).toStringAsFixed(1)}%',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: _primarySoft),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        // Radar legend
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _legendDot(AppHelper.translate('this_subject'), _primarySoft),
                            const SizedBox(width: 16),
                            _legendDot(AppHelper.translate('all_subjects_avg'), _textSub.withOpacity(0.5)),
                          ],
                        ),
                        const SizedBox(height: 32),

                        // ── Trend chart ──────────────────────────────────────
                        Text(
                          AppHelper.translate('performance_trend'),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          height: 140,
                          padding: const EdgeInsets.only(top: 10, right: 10, left: 10),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _borderColor),
                          ),
                          child: LineChart(
                            LineChartData(
                              lineTouchData: LineTouchData(
                                enabled: true,
                                touchTooltipData: LineTouchTooltipData(
                                  getTooltipColor: (_) => _cardBg,
                                  getTooltipItems: (spots) => spots
                                      .map(
                                        (s) => LineTooltipItem(
                                          '${s.y.toStringAsFixed(1)}%',
                                          const TextStyle(color: _primarySoft, fontWeight: FontWeight.bold, fontSize: 10),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                              gridData: FlGridData(show: false),
                              titlesData: FlTitlesData(show: false),
                              borderData: FlBorderData(show: false),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: _getTrendSpots(),
                                  isCurved: true,
                                  color: scoreColor,
                                  barWidth: 2,
                                  isStrokeCapRound: true,
                                  dotData: FlDotData(show: false),
                                  belowBarData: BarAreaData(
                                    show: true,
                                    color: scoreColor.withOpacity(0.1),
                                  ),
                                ),
                              ],
                              minY: 0,
                              maxY: 100,
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),

                        // ── Task accordion ───────────────────────────────────
                        _buildTaskAccordion(
                          AppHelper.translate('tasks_count', args: [report.taskDetails.length.toString()]),
                          report.taskDetails,
                        ),

                        // ── Quiz accordion ───────────────────────────────────
                        _buildQuizAccordion(
                          AppHelper.translate('quizzes_count', args: [report.quizDetails.length.toString()]),
                          report.quizDetails,
                        ),

                        // ── Teacher Marks accordion ──────────────────────────
                        _buildMarksAccordion(
                          AppHelper.translate('teacher_marks_count', args: [report.marksDetails.length.toString()]),
                          report.marksDetails,
                        ),

                        // ── Attendance accordion ─────────────────────────────
                        _buildAttendanceAccordion(
                          AppHelper.translate('class_attendance_count', args: [report.attendanceLogs.length.toString()]),
                          report.attendanceLogs,
                          Remix.calendar_check_line,
                          _primarySoft,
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
    );
  }

  // ── Shared helpers ─────────────────────────────────────────────────────────
  Widget _legendDot(String label, Color color) {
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
          style: TextStyle(fontSize: 9, color: _textSub, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _miniChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(4)),
      child: Text(
        label,
        style: TextStyle(fontSize: 8, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }

  // ── Task accordion ─────────────────────────────────────────────────────────
  Widget _buildTaskAccordion(String title, Map<String, Map<String, dynamic>> data) {
    const color = _purpleSoft;
    final theme = Theme.of(context);

    final graded = data.values.where((v) => v['status'] == 'graded').length;
    final submitted = data.values.where((v) => v['status'] == 'submitted').length;
    final notSubmitted = data.values.where((v) => v['status'] == 'not_submitted').length;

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
                      if (graded > 0) _miniChip('$graded ${AppHelper.translate("graded")}', _emeraldSoft),
                      if (submitted > 0) _miniChip('$submitted ${AppHelper.translate("pending_grade")}', _orangeSoft),
                      if (notSubmitted > 0) _miniChip('$notSubmitted ${AppHelper.translate("not_submitted")}', _roseSoft),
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
                final info = entry.value;
                final status = info['status'] as String? ?? 'not_submitted';
                final score = info['score'] as num?;

                Color scoreColor;
                IconData statusIcon;
                String statusLabel;
                String scoreText;

                switch (status) {
                  case 'graded':
                    final s = score!.toDouble();
                    final passed = s >= 60;
                    scoreColor = passed ? _emeraldSoft : _roseSoft;
                    statusIcon = passed ? Remix.checkbox_circle_fill : Remix.close_circle_fill;
                    statusLabel = passed ? 'PASS' : 'FAIL';
                    scoreText = '${s.toStringAsFixed(0)}%';
                    break;
                  case 'submitted':
                    scoreColor = _orangeSoft;
                    statusIcon = Remix.time_fill;
                    statusLabel = AppHelper.translate('pending').toUpperCase();
                    scoreText = AppHelper.translate('not_graded_yet');
                    break;
                  default:
                    scoreColor = theme.colorScheme.onSurface.withOpacity(0.35);
                    statusIcon = Remix.close_circle_line;
                    statusLabel = AppHelper.translate('not_submitted').toUpperCase();
                    scoreText = '—';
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

  // ── Quiz accordion ─────────────────────────────────────────────────────────
  Widget _buildQuizAccordion(String title, Map<String, List<double>> data) {
    const color = _orangeSoft;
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
                final passed = !notAttempted && best >= 60;
                final scoreColor = notAttempted
                    ? theme.colorScheme.onSurface.withOpacity(0.4)
                    : passed
                    ? _emeraldSoft
                    : _roseSoft;
                final statusLabel = notAttempted
                    ? 'N/A'
                    : passed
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
                                : passed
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
                                  notAttempted ? '—' : '${best.toStringAsFixed(0)}%',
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
                      // Attempt breakdown (if multiple tries)
                      if (!notAttempted && list.length > 1) ...[
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.only(left: 22),
                          child: Wrap(
                            spacing: 6,
                            children: list.asMap().entries.map((e) {
                              final attempt = e.value;
                              final attColor = attempt >= 60 ? _emeraldSoft : _roseSoft;
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: attColor.withOpacity(0.10), borderRadius: BorderRadius.circular(4)),
                                child: Text(
                                  '#${e.key + 1}: ${attempt.toStringAsFixed(0)}%',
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

  // ── Teacher Marks accordion ────────────────────────────────────────────────
  Widget _buildMarksAccordion(String title, Map<String, String> data) {
    const color = _roseSoft; // Rose accent untuk Marks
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
                          ? _emeraldSoft
                          : percent >= 70
                          ? _primarySoft
                          : percent >= 50
                          ? _orangeSoft
                          : _roseSoft)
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

  double _parseMarksToPercent(String value) {
    if (value == '-' || !value.contains('/')) return -1;
    final parts = value.split('/');
    if (parts.length != 2) return -1;
    final score = double.tryParse(parts[0].trim()) ?? 0;
    final max = double.tryParse(parts[1].trim()) ?? 100;
    if (max <= 0) return -1;
    return (score / max) * 100;
  }

  // ── Attendance accordion ───────────────────────────────────────────────────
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
                final style = _attendanceStyle(entry.value);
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
                          entry.value,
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

  ({Color color, IconData icon}) _attendanceStyle(String status) {
    final s = status.toLowerCase();
    if (s.contains('present')) return (color: _emeraldSoft, icon: Remix.checkbox_circle_fill);
    if (s.contains('late')) return (color: _orangeSoft, icon: Remix.time_fill);
    if (s.contains('sick') || s.contains('sakit')) return (color: _purpleSoft, icon: Remix.heart_pulse_fill);
    if (s.contains('permission') || s.contains('izin')) return (color: _cyanSoft, icon: Remix.mail_fill);
    if (s.contains('absent') || s.contains('alpha')) return (color: _roseSoft, icon: Remix.close_circle_fill);
    return (color: _primarySoft, icon: Remix.question_fill);
  }
}

// =============================================================================
// STUDY-PROGRAM FILTER SHEET (unchanged from original)
// =============================================================================
class _ProgramFilterSheet extends StatefulWidget {
  final String subjectId;
  final StudentReportViewController controller;

  const _ProgramFilterSheet({required this.subjectId, required this.controller});

  @override
  State<_ProgramFilterSheet> createState() => _ProgramFilterSheetState();
}

class _ProgramFilterSheetState extends State<_ProgramFilterSheet> {
  List<StudyProgram> _filtered = [];
  final _search = TextEditingController();

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    _filtered = widget.controller.subjectStudyPrograms[widget.subjectId] ?? [];
  }

  void _filter(String q) {
    setState(() {
      final all = widget.controller.subjectStudyPrograms[widget.subjectId] ?? [];
      _filtered = q.isEmpty ? all : all.where((p) => (p.name ?? '').toLowerCase().contains(q.toLowerCase())).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 4),
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('filter_topics'),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textMain),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppHelper.translate('grades_calculated_by_selected_topics'),
                        style: TextStyle(color: _textSub, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                Obx(() {
                  final all = widget.controller.subjectStudyPrograms[widget.subjectId] ?? [];
                  final sel = widget.controller.selectedProgramIds[widget.subjectId] ?? {};
                  return TextButton(
                    onPressed: () {
                      final ids = all.map((p) => p.id!).toSet();
                      widget.controller.selectedProgramIds[widget.subjectId] = sel.length == all.length ? {} : ids;
                      widget.controller.toggleStudyProgram(widget.subjectId, '');
                    },
                    child: Text(
                      sel.length == all.length ? AppHelper.translate('clear_all') : AppHelper.translate('select_all'),
                      style: const TextStyle(color: Color(0xFF7BAAF7), fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  );
                }),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(EvaIcons.close, size: 18, color: _textSub),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: TextField(
              controller: _search,
              onChanged: _filter,
              decoration: InputDecoration(
                hintText: AppHelper.translate('search_topics'),
                prefixIcon: const Icon(EvaIcons.searchOutline, size: 18),
                isDense: true,
                filled: true,
                fillColor: _scaffoldBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Flexible(
            child: _filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      AppHelper.translate('no_programs_available'),
                      style: TextStyle(color: _textSub),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    physics: const BouncingScrollPhysics(),
                    itemCount: _filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      return Obx(() {
                        final program = _filtered[i];
                        final sel = widget.controller.selectedProgramIds[widget.subjectId] ?? {};
                        final isSelected = sel.contains(program.id);
                        return InkWell(
                          onTap: () => widget.controller.toggleStudyProgram(widget.subjectId, program.id!),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFF7BAAF7).withOpacity(0.05) : _scaffoldBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? const Color(0xFF7BAAF7).withOpacity(0.3) : _borderColor,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: isSelected ? const Color(0xFF7BAAF7).withOpacity(0.1) : _cardBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    EvaIcons.layersOutline,
                                    size: 18,
                                    color: isSelected ? const Color(0xFF7BAAF7) : _textSub,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    program.name ?? AppHelper.translate('unknown'),
                                    style: TextStyle(
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                      fontSize: 13,
                                      color: isSelected ? _textMain : _textSub,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isSelected ? const Color(0xFF7BAAF7) : Colors.transparent,
                                    border: Border.all(
                                      color: isSelected ? const Color(0xFF7BAAF7) : _textSub.withOpacity(0.3),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: isSelected ? const Icon(EvaIcons.checkmark, size: 13, color: Colors.white) : null,
                                ),
                              ],
                            ),
                          ),
                        );
                      });
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Sticky header delegate ─────────────────────────────────────────────────
class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double minHeight;
  final double maxHeight;

  const _StickyHeaderDelegate({
    required this.child,
    required this.minHeight,
    required this.maxHeight,
  });

  @override
  double get minExtent => minHeight;
  @override
  double get maxExtent => maxHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox.expand(child: child);

  @override
  bool shouldRebuild(_StickyHeaderDelegate old) => maxHeight != old.maxHeight || minHeight != old.minHeight || child != old.child;
}
