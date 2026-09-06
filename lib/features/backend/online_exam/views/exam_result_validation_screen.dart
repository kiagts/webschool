import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/Get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_view_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

// --- TAMBAHAN IMPORT UNTUK MARKDOWN & LATEX ---
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:flutter_math_fork/flutter_math.dart';

// ----------------------------------------------

class ExamResultValidationScreen extends StatefulWidget {
  final UserModel student;
  final ExamResultModel result;
  const ExamResultValidationScreen({super.key, required this.result, required this.student});

  @override
  State<ExamResultValidationScreen> createState() => _ExamResultValidationScreenState();
}

class _ExamResultValidationScreenState extends State<ExamResultValidationScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  bool bodyLoading = true;
  List<QuestionModel> questions = [];
  ExamResultModel? examResult;
  bool isLoading = false;

  Future<void> calculateResult() async {
    if (examResult == null) return;

    double maxTotalMark = 0;
    double totalMark = 0;
    ExamPassingStatus passingStatus;

    // Iterate directly over the objects
    var futureLoop = examResult!.answers.map((answer) async {
      maxTotalMark += answer.maxMark;
      totalMark += answer.mark;
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();

    await Future.wait(futureLoop);

    double tmpMarkPercentage = (totalMark == 0 || maxTotalMark == 0) ? 0 : (totalMark / maxTotalMark) * 100;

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

  void getQuestion() async {
    bodyLoading = false;

    List questionIds = examResult?.questions ?? [];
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
      examResult = widget.result;
      getQuestion();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: theme.canvasColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('validate_result').toTitleCase(),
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
                  _buildHeaderCard(context),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Icon(Remix.file_list_3_line, size: 18, color: theme.primaryColor),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate("answer_sheet_label"),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: theme.textTheme.bodyLarge?.color),
                      ),
                      const Spacer(),
                      Text(
                        AppHelper.translate("questions_count", args: [questions.length.toString()]),
                        style: TextStyle(color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ...questions.map((q) => _buildQuestionCard(q)),
                  const SizedBox(height: 30),
                  _buildSaveButton(context),
                  const SizedBox(height: 50),
                ],
              ),
            ),
    );
  }

  // --- Header Section ---

  Widget _buildHeaderCard(BuildContext context) {
    final theme = Theme.of(context);
    final percentage = (examResult?.markPercentage ?? 0);
    final total = examResult?.totalMark ?? 0;
    final max = examResult?.maxMark ?? 0;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 16, offset: const Offset(0, 4))],
      ),
      padding: const EdgeInsets.all(24),
      child: Row(
        children: [
          // Student Info
          CircleAvatar(
            radius: 28,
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
                Text(widget.student.name ?? 'Unknown Student', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(AppHelper.translate("reviewing_submission"), style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
              ],
            ),
          ),
          // Score Info
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: theme.primaryColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.primaryColor.withOpacity(0.1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  "${percentage.toStringAsFixed(1)}%",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: theme.primaryColor),
                ),
                Text(
                  "${total.toStringAsFixed(1)} / ${max.toStringAsFixed(1)} Marks",
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Question Card ---

  Widget _buildQuestionCard(QuestionModel q) {
    ExamResultAnswerModel? answer;
    try {
      answer = (examResult?.answers ?? []).firstWhere((element) => element.questionId == q.id);
    } catch (e) {
      answer = null;
    }

    final theme = Theme.of(context);
    final earned = answer?.mark ?? 0;
    final max = answer?.maxMark ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4))],
        border: Border.all(color: theme.dividerColor.withOpacity(0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: theme.canvasColor.withOpacity(0.5),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.5))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: theme.primaryColor, borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        "Q${questions.indexOf(q) + 1}",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      q.questionType.toString().split('.').last.replaceAllMapped(RegExp(r'([A-Z])'), (match) => ' ${match.group(0)}').trim().capitalizeFirst ?? "Question",
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                Text(
                  "${earned.toStringAsFixed(1)} / ${max.toStringAsFixed(1)}",
                  style: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          ),

          // Question Content
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ViewQuestionContent(question: q),
                const SizedBox(height: 20),
                Divider(height: 1, color: theme.dividerColor),
                const SizedBox(height: 20),

                // Answer Logic
                if (q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) _buildMcqOptions(question: q, answer: answer),
                if (q.questionType == QuestionType.crossWord) _buildCrosswordAnswer(question: q, answer: answer),
                if (q.questionType == QuestionType.subjective) _buildSubjectiveAnswer(question: q, answer: answer),

                // --- EXPLANATION SECTION (WITH MARKDOWN & LATEX) ---
                if (q.explanation != null && q.explanation!.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Divider(color: theme.dividerColor, height: 1),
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
                      color: theme.primaryColor.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.primaryColor.withOpacity(0.2)),
                    ),
                    child: MarkdownBody(
                      data: q.explanation!,
                      styleSheet: MarkdownStyleSheet(
                        p: TextStyle(fontSize: 13, height: 1.5, color: theme.colorScheme.onSurface),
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

  // --- Answer Widgets ---

  Widget _buildMcqOptions({required QuestionModel question, ExamResultAnswerModel? answer}) {
    return Column(
      children: (question.mcqOptions ?? []).map((o) {
        final isSelected = (answer?.mcqAnswer ?? []).contains(o.id);
        final isCorrect = (question.mcqAnswers ?? []).contains(o.id);

        Color borderColor = Theme.of(context).dividerColor;
        Color bgColor = Theme.of(context).cardColor;
        IconData icon = Remix.checkbox_blank_circle_line;
        Color iconColor = Colors.grey;

        if (isSelected) {
          if (isCorrect) {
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
        } else if (isCorrect) {
          borderColor = Colors.green.withOpacity(0.5);
          icon = Remix.check_line;
          iconColor = Colors.green;
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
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
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 12),

              // --- UBAH DARI TEXT KE MARKDOWNBODY ---
              Expanded(
                child: MarkdownBody(
                  data: o.text ?? '',
                  styleSheet: MarkdownStyleSheet(
                    p: const TextStyle(fontSize: 13),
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
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCrosswordAnswer({required QuestionModel question, ExamResultAnswerModel? answer}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(AppHelper.translate("correct_answers_label")),
        Wrap(
          spacing: 8,
          children: (question.crosswordAnswers ?? []).map((e) => _chip(e, Colors.green)).toList(),
        ),
        const SizedBox(height: 16),
        _label("Student Answer"),
        if ((answer?.crosswordAnswer ?? []).isEmpty)
          const Text(
            "No answer provided",
            style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey),
          ),
        Wrap(
          spacing: 8,
          children: (answer?.crosswordAnswer ?? []).map((e) {
            bool isCorrect = (question.crosswordAnswers ?? []).contains(e);
            return _chip(e, isCorrect ? Colors.green : Colors.red, strikethrough: !isCorrect);
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSubjectiveAnswer({required QuestionModel question, ExamResultAnswerModel? answer}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((question.subjectivePossibleAnswers ?? []).isNotEmpty) ...[
          _label("Reference / Key Points"),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.blue.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
            child: Text(
              (question.subjectivePossibleAnswers ?? []).join('\n• '),
              style: TextStyle(color: Colors.blue.shade800, height: 1.5, fontSize: 13),
            ),
          ),
          const SizedBox(height: 16),
        ],
        _label("Student Answer"),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).canvasColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Text(
            (answer?.subjectiveAnswer.isEmpty ?? true) ? "No text answer provided" : answer!.subjectiveAnswer,
            style: const TextStyle(height: 1.5, fontSize: 13),
          ),
        ),

        // Actions Row
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Row(
            children: [
              if ((answer?.answerFile ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 12.0),
                  child: OutlinedButton.icon(
                    onPressed: () => AppRoutes.pushScreen(
                      context: context,
                      child: PhotoViewWidget(imageUrl: answer?.answerFile ?? ''),
                    ),
                    icon: const Icon(Remix.attachment_2, size: 16),
                    label: Text(AppHelper.translate("attachment_label")),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
              ElevatedButton.icon(
                onPressed: () => AppModal.show(
                  context: context,
                  builder: (ctx) => _buildSetMarkDialog(answer: answer),
                ),
                icon: const Icon(Remix.edit_line, size: 16, color: Colors.white),
                label: Text(AppHelper.translate("grade_answer"), style: TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- Helper Widgets ---

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade500, letterSpacing: 0.5),
      ),
    );
  }

  Widget _chip(String text, Color color, {bool strikethrough = false}) {
    return Chip(
      label: Text(
        text,
        style: TextStyle(color: color, fontWeight: FontWeight.bold, decoration: strikethrough ? TextDecoration.lineThrough : null),
      ),
      backgroundColor: color.withOpacity(0.1),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildSaveButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: DynamicButton(
        onTap: () async {
          if (examResult == null) return;
          setState(() => isLoading = true);
          await calculateResult();
          examResult?.isValidated = true;
          await dbRefs.examResultsRef.doc(examResult?.id ?? 'xxx').set(examResult!.toFirestore(), SetOptions(merge: true));
          setState(() => isLoading = false);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppHelper.translate("validation_saved_successfully")),
                backgroundColor: Colors.green,
              ),
            );
            Navigator.pop(context);
          }
        },
        backgroundColor: Theme.of(context).primaryColor,
        hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
        isLoading: isLoading,
        builder: (hovered) => Text(
          AppHelper.translate("complete_validation_caps"),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 1),
        ),
      ),
    );
  }

  // --- Dialogs ---

  Widget _buildSetMarkDialog({required ExamResultAnswerModel? answer}) {
    TextEditingController textController = TextEditingController();
    textController.text = (answer?.mark ?? 0).toString();
    final maxMark = answer?.maxMark ?? 0;

    return Container(
      padding: const EdgeInsets.all(24),
      constraints: const BoxConstraints(maxWidth: 400),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate("grade_question"), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Remix.close_line)),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            AppHelper.translate("enter_mark_max", args: [maxMark.toString()]),
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: textController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: AppDecoration.customInputDecoration(context, hintText: '0').copyWith(
              suffixText: "/ $maxMark",
            ),
            style: AppDecoration.inputTextStyle(context),
            autofocus: true,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: DynamicButton(
              onTap: () async {
                double? value = double.tryParse(textController.text);
                if (value == null || answer == null) return;

                if (value > maxMark) {
                  // Simple alert if mark exceeds max
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppHelper.translate("mark_cannot_exceed", args: [maxMark.toString()])),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                Navigator.pop(context);

                // Directly access objects instead of maps
                int index = (examResult?.answers ?? []).indexWhere((element) => element.questionId == answer.questionId);
                if (index != -1) {
                  answer.mark = value;
                  examResult!.answers[index] = answer;
                  await calculateResult();
                  setState(() {});
                }
              },
              backgroundColor: Theme.of(context).primaryColor,
              hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
              isLoading: isLoading,
              builder: (hovered) => Text(
                AppHelper.translate("confirm_score"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
