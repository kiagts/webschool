import 'dart:async';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_result_model.dart';
import 'package:skulhub/models/public_question/public_question_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

class CompetitionPlayerController extends GetxController with WidgetsBindingObserver {
  final String competitionId;
  final String stageId;

  CompetitionPlayerController({required this.competitionId, required this.stageId});

  final dbRefs = Get.find<FirestoreReferences>();
  final user = Get.find<UserController>().userData;

  final stage = Rxn<CompetitionStageModel>();
  final currentParticipant = Rxn<CompetitionParticipantModel>();
  final activeResult = Rxn<CompetitionStageResultModel>();

  // Dipisahkan agar PageView soal tidak ikut ter-rebuild saat dokumen activeResult berubah setiap 10 detik
  final questionIds = RxList<String>([]);
  int totalTimeSeconds = 1;

  final questionMap = RxMap<String, PublicQuestionModel>();
  final listAnswer = RxList<StageResultAnswerModel>([]);

  final loading = RxBool(false);
  final isSubmitting = false.obs;

  final activePage = RxInt(0);
  final currentQuestionId = RxString('');
  final duration = RxInt(0);
  final warningDialogOpen = RxBool(false);

  PageController pageController = PageController();
  Timer? timer;
  StreamSubscription<firestore.DocumentSnapshot>? resultSubscription;

  DateTime? _lastControllerViolationTime;

  BuildContext? get _globalContext => AppRoutes.rootNavigatorKey.currentContext;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _initializeGame();
  }

  @override
  void onClose() {
    timer?.cancel();
    resultSubscription?.cancel();
    pageController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) return;
    if (stage.value?.enableSuspiciousActivity != true || warningDialogOpen.value || isSubmitting.value) return;

    bool lostFocus = false;

    if (kIsWeb) {
      if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) lostFocus = true;
    } else {
      if (state == AppLifecycleState.inactive || state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
        lostFocus = true;
      }
    }

    if (lostFocus) {
      final now = DateTime.now();
      if (_lastControllerViolationTime != null && now.difference(_lastControllerViolationTime!).inSeconds < 2) return;

      _lastControllerViolationTime = now;
      showWarningDialog(
        'APP_SWITCH',
        AppHelper.translate("suspicious_activity_title"),
        AppHelper.translate("mission_terminal_violation_warning"),
      );
    }
  }

  Future<void> _initializeGame() async {
    loading.value = true;
    try {
      final stageDoc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      stage.value = CompetitionStageModel.fromFirestore(stageDoc);

      final pSnap = await dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: user.value!.id).limit(1).get();
      currentParticipant.value = CompetitionParticipantModel.fromFirestore(pSnap.docs.first);

      final resQuery = await dbRefs.competitionStageResultRef(competitionId, stageId).where('userId', isEqualTo: user.value!.id).limit(1).get();

      if (resQuery.docs.isNotEmpty) {
        activeResult.value = CompetitionStageResultModel.fromFirestore(resQuery.docs.first);
        listAnswer.value = [...(activeResult.value?.answers ?? [])];
      } else {
        throw Exception(AppHelper.translate("exam_session_not_found"));
      }

      final List<String> qIds = activeResult.value!.questionIds.map((e) => e.toString()).toList();
      questionIds.assignAll(qIds);
      totalTimeSeconds = activeResult.value!.totalTimeSeconds > 0 ? activeResult.value!.totalTimeSeconds : 1;

      for (var i = 0; i < qIds.length; i += 10) {
        final chunk = qIds.sublist(i, i + 10 > qIds.length ? qIds.length : i + 10);
        final snapshot = await dbRefs.publicQuestionRef.where(firestore.FieldPath.documentId, whereIn: chunk).get();
        for (var doc in snapshot.docs) {
          final q = PublicQuestionModel.fromFirestore(doc);
          questionMap[q.id] = q;
        }
      }

      duration.value = activeResult.value!.remainingSeconds;
      _startTimer();
      _listenToUpdates();
      _getCurrentQuestion();

      loading.value = false;
    } catch (e) {
      loading.value = false;
      if (_globalContext != null) {
        AppSnackbar.error(_globalContext!, AppHelper.translate("initial_sequence_failed", args: [e.toString()]));
        await Future.delayed(const Duration(seconds: 2));
        if (_globalContext!.canPop()) _globalContext!.pop();
      }
    }
  }

  void _startTimer() {
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (loading.value || activeResult.value?.isPaused == true || isSubmitting.value) return;

      duration.value--;

      if (duration.value % 10 == 0) {
        dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).update({'remainingSeconds': duration.value});
      }

      if (duration.value < 1) {
        timer?.cancel();
        submitExam(force: true);
      }
    });
  }

  void _listenToUpdates() {
    resultSubscription = dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).snapshots().listen((snapshot) {
      if (!snapshot.exists) return;
      final updated = CompetitionStageResultModel.fromFirestore(snapshot);

      if (!isSubmitting.value && (updated.status == StageResultStatus.submitted || updated.status == StageResultStatus.auto_submitted || updated.status == StageResultStatus.suspended)) {
        timer?.cancel();
        if (_globalContext != null) {
          AppSnackbar.error(_globalContext!, AppHelper.translate("session_stopped_by_system"));
          if (_globalContext!.canPop()) _globalContext!.pop();
        }
        activeResult.value = updated;
        return;
      }

      // Hanya trigger update reaktif pada activeResult jika status atau isPaused berubah dari server
      final current = activeResult.value;
      if (current == null || current.status != updated.status || current.isPaused != updated.isPaused) {
        activeResult.value = updated;
      } else {
        current.isPaused = updated.isPaused;
        current.status = updated.status;
      }
    });
  }

  void _getCurrentQuestion() {
    if (questionIds.isEmpty) return;

    final current = activeResult.value?.currentQuestionId;
    if (current != null && current.isNotEmpty && questionIds.contains(current)) {
      activePage.value = questionIds.indexOf(current);
      currentQuestionId.value = current;
    } else {
      activePage.value = 0;
      currentQuestionId.value = questionIds.first;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (pageController.hasClients) pageController.jumpToPage(activePage.value);
    });
  }

  void changePage(int page) {
    if (page >= questionIds.length || page < 0) return;
    saveAnswer();
    activePage.value = page;
    currentQuestionId.value = questionIds[page];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (pageController.hasClients) {
        pageController.animateToPage(page, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
      }
    });
  }

  void next() {
    if (activePage.value + 1 < questionIds.length) changePage(activePage.value + 1);
  }

  void previous() {
    if (activePage.value > 0) changePage(activePage.value - 1);
  }

  void review() {
    if (questionIds.isEmpty) return;
    final currentQId = questionIds[activePage.value];
    final index = listAnswer.indexWhere((element) => element.questionId == currentQId);
    if (index != -1) {
      final answer = listAnswer[index];
      answer.inReview = !answer.inReview;
      listAnswer[index] = answer;
    } else {
      listAnswer.add(StageResultAnswerModel(questionId: currentQId, inReview: true));
    }
    saveAnswer();
  }

  void saveAnswer() async {
    if (activeResult.value == null || questionIds.isEmpty) return;
    try {
      await dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).set({
        'answers': listAnswer.map((a) => a.toMap()).toList(),
        'currentQuestionId': questionIds[activePage.value],
        'remainingSeconds': duration.value,
      }, firestore.SetOptions(merge: true));
    } catch (e) {
      debugPrint('Silent error on save: $e');
    }
  }

  void answerSingleMcq(String questionId, String optionId) {
    int index = listAnswer.indexWhere((e) => e.questionId == questionId);
    if (index == -1) {
      listAnswer.add(StageResultAnswerModel(questionId: questionId, mcqAnswer: [optionId]));
    } else {
      final ans = listAnswer[index];
      ans.mcqAnswer = [optionId];
      listAnswer[index] = ans;
    }
    saveAnswer();
  }

  void answerMultipleMcq(String questionId, String optionId) {
    int index = listAnswer.indexWhere((e) => e.questionId == questionId);
    if (index == -1) {
      listAnswer.add(StageResultAnswerModel(questionId: questionId, mcqAnswer: [optionId]));
    } else {
      var ans = listAnswer[index];
      if (ans.mcqAnswer.contains(optionId)) {
        ans.mcqAnswer.remove(optionId);
      } else {
        ans.mcqAnswer.add(optionId);
      }
      listAnswer[index] = ans;
    }
    saveAnswer();
  }

  void answerSubjective(String questionId, String text, {String fileUrl = ''}) {
    int index = listAnswer.indexWhere((e) => e.questionId == questionId);
    if (index == -1) {
      listAnswer.add(StageResultAnswerModel(questionId: questionId, subjectiveAnswer: text, answerFile: fileUrl));
    } else {
      final ans = listAnswer[index];
      ans.subjectiveAnswer = text;
      ans.answerFile = fileUrl;
      listAnswer[index] = ans;
    }
    saveAnswer();
  }

  void answerCrossword(String questionId, List<dynamic> answers, String grid) {
    int index = listAnswer.indexWhere((e) => e.questionId == questionId);
    if (index == -1) {
      listAnswer.add(StageResultAnswerModel(questionId: questionId, crosswordAnswer: answers, crosswordGrid: grid));
    } else {
      final ans = listAnswer[index];
      ans.crosswordAnswer = answers;
      ans.crosswordGrid = grid;
      listAnswer[index] = ans;
    }
    saveAnswer();
  }

  Future<void> _logViolation(String type, String message, {String? photoUrl}) async {
    try {
      await dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).update({
        'violationLogs': firestore.FieldValue.arrayUnion([
          {
            'type': type,
            'message': message,
            'timestamp': firestore.Timestamp.now(),
            if (photoUrl != null) 'photoUrl': photoUrl,
          },
        ]),
      });
    } catch (e) {
      debugPrint("Gagal menyimpan log pelanggaran: $e");
    }
  }

  void setSuspiciousAttempt() async {
    final tolerance = stage.value?.suspiciousTolerance ?? 0;
    final userAttempted = activeResult.value?.suspiciousAttempts ?? 0;

    await _logViolation('APP_SWITCH', AppHelper.translate("operative_left_terminal_interface"));

    if (tolerance < 1) return;

    activeResult.value?.suspiciousAttempts = userAttempted + 1;
    await dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).update({
      'suspiciousAttempts': activeResult.value!.suspiciousAttempts,
    });

    if (activeResult.value!.suspiciousAttempts > tolerance) {
      await submitExam(force: true);
    }
  }

  void setAiSuspiciousAttempt(String type, String message, {String? photoUrl}) async {
    final aiTolerance = stage.value?.aiObjectTolerance ?? 0;
    final userAiAttempted = activeResult.value?.suspiciousAttempts ?? 0;

    await _logViolation(type, message, photoUrl: photoUrl);

    activeResult.value?.suspiciousAttempts = userAiAttempted + 1;
    await dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).update({
      'suspiciousAttempts': activeResult.value!.suspiciousAttempts,
    });

    if (activeResult.value!.suspiciousAttempts > aiTolerance) {
      submitExam(force: true);
    }
  }

  Future<void> showWarningDialog(
    String type,
    String title,
    String message, {
    bool isAiViolation = false,
    String? photoUrl,
    VoidCallback? onDialogClosed,
  }) async {
    // Jika dialog sedang terbuka atau context null, pastikan callback onDialogClosed tetap dipanggil
    // agar AI Proctoring tidak terkunci selamanya pada state isPaused = true
    if (warningDialogOpen.value || _globalContext == null) {
      if (onDialogClosed != null) {
        Future.delayed(const Duration(seconds: 3), onDialogClosed);
      }
      return;
    }
    warningDialogOpen.value = true;

    if (isAiViolation) {
      setAiSuspiciousAttempt(type, message, photoUrl: photoUrl);
    } else {
      setSuspiciousAttempt();
    }

    await AppModal.show(
      context: _globalContext!,
      builder: (context) => WillPopScope(
        onWillPop: () async => false,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Container(
            color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.4),
            alignment: Alignment.center,
            child: Container(
              padding: const EdgeInsets.all(24),
              margin: const EdgeInsets.all(24),
              constraints: const BoxConstraints(maxWidth: 400),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 24, offset: const Offset(0, 12))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: const Color(0xFFE56A63).withOpacity(0.1), shape: BoxShape.circle),
                    child: const Icon(EvaIcons.alertTriangleOutline, size: 40, color: Color(0xFFE56A63)),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.3),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                      height: 1.5,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE56A63),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () async {
                        Navigator.pop(context);
                        await Future.delayed(const Duration(seconds: 3));
                        warningDialogOpen.value = false;
                        if (onDialogClosed != null) onDialogClosed();
                      },
                      child: Text(
                        AppHelper.translate("i_understand"),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, letterSpacing: 0.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> submitExam({bool force = false, BuildContext? context}) async {
    if (isSubmitting.value) return;
    isSubmitting.value = true;
    timer?.cancel();

    double obtainedScore = 0.0;
    double maxPossibleScore = 0.0;

    for (var qId in questionIds) {
      final q = questionMap[qId];
      if (q == null) continue;

      final double questionMark = q.mark ?? 10.0;
      maxPossibleScore += questionMark;

      final answer = listAnswer.firstWhereOrNull((e) => e.questionId == qId);
      if (answer == null) continue;

      if (q.questionType == QuestionType.mcqSingleAnswer) {
        if (q.mcqAnswers != null && answer.mcqAnswer.isNotEmpty && q.mcqAnswers!.contains(answer.mcqAnswer.first)) {
          obtainedScore += questionMark;
        }
      } else if (q.questionType == QuestionType.mcqMultipleAnswer) {
        if (q.mcqAnswers != null && answer.mcqAnswer.length == q.mcqAnswers!.length) {
          if (answer.mcqAnswer.every((e) => q.mcqAnswers!.contains(e))) {
            obtainedScore += questionMark;
          }
        }
      } else if (q.questionType == QuestionType.crossWord) {
        if (q.crosswordAnswers != null && answer.crosswordAnswer.isNotEmpty) {
          int correctCount = answer.crosswordAnswer.where((a) => q.crosswordAnswers!.contains(a)).length;
          if (correctCount == q.crosswordAnswers!.length) {
            obtainedScore += questionMark;
          }
        }
      }
    }

    double rawPercentage = maxPossibleScore > 0 ? (obtainedScore / maxPossibleScore) * 100 : 0.0;
    double finalScorePercentage = double.parse(rawPercentage.toStringAsFixed(2));

    final criteriaType = stage.value?.passingCriteriaType ?? PassingCriteriaType.global_score;
    final bool isAbsoluteScore = (criteriaType == PassingCriteriaType.global_score);
    final bool isSoloGlobalScore = (stage.value?.isTeamBased == false || stage.value?.isTeamBased == null) && isAbsoluteScore;

    ParticipantStageStatus status;
    bool isPassed = false;
    SurvivalStatus updatedSurvivalStatus = currentParticipant.value?.survivalStatus ?? SurvivalStatus.alive;

    if (isAbsoluteScore) {
      isPassed = finalScorePercentage >= (stage.value?.minimumScore ?? 0.0);
      status = isPassed ? ParticipantStageStatus.passed : ParticipantStageStatus.failed;

      if (isSoloGlobalScore && !isPassed) {
        updatedSurvivalStatus = SurvivalStatus.eliminated;
      }
    } else {
      isPassed = false;
      status = ParticipantStageStatus.waiting;
    }

    try {
      await dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).update({
        'status': force ? 'auto_submitted' : 'submitted',
        'totalMark': finalScorePercentage,
        'isPassed': isPassed,
        'answers': listAnswer.map((a) => a.toMap()).toList(),
      });

      final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(currentParticipant.value!.id);

      final newLog = ParticipantStageLogModel(
        stageId: stageId,
        stageOrder: stage.value?.stageOrder,
        score: finalScorePercentage,
        completionTimeSeconds: totalTimeSeconds - duration.value,
        status: status,
        completedAt: firestore.Timestamp.now(),
      );

      List<ParticipantStageLogModel> existingLogs = currentParticipant.value?.stageLogs ?? [];
      existingLogs.removeWhere((log) => log.stageId == stageId);
      existingLogs.add(newLog);

      final Map<String, dynamic> updatePayload = {
        'stage_logs': existingLogs.map((e) => e.toMap()).toList(),
        'accumulative_score': firestore.FieldValue.increment(finalScorePercentage),
      };

      if (isSoloGlobalScore) {
        updatePayload['survival_status'] = CompetitionParticipantModel.survivalStatusString(updatedSurvivalStatus);
      }

      await participantRef.update(updatePayload);

      _showExecutionResultDialog(status, finalScorePercentage, targetContext: context ?? _globalContext);
    } catch (e) {
      debugPrint('Error submit: $e');
      isSubmitting.value = false;
      final ctx = context ?? _globalContext;
      if (ctx != null) AppSnackbar.error(ctx, AppHelper.translate("failed_to_transmit_data", args: [e.toString()]));
    }
  }

  void _showExecutionResultDialog(ParticipantStageStatus status, double scorePercentage, {BuildContext? targetContext}) {
    final ctx = targetContext ?? _globalContext;
    if (ctx == null) return;

    final isDark = Theme.of(ctx).brightness == Brightness.dark;

    Color color;
    IconData icon;
    String title;
    String message;

    final String displayScore = scorePercentage.truncateToDouble() == scorePercentage ? scorePercentage.toStringAsFixed(0) : scorePercentage.toStringAsFixed(2);

    if (status == ParticipantStageStatus.passed) {
      color = const Color(0xFF10B981);
      icon = EvaIcons.checkmarkCircle2;
      title = AppHelper.translate("mission_accomplished_caps");
      message = AppHelper.translate("secured_score_message", args: [displayScore.toString()]);
    } else if (status == ParticipantStageStatus.failed) {
      color = const Color(0xFFE56A63);
      icon = EvaIcons.closeCircle;
      title = AppHelper.translate("mission_failed_caps");
      message = AppHelper.translate("secured_score_message", args: [displayScore.toString()]);
    } else {
      color = const Color(0xFFF59E0B);
      icon = EvaIcons.clockOutline;
      title = AppHelper.translate("awaiting_evaluation_caps");
      message = AppHelper.translate("secured_score_evaluating_message", args: [displayScore.toString()]);
    }

    showDialog(
      context: ctx,
      barrierDismissible: false,
      builder: (dialogCtx) => WillPopScope(
        onWillPop: () async => false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Material(
              color: Colors.transparent,
              child: Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: color.withOpacity(0.5), width: 1.5),
                  boxShadow: [
                    BoxShadow(color: color.withOpacity(0.15), blurRadius: 40, spreadRadius: 5, offset: const Offset(0, 10)),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
                      child: Icon(icon, color: color, size: 48),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : Colors.black87,
                        letterSpacing: -0.3,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      message,
                      style: TextStyle(fontSize: 13, color: Theme.of(ctx).disabledColor),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          Navigator.pop(dialogCtx);
                          if (ctx.canPop()) ctx.pop();
                        },
                        child: Text(
                          AppHelper.translate("return_to_hub"),
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.0),
                        ),
                      ),
                    ),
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
