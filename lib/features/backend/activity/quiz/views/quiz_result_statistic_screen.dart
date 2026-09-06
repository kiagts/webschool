// quiz_result_statistic_screen.dart
import 'package:flutter/material.dart';
import 'package:get/Get.dart';
import 'package:remixicon_updated/remixicon_updated.dart'; // Added for better icons
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_view_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

// --- TAMBAHAN IMPORT UNTUK MARKDOWN & LATEX ---
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;

// ----------------------------------------------

class QuizResultStatisticScreen extends StatefulWidget {
  final UserModel student;
  final QuizResultModel result;
  const QuizResultStatisticScreen({super.key, required this.result, required this.student});

  @override
  State<QuizResultStatisticScreen> createState() => _QuizResultStatisticScreenState();
}

class _QuizResultStatisticScreenState extends State<QuizResultStatisticScreen> {
  bool bodyLoading = true;
  List<QuestionModel> questions = [];
  QuizResultModel? quizResult;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  // --- Logic (Unchanged) ---
  Future<void> calculateResult() async {
    double maxTotalMark = 0;
    double totalMark = 0;
    QuizResultPassingStatus? passingStatus;

    var futureLoop = (quizResult?.answers ?? []).map((data) async {
      QuizResultAnswerModel answer = QuizResultAnswerModel.fromMap(data);
      maxTotalMark += answer.maxMark ?? 0;
      totalMark += answer.mark ?? 0;
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();

    await Future.wait(futureLoop);

    double tmpMarkPercentage = (totalMark == 0 || maxTotalMark == 0) ? 0 : (totalMark / maxTotalMark) * 100;

    if (tmpMarkPercentage >= (widget.result.passingGrade ?? 0)) {
      passingStatus = QuizResultPassingStatus.passed;
    } else {
      passingStatus = QuizResultPassingStatus.failed;
    }

    quizResult?.totalMark = totalMark;
    quizResult?.maxMark = maxTotalMark;
    quizResult?.markPercentage = tmpMarkPercentage;
    quizResult?.passingStatus = passingStatus;
  }

  void getQuestion() async {
    bodyLoading = false;
    List questionIds = quizResult?.questions ?? [];
    List<QuestionModel> listQuestion = await FirebaseService.getItemsByListId<QuestionModel>(
      collectionRef: dbRefs.questionRef,
      listIds: questionIds,
      fromFirestore: QuestionModel.fromFirestore,
    );
    questions = listQuestion;
    bodyLoading = false;
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      quizResult = widget.result;
      getQuestion();
    });
  }

  // --- UI Build ---
  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.canvasColor, // Use canvas/background color for contrast
      appBar: AppBar(
        title: Text(
          AppHelper.translate('quiz_statistics').toTitleCase(),
          style: TextStyle(color: theme.textTheme.bodyLarge?.color, fontWeight: FontWeight.bold),
        ),
        backgroundColor: theme.cardColor,
        elevation: 0.5,
        iconTheme: IconThemeData(color: theme.textTheme.bodyLarge?.color),
      ),
      body: bodyLoading
          ? const Center(child: LoadingAnimationWidget())
          : SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: isDesktop ? (MediaQuery.of(context).size.width * 0.15) : 16, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSummaryCard(context),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                        child: Text(
                          AppHelper.translate("detailed_breakdown"),
                          style: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        AppHelper.translate("questions_count", args: [questions.length.toString()]),
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ...questions.map((q) => _buildQuestionCard(q)),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  // --- Summary Card ---
  Widget _buildSummaryCard(BuildContext context) {
    if (quizResult == null) return const SizedBox();

    final isPassed = quizResult?.passingStatus == QuizResultPassingStatus.passed;
    final theme = Theme.of(context);
    final score = double.tryParse(getMarkPercentage(quizResult!)) ?? 0.0;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 16, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          // Header with Student Info
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: theme.primaryColor.withOpacity(0.1),
                  backgroundImage: widget.student.image != null ? NetworkImage(widget.student.image!) : null,
                  child: widget.student.image == null
                      ? Text(
                          AppHelper.getInitials(widget.student.name),
                          style: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.bold),
                        )
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.student.name ?? AppHelper.translate("unknown_student"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                        AppHelper.translate(
                          "attempted_on",
                          args: [AppHelper.dateFormat(timestamp: quizResult?.startAt, format: 'dd MMM yyyy')],
                        ),
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                ),
                _buildStatusBadge(quizResult!),
              ],
            ),
          ),
          Divider(height: 1, color: theme.dividerColor),
          // Stats Grid
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    children: [
                      // Score Circle
                      Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: isPassed ? Colors.green : Colors.redAccent, width: 4),
                          color: (isPassed ? Colors.green : Colors.redAccent).withOpacity(0.05),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "${score.toStringAsFixed(0)}%",
                                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: isPassed ? Colors.green : Colors.redAccent),
                              ),
                              Text(
                                AppHelper.translate("total_score"),
                                style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 80, color: theme.dividerColor),
                Expanded(
                  flex: 5,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 24.0),
                    child: Column(
                      children: [
                        _buildStatRow(Remix.time_line, AppHelper.translate("time_spent"), AppHelper.formatCountDown(quizResult?.timeSpent ?? 0)),
                        const SizedBox(height: 12),
                        _buildStatRow(Remix.calendar_check_line, AppHelper.translate("finished"), AppHelper.dateFormat(timestamp: quizResult?.finishAt, format: 'HH:mm a')),
                        const SizedBox(height: 12),
                        _buildStatRow(Remix.flag_line, AppHelper.translate("passing_grade"), "${quizResult?.passingGrade}%"),
                        const SizedBox(height: 12),
                        _buildStatRow(Remix.alert_line, AppHelper.translate("suspicious_flags"), "${quizResult?.suspiciousAttempted ?? 0}"),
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

  Widget _buildStatRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade400),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        const Spacer(),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      ],
    );
  }

  Widget _buildStatusBadge(QuizResultModel result) {
    Color color;
    String text;
    if (result.status == QuizResultStatus.finish) {
      if (result.isValidated ?? false) {
        if (result.passingStatus == QuizResultPassingStatus.passed) {
          color = Colors.green;
          text = AppHelper.translate("passed");
        } else {
          color = Colors.red;
          text = AppHelper.translate("failed");
        }
      } else {
        color = Colors.orange;
        text = AppHelper.translate("validation");
      }
    } else {
      color = Colors.blue;
      text = AppHelper.translate("in_progress");
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }

  // --- Question Card ---
  Widget _buildQuestionCard(QuestionModel q) {
    Map<String, dynamic>? answerData = (quizResult?.answers ?? []).firstWhere((element) => element['questionId'] == q.id, orElse: () => null);
    QuizResultAnswerModel? answer;
    if (answerData != null) {
      answer = QuizResultAnswerModel.fromMap(answerData);
    }

    final double earned = answer?.mark ?? 0;
    final double max = answer?.maxMark ?? 0;
    final bool isFullMark = earned == max && max > 0;
    final bool isZeroMark = earned == 0;

    // Status color bar
    Color statusColor = isFullMark ? Colors.green : (isZeroMark ? Colors.redAccent : Colors.orange);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4))],
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.05),
                border: Border(bottom: BorderSide(color: statusColor.withOpacity(0.1))),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: Theme.of(context).primaryColor, borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          "Q${questions.indexOf(q) + 1}",
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        q.questionType.toString().split('.').last.replaceAllMapped(RegExp(r'([A-Z])'), (match) => ' ${match.group(0)}').trim().capitalizeFirst ?? AppHelper.translate("question"), // Quick format enum
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  Text(
                    AppHelper.translate("marks_count", args: ["${earned.toStringAsFixed(1)} / ${max.toStringAsFixed(1)}"]),
                    style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
            ),

            // Content
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ViewQuestionContent(question: q),
                  const SizedBox(height: 20),
                  Divider(color: Theme.of(context).dividerColor, height: 1),
                  const SizedBox(height: 20),

                  // Answer Section
                  if (q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) getMcqOptions(question: q, answer: answer),
                  if (q.questionType == QuestionType.crossWord) getCrosswordAnswer(question: q, answer: answer),
                  if (q.questionType == QuestionType.subjective) getSubjectivePossibleAnswer(question: q, answer: answer),

                  // --- EXPLANATION SECTION (WITH MARKDOWN & LATEX) ---
                  if (q.explanation != null && q.explanation!.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Divider(color: Theme.of(context).dividerColor, height: 1),
                    const SizedBox(height: 16),
                    Text(
                      AppHelper.translate('explanation').toUpperCase(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade500, letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                      ),
                      child: MarkdownBody(
                        data: q.explanation!,
                        styleSheet: MarkdownStyleSheet(
                          p: TextStyle(fontSize: 13, height: 1.5, color: Theme.of(context).colorScheme.onSurface),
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
      ),
    );
  }

  // --- Helpers for Answer Display ---

  Widget getMcqOptions({required QuestionModel question, QuizResultAnswerModel? answer}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: (question.mcqOptions ?? []).map((o) {
        bool isStudentSelected = (answer?.mcqAnswer ?? []).contains(o.id);
        bool isCorrectOption = (question.mcqAnswers ?? []).contains(o.id);

        Color borderColor = Colors.transparent;
        Color bgColor = Theme.of(context).canvasColor;
        IconData? icon;
        Color iconColor = Colors.grey;

        if (isStudentSelected) {
          if (isCorrectOption) {
            borderColor = Colors.green;
            bgColor = Colors.green.withOpacity(0.05);
            icon = Remix.checkbox_circle_fill;
            iconColor = Colors.green;
          } else {
            borderColor = Colors.red;
            bgColor = Colors.red.withOpacity(0.05);
            icon = Remix.close_circle_fill;
            iconColor = Colors.red;
          }
        } else if (isCorrectOption) {
          // Show correct answer even if student didn't pick it
          borderColor = Colors.green.withOpacity(0.5);
          bgColor = Colors.transparent;
          icon = Remix.check_line;
          iconColor = Colors.green;
        } else {
          icon = Remix.checkbox_blank_circle_line;
          iconColor = Colors.grey.shade300;
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor == Colors.transparent ? Theme.of(context).dividerColor : borderColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2.0),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 12),

              // --- UBAH DARI TEXT KE MARKDOWNBODY ---
              Expanded(
                child: MarkdownBody(
                  data: o.text ?? '',
                  styleSheet: MarkdownStyleSheet(
                    p: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: Theme.of(context).textTheme.bodySmall?.color,
                      fontWeight: isStudentSelected || isCorrectOption ? FontWeight.w600 : FontWeight.normal,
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

              if (isCorrectOption && !isStudentSelected)
                Padding(
                  padding: const EdgeInsets.only(left: 8.0, top: 2.0),
                  child: Text(
                    AppHelper.translate("correct_answer"),
                    style: TextStyle(fontSize: 10, color: Colors.green.shade700, fontStyle: FontStyle.italic),
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget getCrosswordAnswer({required QuestionModel question, QuizResultAnswerModel? answer}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildAnswerLabel(AppHelper.translate("correct_answers")),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: (question.crosswordAnswers ?? []).map((e) => _buildChip(e, Colors.green)).toList(),
        ),
        const SizedBox(height: 16),
        _buildAnswerLabel(AppHelper.translate("student_answer")),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: (answer?.crosswordAnswer ?? []).map((e) {
            bool isCorrect = (question.crosswordAnswers ?? []).contains(e);
            return _buildChip(e, isCorrect ? Colors.green : Colors.red, strikethrough: !isCorrect);
          }).toList(),
        ),
      ],
    );
  }

  Widget getSubjectivePossibleAnswer({required QuestionModel question, QuizResultAnswerModel? answer}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((question.subjectivePossibleAnswers ?? []).isNotEmpty) ...[
          _buildAnswerLabel(AppHelper.translate("possible_key_points")),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.green.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
            child: Text(
              (question.subjectivePossibleAnswers ?? []).join('\n• '),
              style: TextStyle(color: Colors.green.shade800, height: 1.5, fontSize: 13),
            ),
          ),
          const SizedBox(height: 16),
        ],
        _buildAnswerLabel(AppHelper.translate("student_answer")),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).canvasColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Text(
            (answer?.subjectiveAnswer?.isEmpty ?? true) ? AppHelper.translate("no_text_answer_provided") : answer!.subjectiveAnswer!,
            style: const TextStyle(height: 1.5, fontSize: 13),
          ),
        ),

        if ((answer?.answerFile ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: InkWell(
              onTap: () => AppRoutes.pushGlobalScreen(child: PhotoViewWidget(imageUrl: answer?.answerFile ?? '')),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.attachment_2, color: Theme.of(context).primaryColor, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate("view_attachment"),
                      style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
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
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade500, letterSpacing: 0.5),
    );
  }

  Widget _buildChip(String text, Color color, {bool strikethrough = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
          decoration: strikethrough ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }

  String getMarkPercentage(QuizResultModel result) {
    if (result.isValidated ?? false) {
      return (result.markPercentage ?? 0).toStringAsFixed(1);
    } else {
      return '0';
    }
  }
}
