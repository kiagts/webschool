import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import '../components/crossword_question_quiz_start.dart';
import '../components/mcq_question_quiz_start.dart';
import '../components/subjective_question_quiz_start.dart';
import '../controllers/quiz_taking_controller.dart';

class QuizTakingScreen extends StatefulWidget {
  final String activityId;
  final String? quizResultId;
  final String classroomId;
  final String programId;
  final Function(QuizResultModel)? onQuizSubmitted; // New callback

  const QuizTakingScreen({
    super.key,
    required this.activityId,
    required this.quizResultId,
    required this.classroomId,
    required this.programId,
    this.onQuizSubmitted,
  });

  @override
  State<QuizTakingScreen> createState() => _QuizTakingScreenState();
}

class _QuizTakingScreenState extends State<QuizTakingScreen> with WidgetsBindingObserver {
  late final QuizTakingController controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller = Get.put(
      QuizTakingController(
        activityId: widget.activityId,
        quizResultId: widget.quizResultId,
        classroomId: widget.classroomId,
        programId: widget.programId,
        context: context,
        onQuizSubmitted: widget.onQuizSubmitted, // Pass callback to controller
      ),
      tag: widget.quizResultId ?? widget.activityId,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Get.delete<QuizTakingController>(tag: widget.quizResultId ?? widget.activityId);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.inactive || state == AppLifecycleState.detached) return;

    final isBackground = state == AppLifecycleState.hidden || state == AppLifecycleState.paused;

    if (isBackground) {
      if (controller.quiz.value?.quizSuspiciousProtection ?? false) {
        showCheatingNotification();
      }
    }
  }

  void showCheatingNotification() async {
    if (controller.warningDialogOpen.value) return;
    controller.warningDialogOpen.value = true;

    await AppModal.show(
      context: context,
      builder: (context) {
        return WillPopScope(
          onWillPop: () async => false,
          child: Container(
            padding: const EdgeInsets.all(20),
            constraints: BoxConstraints(maxWidth: 600),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Image.asset("assets/images/raster/red_flag.png"),
                const SizedBox(height: 10),
                Text(
                  'Suspicious Activity Detected!',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 5),
                Text(
                  'You did suspicious activity in this quiz. If you repeat this activity again, your data will be submitted automatically or You will be disqualified',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.redAccent),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 15),
                DynamicButton(
                  backgroundColor: Theme.of(context).primaryColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.6),
                  onTap: () {
                    Navigator.pop(context);
                    controller.setSuspiciousAttempt();
                  },
                  builder: (isHovered) => Text(
                    'Sorry',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    controller.warningDialogOpen.value = false;
  }

  Widget viewQuestion(QuestionModel question) {
    if (question.questionType == QuestionType.mcqMultipleAnswer || question.questionType == QuestionType.mcqSingleAnswer) {
      return McqQuestionQuizStart(controller: controller, question: question);
    } else if (question.questionType == QuestionType.crossWord) {
      return CrosswordQuestionQuizStart(controller: controller, question: question);
    } else if (question.questionType == QuestionType.subjective) {
      return SubjectiveQuestionQuizStart(controller: controller, question: question);
    }
    return const SizedBox();
  }

  Widget questionsList() {
    return Obx(
      () => SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.all(kSpacing),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
          ),
          child: Column(
            children: [
              Text('Question List', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 17)),
              Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              Wrap(
                runSpacing: 8,
                spacing: 8,
                children: (controller.activeQuizResult.value?.questions ?? []).asMap().entries.map((entry) {
                  final index = entry.key;
                  final questionId = entry.value;
                  final answer = controller.listAnswer.firstWhereOrNull((element) => element.questionId == questionId);
                  return InkWell(
                    hoverColor: Colors.transparent,
                    splashColor: Colors.transparent,
                    onTap: () {
                      if (!(controller.activeQuizResult.value?.questionTimer ?? false)) {
                        controller.changePage(index);
                      }
                    },
                    child: Container(
                      height: 50,
                      width: 50,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: getQuestionListColor(answer),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: FittedBox(
                        child: Text(
                          '${index + 1}',
                          style: Theme.of(context).textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color getQuestionListColor(ExamResultAnswerModel? answer) {
    if (answer == null) return Theme.of(context).canvasColor;
    if (answer.inReview ?? false) return Colors.amber;
    if ((answer.mcqAnswer ?? []).isNotEmpty) return Colors.green;
    if ((answer.crosswordAnswer ?? []).isNotEmpty) return Colors.green;
    if ((answer.subjectiveAnswer ?? '') != '' || (answer.answerFile ?? '') != '') return Colors.green;
    return Theme.of(context).canvasColor;
  }

  Widget bottomButton() {
    if ((controller.activeQuizResult.value?.questions ?? []).isEmpty || controller.quiz.value == null) {
      return const SizedBox(height: 60, child: LoadingAnimationWidget());
    }

    final activeQuestionId = controller.activeQuizResult.value!.questions![controller.activePage.value];
    final answer = controller.listAnswer.firstWhereOrNull((element) => element.questionId == activeQuestionId);
    return Row(
      mainAxisSize: MainAxisSize.max,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: kSpacing / 2,
      children: [
        if (!(controller.activeQuizResult.value?.questionTimer ?? false)) ...[
          DynamicButton(
            onTap: controller.activePage.value == 0 ? null : controller.previous,
            backgroundColor: controller.activePage.value == 0 ? Colors.grey.shade300 : Theme.of(context).colorScheme.primary,
            hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
            minimumSize: const Size(40, 40),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EvaIcons.arrowBackOutline, color: Colors.white),
                const SizedBox(width: 8),
                Text('Prev', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white)),
              ],
            ),
          ),
          DynamicButton(
            onTap: controller.review,
            backgroundColor: (answer?.inReview ?? false) ? Colors.redAccent : Colors.amber,
            hoverColor: (answer?.inReview ?? false) ? Colors.redAccent.withOpacity(0.8) : Colors.amber.withOpacity(0.8),
            minimumSize: const Size(40, 40),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EvaIcons.eye, color: Colors.white),
                const SizedBox(width: 8),
                Text((answer?.inReview ?? false) ? 'UnReview' : 'Review', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white)),
              ],
            ),
          ),
          DynamicButton(
            onTap: () => showModalBottomSheet(
              context: context,
              builder: (context) => questionsList(),
            ),
            backgroundColor: Colors.blueAccent,
            hoverColor: Colors.blueAccent.withOpacity(0.8),
            builder: (isHovered) => Icon(EvaIcons.questionMark, color: Colors.white),
            minimumSize: const Size(40, 40), // Adjusted for icon-only button
          ),
        ],
        if (controller.activePage.value + 1 < (controller.activeQuizResult.value?.questions ?? []).length) ...[
          DynamicButton(
            onTap: controller.next,
            backgroundColor: Theme.of(context).colorScheme.primary,
            hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
            minimumSize: const Size(40, 40),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Next', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white)),
                const SizedBox(width: 8),
                Icon(EvaIcons.arrowForwardOutline, color: Colors.white),
              ],
            ),
          ),
        ] else ...[
          DynamicButton(
            onTap: () async {
              controller.submitAlertDialogOpen.value = true;
              await showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => AlertDialog(
                  title: Text(AppHelper.translate('finish_quiz').toTitleCase()),
                  content: Text(AppHelper.translate('are_you_sure_want_finish_this_quiz').toTitleCase()),
                  actions: [
                    TextButton(
                      child: Text(AppHelper.translate('cancel').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Colors.grey)),
                      onPressed: () => context.pop(),
                    ),
                    TextButton(
                      child: Text(AppHelper.translate('yes').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.primary)),
                      onPressed: () {
                        controller.submitQuiz();
                        context.pop();
                      },
                    ),
                  ],
                ),
              );
              controller.submitAlertDialogOpen.value = false;
            },
            backgroundColor: Colors.green,
            hoverColor: Colors.green.withOpacity(0.8),
            minimumSize: const Size(40, 40),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Submit', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white)),
                const SizedBox(width: 8),
                Icon(EvaIcons.checkmark, color: Colors.white),
              ],
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async => false,
      child: Obx(
        () => LoadingOverlay(
          isLoading: controller.loading.value,
          color: Colors.white,
          progressIndicator: SizedBox(
            width: double.infinity,
            height: double.infinity,
            child: Scaffold(
              backgroundColor: Theme.of(context).cardColor,
              body: LoadingAnimationWidget(),
            ),
          ),
          child: Scaffold(
            backgroundColor: Theme.of(context).cardColor,
            body: SafeArea(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${controller.activePage.value + 1}/${(controller.activeQuizResult.value?.questions ?? []).length}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        Obx(() {
                          final question = controller.questionMap[controller.currentQuestion.value];
                          return Text(
                            '${QuestionModel.questionTypeText(question?.questionType)}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          );
                        }),
                        Container(
                          padding: const EdgeInsets.all(kSpacing),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EvaIcons.clockOutline, color: Colors.white, size: 18),
                              SizedBox(width: 6),
                              Text(
                                AppHelper.formatCountDown(
                                  controller.activeQuizResult.value?.questionTimer ?? false ? controller.qDuration.value : controller.duration.value,
                                ),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: kSpacing),
                    if (controller.activeQuizResult.value?.questionTimer ?? false)
                      Obx(
                        () => Padding(
                          padding: const EdgeInsets.only(bottom: kSpacing),
                          child: LinearPercentIndicator(
                            padding: EdgeInsets.zero,
                            linearGradient: LinearGradient(
                              colors: [
                                Theme.of(context).colorScheme.primary,
                                Theme.of(context).colorScheme.primary.withOpacity(0.4),
                              ],
                            ),
                            backgroundColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                            percent: controller.qProgressValue.value.clamp(0.0, 1.0),
                            barRadius: const Radius.circular(10),
                            lineHeight: 4,
                            clipLinearGradient: true,
                          ),
                        ),
                      ),
                    Expanded(
                      child: PageView(
                        controller: controller.pageController,
                        physics: const NeverScrollableScrollPhysics(),
                        children: (controller.activeQuizResult.value?.questions ?? []).map((questionId) {
                          final question = controller.questionMap[questionId];
                          if (question == null) return const LoadingAnimationWidget();
                          return viewQuestion(question);
                        }).toList(),
                      ),
                    ),
                    SizedBox(height: kSpacing),
                    bottomButton(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
