import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/features/backend/online_exam/controllers/exam_player_controller.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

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

  String _optionLetter(int index) {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    if (index >= 0 && index < letters.length) {
      return letters[index];
    }
    return '${index + 1}';
  }

  @override
  Widget build(BuildContext context) {
    final isSingleAnswer = question.questionType == QuestionType.mcqSingleAnswer;
    final options = question.mcqOptions ?? const <McqOptionModel>[];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = AppTheme.primaryGradient.colors.first;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RepaintBoundary(
            child: ViewQuestionContent(question: question),
          ),
          const SizedBox(height: 24),
          Container(
            height: 1,
            color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Icon(
                isSingleAnswer ? EvaIcons.checkmarkCircle2Outline : EvaIcons.doneAllOutline,
                size: 16,
                color: primaryColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isSingleAnswer ? AppHelper.translate("select_one_answer") : AppHelper.translate("select_all_that_apply"),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Obx(() {
            final _ = controller.listAnswer.length;
            final answer = controller.getAnswerForQuestion(question.id);
            final Set<String> selectedIds = (answer?.mcqAnswer ?? const []).map((e) => e.toString()).toSet();

            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: options.length,
              separatorBuilder: (ctx, i) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final McqOptionModel option = options[index];
                final String optionId = option.id ?? '';
                final bool isSelected = selectedIds.contains(optionId);
                return _McqClean3DFeelOptionTile(
                  letter: _optionLetter(index),
                  option: option,
                  isSingleAnswer: isSingleAnswer,
                  isSelected: isSelected,
                  latexExtensionSet: _latexExtensionSet,
                  onTap: () => controller.selectMcqOption(option: option, question: question),
                );
              },
            );
          }),
        ],
      ),
    );
  }
}

// =======================================================================
// CLEAN MODERN MINIMALIST OPTION CARD WITH SUBTLE 3D SPATIAL TOUCH FEEL
// =======================================================================
class _McqClean3DFeelOptionTile extends StatefulWidget {
  final String letter;
  final McqOptionModel option;
  final bool isSingleAnswer;
  final bool isSelected;
  final md.ExtensionSet latexExtensionSet;
  final VoidCallback onTap;

  const _McqClean3DFeelOptionTile({
    required this.letter,
    required this.option,
    required this.isSingleAnswer,
    required this.isSelected,
    required this.latexExtensionSet,
    required this.onTap,
  });

  @override
  State<_McqClean3DFeelOptionTile> createState() => _McqClean3DFeelOptionTileState();
}

class _McqClean3DFeelOptionTileState extends State<_McqClean3DFeelOptionTile> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final String optionText = widget.option.text ?? '';
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isSelected = widget.isSelected;

    final Color activeColor = AppTheme.primaryGradient.colors.first;
    final Color baseColor = isDark ? const Color(0xFF1E222B) : const Color(0xFFF9FAFC);
    final Color selectedBg = isDark ? activeColor.withOpacity(0.14) : activeColor.withOpacity(0.06);
    final Color borderColor = isSelected ? activeColor : (isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.07));
    final Color textColor = Theme.of(context).colorScheme.onSurface;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          transformAlignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..translate(0.0, isSelected ? -1.5 : 0.0)
            ..rotateX(_isPressed ? 0.025 : 0.0),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? selectedBg : baseColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
              width: isSelected ? 1.5 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: activeColor.withOpacity(isDark ? 0.16 : 0.08),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: widget.isSingleAnswer ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: widget.isSingleAnswer ? null : BorderRadius.circular(8),
                  color: isSelected ? activeColor : (isDark ? Colors.white.withOpacity(0.06) : Colors.white),
                  border: Border.all(
                    color: isSelected ? activeColor : (isDark ? Colors.white.withOpacity(0.14) : Colors.black.withOpacity(0.12)),
                    width: 1.2,
                  ),
                ),
                child: Text(
                  widget.letter,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: MarkdownBody(
                  data: optionText,
                  styleSheet: MarkdownStyleSheet(
                    p: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                      color: isSelected ? textColor : textColor.withOpacity(0.85),
                    ),
                  ),
                  builders: {
                    'latex': LatexElementBuilder(),
                  },
                  extensionSet: widget.latexExtensionSet,
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 10),
                Icon(
                  EvaIcons.checkmarkCircle2,
                  size: 18,
                  color: activeColor,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
