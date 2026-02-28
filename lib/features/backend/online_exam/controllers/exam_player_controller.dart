import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart'; // UPDATED IMPORT
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ExamPlayerController extends GetxController with WidgetsBindingObserver {
  final String examId;
  final String? examResultId;
  final String classroomId;
  final String examEventId;
  final BuildContext context;
  final Function(ExamResultModel)? onExamSubmitted;

  ExamPlayerController({
    required this.examId,
    required this.examResultId,
    required this.classroomId,
    required this.examEventId,
    required this.context,
    this.onExamSubmitted,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final user = Get.find<UserController>().userData;

  final activeExamResult = Rxn<ExamResultModel>();
  final exam = Rxn<OnlineExamModel>(); // UPDATED RX TYPE
  final listAnswer = RxList<ExamResultAnswerModel>([]);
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
    // UPDATED: Changed quizSuspiciousProtection to enableSuspiciousProtection
    if (state == AppLifecycleState.paused && (exam.value?.enableSuspiciousProtection ?? false) && !warningDialogOpen.value) {
      showSuspiciousActivityDialog();
    }
  }

  Future<void> initData() async {
    loading.value = true;
    try {
      if (user.value?.id == null) {
        AppSnackbar.error(context, 'User ID not found');
        await Future.delayed(Duration(seconds: 3));
        context.pop();
        return;
      }

      final examDoc = await dbRefs.onlineExamRef.doc(examId).get();
      if (!examDoc.exists) {
        AppSnackbar.error(context, 'Exam does not exist');
        await Future.delayed(Duration(seconds: 3));
        context.pop();
        return;
      }

      // UPDATED: Use OnlineExamModel.fromFirestore
      exam.value = OnlineExamModel.fromFirestore(examDoc);

      final now = await AppService.getInternetTime() ?? DateTime.now();

      // UPDATED: Access classSchedules and ExamTimeWindow objects
      final startTime = exam.value?.classSchedules[classroomId]?.start;
      final endTime = exam.value?.classSchedules[classroomId]?.end;

      if (startTime == null || endTime == null || now.isBefore(startTime) || now.isAfter(endTime)) {
        AppSnackbar.error(context, 'Exam is not available at this time');
        await Future.delayed(Duration(seconds: 3));
        context.pop();
        return;
      }

      if (examResultId != null) {
        final examResultDoc = await dbRefs.examResultsRef.doc(examResultId).get();
        if (!examResultDoc.exists) {
          AppSnackbar.error(context, 'Exam result not found');
          await Future.delayed(Duration(seconds: 3));
          context.pop();
          return;
        }
        activeExamResult.value = ExamResultModel.fromFirestore(examResultDoc);
      } else {
        final maxAttempts = exam.value?.maxAttempts ?? 1;

        final querySnapshot = await dbRefs.examResultsRef.where('studentId', isEqualTo: user.value!.id).where('classroomId', isEqualTo: classroomId).where('examId', isEqualTo: examId).where('examEventId', isEqualTo: examEventId).get();

        // Map docs to a list of ExamResultModels
        final existingResults = querySnapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();

        // 1. Check if there is already an active/unfinished exam
        final activeResult = existingResults.firstWhereOrNull((r) => r.status == ExamResultStatus.working || r.status == ExamResultStatus.paused || r.status == ExamResultStatus.pending);

        if (activeResult != null) {
          // Resume the active exam instead of creating a new one or throwing an error
          activeExamResult.value = activeResult;
        } else {
          // 2. No active exam exists. Check if they are allowed to start a new attempt.
          if (existingResults.length >= maxAttempts) {
            AppSnackbar.error(context, 'Maximum exam attempts reached');
            await Future.delayed(Duration(seconds: 3));
            context.pop();
            return;
          }

          // 3. User is allowed to start a new exam. Initialize it.
          final durationMinutes = exam.value?.durationMinutes ?? 60;

          activeExamResult.value = ExamResultModel(
            runningYear: Get.find<InstitutionSettingController>().schoolSetting.value?.runningYear ?? '',
            id: dbRefs.examResultsRef.doc().id,
            studentId: user.value!.id ?? '',
            examId: examId,
            classroomId: classroomId,
            examEventId: examEventId,
            questions: exam.value?.questions ?? [],
            answers: [],
            status: ExamResultStatus.working,
            startAt: firestore.Timestamp.fromDate(now),
            endAt: firestore.Timestamp.fromDate(now.add(Duration(minutes: durationMinutes))),
            durationMinutes: durationMinutes,
            passingGrade: exam.value?.passingGrade ?? 60,
            suspiciousAttempts: 0,
          );

          await dbRefs.examResultsRef.doc(activeExamResult.value!.id).set(activeExamResult.value!.toFirestore());
        }
      }

      final listQuestion = await FirebaseService.getItemsByListId<QuestionModel>(
        collectionRef: dbRefs.questionRef,
        listIds: activeExamResult.value?.questions.map((e) => e.toString()).toList() ?? [],
        fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
      );

      if (listQuestion.isEmpty) {
        AppSnackbar.error(context, 'Exam has no questions');
        await Future.delayed(Duration(seconds: 3));
        context.pop();
        return;
      }

      await Future.wait(
        listQuestion.map((q) async {
          questionMap[q.id] = q;
          await Future.delayed(Duration(microseconds: 1));
        }),
      );

      listAnswer.value = [...(activeExamResult.value?.answers ?? [])];

      await getExamDuration();

      getCurrentQuestion();
      viewQuestionAction();
      loading.value = false;
    } catch (e) {
      AppSnackbar.error(context, 'Error initializing exam: $e');
      loading.value = false;
      await Future.delayed(Duration(seconds: 3));
      context.pop();
    }
  }

  Future<void> getExamDuration() async {
    final internetTime = await AppService.getInternetTime();
    if (internetTime == null) {
      AppSnackbar.error(context, 'No internet connection');
      context.pop();
      return;
    }

    final endTime = activeExamResult.value?.endAt?.toDate() ?? DateTime.now();
    if (internetTime.isAfter(endTime)) {
      AppSnackbar.error(context, 'Exam has ended');
      await submitExam(force: true);
      return;
    }

    final difference = endTime.difference(internetTime);
    duration.value = difference.inSeconds;

    timer?.cancel();
    timer = Timer.periodic(Duration(seconds: 1), (_) {
      if (loading.value) return;
      duration.value--;

      activeExamResult.value?.remainingSeconds = duration.value;

      if (duration.value < 1) {
        timer?.cancel();
        submitExam();
      }
    });
  }

  void viewQuestionAction() {
    if (!(activeExamResult.value?.questions ?? []).asMap().containsKey(activePage.value)) return;
    final activeQuestionId = activeExamResult.value!.questions[activePage.value];
    final question = questionMap[activeQuestionId];
    if (question == null) return;

    final index = listAnswer.indexWhere((element) => element.questionId == activeQuestionId);
    if (index == -1) {
      listAnswer.add(ExamResultAnswerModel(questionId: activeQuestionId, mcqAnswer: []));
    }
  }

  void getCurrentQuestion() {
    if ((activeExamResult.value?.questions ?? []).isEmpty) return;
    final current = activeExamResult.value?.currentQuestionId;
    if (current != null && current.isNotEmpty && activeExamResult.value!.questions.contains(current)) {
      activePage.value = activeExamResult.value!.questions.indexOf(current);
      currentQuestion.value = current;
    } else {
      currentQuestion.value = activeExamResult.value!.questions[0];
    }
    pageController.jumpToPage(activePage.value);
  }

  void changePage(int page) {
    if (page >= (activeExamResult.value?.questions ?? []).length || page < 0) return;
    if (duration.value < 1 && !loading.value) {
      submitExam();
      return;
    }

    saveAnswer();
    activePage.value = page;
    currentQuestion.value = activeExamResult.value!.questions[page];
    pageController.jumpToPage(page);
    viewQuestionAction();
  }

  void selectMcqOption({required McqOptionModel option, required QuestionModel question}) async {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      listAnswer.add(ExamResultAnswerModel(questionId: question.id, mcqAnswer: [option.id]));
    } else {
      ExamResultAnswerModel answer = listAnswer[index];
      if (question.questionType == QuestionType.mcqSingleAnswer) {
        answer.mcqAnswer = [option.id];
      } else if (question.questionType == QuestionType.mcqMultipleAnswer) {
        if ((answer.mcqAnswer).contains(option.id)) {
          answer.mcqAnswer.remove(option.id);
        } else {
          int maxSelections = question.mcqAnswers?.length ?? question.mcqOptions!.length;
          if ((answer.mcqAnswer.length) < maxSelections) {
            answer.mcqAnswer = [...(answer.mcqAnswer), option.id];
          } else {
            if (context.mounted) {
              AppSnackbar.error(context, 'Maximum selections reached');
            }
          }
        }
      }
      answer.mcqAnswer = answer.mcqAnswer.toSet().toList();
      listAnswer[index] = answer;
    }
  }

  void selectSubjectiveAnswer({required String subjectiveAnswer, required String subjectiveFile, required QuestionModel question}) async {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      listAnswer.add(ExamResultAnswerModel(questionId: question.id, mcqAnswer: [], subjectiveAnswer: subjectiveAnswer, answerFile: subjectiveFile));
    } else {
      ExamResultAnswerModel answer = listAnswer[index];
      answer.subjectiveAnswer = subjectiveAnswer;
      answer.answerFile = subjectiveFile;
      listAnswer[index] = answer;
    }
  }

  // ==========================================
  // TAMBAHAN: FUNGSI SELECT CROSSWORD ANSWER
  // ==========================================
  void selectCrosswordAnswer({required List<dynamic> answer, required String grid, required QuestionModel question}) async {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      listAnswer.add(
        ExamResultAnswerModel(
          questionId: question.id,
          mcqAnswer: [],
          crosswordAnswer: answer,
          crosswordGrid: grid,
        ),
      );
    } else {
      ExamResultAnswerModel ans = listAnswer[index];
      ans.crosswordAnswer = answer;
      ans.crosswordGrid = grid;
      listAnswer[index] = ans;
    }
  }

  void next() {
    if (activePage.value + 1 < (activeExamResult.value?.questions ?? []).length) {
      changePage(activePage.value + 1);
    }
  }

  void previous() {
    if (activePage.value > 0) {
      changePage(activePage.value - 1);
    }
  }

  void review() {
    final activeQuestionId = activeExamResult.value!.questions[activePage.value];
    final index = listAnswer.indexWhere((element) => element.questionId == activeQuestionId);
    if (index != -1) {
      final answer = listAnswer[index];
      answer.inReview = !answer.inReview;
      listAnswer[index] = answer;
    }
    saveAnswer();
  }

  void saveAnswer() async {
    try {
      activeExamResult.value?.answers = listAnswer.toList();
      activeExamResult.value?.currentQuestionId = currentQuestion.value;
      await dbRefs.examResultsRef
          .doc(activeExamResult.value!.id)
          .set(
            activeExamResult.value!.toFirestore(),
            firestore.SetOptions(merge: true),
          );
    } catch (e) {
      AppSnackbar.error(context, 'Failed to save answer: $e');
    }
  }

  void setSuspiciousAttempt() async {
    // UPDATED: Changed quizSuspiciousTolerance to suspiciousTolerance
    final quizTolerance = exam.value?.suspiciousTolerance ?? 0;
    final userAttempted = activeExamResult.value?.suspiciousAttempts ?? 0;
    if (quizTolerance < 1) return;

    try {
      if (userAttempted >= quizTolerance) {
        await submitExam(force: true);
      } else {
        activeExamResult.value?.suspiciousAttempts = userAttempted + 1;
        await dbRefs.examResultsRef
            .doc(activeExamResult.value!.id)
            .set(
              activeExamResult.value!.toFirestore(),
              firestore.SetOptions(merge: true),
            );
      }
    } catch (e) {
      AppSnackbar.error(context, 'Failed to update suspicious attempt: $e');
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
              padding: EdgeInsets.all(20),
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    'Suspicious Activity Detected!',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.redAccent),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 5),
                  Text(
                    'You did suspicious activity in this exam. If you repeat this activity again, your data will be submitted automatically or you will be disqualified',
                    style: TextStyle(fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 15),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.grey.shade300),
                    onPressed: () {
                      context.pop();
                      setSuspiciousAttempt();
                    },
                    child: Text('Sorry', style: TextStyle(color: Colors.white)),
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

  Future<void> submitExam({bool force = false}) async {
    if (loading.value && force == false) return;
    loading.value = true;

    try {
      double maxTotalMark = 0;
      double totalMark = 0;
      ExamPassingStatus passingStatus;
      bool isValidated = true;

      for (final questionId in activeExamResult.value?.questions ?? []) {
        final answer = listAnswer.firstWhereOrNull((element) => element.questionId == questionId);
        final question = questionMap[questionId];
        if (question == null || question.mark == null) continue;

        maxTotalMark += question.mark!;

        if (answer != null) {
          answer.maxMark = question.mark!;

          if (question.questionType == QuestionType.mcqSingleAnswer) {
            final questionAnswerList = [...(question.mcqAnswers ?? [])];
            final userAnswerList = [...(answer.mcqAnswer)];
            if (userAnswerList.length != 1 || questionAnswerList.length != 1) {
              answer.mark = 0;
              answer.isCorrect = false;
            } else if (const firestore.ListEquality().equals(questionAnswerList, userAnswerList)) {
              totalMark += question.mark!;
              answer.mark = question.mark!;
              answer.isCorrect = true;
            } else {
              answer.mark = 0;
              answer.isCorrect = false;
            }
          } else if (question.questionType == QuestionType.mcqMultipleAnswer) {
            if ((question.mcqAnswers ?? []).isEmpty || (question.mcqOptions ?? []).isEmpty) {
              answer.mark = 0;
              answer.isCorrect = false;
            } else {
              final correctAnswers = [...(question.mcqAnswers ?? [])];
              final userAnswers = [...(answer.mcqAnswer)];
              final validOptions = question.mcqOptions!.map((opt) => opt.id!).toList();
              final filteredUserAnswers = userAnswers.where((a) => validOptions.contains(a)).toList();

              final correctCount = filteredUserAnswers.where((a) => correctAnswers.contains(a)).length;
              final incorrectCount = filteredUserAnswers.where((a) => !correctAnswers.contains(a)).length;
              final markPerCorrect = question.mark! / correctAnswers.length;
              final penaltyPerIncorrect = markPerCorrect;

              answer.mark = ((correctCount * markPerCorrect) - (incorrectCount * penaltyPerIncorrect)).clamp(0.0, question.mark!);
              totalMark += answer.mark;
              answer.isCorrect = (answer.mark == question.mark!);
            }
          }
          // ==========================================
          // TAMBAHAN: LOGIKA PENILAIAN CROSSWORD
          // ==========================================
          else if (question.questionType == QuestionType.crossWord) {
            final questionAnswerList = [...(question.crosswordAnswers ?? [])]; // Asumsi model QuestionModel Anda menggunakan field ini
            final userAnswerList = [...(answer.crosswordAnswer)];

            if (const firestore.ListEquality().equals(questionAnswerList, userAnswerList)) {
              totalMark += question.mark!;
              answer.mark = question.mark!;
              answer.isCorrect = true;
            } else {
              answer.mark = 0;
              answer.isCorrect = false;
            }
          } else if (question.questionType == QuestionType.subjective) {
            if (question.subjectiveAutoValidate ?? false) {
              if ((question.subjectivePossibleAnswers ?? []).isEmpty) {
                answer.mark = 0;
                answer.isCorrect = false;
              } else {
                final userAnswerText = answer.subjectiveAnswer.toLowerCase();
                final isCorrect = question.subjectivePossibleAnswers!.contains(userAnswerText);
                answer.mark = isCorrect ? question.mark! : 0;
                answer.isCorrect = isCorrect;
                totalMark += answer.mark;
              }
            } else {
              isValidated = false;
              answer.mark = 0;
              answer.isCorrect = false;
            }
          }
        } else {
          listAnswer.add(ExamResultAnswerModel(questionId: questionId, mcqAnswer: [], mark: 0, maxMark: question.mark!));
        }
      }

      final markPercentage = (maxTotalMark == 0) ? 0 : (totalMark / maxTotalMark) * 100;
      passingStatus = markPercentage >= (activeExamResult.value?.passingGrade ?? 0) ? ExamPassingStatus.passed : ExamPassingStatus.failed;

      final internetTime = await AppService.getInternetTime();
      if (internetTime == null) {
        AppSnackbar.error(context, 'No internet connection');
        loading.value = false;
        return;
      }

      final difference = internetTime.difference((activeExamResult.value?.startAt ?? firestore.Timestamp.now()).toDate());
      final spentTime = difference.inSeconds;

      activeExamResult.value?.answers = listAnswer.toList();
      activeExamResult.value?.totalMark = totalMark;
      activeExamResult.value?.maxMark = maxTotalMark;
      activeExamResult.value?.markPercentage = double.tryParse('$markPercentage') ?? 0;
      activeExamResult.value?.passingStatus = passingStatus;
      activeExamResult.value?.finishAt = firestore.Timestamp.fromDate(internetTime);
      activeExamResult.value?.timeSpentSeconds = spentTime;
      activeExamResult.value?.status = force && duration.value < 1 ? ExamResultStatus.auto_submitted : ExamResultStatus.submitted;
      activeExamResult.value?.isValidated = isValidated;
      activeExamResult.value?.isGraded = isValidated;

      await dbRefs.examResultsRef
          .doc(activeExamResult.value!.id)
          .set(
            activeExamResult.value!.toFirestore(),
            firestore.SetOptions(merge: true),
          );

      if (onExamSubmitted != null && activeExamResult.value != null) {
        onExamSubmitted!(activeExamResult.value!);
      }

      if (context.mounted) {
        if (warningDialogOpen.value || submitAlertDialogOpen.value) {
          context.pop();
        }
        context.pop();
      }
    } catch (e) {
      AppSnackbar.error(context, 'Failed to submit exam: $e');
      loading.value = false;
    }

    AcademyService.setActivityRelationNoTimer(
      studentIds: [user.value?.id ?? ''],
      programId: examEventId,
      activityId: examId,
      classroomId: classroomId,
    );
  }
}
