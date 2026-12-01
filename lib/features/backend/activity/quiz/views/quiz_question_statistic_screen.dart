import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/quiz_management_controller.dart';

enum QuestionStatFilter {
  all,
  mostCorrect,
  mostWrong,
  mostSkipped,
}

class QuizQuestionStatisticScreen extends StatefulWidget {
  final QuizManagementController controller;

  const QuizQuestionStatisticScreen({
    super.key,
    required this.controller,
  });

  @override
  State<QuizQuestionStatisticScreen> createState() => _QuizQuestionStatisticScreenState();
}

class _QuizQuestionStatisticScreenState extends State<QuizQuestionStatisticScreen> {
  QuestionStatFilter _selectedFilter = QuestionStatFilter.all;
  bool _onlyLatestAttempt = false;
  String _searchQuery = '';

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => _isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
  Color get _cardBg => _isDark ? const Color(0xFF1E293B) : Colors.white;
  Color get _borderColor => _isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
  Color get _textMain => _isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
  Color get _textSub => _isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  Color get _indigo => const Color(0xFF6366F1);
  Color get _emerald => const Color(0xFF10B981);
  Color get _rose => const Color(0xFFF43F5E);
  Color get _amber => const Color(0xFFF59E0B);
  Color get _slate => const Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.ensureQuestionsLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: _cardBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Remix.arrow_left_line, color: _textMain, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        titleSpacing: 0,
        title: Text(
          AppHelper.translate('question_item_analysis'),
          style: TextStyle(
            color: _textMain,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _onlyLatestAttempt = !_onlyLatestAttempt),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _onlyLatestAttempt ? _indigo.withOpacity(0.1) : _scaffoldBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _onlyLatestAttempt ? _indigo.withOpacity(0.35) : _borderColor,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _onlyLatestAttempt ? Remix.filter_3_fill : Remix.filter_3_line,
                      size: 13,
                      color: _onlyLatestAttempt ? _indigo : _textSub,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _onlyLatestAttempt ? AppHelper.translate('latest_attempt_only') : AppHelper.translate('all_attempts'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _onlyLatestAttempt ? _indigo : _textSub,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _borderColor),
        ),
      ),
      body: Obx(() {
        if (widget.controller.firstLoading.value || widget.controller.isLoadingQuestions.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        final allStats = widget.controller.computeQuestionStatistics(
          latestAttemptPerStudentOnly: _onlyLatestAttempt,
        );

        if (allStats.isEmpty) {
          return _buildEmptyState();
        }

        final filteredStats = _getFilteredAndSortedStats(allStats);

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _buildAnalyticsHeroCard(allStats, isDesktop),
                      const SizedBox(height: 12),
                      _buildTopHighlightsRow(allStats, isDesktop),
                      const SizedBox(height: 16),
                      _buildFilterAndSearchBar(allStats.length),
                      const SizedBox(height: 14),
                      ...List.generate(
                        filteredStats.length,
                        (idx) => _buildQuestionStatCard(
                          filteredStats[idx],
                          displayOrder: idx + 1,
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  List<QuizQuestionStatItem> _getFilteredAndSortedStats(
    List<QuizQuestionStatItem> allStats,
  ) {
    var list = allStats.where((item) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      final extractedText = QuizManagementController.extractQuestionPlainText(
        item.question,
        number: item.number,
      ).toLowerCase();
      final optionsText = (item.question.mcqOptions ?? []).map((o) => (o.text ?? '').toLowerCase()).join(' ');
      return extractedText.contains(q) || optionsText.contains(q);
    }).toList();

    switch (_selectedFilter) {
      case QuestionStatFilter.all:
        list.sort((a, b) => a.number.compareTo(b.number));
        break;
      case QuestionStatFilter.mostCorrect:
        list.sort((a, b) {
          final cmp = b.correctCount.compareTo(a.correctCount);
          return cmp != 0 ? cmp : b.correctRate.compareTo(a.correctRate);
        });
        break;
      case QuestionStatFilter.mostWrong:
        list.sort((a, b) {
          final bWrong = b.wrongCount + b.partialCount;
          final aWrong = a.wrongCount + a.partialCount;
          final cmp = bWrong.compareTo(aWrong);
          return cmp != 0 ? cmp : b.wrongRate.compareTo(a.wrongRate);
        });
        break;
      case QuestionStatFilter.mostSkipped:
        list.sort((a, b) {
          final cmp = b.skippedCount.compareTo(a.skippedCount);
          return cmp != 0 ? cmp : b.skippedRate.compareTo(a.skippedRate);
        });
        break;
    }
    return list;
  }

  // ── 1. CATCHY & USER-FRIENDLY ANALYTICS CARD (SUPPORTS RANDOMIZED POOL) ──
  Widget _buildAnalyticsHeroCard(
    List<QuizQuestionStatItem> stats,
    bool isDesktop,
  ) {
    int totalCorrect = 0;
    int totalWrong = 0;
    int totalSkipped = 0;

    int easyCount = 0;
    int mediumCount = 0;
    int hardCount = 0;

    for (final s in stats) {
      totalCorrect += s.correctCount;
      totalWrong += (s.wrongCount + s.partialCount);
      totalSkipped += s.skippedCount;

      if (s.difficultyLabel == 'Mudah') {
        easyCount++;
      } else if (s.difficultyLabel == 'Sedang') {
        mediumCount++;
      } else if (s.difficultyLabel == 'Sulit') {
        hardCount++;
      }
    }

    final grandTotal = math.max(1, totalCorrect + totalWrong + totalSkipped);
    final overallAccuracy = (totalCorrect / grandTotal) * 100.0;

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
          Row(
            children: [
              Icon(Remix.donut_chart_line, size: 16, color: _indigo),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppHelper.translate('question_bank_accuracy_and_difficulty_summary'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                  ),
                ),
              ),
              Text(
                '${stats.length} ${AppHelper.translate('items')}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _indigo,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (isDesktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 5,
                  child: _buildDonutAndAnswerBreakdown(
                    overallAccuracy: overallAccuracy,
                    totalCorrect: totalCorrect,
                    totalWrong: totalWrong,
                    totalSkipped: totalSkipped,
                  ),
                ),
                Container(
                  width: 1,
                  height: 84,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  color: _borderColor,
                ),
                Expanded(
                  flex: 5,
                  child: _buildDifficultyDistributionGraph(
                    totalQuestions: stats.length,
                    easyCount: easyCount,
                    mediumCount: mediumCount,
                    hardCount: hardCount,
                  ),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDonutAndAnswerBreakdown(
                  overallAccuracy: overallAccuracy,
                  totalCorrect: totalCorrect,
                  totalWrong: totalWrong,
                  totalSkipped: totalSkipped,
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: _borderColor),
                const SizedBox(height: 12),
                _buildDifficultyDistributionGraph(
                  totalQuestions: stats.length,
                  easyCount: easyCount,
                  mediumCount: mediumCount,
                  hardCount: hardCount,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildDonutAndAnswerBreakdown({
    required double overallAccuracy,
    required int totalCorrect,
    required int totalWrong,
    required int totalSkipped,
  }) {
    final total = math.max(1, totalCorrect + totalWrong + totalSkipped);
    return Row(
      children: [
        SizedBox(
          width: 72,
          height: 72,
          child: CustomPaint(
            painter: _QuestionDonutPainter(
              correctFrac: totalCorrect / total,
              wrongFrac: totalWrong / total,
              skippedFrac: totalSkipped / total,
              emerald: _emerald,
              rose: _rose,
              slate: _slate.withOpacity(0.35),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${overallAccuracy.toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _textMain,
                    ),
                  ),
                  Text(
                    AppHelper.translate('accuracy'),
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
              Text(
                AppHelper.translate('student_response_distribution'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _textSub,
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 6,
                  child: Row(
                    children: [
                      if (totalCorrect > 0)
                        Expanded(
                          flex: totalCorrect,
                          child: Container(color: _emerald),
                        ),
                      if (totalWrong > 0)
                        Expanded(
                          flex: totalWrong,
                          child: Container(color: _rose),
                        ),
                      if (totalSkipped > 0 || total == 0)
                        Expanded(
                          flex: math.max(1, totalSkipped),
                          child: Container(color: _slate.withOpacity(0.4)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  _buildMiniStatLine(AppHelper.translate('correct'), '$totalCorrect', _emerald),
                  _buildMiniStatLine(AppHelper.translate('wrong'), '$totalWrong', _rose),
                  _buildMiniStatLine(AppHelper.translate('skipped'), '$totalSkipped', _slate),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDifficultyDistributionGraph({
    required int totalQuestions,
    required int easyCount,
    required int mediumCount,
    required int hardCount,
  }) {
    final safeMax = math.max(1, totalQuestions);
    final items = [
      {
        'label': AppHelper.translate('easy_gte_75'),
        'count': easyCount,
        'color': _emerald,
      },
      {
        'label': AppHelper.translate('medium_45_74'),
        'count': mediumCount,
        'color': _amber,
      },
      {
        'label': AppHelper.translate('hard_lt_45'),
        'count': hardCount,
        'color': _rose,
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('question_difficulty_composition'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textSub,
          ),
        ),
        const SizedBox(height: 8),
        ...items.map((item) {
          final cnt = item['count'] as int;
          final color = item['color'] as Color;
          final ratio = (cnt / safeMax).clamp(0.0, 1.0);
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  child: Text(
                    item['label'] as String,
                    style: TextStyle(fontSize: 10.5, color: _textSub),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 5.5,
                      backgroundColor: _borderColor.withOpacity(0.5),
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 44,
                  child: Text(
                    '$cnt ${AppHelper.translate('questions_unit')}',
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

  Widget _buildMiniStatLine(String label, String val, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$label: ',
          style: TextStyle(fontSize: 11, color: _textSub),
        ),
        Text(
          val,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textMain,
          ),
        ),
      ],
    );
  }

  // ── 2. THREE HIGHLIGHT CARDS (SHOWING QUESTION PREVIEW, NOT FIXED Q1) ─────
  Widget _buildTopHighlightsRow(
    List<QuizQuestionStatItem> stats,
    bool isDesktop,
  ) {
    final byCorrect = [...stats]..sort((a, b) => b.correctCount.compareTo(a.correctCount));
    final byWrong = [...stats]..sort((a, b) => (b.wrongCount + b.partialCount).compareTo(a.wrongCount + a.partialCount));
    final bySkipped = [...stats]..sort((a, b) => b.skippedCount.compareTo(a.skippedCount));

    final topCorrect = byCorrect.first;
    final topWrong = byWrong.first;
    final topSkipped = bySkipped.first;

    final cards = [
      _buildHighlightCard(
        title: AppHelper.translate('most_answered_correctly'),
        questionPreview: topCorrect.previewSnippet,
        metricText: '${topCorrect.correctCount}/${topCorrect.totalAttempts} ${AppHelper.translate('correct').toLowerCase()} (${topCorrect.correctRate.toStringAsFixed(0)}%)',
        icon: Remix.checkbox_circle_line,
        color: _emerald,
        isSelected: _selectedFilter == QuestionStatFilter.mostCorrect,
        onTap: () => setState(() {
          _selectedFilter = _selectedFilter == QuestionStatFilter.mostCorrect ? QuestionStatFilter.all : QuestionStatFilter.mostCorrect;
        }),
      ),
      _buildHighlightCard(
        title: AppHelper.translate('most_answered_wrongly'),
        questionPreview: topWrong.previewSnippet,
        metricText: '${topWrong.wrongCount + topWrong.partialCount}/${topWrong.totalAttempts} ${AppHelper.translate('wrong').toLowerCase()} (${topWrong.wrongRate.toStringAsFixed(0)}%)',
        icon: Remix.close_circle_line,
        color: _rose,
        isSelected: _selectedFilter == QuestionStatFilter.mostWrong,
        onTap: () => setState(() {
          _selectedFilter = _selectedFilter == QuestionStatFilter.mostWrong ? QuestionStatFilter.all : QuestionStatFilter.mostWrong;
        }),
      ),
      _buildHighlightCard(
        title: AppHelper.translate('most_skipped_or_blank'),
        questionPreview: topSkipped.previewSnippet,
        metricText: '${topSkipped.skippedCount}/${topSkipped.totalAttempts} ${AppHelper.translate('skipped').toLowerCase()} (${topSkipped.skippedRate.toStringAsFixed(0)}%)',
        icon: Remix.skip_forward_line,
        color: _amber,
        isSelected: _selectedFilter == QuestionStatFilter.mostSkipped,
        onTap: () => setState(() {
          _selectedFilter = _selectedFilter == QuestionStatFilter.mostSkipped ? QuestionStatFilter.all : QuestionStatFilter.mostSkipped;
        }),
      ),
    ];

    if (isDesktop) {
      return Row(
        children: [
          Expanded(child: cards[0]),
          const SizedBox(width: 10),
          Expanded(child: cards[1]),
          const SizedBox(width: 10),
          Expanded(child: cards[2]),
        ],
      );
    }

    return Column(
      children: [
        cards[0],
        const SizedBox(height: 8),
        cards[1],
        const SizedBox(height: 8),
        cards[2],
      ],
    );
  }

  Widget _buildHighlightCard({
    required String title,
    required String questionPreview,
    required String metricText,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : _borderColor,
            width: isSelected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _textMain,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        metricText,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    questionPreview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: _textSub),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 3. FILTER CHIPS & SEARCH BAR ──────────────────────────────────────────
  Widget _buildFilterAndSearchBar(int totalQuestions) {
    final filters = [
      {'val': QuestionStatFilter.all, 'label': '${AppHelper.translate('all_questions')} ($totalQuestions)'},
      {'val': QuestionStatFilter.mostCorrect, 'label': AppHelper.translate('most_correct')},
      {'val': QuestionStatFilter.mostWrong, 'label': AppHelper.translate('most_wrong')},
      {'val': QuestionStatFilter.mostSkipped, 'label': AppHelper.translate('most_skipped')},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 38,
          child: TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            style: TextStyle(fontSize: 12, color: _textMain),
            decoration: InputDecoration(
              hintText: AppHelper.translate('search_question_or_option_hint'),
              hintStyle: TextStyle(fontSize: 12, color: _textSub),
              prefixIcon: Icon(Remix.search_line, size: 15, color: _textSub),
              filled: true,
              fillColor: _cardBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: _borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: _borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: _indigo),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: filters.map((f) {
              final val = f['val'] as QuestionStatFilter;
              final selected = _selectedFilter == val;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                    f['label'] as String,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? Colors.white : _textSub,
                    ),
                  ),
                  selected: selected,
                  selectedColor: _indigo,
                  backgroundColor: _cardBg,
                  side: BorderSide(color: selected ? _indigo : _borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _selectedFilter = val),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ── 4. MINIMALIST QUESTION BREAKDOWN CARD (NO FIXED Q1 ASSUMPTION) ────────
  Widget _buildQuestionStatCard(
    QuizQuestionStatItem stat, {
    required int displayOrder,
  }) {
    final q = stat.question;
    final total = math.max(1, stat.totalAttempts);
    final cRatio = (stat.correctCount / total).clamp(0.0, 1.0);
    final wRatio = ((stat.wrongCount + stat.partialCount) / total).clamp(0.0, 1.0);
    final sRatio = (stat.skippedCount / total).clamp(0.0, 1.0);

    Color diffColor = _emerald;
    if (stat.difficultyLabel == 'Sedang') diffColor = _amber;
    if (stat.difficultyLabel == 'Sulit') diffColor = _rose;

    final qTypeLabel =
        q.questionType
            .toString()
            .split('.')
            .last
            .replaceAllMapped(
              RegExp(r'([A-Z])'),
              (match) => ' ${match.group(0)}',
            )
            .trim()
            .capitalizeFirst ??
        AppHelper.translate('question');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Clean Minimalist Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Text(
                        '#$displayOrder',
                        style: TextStyle(
                          color: _textMain,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$qTypeLabel  •  ${stat.maxMark.toStringAsFixed(0)} ${AppHelper.translate('points')}  •  ${AppHelper.translate('appeared')} ${stat.totalAttempts}x',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _textSub,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      stat.difficultyLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: diffColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 5,
                    child: Row(
                      children: [
                        if (cRatio > 0)
                          Expanded(
                            flex: math.max(1, (cRatio * 1000).round()),
                            child: Container(color: _emerald),
                          ),
                        if (wRatio > 0)
                          Expanded(
                            flex: math.max(1, (wRatio * 1000).round()),
                            child: Container(color: _rose),
                          ),
                        if (sRatio > 0)
                          Expanded(
                            flex: math.max(1, (sRatio * 1000).round()),
                            child: Container(color: _slate.withOpacity(0.35)),
                          ),
                        if (stat.totalAttempts == 0) Expanded(child: Container(color: _borderColor)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    _buildSimpleStatText(
                      '${AppHelper.translate('correct')} ${stat.correctCount} (${stat.correctRate.toStringAsFixed(0)}%)',
                      _emerald,
                    ),
                    _buildSimpleStatText(
                      '${AppHelper.translate('wrong')} ${stat.wrongCount + stat.partialCount} (${stat.wrongRate.toStringAsFixed(0)}%)',
                      _rose,
                    ),
                    _buildSimpleStatText(
                      '${AppHelper.translate('skipped')} ${stat.skippedCount} (${stat.skippedRate.toStringAsFixed(0)}%)',
                      _textSub,
                    ),
                  ],
                ),
              ],
            ),
          ),

          Divider(height: 1, color: _borderColor),

          // Question Content & Options
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ViewQuestionContent(question: q),
                const SizedBox(height: 14),
                Divider(color: _borderColor, height: 1),
                const SizedBox(height: 14),
                if (q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) _buildMcqOptionsWithStats(stat),
                if (q.questionType == QuestionType.crossWord) _buildCrosswordAnswerInfo(q),
                if (q.questionType == QuestionType.subjective) _buildSubjectiveAnswerInfo(q),
                if (q.explanation != null && q.explanation!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Divider(color: _borderColor, height: 1),
                  const SizedBox(height: 12),
                  Text(
                    AppHelper.translate('explanation').toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: _textSub,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: MarkdownBody(
                      data: q.explanation!,
                      styleSheet: MarkdownStyleSheet(
                        p: TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          color: _textMain,
                        ),
                      ),
                      builders: {
                        'latex': LatexElementBuilder(),
                      },
                      extensionSet: md.ExtensionSet(
                        [LatexBlockSyntax()],
                        [LatexInlineSyntax()],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleStatText(String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: _textSub,
          ),
        ),
      ],
    );
  }

  Widget _buildMcqOptionsWithStats(QuizQuestionStatItem stat) {
    final question = stat.question;
    final total = math.max(1, stat.totalAttempts);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: (question.mcqOptions ?? []).map((o) {
        final bool isCorrectOption = (question.mcqAnswers ?? []).contains(o.id);
        final int pickCount = stat.optionSelectionCounts[o.id] ?? 0;
        final double pickPct = (pickCount / total) * 100.0;

        final Color borderColor = isCorrectOption ? _emerald.withOpacity(0.5) : _borderColor;
        final Color bgColor = isCorrectOption ? _emerald.withOpacity(0.04) : _scaffoldBg;
        final IconData icon = isCorrectOption ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line;
        final Color iconColor = isCorrectOption ? _emerald : _textSub;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2.0),
                    child: Icon(icon, size: 16, color: iconColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MarkdownBody(
                      data: o.text ?? '',
                      styleSheet: MarkdownStyleSheet(
                        p: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: _textMain,
                          fontWeight: isCorrectOption ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                      builders: {
                        'latex': LatexElementBuilder(),
                      },
                      extensionSet: md.ExtensionSet(
                        [LatexBlockSyntax()],
                        [LatexInlineSyntax()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$pickCount (${pickPct.toStringAsFixed(0)}%)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isCorrectOption ? _emerald : _textSub,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (pickPct / 100.0).clamp(0.0, 1.0),
                  minHeight: 3.5,
                  backgroundColor: _borderColor.withOpacity(0.6),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isCorrectOption ? _emerald : _indigo.withOpacity(0.75),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCrosswordAnswerInfo(QuestionModel question) {
    if ((question.crosswordAnswers ?? []).isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('correct_answers').toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: _textSub,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: (question.crosswordAnswers ?? []).map((e) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _emerald.withOpacity(0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _emerald.withOpacity(0.25)),
              ),
              child: Text(
                e,
                style: TextStyle(
                  color: _emerald,
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSubjectiveAnswerInfo(QuestionModel question) {
    if ((question.subjectivePossibleAnswers ?? []).isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('possible_key_points').toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: _textSub,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _scaffoldBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: Text(
            (question.subjectivePossibleAnswers ?? []).join('\n• '),
            style: TextStyle(
              color: _textMain,
              height: 1.5,
              fontSize: 12.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Remix.questionnaire_line, size: 42, color: _textSub),
            const SizedBox(height: 10),
            Text(
              AppHelper.translate('no_question_item_data_yet'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textMain,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('quiz_question_statistics_will_appear_desc'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: _textSub),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuestionDonutPainter extends CustomPainter {
  final double correctFrac;
  final double wrongFrac;
  final double skippedFrac;
  final Color emerald;
  final Color rose;
  final Color slate;

  _QuestionDonutPainter({
    required this.correctFrac,
    required this.wrongFrac,
    required this.skippedFrac,
    required this.emerald,
    required this.rose,
    required this.slate,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 5;
    const strokeW = 7.5;

    final bgPaint = Paint()
      ..color = slate.withOpacity(0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    canvas.drawCircle(center, radius, bgPaint);

    double startAngle = -math.pi / 2;
    final segments = [
      MapEntry(correctFrac, emerald),
      MapEntry(wrongFrac, rose),
      MapEntry(skippedFrac, slate),
    ];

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
  bool shouldRepaint(covariant _QuestionDonutPainter oldDelegate) {
    return oldDelegate.correctFrac != correctFrac || oldDelegate.wrongFrac != wrongFrac || oldDelegate.skippedFrac != skippedFrac;
  }
}
