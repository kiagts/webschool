import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_view_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

class ExamResultValidationScreen extends StatefulWidget {
  final UserModel student;
  final ExamResultModel result;
  const ExamResultValidationScreen({
    super.key,
    required this.result,
    required this.student,
  });

  @override
  State<ExamResultValidationScreen> createState() => _ExamResultValidationScreenState();
}

class _ExamResultValidationScreenState extends State<ExamResultValidationScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  final ValueNotifier<bool> _bodyLoading = ValueNotifier<bool>(true);
  final ValueNotifier<bool> _isSaving = ValueNotifier<bool>(false);
  final ValueNotifier<String> _selectedFilter = ValueNotifier<String>('all');
  final ValueNotifier<int> _scoreRevision = ValueNotifier<int>(0);

  List<QuestionModel> questions = [];
  ExamResultModel? examResult;

  Color get _scaffoldBg => AppTheme.subtleBg(context);
  Color get _cardBg => AppTheme.cardBg(context);
  Color get _borderColor => AppTheme.borderColor(context);
  Color get _textMain => AppTheme.textMain(context);
  Color get _textSub => AppTheme.textSub(context);

  Color get _indigo => AppTheme.primary(context);
  Color get _emerald => AppTheme.successColor;
  Color get _rose => AppTheme.dangerColor;
  Color get _amber => AppTheme.warningColor;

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
    _isSaving.dispose();
    _selectedFilter.dispose();
    _scoreRevision.dispose();
    super.dispose();
  }

  Future<void> _setQuestionScore(
    QuestionModel q,
    ExamResultAnswerModel? existingAnswer,
    double newMark,
  ) async {
    if (examResult == null) return;
    final maxMark = (existingAnswer != null && existingAnswer.maxMark > 0) ? existingAnswer.maxMark : (q.mark ?? 0.0);
    final clamped = newMark.clamp(0.0, maxMark);

    final idx = examResult!.answers.indexWhere((element) => element.questionId == q.id);
    if (idx != -1) {
      examResult!.answers[idx].mark = clamped;
      examResult!.answers[idx].maxMark = maxMark;
    } else {
      examResult!.answers.add(
        ExamResultAnswerModel(
          questionId: q.id ?? '',
          mark: clamped,
          maxMark: maxMark,
          mcqAnswer: [],
          crosswordAnswer: [],
          subjectiveAnswer: '',
          answerFile: '',
        ),
      );
    }

    await calculateResult();
    if (mounted) {
      _scoreRevision.value++;
    }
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
              AppHelper.translate('validate_result').toTitleCase(),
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
      bottomNavigationBar: ValueListenableBuilder<bool>(
        valueListenable: _bodyLoading,
        builder: (context, loading, _) {
          if (loading) return const SizedBox.shrink();
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: _cardBg,
              border: Border(top: BorderSide(color: _borderColor)),
            ),
            child: SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 968),
                  child: _buildSaveButton(context),
                ),
              ),
            ),
          );
        },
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
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                child: ValueListenableBuilder<int>(
                  valueListenable: _scoreRevision,
                  builder: (context, _, __) {
                    return ValueListenableBuilder<String>(
                      valueListenable: _selectedFilter,
                      builder: (context, selectedFilter, _) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeaderCard(context),
                            const SizedBox(height: 16),
                            _buildFilterRow(selectedFilter),
                            const SizedBox(height: 14),
                            ..._buildFilteredQuestions(selectedFilter),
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

  // ── 1. MOBILE-FRIENDLY LIVE SCORE & VALIDATION HEADER CARD ────────────────
  Widget _buildHeaderCard(BuildContext context) {
    final percentage = examResult?.markPercentage ?? 0.0;
    final total = examResult?.totalMark ?? 0.0;
    final max = examResult?.maxMark ?? 0.0;
    final kkm = examResult?.passingGrade ?? 0.0;
    final isPassed = percentage >= kkm;
    final statusColor = isPassed ? _emerald : _rose;

    final essayCount = questions.where((q) => q.questionType == QuestionType.subjective).length;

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
          // Top Row: Avatar + Student Name + Live Score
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
                      AppHelper.translate('reviewing_submission'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: _textSub),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${percentage.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                  Text(
                    '${total.toStringAsFixed(1)} / ${max.toStringAsFixed(1)} ${AppHelper.translate('points')}',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: _textSub,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Live Score Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (percentage / 100.0).clamp(0.0, 1.0),
              minHeight: 5.5,
              backgroundColor: _borderColor.withOpacity(0.6),
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),

          const SizedBox(height: 12),

          // 3-Column Equal-Width Summary Strip
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildSummaryCol(
                    AppHelper.translate('total_questions'),
                    AppHelper.translate('items_unit', args: ['${questions.length}']),
                    _textMain,
                  ),
                ),
                Container(width: 1, height: 24, color: _borderColor),
                Expanded(
                  child: _buildSummaryCol(
                    AppHelper.translate('essay_questions'),
                    AppHelper.translate('items_unit', args: ['$essayCount']),
                    essayCount > 0 ? _amber : _textSub,
                  ),
                ),
                Container(width: 1, height: 24, color: _borderColor),
                Expanded(
                  child: _buildSummaryCol(
                    AppHelper.translate('status_with_kkm', args: ['${kkm.toStringAsFixed(0)}']),
                    isPassed ? AppHelper.translate('passed') : AppHelper.translate('not_passed'),
                    statusColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCol(String label, String value, Color valueColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10, color: _textSub),
        ),
      ],
    );
  }

  // ── 2. FILTER PILLS ───────────────────────────────────────────────────────
  Widget _buildFilterRow(String selectedFilter) {
    final essayCount = questions.where((q) => q.questionType == QuestionType.subjective).length;
    final objCount = questions.length - essayCount;

    final filters = [
      {'key': 'all', 'label': '${AppHelper.translate('all')} (${questions.length})'},
      {
        'key': 'subjective',
        'label': AppHelper.translate('essay_short', args: ['$essayCount']),
      },
      {
        'key': 'objective',
        'label': AppHelper.translate('mcq_and_crossword', args: ['$objCount']),
      },
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: filters.map((f) {
          final key = f['key']!;
          final selected = selectedFilter == key;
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
              onSelected: (_) => _selectedFilter.value = key,
            ),
          );
        }).toList(),
      ),
    );
  }

  List<Widget> _buildFilteredQuestions(String selectedFilter) {
    final items = <Widget>[];
    for (int i = 0; i < questions.length; i++) {
      final q = questions[i];
      if (selectedFilter == 'subjective' && q.questionType != QuestionType.subjective) {
        continue;
      }
      if (selectedFilter == 'objective' && q.questionType == QuestionType.subjective) {
        continue;
      }
      items.add(_buildQuestionCard(q, i + 1));
    }
    return items;
  }

  // ── 3. MINIMALIST QUESTION CARD WITH 1-TAP QUICK SCORE CHIPS ──────────────
  Widget _buildQuestionCard(QuestionModel q, int number) {
    ExamResultAnswerModel? answer;
    for (final element in (examResult?.answers ?? [])) {
      if (element.questionId == q.id) {
        answer = element;
        break;
      }
    }

    final earned = answer?.mark ?? 0.0;
    final max = (answer != null && answer.maxMark > 0) ? answer.maxMark : (q.mark ?? 0.0);
    final isFull = max > 0 && earned >= max;
    final scoreColor = isFull ? _emerald : (earned > 0 ? _amber : _rose);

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
                Text(
                  '${earned.toStringAsFixed(1)} / ${max.toStringAsFixed(1)} ${AppHelper.translate('points')}',
                  style: TextStyle(
                    color: scoreColor,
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
                Divider(height: 1, color: _borderColor),
                const SizedBox(height: 14),
                if (q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) _buildMcqOptions(question: q, answer: answer),
                if (q.questionType == QuestionType.crossWord) _buildCrosswordAnswer(question: q, answer: answer),
                if (q.questionType == QuestionType.subjective) _buildSubjectiveAnswer(question: q, answer: answer),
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

  Widget _buildMcqOptions({
    required QuestionModel question,
    ExamResultAnswerModel? answer,
  }) {
    return Column(
      children: (question.mcqOptions ?? []).map((o) {
        final isSelected = (answer?.mcqAnswer ?? []).contains(o.id);
        final isCorrect = (question.mcqAnswers ?? []).contains(o.id);

        Color borderColor = _borderColor;
        Color bgColor = _scaffoldBg;
        IconData icon = Remix.checkbox_blank_circle_line;
        Color iconColor = _textSub;

        if (isSelected) {
          if (isCorrect) {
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
        } else if (isCorrect) {
          borderColor = _emerald.withOpacity(0.45);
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
                    p: TextStyle(fontSize: 12.5, color: _textMain),
                  ),
                  builders: {'latex': LatexElementBuilder()},
                  extensionSet: md.ExtensionSet(
                    [LatexBlockSyntax()],
                    [LatexInlineSyntax()],
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCrosswordAnswer({
    required QuestionModel question,
    ExamResultAnswerModel? answer,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(AppHelper.translate('correct_answers')),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: (question.crosswordAnswers ?? []).map((e) => _chip(e, _emerald)).toList(),
        ),
        const SizedBox(height: 12),
        _label(AppHelper.translate('student_answer')),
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
            return _chip(
              e,
              isCorrect ? _emerald : _rose,
              strikethrough: !isCorrect,
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSubjectiveAnswer({
    required QuestionModel question,
    ExamResultAnswerModel? answer,
  }) {
    final maxMark = (answer != null && answer.maxMark > 0) ? answer.maxMark : (question.mark ?? 10.0);
    final currentMark = answer?.mark ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((question.subjectivePossibleAnswers ?? []).isNotEmpty) ...[
          _label(AppHelper.translate('reference_key_points')),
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
        _label(AppHelper.translate('student_answer')),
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
        const SizedBox(height: 12),
        Text(
          AppHelper.translate('quick_grading_max', args: [maxMark.toStringAsFixed(1)]),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: _textSub,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildQuickGradeChip(
              label: '0',
              targetMark: 0.0,
              currentMark: currentMark,
              color: _rose,
              onTap: () => _setQuestionScore(question, answer, 0.0),
            ),
            _buildQuickGradeChip(
              label: '50% (${(maxMark * 0.5).toStringAsFixed(1)})',
              targetMark: maxMark * 0.5,
              currentMark: currentMark,
              color: _amber,
              onTap: () => _setQuestionScore(question, answer, maxMark * 0.5),
            ),
            _buildQuickGradeChip(
              label: '75% (${(maxMark * 0.75).toStringAsFixed(1)})',
              targetMark: maxMark * 0.75,
              currentMark: currentMark,
              color: _indigo,
              onTap: () => _setQuestionScore(question, answer, maxMark * 0.75),
            ),
            _buildQuickGradeChip(
              label: '100% (${maxMark.toStringAsFixed(1)})',
              targetMark: maxMark,
              currentMark: currentMark,
              color: _emerald,
              onTap: () => _setQuestionScore(question, answer, maxMark),
            ),
            OutlinedButton.icon(
              onPressed: () => AppModal.show(
                context: context,
                builder: (ctx) => _buildSetMarkDialog(
                  question: question,
                  answer: answer,
                ),
              ),
              icon: Icon(Remix.edit_line, size: 13, color: _indigo),
              label: Text(
                AppHelper.translate('custom'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _indigo,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: _borderColor),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            if ((answer?.answerFile ?? '').isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => AppRoutes.pushScreen(
                  context: context,
                  child: PhotoViewWidget(imageUrl: answer?.answerFile ?? ''),
                ),
                icon: const Icon(Remix.attachment_2, size: 13),
                label: Text(
                  AppHelper.translate('attachment'),
                  style: const TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickGradeChip({
    required String label,
    required double targetMark,
    required double currentMark,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isSelected = (currentMark - targetMark).abs() < 0.05;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color : _scaffoldBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : _borderColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : _textMain,
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: _textSub,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _chip(String text, Color color, {bool strikethrough = false}) {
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

  Widget _buildSaveButton(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _isSaving,
      builder: (context, saving, _) {
        return SizedBox(
          width: double.infinity,
          height: 46,
          child: DynamicButton(
            onTap: () async {
              if (examResult == null) return;
              _isSaving.value = true;
              await calculateResult();
              examResult?.isGraded = true;
              examResult?.isValidated = true;
              await dbRefs.examResultsRef.doc(examResult?.id ?? 'xxx').set(examResult!.toFirestore(), SetOptions(merge: true));
              _isSaving.value = false;
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      AppHelper.translate('validation_saved_successfully'),
                    ),
                    backgroundColor: _emerald,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                Navigator.pop(context);
              }
            },
            backgroundColor: _indigo,
            hoverColor: _indigo.withOpacity(0.85),
            isLoading: saving,
            builder: (hovered) => Text(
              AppHelper.translate('complete_validation'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSetMarkDialog({
    required QuestionModel question,
    required ExamResultAnswerModel? answer,
  }) {
    final maxMark = (answer != null && answer.maxMark > 0) ? answer.maxMark : (question.mark ?? 10.0);
    final textController = TextEditingController(
      text: (answer?.mark ?? 0).toString(),
    );

    return Container(
      padding: const EdgeInsets.all(20),
      constraints: const BoxConstraints(maxWidth: 380),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('grade_question'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _textMain,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Remix.close_line, size: 18, color: _textSub),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            AppHelper.translate('enter_mark_max', args: [maxMark.toString()]),
            style: TextStyle(color: _textSub, fontSize: 12),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: textController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: AppDecoration.customInputDecoration(context, hintText: '0').copyWith(suffixText: '/ $maxMark'),
            style: AppDecoration.inputTextStyle(context),
            autofocus: true,
          ),
          const SizedBox(height: 18),
          ValueListenableBuilder<bool>(
            valueListenable: _isSaving,
            builder: (context, saving, _) {
              return SizedBox(
                width: double.infinity,
                child: DynamicButton(
                  onTap: () async {
                    final double? value = double.tryParse(textController.text);
                    if (value == null) return;

                    if (value > maxMark) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            AppHelper.translate(
                              'mark_cannot_exceed',
                              args: [maxMark.toString()],
                            ),
                          ),
                          backgroundColor: _rose,
                        ),
                      );
                      return;
                    }

                    Navigator.pop(context);
                    await _setQuestionScore(question, answer, value);
                  },
                  backgroundColor: _indigo,
                  hoverColor: _indigo.withOpacity(0.85),
                  isLoading: saving,
                  builder: (hovered) => Text(
                    AppHelper.translate('confirm_score'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
