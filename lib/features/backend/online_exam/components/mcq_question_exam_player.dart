import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/features/backend/online_exam/controllers/exam_player_controller.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';

class McqQuestionExamPlayer extends StatelessWidget {
  final ExamPlayerController controller;
  final QuestionModel question;

  static final md.ExtensionSet _latexExtensionSet = md.ExtensionSet(
    [LatexBlockSyntax()],
    [LatexInlineSyntax()],
  );

  const McqQuestionExamPlayer({
    super.key,
    required this.question,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final isSingleAnswer = question.questionType == QuestionType.mcqSingleAnswer;
    final options = question.mcqOptions ?? const <McqOptionModel>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RepaintBoundary(
            child: ViewQuestionContent(question: question),
          ),
          const SizedBox(height: 24),
          Divider(height: 1, color: Theme.of(context).dividerColor),
          const SizedBox(height: 24),
          Text(
            isSingleAnswer ? "Select one answer:" : "Select all that apply:",
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.grey,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 16),
          Obx(() {
            final answer = controller.getAnswerForQuestion(question.id);
            final Set<String> selectedIds = (answer?.mcqAnswer ?? const []).map((e) => e.toString()).toSet();

            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: options.length,
              separatorBuilder: (ctx, i) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final McqOptionModel option = options[index];
                final String optionId = option.id ?? '';
                final bool isSelected = selectedIds.contains(optionId);
                return _buildAnimatedOption(
                  context,
                  option: option,
                  isSingleAnswer: isSingleAnswer,
                  isSelected: isSelected,
                );
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAnimatedOption(
    BuildContext context, {
    required McqOptionModel option,
    required bool isSingleAnswer,
    required bool isSelected,
  }) {
    final String optionText = option.text ?? '';
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Color activeColor = AppTheme.primaryGradient.colors.first;
    final Color baseColor = isDark ? Theme.of(context).cardColor : Colors.white;
    final Color solidSelectedColor = Color.alphaBlend(activeColor.withOpacity(0.08), baseColor);
    final Color borderColor = isSelected ? activeColor : (isDark ? Colors.grey.shade700 : Colors.grey.shade300);
    final Color textColor = isDark ? Colors.white : Colors.black87;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          controller.selectMcqOption(option: option, question: question);
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: isSelected ? solidSelectedColor : baseColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: activeColor.withOpacity(0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                      spreadRadius: 0,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: _buildAnimatedIndicator(isSelected, isSingleAnswer, activeColor, isDark),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: MarkdownBody(
                  data: optionText,
                  styleSheet: MarkdownStyleSheet(
                    p: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      color: isSelected ? textColor : textColor.withOpacity(0.8),
                    ),
                  ),
                  builders: {
                    'latex': LatexElementBuilder(),
                  },
                  extensionSet: _latexExtensionSet,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedIndicator(bool isSelected, bool isRadio, Color activeColor, bool isDark) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: 22,
      width: 22,
      decoration: BoxDecoration(
        shape: isRadio ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isRadio ? null : BorderRadius.circular(6),
        color: isSelected ? activeColor : Colors.transparent,
        border: Border.all(
          color: isSelected ? activeColor : (isDark ? Colors.grey.shade600 : Colors.grey.shade400),
          width: 2,
        ),
      ),
      child: isSelected
          ? Center(
              child: isRadio
                  ? Container(
                      height: 8,
                      width: 8,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    )
                  : const Icon(Icons.check, size: 14, color: Colors.white),
            )
          : null,
    );
  }
}
