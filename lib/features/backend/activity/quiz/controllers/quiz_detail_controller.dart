import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/activity/quiz/views/quiz_taking_screen.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class QuizDetailController extends GetxController {
  final Activity activity;
  final String classroomId;
  final String programId;
  final BuildContext context;

  QuizDetailController({
    required this.activity,
    required this.classroomId,
    required this.programId,
    required this.context,
  });

  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxList<QuizResultModel> quizResults = <QuizResultModel>[].obs;
  final RxBool isFetchingQuizResults = true.obs;
  final RxBool canStartQuiz = false.obs;
  final Rxn<UserModel> user = Get.find<UserController>().userData;
  final TextEditingController token = TextEditingController();
  final RxBool verifyLoading = false.obs;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  @override
  void onInit() {
    super.onInit();
    if (activity.type != ActivityType.quiz) {
      errorMessage.value = 'Invalid activity type';
      AppSnackbar.error(context, errorMessage.value);
      return;
    }
    if (user.value?.role == 'student') {
      // FIX: Only call fetchQuizResults.
      // validateQuizAvailability will be called internally after data is loaded.
      fetchQuizResults();
    }
    isLoading.value = false;
  }

  @override
  void onClose() {
    token.dispose();
    super.onClose();
  }

  Future<void> fetchQuizResults() async {
    if (user.value?.id == null) {
      errorMessage.value = 'User ID not found';
      AppSnackbar.error(context, errorMessage.value);
      return;
    }
    isFetchingQuizResults.value = true;
    try {
      final querySnapshot = await dbRefs.quizResultRef
          .where('userId', isEqualTo: user.value!.id)
          .where('classroomId', isEqualTo: classroomId)
          .where('activityId', isEqualTo: activity.id)
          .where(
            'programId',
            isEqualTo: programId,
          )
          .get();
      List<QuizResultModel> results = querySnapshot.docs.map((doc) => QuizResultModel.fromFirestore(doc)).toList();
      results.sort((a, b) => (a.startAt ?? Timestamp.now()).compareTo(b.startAt ?? Timestamp.now()));

      quizResults.assignAll(results);

      // FIX: Validate availability ONLY after results are fetched and assigned
      await validateQuizAvailability();
    } catch (e) {
      errorMessage.value = 'Failed to fetch quiz results: $e';
      AppSnackbar.error(context, errorMessage.value);
    } finally {
      isFetchingQuizResults.value = false;
    }
  }

  Future<void> validateQuizAvailability() async {
    if (user.value?.id == null) {
      errorMessage.value = 'User ID not found';
      canStartQuiz.value = false;
      AppSnackbar.error(context, errorMessage.value);
      return;
    }

    final maxAttempts = activity.quizNumberOfAttempt ?? 1;
    final attemptCount = quizResults.length;
    final hasPendingOrInProgressQuiz = quizResults.any((result) => result.status == QuizResultStatus.pending || result.status == QuizResultStatus.progress);

    final now = await AppService.getInternetTime() ?? DateTime.now();
    final startTime = activity.classSchedules?[classroomId]?['startTime']?.toDate();
    final endTime = activity.classSchedules?[classroomId]?['endTime']?.toDate();
    final isWithinTime = startTime != null && endTime != null && now.isAfter(startTime) && now.isBefore(endTime);

    // Logic: Allowed if attempts < max AND no active quiz AND within time window
    canStartQuiz.value = attemptCount < maxAttempts && !hasPendingOrInProgressQuiz && isWithinTime;

    // Optional: You can set specific error messages here if needed for debugging
    // if (!isWithinTime) errorMessage.value = 'Quiz is not available at this time.';
  }

  bool hasPendingOrInProgressQuiz() {
    return quizResults.any((result) => result.status == QuizResultStatus.pending || result.status == QuizResultStatus.progress);
  }

  void triggerStartQuiz() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      DateTime? internetTime = await AppService.getInternetTime();
      if (internetTime == null) {
        AppSnackbar.error(context, 'No Internet Connection');
        isLoading.value = false;
        return;
      }

      final startTime = activity.classSchedules?[classroomId]?['startTime']?.toDate();
      final endTime = activity.classSchedules?[classroomId]?['endTime']?.toDate();
      if (startTime != null && internetTime.isBefore(startTime)) {
        AppSnackbar.error(context, 'Quiz is not yet started');
        isLoading.value = false;
        return;
      }

      if (endTime != null && internetTime.isAfter(endTime)) {
        AppSnackbar.error(context, 'Quiz is already ended');
        isLoading.value = false;
        return;
      }

      await checkUserAttempt();
      isLoading.value = false;
    } catch (e) {
      AppSnackbar.error(context, e.toString());
      isLoading.value = false;
    }
  }

  void triggerResumeQuiz(String quizResultId) async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      final querySnapshot = await dbRefs.quizResultRef.where('id', isEqualTo: quizResultId).where('userId', isEqualTo: user.value?.id).get();

      if (querySnapshot.docs.isEmpty) {
        AppSnackbar.error(context, 'Quiz result not found');
        isLoading.value = false;
        return;
      }

      QuizResultModel quizResult = QuizResultModel.fromFirestore(querySnapshot.docs.first);
      if (quizResult.status == QuizResultStatus.pending || quizResult.status == QuizResultStatus.progress) {
        AppRoutes.pushGlobalScreen(
          child: QuizTakingScreen(
            activityId: activity.id,
            quizResultId: quizResult.id,
            classroomId: classroomId,
            programId: programId,
            onQuizSubmitted: (QuizResultModel updatedResult) {
              quizResults.removeWhere((result) => result.id == updatedResult.id);
              quizResults.add(updatedResult);
              quizResults.sort((a, b) => (a.startAt ?? Timestamp.now()).compareTo(b.startAt ?? Timestamp.now()));
              validateQuizAvailability();
            },
          ),
        );
      } else {
        AppSnackbar.error(context, 'This quiz attempt is already completed');
      }
    } catch (e) {
      AppSnackbar.error(context, 'Failed to resume quiz: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> checkUserAttempt() async {
    Query query = dbRefs.quizResultRef.where('userId', isEqualTo: user.value?.id ?? '').where('activityId', isEqualTo: activity.id).where('classroomId', isEqualTo: classroomId);

    QuerySnapshot checkAttemptQuery = await query.get();

    if (checkAttemptQuery.size < 1) {
      await setNewQuizResult();
    } else {
      QuizResultModel quizResult = QuizResultModel.fromFirestore(checkAttemptQuery.docs.first);
      // Logic for existing attempt but not finished (edge case handled by resume usually)
      if (quizResult.status != QuizResultStatus.finish) {
        AppRoutes.pushGlobalScreen(
          child: QuizTakingScreen(
            activityId: activity.id,
            quizResultId: quizResult.id,
            classroomId: classroomId,
            programId: programId,
            onQuizSubmitted: (QuizResultModel updatedResult) {
              quizResults.removeWhere((result) => result.id == updatedResult.id);
              quizResults.add(updatedResult);
              quizResults.sort((a, b) => (a.startAt ?? Timestamp.now()).compareTo(b.startAt ?? Timestamp.now()));
              validateQuizAvailability();
            },
          ),
        );
      } else {
        // Check max attempts
        if ((activity.quizNumberOfAttempt ?? 0) > 0) {
          if (checkAttemptQuery.size < (activity.quizNumberOfAttempt ?? 0)) {
            await setNewQuizResult();
          } else {
            // This is the fallback safety, but UI should prevent it first
            AppSnackbar.error(context, 'You have reached the maximum number of attempts.');
            return;
          }
        } else {
          // 0 means unlimited? or if not set. Usually > 0.
          // Assuming 0/null logic is handled in validateQuizAvailability as '1' or 'unlimited'
          await setNewQuizResult();
        }
      }
    }
  }

  Future<void> setNewQuizResult() async {
    DocumentReference ref = dbRefs.quizResultRef.doc();
    DateTime? startTime = await AppService.getInternetTime();
    if (startTime == null) {
      AppSnackbar.error(context, 'No Internet Connection');
      return;
    }

    DateTime endTime = startTime.add(Duration(minutes: activity.quizDuration ?? 0));
    Timestamp startTimestamp = Timestamp.fromDate(startTime);
    Timestamp endTimestamp = Timestamp.fromDate(endTime);

    List quizQuestions = activity.quizQuestions ?? [];
    List<String> questions = [];
    int numberOfQuestion = quizQuestions.length < (activity.quizNumberOfQuestion ?? 0) ? quizQuestions.length : (activity.quizNumberOfQuestion ?? 0);

    if (activity.quizRandomQuestion ?? false) {
      final random = Random();
      while (questions.length < numberOfQuestion) {
        int randomIndex = random.nextInt(quizQuestions.length);
        dynamic randomQuestion = quizQuestions[randomIndex];
        if (!questions.contains(randomQuestion)) {
          questions.add(randomQuestion);
        }
        await Future.delayed(const Duration(microseconds: 1));
      }
    } else {
      questions = [...quizQuestions.take(numberOfQuestion).map((e) => e)];
      await Future.delayed(const Duration(microseconds: 1));
    }

    // --- FIX START: Get correct Running Year (e.g., "2025-2026") ---
    String currentRunningYear = Get.find<InstitutionSettingController>().schoolSetting.value?.runningYear ?? '';

    // If empty or invalid format (no hyphen), calculate it manually
    if (currentRunningYear.isEmpty || !currentRunningYear.contains('-')) {
      final now = DateTime.now();
      final int currentYear = now.year;
      // If currently Jan-Jun (months 1-6), it belongs to previous academic year start
      if (now.month < 7) {
        currentRunningYear = '${currentYear - 1}-$currentYear';
      } else {
        currentRunningYear = '$currentYear-${currentYear + 1}';
      }
    }
    // --- FIX END ---

    QuizResultModel data = QuizResultModel(
      id: ref.id,
      activityId: activity.id,
      classroomId: classroomId,
      programId: programId,
      userId: user.value?.id,
      duration: activity.quizDuration,
      startAt: startTimestamp,
      endAt: endTimestamp,
      status: QuizResultStatus.pending,
      questions: questions,
      passingGrade: activity.quizPassingGrade,
      questionTimer: activity.quizQuestionTimer,
      runningYear: currentRunningYear,
    );

    await ref.set(data.toFirestore(), SetOptions(merge: true));

    // Navigate
    AppRoutes.pushGlobalScreen(
      child: QuizTakingScreen(
        activityId: activity.id,
        quizResultId: data.id,
        classroomId: classroomId,
        programId: programId,
        onQuizSubmitted: (QuizResultModel updatedResult) {
          quizResults.removeWhere((result) => result.id == updatedResult.id);
          quizResults.add(updatedResult);
          quizResults.sort((a, b) => (a.startAt ?? Timestamp.now()).compareTo(b.startAt ?? Timestamp.now()));
          validateQuizAvailability();
        },
      ),
    );
  }
}
