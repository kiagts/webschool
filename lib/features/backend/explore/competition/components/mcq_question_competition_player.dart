import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:skulhub/models/public_question/public_question_model.dart';
import 'package:skulhub/shared_components/backend/widget/view_public_question_content.dart';

import '../controllers/competition_player_controller.dart';

class McqQuestionCompetitionPlayer extends StatelessWidget {
  final CompetitionPlayerController controller;
  final PublicQuestionModel question;

  const McqQuestionCompetitionPlayer({
    super.key,
    required this.question,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final isSingleAnswer = question.questionType == QuestionType.mcqSingleAnswer;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: const Color(0xFF6A82FB).withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                child: Text(
                  PublicQuestionModel.questionTypeText(question.questionType) ?? 'Multiple Choice',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF6A82FB), letterSpacing: 0.5),
                ),
              ),
              Text(
                '${question.mark?.toInt() ?? 10}',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ViewPublicQuestionContent(question: question),
          const SizedBox(height: 24),
          Divider(height: 1, color: Theme.of(context).dividerColor),
          const SizedBox(height: 24),
          Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.5)),
          const SizedBox(height: 24),
          Text(
            isSingleAnswer ? "Select one target:" : "Select all matching targets:",
            style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 16),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = const Color(0xFF6A82FB);

    return Obx(() {
      // 🔹 MENGGUNAKAN listAnswer DARI CONTROLLER
      final answerModel = controller.listAnswer.firstWhereOrNull((e) => e.questionId == question.id);
      final List<String> currentAnsList = (answerModel?.mcqAnswer ?? []).map((e) => e.toString()).toList();

      bool isSelected = currentAnsList.contains(optionId);

      final borderColor = isSelected ? activeColor : (isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade300);
      final textColor = isDark ? Colors.white : Colors.black87;

      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (isSingleAnswer) {
              controller.answerSingleMcq(question.id, optionId);
            } else {
              controller.answerMultipleMcq(question.id, optionId);
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: isSelected ? activeColor.withOpacity(0.08) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: isSelected ? 1.5 : 1),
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
                      p: TextStyle(fontSize: 13, height: 1.4, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? textColor : textColor.withOpacity(0.8)),
                    ),
                    builders: {'latex': LatexElementBuilder()},
                    extensionSet: md.ExtensionSet([LatexBlockSyntax()], [LatexInlineSyntax()]),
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
      height: 20,
      width: 20,
      decoration: BoxDecoration(
        shape: isRadio ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isRadio ? null : BorderRadius.circular(6),
        color: isSelected ? activeColor : Colors.transparent,
        border: Border.all(color: isSelected ? activeColor : (isDark ? Colors.white.withOpacity(0.3) : Colors.grey.shade400), width: 1.5),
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
