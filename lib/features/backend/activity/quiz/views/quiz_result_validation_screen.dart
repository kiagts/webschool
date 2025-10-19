import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/Get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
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

class QuizResultValidationScreen extends StatefulWidget {
  final UserModel student;
  final QuizResultModel result;
  const QuizResultValidationScreen({super.key, required this.result, required this.student});

  @override
  State<QuizResultValidationScreen> createState() => _QuizResultValidationScreenState();
}

class _QuizResultValidationScreenState extends State<QuizResultValidationScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  bool bodyLoading = true;
  List<QuestionModel> questions = [];
  QuizResultModel? quizResult;
  bool isLoading = false;

  Future<void> calculateResult() async {
    double maxTotalMark = 0;
    double totalMark = 0;
    QuizResultPassingStatus? passingStatus;

    var futureLoop = (quizResult?.answers ?? []).map((data) async {
      ExamResultAnswerModel answer = ExamResultAnswerModel.fromMap(data);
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

    List questionIds = [];
    questionIds = quizResult?.questions ?? [];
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(),
      body: bodyLoading
          ? const LoadingAnimationWidget()
          : ListView(
              padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing),
              children: [
                Container(
                  padding: EdgeInsets.all(kSpacing),
                  margin: EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Text(widget.student.name ?? '', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white)),
                        Text(
                          (quizResult?.markPercentage ?? 0).toStringAsFixed(1),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 34, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        Text('${(quizResult?.totalMark ?? 0).toStringAsFixed(1)}/${(quizResult?.maxMark ?? 0).toStringAsFixed(1)}', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 30),
                Column(
                  children: [
                    ...questions.map((q) {
                      Map<String, dynamic>? answerData = (quizResult?.answers ?? []).firstWhere((element) => element['questionId'] == q.id, orElse: () => null);
                      ExamResultAnswerModel? answer;
                      if (answerData != null) {
                        answer = ExamResultAnswerModel.fromMap(answerData);
                      }

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: EdgeInsets.all(kSpacing),
                          margin: EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('#${questions.indexOf(q) + 1}', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
                                  Text('${answer?.mark}/${answer?.maxMark}', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
                                ],
                              ),
                              ViewQuestionContent(question: q),
                              if (q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) getMcqOptions(question: q, answer: answer),
                              if (q.questionType == QuestionType.crossWord) getCrosswordAnswer(question: q, answer: answer),
                              if (q.questionType == QuestionType.subjective) getSubjectivePossibleAnswer(question: q, answer: answer),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: DynamicButton(
                    onTap: () async {
                      if (quizResult == null) return;
                      setState(() => isLoading = true);
                      await calculateResult();
                      quizResult?.isValidated = true;
                      await dbRefs.quizResultRef.doc(quizResult?.id ?? 'xxx').set(quizResult!.toFirestore(), SetOptions(merge: true));
                      setState(() => isLoading = false);
                      if (context.mounted) Navigator.pop(context);
                    },
                    backgroundColor: Theme.of(context).primaryColor,
                    hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                    isLoading: isLoading,
                    builder: (hovered) => Text(AppHelper.translate('save').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white)),
                  ),
                ),
              ],
            ),
    );
  }

  getMcqOptions({required QuestionModel question, ExamResultAnswerModel? answer}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: (question.mcqOptions ?? []).map((o) {
          McqOptionModel option = o;
          return Row(
            children: [
              SizedBox(width: 25, child: (question.mcqAnswers ?? []).contains(option.id) ? const Icon(Icons.check_circle_outline, color: Colors.green) : null),
              Expanded(
                child: Container(
                  padding: EdgeInsets.all(kSpacing),
                  margin: EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: (answer?.mcqAnswer ?? []).contains(option.id) ? ((question.mcqAnswers ?? []).contains(option.id) ? Colors.green : Colors.redAccent) : Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                  ),
                  child: Text(option.text ?? '', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  getCrosswordAnswer({required QuestionModel question, ExamResultAnswerModel? answer}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate('answer').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
          Text((question.crosswordAnswers ?? []).join(', '), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
          const SizedBox(height: 10),
          Text(AppHelper.translate('student_answer').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
          Wrap(
            children: (answer?.crosswordAnswer ?? []).map((e) {
              return Text(
                '$e${(answer?.crosswordAnswer ?? []).indexOf(e) + 1 >= (answer?.crosswordAnswer ?? []).length ? '' : ', '}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  decoration: (question.crosswordAnswers ?? []).contains(e) ? null : TextDecoration.lineThrough,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  getSubjectivePossibleAnswer({required QuestionModel question, ExamResultAnswerModel? answer}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate('possible_answer').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
          Text((question.subjectivePossibleAnswers ?? []).join(', '), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
          const SizedBox(height: 10),
          Text(AppHelper.translate('student_answer').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
          Text(answer?.subjectiveAnswer ?? '', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                if ((answer?.answerFile ?? '') != '')
                  TextButton.icon(
                    onPressed: () => AppRoutes.pushScreen(
                      context: context,
                      child: PhotoViewWidget(imageUrl: answer?.answerFile ?? ''),
                    ),
                    icon: Icon(Icons.attach_file, color: Theme.of(context).primaryColor, size: 18),
                    label: Text('View Attachment', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor)),
                  ),
                TextButton(
                  onPressed: () => AppModal.show(
                    context: context,
                    builder: (ctx) => setMarkDialog(answer: answer),
                  ),
                  child: Text('Set Mark', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget setMarkDialog({required ExamResultAnswerModel? answer}) {
    TextEditingController textController = TextEditingController();
    textController.text = (answer?.mark ?? 0).toString();
    return Container(
      padding: EdgeInsets.all(kSpacing),
      margin: EdgeInsets.all(5),
      constraints: BoxConstraints(maxWidth: 400),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            decoration: AppDecoration.customInputDecoration(context, hintText: 'mark'),
            style: AppDecoration.inputTextStyle(context),
            controller: textController,
          ),
          const SizedBox(height: 10),
          DynamicButton(
            onTap: () async {
              double? value = double.tryParse(textController.text);

              if (value == null || answer == null) return;
              if (value > (answer.maxMark ?? 0)) return;

              Navigator.pop(context);
              int index = (quizResult?.answers ?? []).indexWhere((element) => element['questionId'] == answer.questionId);
              if (index != -1) {
                answer.mark = value;
                quizResult!.answers![index] = answer.toMap();
                await calculateResult();
                setState(() {});
              }
            },
            backgroundColor: Theme.of(context).primaryColor,
            hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
            isLoading: isLoading,
            builder: (hovered) => Text(AppHelper.translate('save').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
