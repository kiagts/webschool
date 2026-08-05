import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/public_question/public_question_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class CompetitionPlayerController extends GetxController {
  final String competitionId;
  final String stageId;

  CompetitionPlayerController({required this.competitionId, required this.stageId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  final stage = Rxn<CompetitionStageModel>();
  final currentParticipant = Rxn<CompetitionParticipantModel>();
  final questions = RxList<PublicQuestionModel>([]);

  // 🔹 STATE PERMAINAN
  final isLoading = true.obs;
  final isSubmitting = false.obs;
  final currentIndex = 0.obs;

  // Map untuk menyimpan jawaban user. Key: questionId, Value: dynamic (String atau List<String>)
  final userAnswers = RxMap<String, dynamic>({});

  // 🔹 TIMER STATE
  Timer? _timer;
  final timeRemaining = 0.obs; // Dalam detik
  final totalTime = 0.obs;

  @override
  void onInit() {
    super.onInit();
    _initializeGame();
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }

  Future<void> _initializeGame() async {
    isLoading.value = true;

    // 1. Ambil data Stage dan Participant
    await Future.wait([
      fetchStageDetail(),
      fetchCurrentParticipant(),
    ]);

    // 2. Ambil Soal berdasarkan questionIds[cite: 1]
    if (stage.value != null && stage.value!.questionIds != null && stage.value!.questionIds!.isNotEmpty) {
      await fetchQuestions(stage.value!.questionIds!);

      // 3. Set Timer Global (Misal: Total waktu dari akumulasi timer soal atau default stage)
      int calcTime = 0;
      for (var q in questions) {
        calcTime += q.timer ?? 120; // Default 120 detik per soal
      }
      totalTime.value = calcTime;
      timeRemaining.value = calcTime;

      _startTimer();
    }

    isLoading.value = false;
  }

  Future<void> fetchStageDetail() async {
    try {
      final doc = await dbRefs.competitionStageRef(competitionId).doc(stageId).get();
      if (doc.exists) stage.value = CompetitionStageModel.fromFirestore(doc);
    } catch (e) {
      debugPrint('Error fetching stage detail: $e');
    }
  }

  Future<void> fetchCurrentParticipant() async {
    if (userId == null) return;
    try {
      final snapshot = await dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: userId).limit(1).get();

      if (snapshot.docs.isNotEmpty) {
        currentParticipant.value = CompetitionParticipantModel.fromFirestore(snapshot.docs.first);
      }
    } catch (e) {
      debugPrint('Error fetching participant data: $e');
    }
  }

  Future<void> fetchQuestions(List<String> qIds) async {
    try {
      List<PublicQuestionModel> fetchedQuestions = [];
      // Firestore 'whereIn' maksimal 10 elemen, jadi kita chunk
      for (var i = 0; i < qIds.length; i += 10) {
        final chunk = qIds.sublist(i, i + 10 > qIds.length ? qIds.length : i + 10);
        final snapshot = await dbRefs.publicQuestionRef.where(FieldPath.documentId, whereIn: chunk).get();
        fetchedQuestions.addAll(snapshot.docs.map((doc) => PublicQuestionModel.fromFirestore(doc)));
      }
      questions.value = fetchedQuestions;
    } catch (e) {
      debugPrint('Error fetching questions: $e');
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (timeRemaining.value > 0) {
        timeRemaining.value--;
      } else {
        _timer?.cancel();
        submitExam(Get.context!); // Force submit jika waktu habis
      }
    });
  }

  // 🔹 LOGIKA MENJAWAB SOAL
  void answerSingleMcq(String questionId, String answerId) {
    userAnswers[questionId] = answerId;
  }

  void answerMultipleMcq(String questionId, String answerId) {
    List<String> currentAns = List<String>.from(userAnswers[questionId] ?? []);
    if (currentAns.contains(answerId)) {
      currentAns.remove(answerId);
    } else {
      currentAns.add(answerId);
    }
    userAnswers[questionId] = currentAns;
  }

  void answerSubjective(String questionId, String text) {
    userAnswers[questionId] = text;
  }

  // 🔹 NAVIGASI SOAL
  void nextQuestion() {
    if (currentIndex.value < questions.length - 1) currentIndex.value++;
  }

  void previousQuestion() {
    if (currentIndex.value > 0) currentIndex.value--;
  }

  // 🔹 PENILAIAN DAN SUBMISI
  Future<void> submitExam(BuildContext context) async {
    if (isSubmitting.value) return;
    isSubmitting.value = true;
    _timer?.cancel();

    double totalScore = 0.0;

    // Auto-grading sederhana untuk MCQ
    for (var q in questions) {
      final answer = userAnswers[q.id];
      if (answer == null) continue;

      if (q.questionType == QuestionType.mcqSingleAnswer) {
        if (q.mcqAnswers != null && q.mcqAnswers!.contains(answer)) {
          totalScore += q.mark ?? 10.0;
        }
      } else if (q.questionType == QuestionType.mcqMultipleAnswer) {
        if (answer is List && q.mcqAnswers != null) {
          // Cek apakah jawaban list sama persis
          bool isCorrect = answer.length == q.mcqAnswers!.length && answer.every((e) => q.mcqAnswers!.contains(e));
          if (isCorrect) totalScore += q.mark ?? 10.0;
        }
      }
    }

    // Tentukan Status Lulus (berdasarkan minimumScore)[cite: 1]
    final minScore = stage.value?.minimumScore ?? 0.0;
    final isPassed = totalScore >= minScore;
    final status = isPassed ? 'passed' : 'failed';

    try {
      final participantRef = dbRefs.competitionParticipantRef(competitionId).doc(currentParticipant.value!.id);

      // Update Log Peserta[cite: 3]
      final newLog = ParticipantStageLogModel(
        stageId: stageId,
        stageOrder: stage.value?.stageOrder,
        score: totalScore,
        completionTimeSeconds: totalTime.value - timeRemaining.value,
        status: status,
        completedAt: Timestamp.now(),
      );

      // Cari log lama jika ada, lalu timpa, atau tambahkan baru
      List<ParticipantStageLogModel> existingLogs = currentParticipant.value?.stageLogs ?? [];
      existingLogs.removeWhere((log) => log.stageId == stageId);
      existingLogs.add(newLog);

      await participantRef.update({
        'stage_logs': existingLogs.map((e) => e.toMap(exceptNull: true)).toList(),
        'accumulative_score': FieldValue.increment(totalScore),
      });

      if (context.mounted) {
        _showExecutionResultDialog(context, isPassed, totalScore);
      }
    } catch (e) {
      debugPrint('Error submitting exam: $e');
      isSubmitting.value = false;
    }
  }

  void _showExecutionResultDialog(BuildContext context, bool isPassed, double score) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isPassed ? const Color(0xFF10B981) : const Color(0xFFE56A63);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Center(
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
                boxShadow: [BoxShadow(color: color.withOpacity(0.15), blurRadius: 40, spreadRadius: 5, offset: const Offset(0, 10))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(isPassed ? Remix.medal_fill : Remix.skull_2_fill, color: color, size: 48),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    isPassed ? 'MISSION ACCOMPLISHED' : 'MISSION FAILED',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: isDark ? Colors.white : Colors.black87, letterSpacing: -0.3),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'You secured a total of $score points.',
                    style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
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
                        ctx.pop(); // Tutup Dialog
                        context.pop(); // Kembali ke Stage Hub
                      },
                      child: const Text('RETURN TO HUB', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.0)),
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
}
