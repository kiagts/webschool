import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/app_helper.dart'; // Import AppHelper untuk translation

class QuizTakingController extends GetxController with WidgetsBindingObserver {
  final String activityId;
  final String? quizResultId;
  final String classroomId;
  final String programId;
  final BuildContext context;
  final Function(QuizResultModel)? onQuizSubmitted; // New callback

  QuizTakingController({
    required this.activityId,
    required this.quizResultId,
    required this.classroomId,
    required this.programId,
    required this.context,
    this.onQuizSubmitted,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final user = Get.find<UserController>().userData;
  final activeQuizResult = Rxn<QuizResultModel>();
  final quiz = Rxn<Activity>();
  final listAnswer = RxList<QuizResultAnswerModel>([]);
  final questionMap = RxMap<String, QuestionModel>();
  final activePage = RxInt(0);
  final currentQuestion = RxString('');
  final duration = RxInt(0);
  final qDuration = RxInt(0);
  final qProgressValue = RxDouble(0);
  final loading = RxBool(false);
  final warningDialogOpen = RxBool(false);
  final submitAlertDialogOpen = RxBool(false);
  PageController pageController = PageController();
  Timer? timer;
  Timer? questionTimer;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    initData();
  }

  @override
  void onClose() {
    timer?.cancel();
    questionTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    pageController.dispose();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.detached) return;
    if (state == AppLifecycleState.paused && (quiz.value?.quizSuspiciousProtection ?? false) && !warningDialogOpen.value) {
      showSuspiciousActivityDialog();
    }
  }

  Future<void> initData() async {
    loading.value = true;
    try {
      // Fetch user data
      if (user.value?.id == null) {
        AppSnackbar.error(context, AppHelper.translate("user_id_not_found"));
        await Future.delayed(const Duration(seconds: 3));
        context.pop();
        return;
      }

      // Fetch activity (quiz) data
      final activityDoc = await dbRefs.activityRef.doc(activityId).get();
      if (!activityDoc.exists) {
        AppSnackbar.error(context, AppHelper.translate("quiz_does_not_exist"));
        await Future.delayed(const Duration(seconds: 3));
        context.pop();
        return;
      }
      quiz.value = Activity.fromFirebase(activityDoc);

      // Validate quiz availability
      final now = await AppService.getInternetTime() ?? DateTime.now();
      final startTime = quiz.value?.classSchedules?[classroomId]?['startTime']?.toDate();
      final endTime = quiz.value?.classSchedules?[classroomId]?['endTime']?.toDate();
      if (startTime == null || endTime == null || now.isBefore(startTime) || now.isAfter(endTime)) {
        AppSnackbar.error(context, AppHelper.translate("quiz_not_available_time"));
        await Future.delayed(const Duration(seconds: 3));
        context.pop();
        return;
      }

      // Initialize quiz result
      if (quizResultId != null) {
        // Resume existing quiz
        final quizResultDoc = await dbRefs.quizResultRef.doc(quizResultId).get();
        if (!quizResultDoc.exists) {
          AppSnackbar.error(context, AppHelper.translate("quiz_result_not_found"));
          await Future.delayed(const Duration(seconds: 3));
          context.pop();
          return;
        }
        activeQuizResult.value = QuizResultModel.fromFirestore(quizResultDoc);
      } else {
        // Start new quiz
        final maxAttempts = quiz.value?.quizNumberOfAttempt ?? 1;
        final querySnapshot = await dbRefs.quizResultRef.where('userId', isEqualTo: user.value!.id).where('classroomId', isEqualTo: classroomId).where('activityId', isEqualTo: activityId).where('programId', isEqualTo: programId).get();
        final attemptCount = querySnapshot.docs.length;
        if (attemptCount >= maxAttempts) {
          AppSnackbar.error(context, AppHelper.translate("max_quiz_attempts_reached"));
          await Future.delayed(const Duration(seconds: 3));
          context.pop();
          return;
        }
        if (querySnapshot.docs.any((doc) => QuizResultModel.fromFirestore(doc).status != QuizResultStatus.finish)) {
          AppSnackbar.error(context, AppHelper.translate("unfinished_quiz_exists"));
          await Future.delayed(const Duration(seconds: 3));
          context.pop();
          return;
        }

        // Create new quiz result
        activeQuizResult.value = QuizResultModel(
          runningYear: Get.find<InstitutionSettingController>().schoolSetting.value?.runningYear ?? '',
          id: dbRefs.quizResultRef.doc().id,
          userId: user.value!.id,
          activityId: activityId,
          classroomId: classroomId,
          programId: programId,
          questions: quiz.value?.quizQuestions ?? [],
          answers: [],
          status: QuizResultStatus.progress,
          startAt: firestore.Timestamp.fromDate(now),
          endAt: firestore.Timestamp.fromDate(now.add(Duration(minutes: quiz.value?.quizDuration ?? 60))),
          passingGrade: quiz.value?.quizPassingGrade ?? 60,
          questionTimer: quiz.value?.quizQuestionTimer ?? false,
          suspiciousAttempted: 0,
        );
        await dbRefs.quizResultRef.doc(activeQuizResult.value!.id).set(activeQuizResult.value!.toFirestore());
      }

      // Fetch questions
      final listQuestion = await FirebaseService.getItemsByListId<QuestionModel>(
        collectionRef: dbRefs.questionRef,
        listIds: activeQuizResult.value?.questions ?? [],
        fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
      );
      if (listQuestion.isEmpty) {
        AppSnackbar.error(context, AppHelper.translate("quiz_has_no_questions"));
        await Future.delayed(const Duration(seconds: 3));
        context.pop();
        return;
      }

      await Future.wait(
        listQuestion.map((q) async {
          questionMap[q.id] = q;
          await Future.delayed(const Duration(microseconds: 1));
        }),
      );

      // Initialize answers
      listAnswer.value = [...(activeQuizResult.value?.answers ?? []).map((e) => QuizResultAnswerModel.fromMap(e))];

      // Set timers
      if (!(activeQuizResult.value?.questionTimer ?? false)) {
        await getQuizDuration();
      }
      getCurrentQuestion();
      viewQuestionAction();
      loading.value = false;
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate("error_initializing_quiz", args: [e.toString()]));
      loading.value = false;
      await Future.delayed(const Duration(seconds: 3));
      context.pop();
    }
  }

  Future<void> getQuizDuration() async {
    final internetTime = await AppService.getInternetTime();
    if (internetTime == null) {
      AppSnackbar.error(context, AppHelper.translate("no_internet_connection"));
      context.pop();
      return;
    }

    final endTime = activeQuizResult.value?.endAt?.toDate() ?? DateTime.now();
    if (internetTime.isAfter(endTime)) {
      AppSnackbar.error(context, AppHelper.translate("quiz_has_ended"));
      await submitQuiz(force: true);
      return;
    }

    final difference = endTime.difference(internetTime);
    duration.value = difference.inSeconds;
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (loading.value) return;
      duration.value--;
      if (duration.value < 1) {
        timer?.cancel();
        submitQuiz();
      }
    });
  }

  void viewQuestionAction() {
    if (!(activeQuizResult.value?.questions ?? []).asMap().containsKey(activePage.value)) return;
    final activeQuestionId = activeQuizResult.value!.questions![activePage.value];
    final question = questionMap[activeQuestionId];
    if (question == null) return;

    final index = listAnswer.indexWhere((element) => element.questionId == activeQuestionId);
    if (index == -1) {
      listAnswer.add(QuizResultAnswerModel(questionId: activeQuestionId, mcqAnswer: []));
    }

    if (activeQuizResult.value?.questionTimer ?? false) {
      setQuestionTimer();
    }
  }

  void setQuestionTimer() {
    final activeQuestionId = activeQuizResult.value!.questions![activePage.value];
    currentQuestion.value = activeQuestionId;
    final question = questionMap[activeQuestionId];
    if (question == null) return;

    qDuration.value = question.timer ?? 60;
    questionTimer?.cancel();
    questionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (qDuration.value < 1) {
        questionTimer?.cancel();
        if (activePage.value + 1 < (activeQuizResult.value?.questions ?? []).length) {
          next();
        } else {
          submitQuiz();
        }
      } else if (!loading.value) {
        qDuration.value--;
        qProgressValue.value = (qDuration.value / (question.timer ?? 60)).clamp(0.0, 1.0);
      }
    });
  }

  void getCurrentQuestion() {
    if ((activeQuizResult.value?.questions ?? []).isEmpty) return;
    final current = activeQuizResult.value?.currentQuestion;
    if (current != null && activeQuizResult.value!.questions!.contains(current)) {
      activePage.value = activeQuizResult.value!.questions!.indexOf(current);
      currentQuestion.value = current;
    } else {
      currentQuestion.value = activeQuizResult.value!.questions![0];
    }
    pageController.jumpToPage(activePage.value);
  }

  void changePage(int page) {
    if (page >= (activeQuizResult.value?.questions ?? []).length || page < 0) return;
    if (!(activeQuizResult.value?.questionTimer ?? false) && duration.value < 1 && !loading.value) {
      submitQuiz();
      return;
    }
    // Save answers and current question before changing page
    saveAnswer();
    activePage.value = page;
    currentQuestion.value = activeQuizResult.value!.questions![page];
    pageController.jumpToPage(page);
    viewQuestionAction();
  }

  void selectMcqOption({required McqOptionModel option, required QuestionModel question}) async {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      listAnswer.add(QuizResultAnswerModel(questionId: question.id, mcqAnswer: [option.id]));
    } else {
      QuizResultAnswerModel answer = listAnswer[index];
      if (question.questionType == QuestionType.mcqSingleAnswer) {
        answer.mcqAnswer = [option.id];
      } else if (question.questionType == QuestionType.mcqMultipleAnswer) {
        if ((answer.mcqAnswer ?? []).contains(option.id)) {
          answer.mcqAnswer?.remove(option.id);
        } else {
          // Limit to number of correct answers or options
          int maxSelections = question.mcqAnswers?.length ?? question.mcqOptions!.length;
          if ((answer.mcqAnswer?.length ?? 0) < maxSelections) {
            answer.mcqAnswer = [...(answer.mcqAnswer ?? []), option.id];
          } else {
            if (context.mounted) {
              AppSnackbar.error(context, AppHelper.translate("maximum_selections_reached"));
            }
          }
        }
      }
      answer.mcqAnswer = answer.mcqAnswer?.toSet().toList() ?? [];
      listAnswer[index] = answer;
    }
  }

  Future<void> saveCrosswordGrid({required QuestionModel question, required List<List<String>> grid}) async {
    // Encode the grid to JSON string
    String encodedGrid = jsonEncode(grid);

    // 1. Update Local State
    QuizResultAnswerModel? answer = listAnswer.firstWhereOrNull((element) => element.questionId == question.id);

    if (answer != null) {
      answer.crosswordGrid = encodedGrid;
    } else {
      listAnswer.add(
        QuizResultAnswerModel(
          questionId: question.id,
          crosswordGrid: encodedGrid,
        ),
      );
    }

    // 2. Sync with main model
    activeQuizResult.value?.answers = listAnswer.map((e) => e.toMap()).toList();

    // 3. Save to Database
    if (activeQuizResult.value?.id != null) {
      try {
        await dbRefs.quizResultRef.doc(activeQuizResult.value!.id).update({'answers': activeQuizResult.value?.answers});
      } catch (e) {
        debugPrint("Error saving crossword grid: $e");
      }
    }
  }

  void selectCrosswordAnswer({required List crosswordAnswer, required QuestionModel question}) async {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      listAnswer.add(QuizResultAnswerModel(questionId: question.id, mcqAnswer: [], crosswordAnswer: crosswordAnswer));
    } else {
      QuizResultAnswerModel answer = listAnswer[index];
      answer.crosswordAnswer = crosswordAnswer;
      (answer.crosswordAnswer ?? []).toSet().toList();
      listAnswer[index] = answer;
    }
  }

  void selectSubjectiveAnswer({required String subjectiveAnswer, required String subjectiveFile, required QuestionModel question}) async {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      listAnswer.add(QuizResultAnswerModel(questionId: question.id, mcqAnswer: [], crosswordAnswer: [], subjectiveAnswer: subjectiveAnswer, answerFile: subjectiveFile));
    } else {
      QuizResultAnswerModel answer = listAnswer[index];
      answer.subjectiveAnswer = subjectiveAnswer;
      answer.answerFile = subjectiveFile;
      listAnswer[index] = answer;
    }
  }

  void next() {
    if (activePage.value + 1 < (activeQuizResult.value?.questions ?? []).length) {
      changePage(activePage.value + 1);
    }
  }

  void previous() {
    if (activePage.value > 0) {
      changePage(activePage.value - 1);
    }
  }

  void review() {
    final activeQuestionId = activeQuizResult.value!.questions![activePage.value];
    final index = listAnswer.indexWhere((element) => element.questionId == activeQuestionId);
    if (index != -1) {
      final answer = listAnswer[index];
      answer.inReview = !(answer.inReview ?? false);
      listAnswer[index] = answer;
    }
    saveAnswer();
  }

  void saveAnswer() async {
    try {
      activeQuizResult.value?.answers = listAnswer.map((e) => e.toMap()).toList();
      activeQuizResult.value?.currentQuestion = currentQuestion.value;
      await dbRefs.quizResultRef
          .doc(activeQuizResult.value!.id)
          .set(
            activeQuizResult.value!.toFirestore(),
            firestore.SetOptions(merge: true),
          );
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate("failed_to_save_answer", args: [e.toString()]));
    }
  }

  void setSuspiciousAttempt() async {
    final quizTolerance = quiz.value?.quizSuspiciousTolerance ?? 0;
    final userAttempted = activeQuizResult.value?.suspiciousAttempted ?? 0;
    if (quizTolerance < 1) return;
    try {
      if (userAttempted >= quizTolerance) {
        await submitQuiz();
      } else {
        activeQuizResult.value?.suspiciousAttempted = userAttempted + 1;
        await dbRefs.quizResultRef
            .doc(activeQuizResult.value!.id)
            .set(
              activeQuizResult.value!.toFirestore(),
              firestore.SetOptions(merge: true),
            );
      }
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate("failed_update_suspicious", args: [e.toString()]));
    }
  }

  Future<void> showSuspiciousActivityDialog() async {
    if (warningDialogOpen.value) return;
    warningDialogOpen.value = true;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => WillPopScope(
        onWillPop: () async => false,
        child: Dialog(
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.all(20),
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    AppHelper.translate("suspicious_activity_detected"),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.redAccent),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    AppHelper.translate("suspicious_activity_desc"),
                    style: const TextStyle(fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 15),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.grey.shade300),
                    onPressed: () {
                      context.pop();
                      setSuspiciousAttempt();
                    },
                    child: Text(AppHelper.translate("sorry"), style: const TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    warningDialogOpen.value = false;
  }

  Future<void> submitQuiz({bool force = false}) async {
    print('submit Quiz');
    print('isLoading ${loading.value}');

    if (loading.value && force == false) return;
    loading.value = true;

    try {
      double maxTotalMark = 0;
      double totalMark = 0;
      QuizResultPassingStatus? passingStatus;
      bool isValidated = true;

      for (final questionId in activeQuizResult.value?.questions ?? []) {
        final answer = listAnswer.firstWhereOrNull((element) => element.questionId == questionId);
        final question = questionMap[questionId];
        if (question == null || question.mark == null) continue;

        maxTotalMark += question.mark!;

        if (answer != null) {
          answer.maxMark = question.mark;

          if (question.questionType == QuestionType.mcqSingleAnswer) {
            final questionAnswerList = [...(question.mcqAnswers ?? [])];
            final userAnswerList = [...(answer.mcqAnswer ?? [])];
            if (userAnswerList.length != 1 || questionAnswerList.length != 1) {
              answer.mark = 0;
            } else if (const firestore.ListEquality().equals(questionAnswerList, userAnswerList)) {
              totalMark += question.mark!;
              answer.mark = question.mark;
            } else {
              answer.mark = 0;
            }
          } else if (question.questionType == QuestionType.mcqMultipleAnswer) {
            if ((question.mcqAnswers ?? []).isEmpty || (question.mcqOptions ?? []).isEmpty) {
              answer.mark = 0;
            } else {
              final correctAnswers = [...(question.mcqAnswers ?? [])];
              final userAnswers = [...(answer.mcqAnswer ?? [])];
              final validOptions = question.mcqOptions!.map((opt) => opt.id!).toList();
              final filteredUserAnswers = userAnswers.where((a) => validOptions.contains(a)).toList();
              final correctCount = filteredUserAnswers.where((a) => correctAnswers.contains(a)).length;
              final incorrectCount = filteredUserAnswers.where((a) => !correctAnswers.contains(a)).length;
              final markPerCorrect = question.mark! / correctAnswers.length;
              final penaltyPerIncorrect = markPerCorrect;
              answer.mark = ((correctCount * markPerCorrect) - (incorrectCount * penaltyPerIncorrect)).clamp(0.0, question.mark!);
              totalMark += answer.mark!;
            }
          } else if (question.questionType == QuestionType.crossWord) {
            if ((question.crosswordAnswers ?? []).isEmpty) {
              answer.mark = 0;
            } else {
              final numberOfCorrect = (answer.crosswordAnswer ?? []).where((a) => (question.crosswordAnswers ?? []).contains(a)).length;
              final fractionCorrect = numberOfCorrect / question.crosswordAnswers!.length;
              totalMark += question.mark! * fractionCorrect;
              answer.mark = question.mark! * fractionCorrect;
            }
          } else if (question.questionType == QuestionType.subjective) {
            if (question.subjectiveAutoValidate ?? false) {
              if ((question.subjectivePossibleAnswers ?? []).isEmpty) {
                answer.mark = 0;
              } else {
                final userAnswer = answer.subjectiveAnswer?.toLowerCase();
                final isCorrect = userAnswer != null && question.subjectivePossibleAnswers!.contains(userAnswer);
                answer.mark = isCorrect ? question.mark : 0;
                totalMark += answer.mark!;
              }
            } else {
              isValidated = false;
              answer.mark = 0;
            }
          }
        } else {
          listAnswer.add(QuizResultAnswerModel(questionId: questionId, mcqAnswer: [], mark: 0, maxMark: question.mark));
        }
      }

      final markPercentage = (maxTotalMark == 0) ? 0 : (totalMark / maxTotalMark) * 100;
      passingStatus = markPercentage >= (activeQuizResult.value?.passingGrade ?? 0) ? QuizResultPassingStatus.passed : QuizResultPassingStatus.failed;

      final internetTime = await AppService.getInternetTime();
      if (internetTime == null) {
        AppSnackbar.error(context, AppHelper.translate("no_internet_connection"));
        loading.value = false;
        return;
      }

      final difference = internetTime.difference((activeQuizResult.value?.startAt ?? firestore.Timestamp.now()).toDate());
      final spentTime = difference.inSeconds;

      activeQuizResult.value?.answers = listAnswer.map((e) => e.toMap()).toList();
      activeQuizResult.value?.totalMark = totalMark;
      activeQuizResult.value?.maxMark = maxTotalMark;
      activeQuizResult.value?.markPercentage = double.tryParse('$markPercentage') ?? 0;
      activeQuizResult.value?.passingStatus = passingStatus;
      activeQuizResult.value?.finishAt = firestore.Timestamp.fromDate(internetTime);
      activeQuizResult.value?.timeSpent = spentTime;
      activeQuizResult.value?.status = QuizResultStatus.finish;
      activeQuizResult.value?.isValidated = isValidated;

      await dbRefs.quizResultRef
          .doc(activeQuizResult.value!.id)
          .set(
            activeQuizResult.value!.toFirestore(),
            firestore.SetOptions(merge: true),
          );

      // Invoke callback with updated QuizResultModel
      if (onQuizSubmitted != null && activeQuizResult.value != null) {
        onQuizSubmitted!(activeQuizResult.value!);
      }

      if (context.mounted) {
        if (warningDialogOpen.value || submitAlertDialogOpen.value) {
          context.pop();
        }
        context.pop();
      }
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate("failed_to_submit_quiz", args: [e.toString()]));
      loading.value = false;
    }

    AcademyService.setActivityRelationNoTimer(
      studentIds: [user.value?.id ?? ''],
      programId: programId,
      activityId: quiz.value?.id ?? 'xxx',
      classroomId: classroomId,
    );
  }
}
