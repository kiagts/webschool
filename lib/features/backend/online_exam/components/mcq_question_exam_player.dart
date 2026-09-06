import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/features/backend/online_exam/controllers/exam_player_controller.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';

// --- TAMBAHAN IMPORT UNTUK MARKDOWN & LATEX ---
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;

// ----------------------------------------------

class McqQuestionExamPlayer extends StatelessWidget {
  final ExamPlayerController controller; // Diubah menggunakan ExamStartController
  final QuestionModel question;

  const McqQuestionExamPlayer({
    super.key,
    required this.question,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final isSingleAnswer = question.questionType == QuestionType.mcqSingleAnswer;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- Question Content ---
          ViewQuestionContent(question: question),

          const SizedBox(height: 24),
          Divider(height: 1, color: Theme.of(context).dividerColor),
          const SizedBox(height: 24),

          // --- Instructions Label ---
          Text(
            isSingleAnswer ? "Select one answer:" : "Select all that apply:",
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.grey,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 16),

          // --- Options List ---
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: question.mcqOptions?.length ?? 0,
            separatorBuilder: (ctx, i) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final McqOptionModel option = question.mcqOptions![index];
              return _buildAnimatedOption(context, option, isSingleAnswer);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedOption(BuildContext context, McqOptionModel option, bool isSingleAnswer) {
    final String optionText = option.text ?? '';
    final String optionId = option.id ?? '';

    return Obx(() {
      final answer = controller.listAnswer.firstWhereOrNull((element) => element.questionId == question.id);
      final List<String> selectedIds = (answer?.mcqAnswer ?? []).map((e) => e.toString()).toList();

      bool isSelected = selectedIds.contains(optionId);
      final isDark = Theme.of(context).brightness == Brightness.dark;

      // --- Colors ---
      final activeColor = AppTheme.primaryGradient.colors.first;

      // Base solid color (White in light mode, Card Color in dark mode)
      final baseColor = isDark ? Theme.of(context).cardColor : Colors.white;

      // 1. Create a SOLID selected color by blending the tint over the base color.
      //    This prevents the shadow from showing through the card.
      final solidSelectedColor = Color.alphaBlend(activeColor.withOpacity(0.08), baseColor);

      final borderColor = isSelected ? activeColor : (isDark ? Colors.grey.shade700 : Colors.grey.shade300);

      final textColor = isDark ? Colors.white : Colors.black87;

      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            controller.selectMcqOption(option: option, question: question);
          },
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              // 2. Use the SOLID colors calculated above
              color: isSelected ? solidSelectedColor : baseColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: borderColor,
                width: 1,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: activeColor.withOpacity(0.2), // Shadow color
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                        spreadRadius: 0, // Keep it subtle
                      ),
                    ]
                  : [
                      // Optional: Very subtle shadow for unselected state to give depth (optional)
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

                // --- UBAH DARI TEXT KE MARKDOWNBODY ---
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
                    extensionSet: md.ExtensionSet(
                      [LatexBlockSyntax()],
                      [LatexInlineSyntax()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildAnimatedIndicator(bool isSelected, bool isRadio, Color activeColor, bool isDark) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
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
