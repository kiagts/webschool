import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_view_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

class ExamResultStatisticScreen extends StatefulWidget {
  final UserModel student;
  final ExamResultModel result;

  const ExamResultStatisticScreen({
    super.key,
    required this.result,
    required this.student,
  });

  @override
  State<ExamResultStatisticScreen> createState() => _ExamResultStatisticScreenState();
}

class _ExamResultStatisticScreenState extends State<ExamResultStatisticScreen> {
  final ValueNotifier<bool> _bodyLoading = ValueNotifier<bool>(true);
  final ValueNotifier<String> _selectedFilter = ValueNotifier<String>('all');
  final ValueNotifier<int?> _focusedQuestionNumber = ValueNotifier<int?>(null);

  List<QuestionModel> questions = [];
  ExamResultModel? examResult;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  Color get _scaffoldBg => AppTheme.subtleBg(context);
  Color get _cardBg => AppTheme.cardBg(context);
  Color get _borderColor => AppTheme.borderColor(context);
  Color get _textMain => AppTheme.textMain(context);
  Color get _textSub => AppTheme.textSub(context);

  Color get _indigo => AppTheme.primary(context);
  Color get _emerald => AppTheme.successColor;
  Color get _rose => AppTheme.dangerColor;
  Color get _amber => AppTheme.warningColor;
  Color get _slate => AppTheme.neutralColor;

  Future<void> calculateResult() async {
    if (examResult == null) return;

    double maxTotalMark = 0;
    double totalMark = 0;
    ExamPassingStatus passingStatus;

    for (final answer in examResult!.answers) {
      maxTotalMark += answer.maxMark;
      totalMark += answer.mark;
    }

    final double tmpMarkPercentage = (totalMark == 0 || maxTotalMark == 0) ? 0 : (totalMark / maxTotalMark) * 100;

    if (tmpMarkPercentage >= widget.result.passingGrade) {
      passingStatus = ExamPassingStatus.passed;
    } else {
      passingStatus = ExamPassingStatus.failed;
    }

    examResult!.totalMark = totalMark;
    examResult!.maxMark = maxTotalMark;
    examResult!.markPercentage = tmpMarkPercentage;
    examResult!.passingStatus = passingStatus;
  }

  Future<void> getQuestion() async {
    _bodyLoading.value = true;
    final List questionIds = examResult?.questions ?? [];
    final List<QuestionModel> listQuestion = await FirebaseService.getItemsByListId<QuestionModel>(
      collectionRef: dbRefs.questionRef,
      listIds: questionIds,
      fromFirestore: QuestionModel.fromFirestore,
    );

    final mapById = {for (final q in listQuestion) q.id: q};
    final ordered = <QuestionModel>[];
    for (final id in questionIds) {
      final q = mapById[id.toString()];
      if (q != null) ordered.add(q);
    }

    questions = ordered.isNotEmpty ? ordered : listQuestion;
    if (mounted) {
      _bodyLoading.value = false;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      examResult = widget.result;
      getQuestion();
    });
  }

  @override
  void dispose() {
    _bodyLoading.dispose();
    _selectedFilter.dispose();
    _focusedQuestionNumber.dispose();
    super.dispose();
  }

  ExamResultAnswerModel? _getAnswerForQuestion(QuestionModel q) {
    for (final element in (examResult?.answers ?? [])) {
      if (element.questionId == q.id) return element;
    }
    return null;
  }

  String _classifyAnswerStatus(QuestionModel q, ExamResultAnswerModel? ans) {
    if (ans == null) return 'skipped';

    bool hasAnswer = false;
    if (q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) {
      hasAnswer = (ans.mcqAnswer ?? []).isNotEmpty;
    } else if (q.questionType == QuestionType.crossWord) {
      hasAnswer = (ans.crosswordAnswer ?? []).isNotEmpty;
    } else {
      hasAnswer = ans.subjectiveAnswer.trim().isNotEmpty || (ans.answerFile ?? '').isNotEmpty;
    }

    if (!hasAnswer) return 'skipped';

    final double maxMark = ans.maxMark > 0 ? ans.maxMark : (q.mark ?? 0.0);
    if (maxMark > 0 && ans.mark >= maxMark) return 'correct';
    if (ans.mark > 0) return 'partial';
    return 'wrong';
  }

  @override
  Widget build(BuildContext context) {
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('exam_statistics').toTitleCase(),
              style: TextStyle(
                color: _textMain,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
            Text(
              widget.student.name ?? AppHelper.translate('unknown_student'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _textSub,
                fontSize: 11,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _borderColor),
        ),
      ),
      body: ValueListenableBuilder<bool>(
        valueListenable: _bodyLoading,
        builder: (context, loading, _) {
          if (loading) {
            return const Center(child: LoadingAnimationWidget());
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                child: ValueListenableBuilder<String>(
                  valueListenable: _selectedFilter,
                  builder: (context, selectedFilter, _) {
                    return ValueListenableBuilder<int?>(
                      valueListenable: _focusedQuestionNumber,
                      builder: (context, focusedNum, _) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildAnalyticsSummaryCard(selectedFilter, focusedNum),
                            const SizedBox(height: 16),
                            _buildFilterBar(selectedFilter, focusedNum),
                            const SizedBox(height: 14),
                            ..._buildFilteredQuestionCards(selectedFilter, focusedNum),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── 1. MOBILE-FRIENDLY, CATCHY & MINIMALIST ANALYTICS CARD ────────────────
  Widget _buildAnalyticsSummaryCard(String selectedFilter, int? focusedNum) {
    if (examResult == null) return const SizedBox.shrink();

    int correctCount = 0;
    int partialCount = 0;
    int wrongCount = 0;
    int skippedCount = 0;

    for (final q in questions) {
      final ans = _getAnswerForQuestion(q);
      final st = _classifyAnswerStatus(q, ans);
      if (st == 'skipped') {
        skippedCount++;
      } else if (st == 'correct') {
        correctCount++;
      } else if (st == 'partial') {
        partialCount++;
      } else {
        wrongCount++;
      }
    }

    final score = examResult?.markPercentage ?? 0.0;
    final isPassed = examResult?.passingStatus == ExamPassingStatus.passed;
    final totalQ = math.max(1, questions.length);
    final suspiciousCount = examResult?.suspiciousAttempts ?? 0;

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Student Info + Status Pill
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: _indigo.withOpacity(0.1),
                backgroundImage: widget.student.image != null ? NetworkImage(widget.student.image!) : null,
                child: widget.student.image == null
                    ? Text(
                        AppHelper.getInitials(widget.student.name),
                        style: TextStyle(
                          color: _indigo,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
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
                      widget.student.name ?? AppHelper.translate('unknown_student'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${AppHelper.dateFormat(timestamp: examResult?.startAt, format: 'dd MMM yyyy, HH:mm')}  •  ${AppHelper.formatCountDown(examResult?.timeSpentSeconds ?? 0)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: _textSub),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(examResult!),
            ],
          ),

          const SizedBox(height: 16),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 16),

          // Middle Row: Radial Score Donut + Segmented Accuracy Bar & Metadata
          Row(
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: CustomPaint(
                  painter: _ExamResultBreakdownDonutPainter(
                    correctFrac: correctCount / totalQ,
                    partialFrac: partialCount / totalQ,
                    wrongFrac: wrongCount / totalQ,
                    skippedFrac: skippedCount / totalQ,
                    emerald: _emerald,
                    amber: _amber,
                    rose: _rose,
                    slate: _slate.withOpacity(0.35),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${score.toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isPassed ? _emerald : _rose,
                          ),
                        ),
                        Text(
                          AppHelper.translate('score'),
                          style: TextStyle(
                            fontSize: 9,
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
                        Flexible(
                          child: Text(
                            '${AppHelper.translate('total_points')}: ${(examResult?.totalMark ?? 0).toStringAsFixed(1)} / ${(examResult?.maxMark ?? 0).toStringAsFixed(1)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _textMain,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${AppHelper.translate('passing_grade_short')} ${examResult?.passingGrade ?? 0}%',
                          style: TextStyle(
                            fontSize: 11,
                            color: _textSub,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Multi-segment Proportional Bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 6,
                        child: Row(
                          children: [
                            if (correctCount > 0)
                              Expanded(
                                flex: correctCount,
                                child: Container(color: _emerald),
                              ),
                            if (partialCount > 0)
                              Expanded(
                                flex: partialCount,
                                child: Container(color: _amber),
                              ),
                            if (wrongCount > 0)
                              Expanded(
                                flex: wrongCount,
                                child: Container(color: _rose),
                              ),
                            if (skippedCount > 0 || questions.isEmpty)
                              Expanded(
                                flex: math.max(1, skippedCount),
                                child: Container(color: _slate.withOpacity(0.35)),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppHelper.translate('cheating_indication', args: ['$suspiciousCount']),
                      style: TextStyle(
                        fontSize: 11,
                        color: suspiciousCount > 0 ? _amber : _textSub,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 4-Column Equal-Width Metric Strip
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildEqualMetricCol(
                    AppHelper.translate('correct'),
                    '$correctCount',
                    _emerald,
                    'correct',
                    selectedFilter,
                  ),
                ),
                Container(width: 1, height: 26, color: _borderColor),
                Expanded(
                  child: _buildEqualMetricCol(
                    AppHelper.translate('partial'),
                    '$partialCount',
                    _amber,
                    'partial',
                    selectedFilter,
                  ),
                ),
                Container(width: 1, height: 26, color: _borderColor),
                Expanded(
                  child: _buildEqualMetricCol(
                    AppHelper.translate('wrong'),
                    '$wrongCount',
                    _rose,
                    'wrong',
                    selectedFilter,
                  ),
                ),
                Container(width: 1, height: 26, color: _borderColor),
                Expanded(
                  child: _buildEqualMetricCol(
                    AppHelper.translate('empty_skipped'),
                    '$skippedCount',
                    _slate,
                    'skipped',
                    selectedFilter,
                  ),
                ),
              ],
            ),
          ),

          // Interactive Question Navigator Strip
          if (questions.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppHelper.translate('question_accuracy_map'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _textSub,
                  ),
                ),
                if (focusedNum != null)
                  InkWell(
                    onTap: () => _focusedQuestionNumber.value = null,
                    child: Text(
                      AppHelper.translate('show_all'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _indigo,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(questions.length, (i) {
                final q = questions[i];
                final num = i + 1;
                final ans = _getAnswerForQuestion(q);
                final st = _classifyAnswerStatus(q, ans);
                final isFocused = focusedNum == num;

                Color chipColor = _slate;
                if (st == 'correct') chipColor = _emerald;
                if (st == 'partial') chipColor = _amber;
                if (st == 'wrong') chipColor = _rose;

                return InkWell(
                  borderRadius: BorderRadius.circular(7),
                  onTap: () {
                    _focusedQuestionNumber.value = isFocused ? null : num;
                  },
                  child: Container(
                    width: 30,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isFocused ? chipColor : chipColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: isFocused ? chipColor : chipColor.withOpacity(0.35),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$num',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isFocused ? Colors.white : chipColor,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEqualMetricCol(
    String label,
    String value,
    Color color,
    String filterKey,
    String selectedFilter,
  ) {
    final isSelected = selectedFilter == filterKey;
    return InkWell(
      onTap: () {
        _focusedQuestionNumber.value = null;
        _selectedFilter.value = isSelected ? 'all' : filterKey;
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              color: isSelected ? _textMain : _textSub,
            ),
          ),
        ],
      ),
    );
  }

  // ── 2. FILTER PILLS ───────────────────────────────────────────────────────
  Widget _buildFilterBar(String selectedFilter, int? focusedNum) {
    final filters = [
      {'key': 'all', 'label': '${AppHelper.translate('all')} (${questions.length})'},
      {'key': 'correct', 'label': AppHelper.translate('correct')},
      {'key': 'partial', 'label': AppHelper.translate('partial')},
      {'key': 'wrong', 'label': AppHelper.translate('wrong')},
      {'key': 'skipped', 'label': AppHelper.translate('empty_skipped')},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: filters.map((f) {
          final key = f['key']!;
          final selected = selectedFilter == key && focusedNum == null;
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
              selectedColor: _indigo,
              backgroundColor: _cardBg,
              side: BorderSide(color: selected ? _indigo : _borderColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              visualDensity: VisualDensity.compact,
              onSelected: (_) {
                _focusedQuestionNumber.value = null;
                _selectedFilter.value = key;
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  List<Widget> _buildFilteredQuestionCards(String selectedFilter, int? focusedNum) {
    final widgets = <Widget>[];
    for (int i = 0; i < questions.length; i++) {
      final num = i + 1;
      if (focusedNum != null && focusedNum != num) {
        continue;
      }
      final q = questions[i];
      final ans = _getAnswerForQuestion(q);
      final st = _classifyAnswerStatus(q, ans);
      if (focusedNum == null && selectedFilter != 'all' && selectedFilter != st) {
        continue;
      }
      widgets.add(_buildQuestionCard(q, num, ans, st));
    }

    if (widgets.isEmpty) {
      return [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: Center(
            child: Text(
              AppHelper.translate('no_questions_in_filter'),
              style: TextStyle(fontSize: 12, color: _textSub),
            ),
          ),
        ),
      ];
    }
    return widgets;
  }

  Widget _buildStatusBadge(ExamResultModel result) {
    late final AppStatusTone tone;
    late final String text;
    if (result.status == ExamResultStatus.submitted || result.status == ExamResultStatus.auto_submitted) {
      if (result.isValidated) {
        if (result.passingStatus == ExamPassingStatus.passed) {
          tone = AppStatusTone.success;
          text = AppHelper.translate('passed');
        } else {
          tone = AppStatusTone.danger;
          text = AppHelper.translate('failed');
        }
      } else {
        tone = AppStatusTone.warning;
        text = AppHelper.translate('validation');
      }
    } else {
      tone = AppStatusTone.info;
      text = AppHelper.translate('in_progress');
    }

    final badge = AppTheme.softBadge(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: badge.bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: badge.border),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: badge.text,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ── 3. MINIMALIST QUESTION CARD ───────────────────────────────────────────
  Widget _buildQuestionCard(
    QuestionModel q,
    int number,
    ExamResultAnswerModel? answer,
    String status,
  ) {
    final double earned = answer?.mark ?? 0;
    final double max = (answer != null && answer.maxMark > 0) ? answer.maxMark : (q.mark ?? 0);

    Color statusColor = _slate;
    String statusBadgeText = AppHelper.translate('empty_skipped');
    if (status == 'correct') {
      statusColor = _emerald;
      statusBadgeText = AppHelper.translate('correct');
    } else if (status == 'partial') {
      statusColor = _amber;
      statusBadgeText = AppHelper.translate('partial');
    } else if (status == 'wrong') {
      statusColor = _rose;
      statusBadgeText = AppHelper.translate('wrong');
    }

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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            child: Row(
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
                    '#$number',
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
                        AppHelper.translate('question'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _textSub,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  statusBadgeText,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${earned.toStringAsFixed(1)}/${max.toStringAsFixed(1)}',
                  style: TextStyle(
                    color: _textMain,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: _borderColor),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ViewQuestionContent(question: q),
                const SizedBox(height: 14),
                Divider(color: _borderColor, height: 1),
                const SizedBox(height: 14),
                if (q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) getMcqOptions(question: q, answer: answer),
                if (q.questionType == QuestionType.crossWord) getCrosswordAnswer(question: q, answer: answer),
                if (q.questionType == QuestionType.subjective) getSubjectivePossibleAnswer(question: q, answer: answer),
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
                      builders: {'latex': LatexElementBuilder()},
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

  Widget getMcqOptions({
    required QuestionModel question,
    ExamResultAnswerModel? answer,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: (question.mcqOptions ?? []).map((o) {
        final bool isStudentSelected = (answer?.mcqAnswer ?? []).contains(o.id);
        final bool isCorrectOption = (question.mcqAnswers ?? []).contains(o.id);

        Color borderColor = _borderColor;
        Color bgColor = _scaffoldBg;
        IconData icon = Remix.checkbox_blank_circle_line;
        Color iconColor = _textSub;

        if (isStudentSelected) {
          if (isCorrectOption) {
            borderColor = _emerald.withOpacity(0.5);
            bgColor = _emerald.withOpacity(0.05);
            icon = Remix.checkbox_circle_fill;
            iconColor = _emerald;
          } else {
            borderColor = _rose.withOpacity(0.5);
            bgColor = _rose.withOpacity(0.05);
            icon = Remix.close_circle_fill;
            iconColor = _rose;
          }
        } else if (isCorrectOption) {
          borderColor = _emerald.withOpacity(0.45);
          bgColor = Colors.transparent;
          icon = Remix.check_line;
          iconColor = _emerald;
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Row(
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
                      fontWeight: isStudentSelected || isCorrectOption ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                  builders: {'latex': LatexElementBuilder()},
                  extensionSet: md.ExtensionSet(
                    [LatexBlockSyntax()],
                    [LatexInlineSyntax()],
                  ),
                ),
              ),
              if (isCorrectOption && !isStudentSelected)
                Padding(
                  padding: const EdgeInsets.only(left: 8.0, top: 2.0),
                  child: Text(
                    AppHelper.translate('correct_answer'),
                    style: TextStyle(
                      fontSize: 10,
                      color: _emerald,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget getCrosswordAnswer({
    required QuestionModel question,
    ExamResultAnswerModel? answer,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildAnswerLabel(AppHelper.translate('correct_answers')),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: (question.crosswordAnswers ?? []).map((e) => _buildChip(e, _emerald)).toList(),
        ),
        const SizedBox(height: 12),
        _buildAnswerLabel(AppHelper.translate('student_answer')),
        const SizedBox(height: 6),
        if ((answer?.crosswordAnswer ?? []).isEmpty)
          Text(
            AppHelper.translate('no_answer_provided'),
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: _textSub,
              fontSize: 12,
            ),
          ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: (answer?.crosswordAnswer ?? []).map((e) {
            final bool isCorrect = (question.crosswordAnswers ?? []).contains(e);
            return _buildChip(
              e,
              isCorrect ? _emerald : _rose,
              strikethrough: !isCorrect,
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget getSubjectivePossibleAnswer({
    required QuestionModel question,
    ExamResultAnswerModel? answer,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((question.subjectivePossibleAnswers ?? []).isNotEmpty) ...[
          _buildAnswerLabel(AppHelper.translate('possible_key_points')),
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
              style: TextStyle(color: _textMain, height: 1.5, fontSize: 12.5),
            ),
          ),
          const SizedBox(height: 12),
        ],
        _buildAnswerLabel(AppHelper.translate('student_answer')),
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
            (answer?.subjectiveAnswer.isEmpty ?? true) ? AppHelper.translate('no_text_answer_provided') : answer!.subjectiveAnswer,
            style: TextStyle(height: 1.5, fontSize: 12.5, color: _textMain),
          ),
        ),
        if ((answer?.answerFile ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: InkWell(
              onTap: () => AppRoutes.pushGlobalScreen(
                child: PhotoViewWidget(imageUrl: answer?.answerFile ?? ''),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.attachment_2, color: _indigo, size: 15),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate('view_attachment'),
                      style: TextStyle(
                        color: _indigo,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAnswerLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w600,
        color: _textSub,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildChip(String text, Color color, {bool strikethrough = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
          decoration: strikethrough ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }
}

class _ExamResultBreakdownDonutPainter extends CustomPainter {
  final double correctFrac;
  final double partialFrac;
  final double wrongFrac;
  final double skippedFrac;
  final Color emerald;
  final Color amber;
  final Color rose;
  final Color slate;

  _ExamResultBreakdownDonutPainter({
    required this.correctFrac,
    required this.partialFrac,
    required this.wrongFrac,
    required this.skippedFrac,
    required this.emerald,
    required this.amber,
    required this.rose,
    required this.slate,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 5;
    const strokeW = 7.5;

    final trackPaint = Paint()
      ..color = slate.withOpacity(0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    canvas.drawCircle(center, radius, trackPaint);

    double startAngle = -math.pi / 2;
    final segments = [
      MapEntry(correctFrac, emerald),
      MapEntry(partialFrac, amber),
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
  bool shouldRepaint(covariant _ExamResultBreakdownDonutPainter oldDelegate) => true;
}
