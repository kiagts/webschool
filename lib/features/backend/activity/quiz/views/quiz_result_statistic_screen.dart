import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/Get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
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
  bool isLoading = false;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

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
    // TODO: implement initState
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
          : SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing),
              child: Column(
                children: [
                  infoRow(title: 'Student', description: widget.student.name ?? ''),
                  infoRow(
                    title: 'Start At',
                    description: AppHelper.dateFormat(timestamp: quizResult?.startAt, format: 'dd MMMM yyyy hh:mm a'),
                  ),
                  infoRow(
                    title: 'Finish At',
                    description: AppHelper.dateFormat(timestamp: quizResult?.finishAt, format: 'dd MMMM yyyy hh:mm a'),
                  ),
                  infoRow(title: 'Time Spent', description: AppHelper.formatCountDown(quizResult?.timeSpent ?? 0)),
                  infoRow(title: 'Attempt', description: '${(quizResult?.answers ?? []).length}/${(quizResult?.questions ?? []).length} questions'),
                  infoRow(title: 'Passing Grade', description: '${quizResult?.passingGrade}%'),
                  infoRow(title: 'Suspicious', description: '${quizResult?.suspiciousAttempted}'),
                  infoRow(title: 'Mark', description: '${quizResult == null ? '' : getMarkPercentage(quizResult!)}% (${quizResult == null ? '' : getMarkByTotalMark(quizResult!)})'),
                  Container(
                    padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    decoration: BoxDecoration(
                      color: quizResult == null ? Theme.of(context).colorScheme.onSurface.withOpacity(0.1) : getStatusColor(quizResult!),
                      borderRadius: BorderRadiusGeometry.circular(20),
                    ),
                    child: Text(quizResult == null ? '' : getResultStatus(quizResult!), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontSize: 12)),
                  ),

                  Divider(height: 25, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                  ...questions.map((q) {
                    Map<String, dynamic>? answerData = (quizResult?.answers ?? []).firstWhere((element) => element['questionId'] == q.id, orElse: () => null);
                    ExamResultAnswerModel? answer;
                    if (answerData != null) {
                      answer = ExamResultAnswerModel.fromMap(answerData);
                    }
                    return Container(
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
                    );
                  }),
                ],
              ),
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
                  child: Text(
                    option.text ?? '',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400),
                  ),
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
          Text((question.crosswordAnswers ?? []).join(', '), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Text(AppHelper.translate('student_answer').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
          Wrap(
            children: (answer?.crosswordAnswer ?? []).map((e) {
              return Text(
                '$e${(answer?.crosswordAnswer ?? []).indexOf(e) + 1 >= (answer?.crosswordAnswer ?? []).length ? '' : ', '}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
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
          Text((question.subjectivePossibleAnswers ?? []).join(', '), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400)),
          const SizedBox(height: 10),
          Text(AppHelper.translate('student_answer').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400)),
          Text(answer?.subjectiveAnswer ?? '', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400)),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                if ((answer?.answerFile ?? '') != '')
                  TextButton.icon(
                    onPressed: () => AppRoutes.pushGlobalScreen(
                      child: PhotoViewWidget(imageUrl: answer?.answerFile ?? ''),
                    ),
                    icon: Icon(Icons.attach_file, color: Theme.of(context).primaryColor, size: 18),
                    label: Text(
                      'View Attachment',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color getStatusColor(QuizResultModel result) {
    if (result.status == QuizResultStatus.finish) {
      if (result.isValidated ?? false) {
        if (result.passingStatus == QuizResultPassingStatus.passed) {
          return Colors.green;
        } else {
          return Colors.redAccent;
        }
      } else {
        return Colors.amber;
      }
    } else {
      return Colors.grey;
    }
  }

  String getMarkPercentage(QuizResultModel result) {
    if (result.isValidated ?? false) {
      return (result.markPercentage ?? 0).toStringAsFixed(1);
    } else {
      return '0';
    }
  }

  String getMarkByTotalMark(QuizResultModel result) {
    if (result.isValidated ?? false) {
      return '${(result.totalMark ?? 0).toStringAsFixed(1)}/${(result.maxMark ?? 0).toStringAsFixed(1)}';
    } else {
      return '0/0';
    }
  }

  String getResultStatus(QuizResultModel result) {
    if (result.status == QuizResultStatus.finish) {
      if (result.isValidated ?? false) {
        return result.passingStatus == QuizResultPassingStatus.passed ? AppHelper.translate('passed').toSentenceCase() : AppHelper.translate('failed').toSentenceCase();
      } else {
        return AppHelper.translate('need_validation').toTitleCase();
      }
    } else {
      return result.status == QuizResultStatus.progress ? AppHelper.translate('on_progress').toSentenceCase() : AppHelper.translate('pending').toSentenceCase();
    }
  }

  Widget infoRow({required String title, required String description}) => Row(
    mainAxisSize: MainAxisSize.max,
    mainAxisAlignment: MainAxisAlignment.start,
    children: [
      Expanded(
        flex: 2,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Text(title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400)),
        ),
      ),
      Expanded(
        flex: 5,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Text(
            ': $description',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400, fontStyle: FontStyle.italic),
          ),
        ),
      ),
    ],
  );
}
