import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/quiz_management_controller.dart';
import 'quiz_question_statistic_screen.dart';
import 'quiz_result_statistic_screen.dart';
import 'quiz_result_validation_screen.dart';

class QuizManagementScreen extends StatefulWidget {
  final String activityId;
  final String classroomId;
  final String programId;

  const QuizManagementScreen({
    super.key,
    required this.activityId,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<QuizManagementScreen> createState() => _QuizManagementScreenState();
}

class _QuizManagementScreenState extends State<QuizManagementScreen> {
  late QuizManagementController controller;
  final TextEditingController _searchController = TextEditingController();

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => _isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
  Color get _cardBg => _isDark ? const Color(0xFF1E293B) : Colors.white;
  Color get _borderColor => _isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
  Color get _textMain => _isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
  Color get _textSub => _isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  Color get _primarySoft => const Color(0xFF6366F1); // Indigo
  Color get _emeraldSoft => const Color(0xFF10B981); // Emerald
  Color get _roseSoft => const Color(0xFFF43F5E); // Rose
  Color get _orangeSoft => const Color(0xFFF59E0B); // Amber
  Color get _blueSoft => const Color(0xFF3B82F6); // Blue

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      QuizManagementController(
        activityId: widget.activityId,
        classroomId: widget.classroomId,
        programId: widget.programId,
      ),
      tag: widget.activityId,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildMinimalAppBar(isDesktop),
      body: Stack(
        children: [
          Obx(() {
            if (controller.firstLoading.value) {
              return const Center(child: LoadingAnimationWidget());
            }

            final filteredStudents = controller.filteredStudents;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCatchyMinimalistAnalyticsCard(isDesktop),
                            const SizedBox(height: 14),
                            _buildFilterAndSearchToolbar(isDesktop),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      sliver: filteredStudents.isEmpty
                          ? SliverToBoxAdapter(
                              child: _buildEmptyStudentState(),
                            )
                          : SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final student = filteredStudents[index];
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: _buildMinimalStudentCard(
                                      student,
                                      index + 1,
                                    ),
                                  );
                                },
                                childCount: filteredStudents.length,
                              ),
                            ),
                    ),
                    const SliverPadding(padding: EdgeInsets.only(bottom: 40)),
                  ],
                ),
              ),
            );
          }),

          // Loading Overlay for Excel / Vector PDF Export
          Obx(() {
            final busy = controller.isExporting.value || controller.isExportingPdf.value;
            if (!busy) return const SizedBox.shrink();
            return Container(
              color: Colors.black.withOpacity(0.4),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 20,
                  ),
                  constraints: const BoxConstraints(maxWidth: 300),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(_primarySoft),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        controller.isExportingPdf.value ? AppHelper.translate('exporting_pdf') : AppHelper.translate('exporting_excel'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _textMain,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        controller.exportStatusMessage.value.isNotEmpty ? controller.exportStatusMessage.value : AppHelper.translate('please_wait_a_moment'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11.5, color: _textSub),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── 1. MINIMALIST APP BAR ─────────────────────────────────────────────────
  PreferredSizeWidget _buildMinimalAppBar(bool isDesktop) {
    return AppBar(
      backgroundColor: _cardBg,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: Icon(Remix.arrow_left_line, color: _textMain, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('quiz_management').toTitleCase(),
            style: TextStyle(
              color: _textMain,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
          Obx(
            () => Text(
              '${controller.listStudent.length} ${AppHelper.translate('students_unit')} • ${controller.listResults.length} ${AppHelper.translate('attempts_unit')}',
              style: TextStyle(
                color: _textSub,
                fontSize: 11,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: OutlinedButton.icon(
            onPressed: _openQuestionStatisticsScreen,
            icon: Icon(Remix.bar_chart_2_line, size: 15, color: _textMain),
            label: Text(
              isDesktop ? AppHelper.translate('question_statistics') : AppHelper.translate('question'),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: _textMain,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: _borderColor),
              backgroundColor: _scaffoldBg,
              padding: EdgeInsets.symmetric(horizontal: isDesktop ? 12 : 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(right: 12, top: 9, bottom: 9),
          child: OutlinedButton.icon(
            onPressed: _showExportOptionsBottomSheet,
            icon: Icon(Remix.download_2_line, size: 15, color: _primarySoft),
            label: Text(
              AppHelper.translate('export'),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: _primarySoft,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: _primarySoft.withOpacity(0.35)),
              backgroundColor: _primarySoft.withOpacity(0.05),
              padding: EdgeInsets.symmetric(horizontal: isDesktop ? 12 : 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: _borderColor),
      ),
    );
  }

  void _openQuestionStatisticsScreen() {
    AppRoutes.pushScreen(
      context: context,
      child: QuizQuestionStatisticScreen(controller: controller),
    );
  }

  // ── 2. CATCHY & USER-FRIENDLY MINIMALIST ANALYTICS CARD ───────────────────
  Widget _buildCatchyMinimalistAnalyticsCard(bool isDesktop) {
    final totalStudents = controller.listStudent.length;
    int submitted = 0;
    int passed = 0;
    int failed = 0;
    int needValidate = 0;
    int working = 0;
    int unattempted = 0;
    final scores = <double>[];

    for (final student in controller.listStudent) {
      final results = controller.getStudentResults(student.id);
      if (results.isEmpty) {
        unattempted++;
      } else {
        final latest = results.first;
        if (latest.status == QuizResultStatus.finish) {
          submitted++;
          scores.add(latest.markPercentage ?? 0.0);
          if (latest.isValidated ?? false) {
            if (latest.passingStatus == QuizResultPassingStatus.passed) {
              passed++;
            } else {
              failed++;
            }
          } else {
            needValidate++;
          }
        } else {
          working++;
        }
      }
    }

    final avgScore = scores.isNotEmpty ? scores.reduce((a, b) => a + b) / scores.length : 0.0;
    final completionRate = totalStudents > 0 ? (submitted / totalStudents) * 100.0 : 0.0;
    final qStats = controller.computeQuestionStatistics();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isDesktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 6,
                  child: _buildDonutAndMetricStrip(
                    totalStudents: totalStudents,
                    passed: passed,
                    failed: failed,
                    needValidate: needValidate,
                    working: working,
                    unattempted: unattempted,
                    avgScore: avgScore,
                    completionRate: completionRate,
                  ),
                ),
                Container(
                  width: 1,
                  height: 86,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  color: _borderColor,
                ),
                Expanded(
                  flex: 4,
                  child: _buildScoreDistributionHistogram(scores),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDonutAndMetricStrip(
                  totalStudents: totalStudents,
                  passed: passed,
                  failed: failed,
                  needValidate: needValidate,
                  working: working,
                  unattempted: unattempted,
                  avgScore: avgScore,
                  completionRate: completionRate,
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: _borderColor),
                const SizedBox(height: 12),
                _buildScoreDistributionHistogram(scores),
              ],
            ),

          if (qStats.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: _borderColor),
            const SizedBox(height: 10),
            _buildSubtleQuestionInsightRow(qStats),
          ],
        ],
      ),
    );
  }

  Widget _buildDonutAndMetricStrip({
    required int totalStudents,
    required int passed,
    required int failed,
    required int needValidate,
    required int working,
    required int unattempted,
    required double avgScore,
    required double completionRate,
  }) {
    final safeTotal = math.max(1, totalStudents);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 68,
              height: 68,
              child: CustomPaint(
                painter: _QuizDonutChartPainter(
                  segments: [
                    MapEntry(passed / safeTotal, _emeraldSoft),
                    MapEntry(failed / safeTotal, _roseSoft),
                    MapEntry(needValidate / safeTotal, _orangeSoft),
                    MapEntry(working / safeTotal, _blueSoft),
                    MapEntry(unattempted / safeTotal, _borderColor),
                  ],
                  bgTrackColor: _borderColor.withOpacity(0.5),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${avgScore.toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _textMain,
                        ),
                      ),
                      Text(
                        AppHelper.translate('average'),
                        style: TextStyle(
                          fontSize: 8.5,
                          color: _textSub,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate('class_progress'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _textMain,
                        ),
                      ),
                      Text(
                        '${completionRate.toStringAsFixed(0)}% ${AppHelper.translate('finished')}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _primarySoft,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Multi-segment Class Status Bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 6,
                      child: Row(
                        children: [
                          if (passed > 0)
                            Expanded(
                              flex: passed,
                              child: Container(color: _emeraldSoft),
                            ),
                          if (needValidate > 0)
                            Expanded(
                              flex: needValidate,
                              child: Container(color: _orangeSoft),
                            ),
                          if (failed > 0)
                            Expanded(
                              flex: failed,
                              child: Container(color: _roseSoft),
                            ),
                          if (working > 0)
                            Expanded(
                              flex: working,
                              child: Container(color: _blueSoft),
                            ),
                          if (unattempted > 0 || totalStudents == 0)
                            Expanded(
                              flex: math.max(1, unattempted),
                              child: Container(color: _borderColor.withOpacity(0.7)),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      _buildLegendStatItem(AppHelper.translate('passed'), passed, _emeraldSoft, 'Passed'),
                      _buildLegendStatItem(AppHelper.translate('failed'), failed, _roseSoft, 'Failed'),
                      if (needValidate > 0)
                        _buildLegendStatItem(
                          AppHelper.translate('need_validation'),
                          needValidate,
                          _orangeSoft,
                          'Validate',
                        ),
                      _buildLegendStatItem(AppHelper.translate('working'), working, _blueSoft, 'Working'),
                      _buildLegendStatItem(
                        AppHelper.translate('not_started_yet'),
                        unattempted,
                        _textSub,
                        'Unattempted',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLegendStatItem(
    String label,
    int count,
    Color color,
    String filterKey,
  ) {
    final isSelected = controller.selectedFilter.value == filterKey;
    return InkWell(
      onTap: () {
        controller.setFilter(isSelected ? 'All' : filterKey);
      },
      borderRadius: BorderRadius.circular(6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            '$label ',
            style: TextStyle(
              fontSize: 11,
              color: isSelected ? _textMain : _textSub,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _textMain,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreDistributionHistogram(List<double> scores) {
    final buckets = [
      {'label': '86–100', 'count': scores.where((s) => s >= 86).length},
      {
        'label': '71–85',
        'count': scores.where((s) => s >= 71 && s < 86).length,
      },
      {
        'label': '56–70',
        'count': scores.where((s) => s >= 56 && s < 71).length,
      },
      {'label': '≤ 55', 'count': scores.where((s) => s < 56).length},
    ];

    final maxCount = math.max(
      1,
      buckets.map((b) => b['count'] as int).fold<int>(0, math.max),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('score_distribution'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textSub,
          ),
        ),
        const SizedBox(height: 6),
        ...buckets.map((b) {
          final cnt = b['count'] as int;
          final ratio = (cnt / maxCount).clamp(0.0, 1.0);
          return Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Text(
                    b['label'] as String,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: _textSub,
                    ),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 5,
                      backgroundColor: _borderColor.withOpacity(0.5),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _primarySoft.withOpacity(0.75),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 22,
                  child: Text(
                    '$cnt',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSubtleQuestionInsightRow(List<QuizQuestionStatItem> qStats) {
    final easyCnt = qStats.where((q) => q.difficultyLabel == 'Mudah').length;
    final medCnt = qStats.where((q) => q.difficultyLabel == 'Sedang').length;
    final hardCnt = qStats.where((q) => q.difficultyLabel == 'Sulit').length;

    return InkWell(
      onTap: _openQuestionStatisticsScreen,
      borderRadius: BorderRadius.circular(6),
      child: Row(
        children: [
          Icon(Remix.bar_chart_grouped_line, size: 14, color: _primarySoft),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Analisis ${qStats.length} Butir Soal:  $easyCnt Mudah  •  $medCnt Sedang  •  $hardCnt Sulit',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: _textSub,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            AppHelper.translate('view_question_analysis'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _primarySoft,
            ),
          ),
          Icon(Remix.arrow_right_s_line, size: 14, color: _primarySoft),
        ],
      ),
    );
  }

  // ── 3. FILTER CHIPS, SEARCH & SORT TOOLBAR ────────────────────────────────
  Widget _buildFilterAndSearchToolbar(bool isDesktop) {
    final filterItems = [
      {'key': 'All', 'label': AppHelper.translate('all')},
      {'key': 'Submitted', 'label': AppHelper.translate('finished')},
      {'key': 'Passed', 'label': AppHelper.translate('passed')},
      {'key': 'Failed', 'label': AppHelper.translate('failed')},
      {'key': 'Validate', 'label': AppHelper.translate('need_validation')},
      {'key': 'Working', 'label': AppHelper.translate('working')},
      {'key': 'Unattempted', 'label': AppHelper.translate('not_started')},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 36,
                child: TextField(
                  controller: _searchController,
                  onChanged: controller.setSearchQuery,
                  style: TextStyle(fontSize: 12, color: _textMain),
                  decoration: InputDecoration(
                    hintText: AppHelper.translate('search_student_name_hint'),
                    hintStyle: TextStyle(fontSize: 12, color: _textSub),
                    prefixIcon: Icon(Remix.search_line, size: 15, color: _textSub),
                    suffixIcon: Obx(
                      () => controller.searchQuery.value.isNotEmpty
                          ? IconButton(
                              icon: Icon(
                                Remix.close_circle_fill,
                                size: 15,
                                color: _textSub,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                controller.setSearchQuery('');
                              },
                            )
                          : const SizedBox.shrink(),
                    ),
                    filled: true,
                    fillColor: _cardBg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _primarySoft),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _buildSortDropdown(),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Obx(
            () => Row(
              children: filterItems.map((f) {
                final key = f['key']!;
                final selected = controller.selectedFilter.value == key;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      f['label']!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected ? Colors.white : _textSub,
                      ),
                    ),
                    selected: selected,
                    selectedColor: _primarySoft,
                    backgroundColor: _cardBg,
                    side: BorderSide(
                      color: selected ? _primarySoft : _borderColor,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => controller.setFilter(key),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSortDropdown() {
    return Obx(
      () => Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonHideUnderline(
              child: DropdownButton<ResultSortBy>(
                value: controller.sortBy.value,
                dropdownColor: _cardBg,
                icon: const SizedBox.shrink(),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: _textMain,
                ),
                onChanged: (val) {
                  if (val != null) controller.toggleSort(val);
                },
                items: ResultSortBy.values.map((s) {
                  return DropdownMenuItem(
                    value: s,
                    child: Text(resultSortByToString(s) ?? ''),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(width: 4),
            InkWell(
              onTap: () => controller.toggleSort(controller.sortBy.value),
              child: Icon(
                controller.sortAscending.value ? Remix.sort_asc : Remix.sort_desc,
                size: 15,
                color: _textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 4. MINIMALIST STUDENT CARD WITH WORK PROGRESS INDICATOR ───────────────
  Widget _buildMinimalStudentCard(UserModel student, int orderNumber) {
    final studentResults = controller.getStudentResults(student.id);
    final latestResult = studentResults.isNotEmpty ? studentResults.first : null;

    String statusText = AppHelper.translate('not_started');
    Color statusColor = _textSub.withOpacity(0.5);

    if (latestResult != null) {
      if (latestResult.status == QuizResultStatus.finish) {
        if (latestResult.isValidated ?? false) {
          if (latestResult.passingStatus == QuizResultPassingStatus.passed) {
            statusText = AppHelper.translate('passed');
            statusColor = _emeraldSoft;
          } else {
            statusText = AppHelper.translate('failed');
            statusColor = _roseSoft;
          }
        } else {
          statusText = AppHelper.translate('need_validation');
          statusColor = _orangeSoft;
        }
      } else {
        statusText = AppHelper.translate('working');
        statusColor = _blueSoft;
      }
    }

    final totalQuestions = latestResult?.questions?.length ?? controller.listQuestions.length;
    final answeredCount = latestResult?.answers?.length ?? 0;
    final progressRatio = totalQuestions > 0 ? (answeredCount / totalQuestions).clamp(0.0, 1.0) : 0.0;
    final scorePct = latestResult?.markPercentage ?? 0.0;
    final suspiciousFlags = latestResult?.suspiciousAttempted ?? 0;

    final metaParts = <String>[];
    if (latestResult != null) {
      if (studentResults.length > 1) {
        metaParts.add('${studentResults.length}x attempt');
      }
      if (latestResult.timeSpent != null) {
        metaParts.add('${(latestResult.timeSpent! / 60).toStringAsFixed(0)}m');
      }
      if (latestResult.startAt != null) {
        metaParts.add(
          AppHelper.dateFormat(
            timestamp: latestResult.startAt,
            format: 'dd MMM, HH:mm',
          ),
        );
      }
    } else {
      metaParts.add(AppHelper.translate('not_started'));
    }

    return InkWell(
      onTap: () {
        if (studentResults.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${student.name ?? AppHelper.translate("participants")} ${AppHelper.translate("has_not_started_quiz")}',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
          return;
        }
        _showStudentActionBottomSheet(student, studentResults);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Minimalist Number / Avatar
                CircleAvatar(
                  radius: 16,
                  backgroundColor: _scaffoldBg,
                  backgroundImage: (student.image != null && student.image!.isNotEmpty) ? NetworkImage(student.image!) : null,
                  child: (student.image == null || student.image!.isEmpty)
                      ? Text(
                          '$orderNumber',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _textSub,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),

                // Student Name & Compact Metadata Line
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              student.name ?? 'Siswa',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _textMain,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            statusText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: _textSub,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              metaParts.join('  •  '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: _textSub,
                              ),
                            ),
                          ),
                          if (suspiciousFlags > 0) ...[
                            const SizedBox(width: 6),
                            Text(
                              '• $suspiciousFlags flag',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: _orangeSoft,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                // Right Side: Clean Score & Subtle Menu Icon
                if (latestResult != null) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${scorePct.toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: _textMain,
                        ),
                      ),
                      Text(
                        '${(latestResult.totalMark ?? 0).toStringAsFixed(1)}/${(latestResult.maxMark ?? 0).toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 10,
                          color: _textSub,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Icon(Remix.more_2_line, size: 16, color: _textSub),
                ] else
                  Text(
                    '-',
                    style: TextStyle(fontSize: 12, color: _textSub),
                  ),
              ],
            ),

            // Sleek, Minimalist Work Progress Indicator Row
            if (latestResult != null || totalQuestions > 0) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: progressRatio,
                        minHeight: 4,
                        backgroundColor: _borderColor.withOpacity(0.55),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          latestResult == null ? _borderColor : statusColor.withOpacity(0.85),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '$answeredCount/${totalQuestions > 0 ? totalQuestions : answeredCount} ${AppHelper.translate('questions_unit')} (${(progressRatio * 100).toStringAsFixed(0)}%)',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: _textSub,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── 5. ACTION MENU BOTTOM SHEET ───────────────────────────────────────────
  void _showStudentActionBottomSheet(
    UserModel student,
    List<QuizResultModel> attempts,
  ) {
    int selectedAttemptIdx = 0;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final currentResult = attempts[selectedAttemptIdx];
            final attemptNum = attempts.length - selectedAttemptIdx;
            final score = currentResult.markPercentage ?? 0.0;

            return Container(
              constraints: const BoxConstraints(maxWidth: 480),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                border: Border.all(color: _borderColor),
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _borderColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: _scaffoldBg,
                          backgroundImage: (student.image != null && student.image!.isNotEmpty) ? NetworkImage(student.image!) : null,
                          child: (student.image == null || student.image!.isEmpty)
                              ? Text(
                                  AppHelper.getInitials(student.name ?? 'S'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _textMain,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                student.name ?? 'Siswa',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: _textMain,
                                ),
                              ),
                              Text(
                                'Attempt #$attemptNum • Skor ${score.toStringAsFixed(1)}% (${(currentResult.totalMark ?? 0).toStringAsFixed(1)}/${(currentResult.maxMark ?? 0).toStringAsFixed(1)})',
                                style: TextStyle(fontSize: 11.5, color: _textSub),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetCtx),
                          icon: Icon(
                            Remix.close_line,
                            size: 18,
                            color: _textSub,
                          ),
                        ),
                      ],
                    ),
                    if (attempts.length > 1) ...[
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(attempts.length, (i) {
                            final att = attempts[i];
                            final no = attempts.length - i;
                            final isSel = i == selectedAttemptIdx;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(
                                  'Attempt #$no (${(att.markPercentage ?? 0).toStringAsFixed(0)}%)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: isSel ? Colors.white : _textMain,
                                  ),
                                ),
                                selected: isSel,
                                selectedColor: _primarySoft,
                                backgroundColor: _scaffoldBg,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => setSheetState(() => selectedAttemptIdx = i),
                              ),
                            );
                          }),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Divider(height: 1, color: _borderColor),
                    const SizedBox(height: 10),
                    _buildBottomSheetActionTile(
                      icon: Remix.edit_box_line,
                      color: _primarySoft,
                      title: AppHelper.translate('validate_and_grade_answers'),
                      subtitle: AppHelper.translate('check_student_answers_and_grade_essay'),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _handleAction('validate', currentResult, student);
                      },
                    ),
                    _buildBottomSheetActionTile(
                      icon: Remix.pie_chart_box_line,
                      color: _emeraldSoft,
                      title: AppHelper.translate('student_answer_statistics'),
                      subtitle: AppHelper.translate('view_accuracy_details_per_question'),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _handleAction('statistic', currentResult, student);
                      },
                    ),
                    _buildBottomSheetActionTile(
                      icon: Remix.information_line,
                      color: _blueSoft,
                      title: AppHelper.translate('time_and_flag_details'),
                      subtitle: AppHelper.translate('working_time_summary_and_flag_count'),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _handleAction('details', currentResult, student);
                      },
                    ),
                    _buildBottomSheetActionTile(
                      icon: Remix.delete_bin_6_line,
                      color: _roseSoft,
                      title: AppHelper.translate('reset_attempt'),
                      subtitle: '${AppHelper.translate('delete_attempt_data')} #$attemptNum',
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _handleAction('reset', currentResult, student);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBottomSheetActionTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _scaffoldBg.withOpacity(0.5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11, color: _textSub),
                    ),
                  ],
                ),
              ),
              Icon(Remix.arrow_right_s_line, size: 16, color: _textSub),
            ],
          ),
        ),
      ),
    );
  }

  // ── 6. EXPORT OPTIONS BOTTOM SHEET (ROOT NAVIGATOR = TRUE) ────────────────
  void _showExportOptionsBottomSheet() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: _borderColor),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _borderColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppHelper.translate('export_quiz_report'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetCtx),
                      icon: Icon(Remix.close_line, size: 18, color: _textSub),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildBottomSheetActionTile(
                  icon: Remix.ri_file_pdf_2_line,
                  color: _roseSoft,
                  title: AppHelper.translate('export_pdf'),
                  subtitle: AppHelper.translate('quiz_pdf_export_subtitle'),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    controller.exportToPdf(context: context);
                  },
                ),
                _buildBottomSheetActionTile(
                  icon: Remix.file_excel_2_line,
                  color: _emeraldSoft,
                  title: AppHelper.translate('export_excel_xlsx'),
                  subtitle: AppHelper.translate('quiz_excel_export_subtitle'),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    controller.exportToExcel(context: context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── 7. HANDLERS & MODALS ──────────────────────────────────────────────────
  void _handleAction(
    String value,
    QuizResultModel result,
    UserModel student,
  ) async {
    switch (value) {
      case 'details':
        AppModal.show(
          context: context,
          builder: (context) => _buildDetailModal(result, student),
        );
        break;
      case 'statistic':
        await AppRoutes.pushScreen(
          context: context,
          child: QuizResultStatisticScreen(result: result, student: student),
        );
        break;
      case 'validate':
        await AppRoutes.pushScreen(
          context: context,
          child: QuizResultValidationScreen(result: result, student: student),
        );
        break;
      case 'reset':
        AppDialog.show(
          context: context,
          title: AppHelper.translate('reset').toTitleCase(),
          content: AppHelper.translate('are_you_sure_want_to_reset').toSentenceCase(),
          onConfirm: () => controller.resetResult(result: result),
        );
        break;
    }
  }

  Widget _buildDetailModal(QuizResultModel result, UserModel student) {
    final score = result.markPercentage ?? 0;
    final isPassed = result.passingStatus == QuizResultPassingStatus.passed;
    final color = isPassed ? _emeraldSoft : _roseSoft;

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 380),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  student.name ?? AppHelper.translate('attempt_details'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Remix.close_line, color: _textSub, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${score.toStringAsFixed(0)}%',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isPassed ? AppHelper.translate('passed') : AppHelper.translate('not_passed_yet'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 16),
          Divider(color: _borderColor),
          const SizedBox(height: 12),
          _buildInfoRow(
            AppHelper.translate('total_points'),
            '${(result.totalMark ?? 0).toStringAsFixed(1)} / ${(result.maxMark ?? 0).toStringAsFixed(1)}',
          ),
          _buildInfoRow(
            AppHelper.translate('duration_label'),
            AppHelper.formatCountDown(result.timeSpent ?? 0),
          ),
          _buildInfoRow(
            AppHelper.translate('start_time'),
            AppHelper.dateFormat(
              timestamp: result.startAt,
              format: 'dd MMM yyyy, HH:mm',
            ),
          ),
          if (result.finishAt != null)
            _buildInfoRow(
              AppHelper.translate('finish_time'),
              AppHelper.dateFormat(
                timestamp: result.finishAt,
                format: 'dd MMM yyyy, HH:mm',
              ),
            ),
          _buildInfoRow(
            AppHelper.translate('answered'),
            '${result.answers?.length ?? 0} / ${result.questions?.length ?? 0} ${AppHelper.translate('questions_unit')}',
          ),
          _buildInfoRow(
            'Flag',
            '${result.suspiciousAttempted ?? 0}',
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: _textSub, fontSize: 12)),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12,
              color: _textMain,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyStudentState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Remix.user_search_line, size: 38, color: _textSub),
            const SizedBox(height: 10),
            Text(
              AppHelper.translate('no_matching_students'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: _textMain,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('try_changing_filter_or_search_keyword'),
              style: TextStyle(fontSize: 11.5, color: _textSub),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuizDonutChartPainter extends CustomPainter {
  final List<MapEntry<double, Color>> segments;
  final Color bgTrackColor;

  _QuizDonutChartPainter({
    required this.segments,
    required this.bgTrackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 5;
    const strokeW = 7.5;

    final trackPaint = Paint()
      ..color = bgTrackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    canvas.drawCircle(center, radius, trackPaint);

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.key <= 0.001) continue;
      final sweep = seg.key.clamp(0.0, 1.0) * 2 * math.pi;
      final paint = Paint()
        ..color = seg.value
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _QuizDonutChartPainter oldDelegate) => true;
}
