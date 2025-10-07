import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/quiz_taking_controller.dart';

class McqQuestionQuizStart extends StatefulWidget {
  final QuizTakingController controller;
  final QuestionModel question;
  const McqQuestionQuizStart({super.key, required this.question, required this.controller});

  @override
  State<McqQuestionQuizStart> createState() => _McqQuestionQuizStartState();
}

class _McqQuestionQuizStartState extends State<McqQuestionQuizStart> {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ViewQuestionContent(question: widget.question),
        Divider(height: kSpacing * 3, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
        if (widget.question.questionType == QuestionType.mcqSingleAnswer || widget.question.questionType == QuestionType.mcqMultipleAnswer) mcqOption(widget.question),
        const SizedBox(height: kSpacing * 3),
      ],
    );
  }

  Widget mcqOption(QuestionModel question) => Column(
    children: (question.mcqOptions ?? []).asMap().entries.map((entry) {
      int index = entry.key;
      McqOptionModel option = entry.value;
      bool selected = false;
      ExamResultAnswerModel? answer = widget.controller.listAnswer.firstWhereOrNull((element) => element.questionId == question.id);
      if (answer != null) {
        if ((answer.mcqAnswer ?? []).contains(option.id)) {
          selected = true;
        }
      }
      return optionItem(
        selected: selected,
        text: option.text ?? '',
        optionId: option.id ?? '',
        index: index,
        question: question,
        onTap: () {
          widget.controller.selectMcqOption(option: option, question: question);
        },
      );
    }).toList(),
  );

  Widget optionItem({
    required String text,
    required String optionId,
    required int index,
    required QuestionModel question,
    Function()? onTap,
    bool selected = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Material(
      color: selected ? Theme.of(context).primaryColor.withOpacity(0.1) : Theme.of(context).canvasColor,
      borderRadius: BorderRadius.circular(5),
      child: InkWell(
        onTap: onTap,
        splashFactory: InkRipple.splashFactory,
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
        ),
        splashColor: Theme.of(context).primaryColor.withOpacity(0.3),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            children: [
              if (question.questionType == QuestionType.mcqSingleAnswer)
                Radio<String>(
                  value: optionId,
                  groupValue: widget.controller.listAnswer.firstWhereOrNull((element) => element.questionId == question.id)?.mcqAnswer?.isNotEmpty == true ? widget.controller.listAnswer.firstWhere((element) => element.questionId == question.id).mcqAnswer!.first : null,
                  onChanged: (value) {
                    if (value != null) {
                      widget.controller.selectMcqOption(option: question.mcqOptions![index], question: question);
                    }
                  },
                  activeColor: Theme.of(context).primaryColor,
                )
              else
                Checkbox(
                  value: selected,
                  onChanged: (value) {
                    widget.controller.selectMcqOption(option: question.mcqOptions![index], question: question);
                  },
                  activeColor: Theme.of(context).primaryColor,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: selected ? Theme.of(context).primaryColor : null, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
