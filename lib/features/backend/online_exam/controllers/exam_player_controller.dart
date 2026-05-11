import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:kiosk_mode/kiosk_mode.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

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
  final exam = Rxn<OnlineExamModel>();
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
  StreamSubscription<firestore.DocumentSnapshot>? examResultSubscription;

  // --- LOGIKA WAKTU SUBMIT ---
  bool get canSubmit {
    final allowedMinutes = exam.value?.submissionAllowedInLastMinutes;
    // Jika null atau 0, berarti BEBAS SUBMIT kapan saja
    if (allowedMinutes == null || allowedMinutes == 0) return true;

    final allowedSeconds = allowedMinutes * 60;
    return duration.value <= allowedSeconds;
  }

  int get secondsUntilSubmitAllowed {
    final allowedMinutes = exam.value?.submissionAllowedInLastMinutes;
    // Jika null atau 0, tidak ada waktu tunggu
    if (allowedMinutes == null || allowedMinutes == 0) return 0;

    final allowedSeconds = allowedMinutes * 60;
    final diff = duration.value - allowedSeconds;
    return diff > 0 ? diff : 0;
  }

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
    examResultSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    pageController.dispose();
    _stopKioskModeIfNeeded();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.detached) return;
    if (state == AppLifecycleState.paused && (exam.value?.enableSuspiciousProtection ?? false) && !warningDialogOpen.value) {
      showSuspiciousActivityDialog();
    }
  }

  void _stopKioskModeIfNeeded() {
    // --- MENGGUNAKAN UNIVERSAL PLATFORM ---
    if (UniversalPlatform.isAndroid || UniversalPlatform.isIOS) {
      if (exam.value?.kioskMode == true) {
        stopKioskMode().catchError((e) => debugPrint('Error stopping kiosk mode: $e'));
      }
    }
  }

  Future<void> initData() async {
    loading.value = true;
    try {
      if (user.value?.id == null) {
        AppSnackbar.error(context, 'User ID not found');
        await Future.delayed(const Duration(seconds: 3));
        context.pop();
        return;
      }

      final examDoc = await dbRefs.onlineExamRef.doc(examId).get();
      if (!examDoc.exists) {
        AppSnackbar.error(context, 'Exam does not exist');
        await Future.delayed(const Duration(seconds: 3));
        context.pop();
        return;
      }

      exam.value = OnlineExamModel.fromFirestore(examDoc);

      // --- START KIOSK MODE JIKA DIAKTIFKAN ---
      if (UniversalPlatform.isAndroid || UniversalPlatform.isIOS) {
        if (exam.value?.kioskMode == true) {
          try {
            await startKioskMode();
          } catch (e) {
            debugPrint('Failed to start Kiosk Mode: $e');
          }
        }
      }

      final now = await AppService.getInternetTime() ?? DateTime.now();

      final startTime = exam.value?.classSchedules[classroomId]?.start;
      final endTime = exam.value?.classSchedules[classroomId]?.end;

      if (startTime == null || endTime == null || now.isBefore(startTime) || now.isAfter(endTime)) {
        AppSnackbar.error(context, 'Exam is not available at this time');
        await Future.delayed(const Duration(seconds: 3));
        context.pop();
        return;
      }

      // =======================================================
      // 1. AMBIL ATAU BUAT DATA EXAM RESULT
      // =======================================================
      if (examResultId != null) {
        final examResultDoc = await dbRefs.examResultsRef.doc(examResultId).get();
        if (!examResultDoc.exists) {
          AppSnackbar.error(context, 'Exam result not found');
          await Future.delayed(const Duration(seconds: 3));
          context.pop();
          return;
        }
        activeExamResult.value = ExamResultModel.fromFirestore(examResultDoc);

        // =======================================================
        // LOGIKA PERBAIKAN RESET BUG DIMASUKKAN KE SINI
        // =======================================================
        if (activeExamResult.value?.status == ExamResultStatus.pending) {
          final durationMinutes = exam.value?.durationMinutes ?? 60;
          final resetStart = firestore.Timestamp.fromDate(now);
          final resetEnd = firestore.Timestamp.fromDate(now.add(Duration(minutes: durationMinutes)));

          final firstQuestionId = activeExamResult.value!.questions.isNotEmpty ? activeExamResult.value!.questions.first : '';

          // Reset state lokal
          activeExamResult.value!.status = ExamResultStatus.working;
          activeExamResult.value!.startAt = resetStart;
          activeExamResult.value!.endAt = resetEnd;
          activeExamResult.value!.remainingSeconds = durationMinutes * 60;
          activeExamResult.value!.timeSpentSeconds = 0;
          activeExamResult.value!.isPaused = false;
          activeExamResult.value!.answers = [];
          activeExamResult.value!.currentQuestionId = firstQuestionId;

          // Bersihkan tracker jawaban dan kembali ke halaman 1
          listAnswer.clear();
          activePage.value = 0;

          // Update Firestore
          await dbRefs.examResultsRef.doc(activeExamResult.value!.id).update({
            'status': examResultStatusRequest(ExamResultStatus.working),
            'startAt': resetStart,
            'endAt': resetEnd,
            'remainingSeconds': durationMinutes * 60,
            'timeSpentSeconds': 0,
            'isPaused': false,
            'answers': [],
            'currentQuestionId': firstQuestionId.isNotEmpty ? firstQuestionId : firestore.FieldValue.delete(),
          });
        }
      } else {
        final maxAttempts = exam.value?.maxAttempts ?? 1;

        final querySnapshot = await dbRefs.examResultsRef.where('studentId', isEqualTo: user.value!.id).where('classroomId', isEqualTo: classroomId).where('examId', isEqualTo: examId).where('examEventId', isEqualTo: examEventId).get();

        final existingResults = querySnapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();
        final activeResult = existingResults.firstWhereOrNull((r) => r.status == ExamResultStatus.working || r.status == ExamResultStatus.paused || r.status == ExamResultStatus.pending);

        if (activeResult != null) {
          activeExamResult.value = activeResult;
        } else {
          if (existingResults.length >= maxAttempts) {
            AppSnackbar.error(context, 'Maximum exam attempts reached');
            await Future.delayed(const Duration(seconds: 3));
            context.pop();
            return;
          }

          final durationMinutes = exam.value?.durationMinutes ?? 60;

          // --- START OF NEW QUESTION LOGIC ---
          List<dynamic> finalQuestions = List.from(exam.value?.questions ?? []);

          // 1. Shuffle if random question is enabled
          if (exam.value?.isRandomQuestion == true) {
            finalQuestions.shuffle();
          }

          // 2. Limit the number of questions if numberOfQuestions is set and less than total questions
          final int? limit = exam.value?.numberOfQuestions;
          if (limit != null && limit > 0 && limit < finalQuestions.length) {
            finalQuestions = finalQuestions.sublist(0, limit);
          }
          // --- END OF NEW QUESTION LOGIC ---

          activeExamResult.value = ExamResultModel(
            runningYear: Get.find<InstitutionSettingController>().schoolSetting.value?.runningYear ?? '',
            id: dbRefs.examResultsRef.doc().id,
            studentId: user.value!.id ?? '',
            examId: examId,
            classroomId: classroomId,
            examEventId: examEventId,
            questions: finalQuestions, // <-- Pass the processed questions here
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

      // =======================================================
      // 1.5. CEK APAKAH UJIAN SUDAH SELESAI / SUBMITTED
      // =======================================================
      // Jika saat pertama kali dimuat statusnya sudah submitted, keluarkan paksa.
      if (activeExamResult.value?.status == ExamResultStatus.submitted || activeExamResult.value?.status == ExamResultStatus.auto_submitted) {
        timer?.cancel();
        loading.value = false;

        AppSnackbar.error(context, 'Ujian ini telah selesai dan tidak dapat diakses lagi.');
        await Future.delayed(const Duration(seconds: 2));

        if (context.mounted) {
          context.pop(); // Keluarkan siswa dari Exam Player
        }
        return;
      }

      // =======================================================
      // 2. AMBIL DATA SOAL & MULAI UJIAN
      // =======================================================
      final listQuestion = await FirebaseService.getItemsByListId<QuestionModel>(
        collectionRef: dbRefs.questionRef,
        listIds: activeExamResult.value?.questions.map((e) => e.toString()).toList() ?? [],
        fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
      );

      if (listQuestion.isEmpty) {
        AppSnackbar.error(context, 'Exam has no questions');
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

      listAnswer.value = [...(activeExamResult.value?.answers ?? [])];

      await getExamDuration();
      _listenToExamUpdates();

      getCurrentQuestion();
      viewQuestionAction();
      loading.value = false;
    } catch (e) {
      AppSnackbar.error(context, 'Error initializing exam: $e');
      loading.value = false;
      await Future.delayed(const Duration(seconds: 3));
      context.pop();
    }
  }

  void _listenToExamUpdates() {
    if (activeExamResult.value?.id == null) return;

    examResultSubscription = dbRefs.examResultsRef.doc(activeExamResult.value!.id).snapshots().listen((snapshot) {
      if (snapshot.exists) {
        final updated = ExamResultModel.fromFirestore(snapshot);
        final currentStatus = activeExamResult.value?.status;

        // Cek Jika Ujian Ditutup Paksa
        if ((updated.status == ExamResultStatus.submitted || updated.status == ExamResultStatus.auto_submitted) && currentStatus != updated.status) {
          activeExamResult.value = updated;
          timer?.cancel();
          loading.value = true;
          AppSnackbar.error(context, updated.proctorMessage.isNotEmpty ? updated.proctorMessage : 'Ujian diselesaikan oleh pengawas.');
          if (onExamSubmitted != null) onExamSubmitted!(updated);

          Future.delayed(const Duration(seconds: 1), () {
            if (context.mounted) context.pop();
          });
          return;
        }

        // Cek Jika Direset di tengah pengerjaan
        if (updated.status == ExamResultStatus.pending && currentStatus != updated.status) {
          timer?.cancel();
          loading.value = true;
          AppSnackbar.error(context, updated.proctorMessage.isNotEmpty ? updated.proctorMessage : 'Ujian Anda telah di-reset oleh pengawas. Silakan masuk kembali.');

          Future.delayed(const Duration(seconds: 1), () {
            if (context.mounted) context.pop();
          });
          return;
        }

        bool wasPaused = activeExamResult.value?.isPaused ?? false;

        // FIX: Only trigger UI rebuild if external/admin states changed.
        // This prevents PageView animations from being interrupted by saveAnswer() stream updates.
        bool needsUpdate = false;
        if (currentStatus != updated.status) needsUpdate = true;
        if (wasPaused != updated.isPaused) needsUpdate = true;
        if (activeExamResult.value?.proctorMessage != updated.proctorMessage) needsUpdate = true;
        if (activeExamResult.value?.endAt != updated.endAt) needsUpdate = true;

        if (needsUpdate) {
          activeExamResult.value = updated;

          if (wasPaused && !updated.isPaused && updated.endAt != null) {
            final diff = updated.endAt!.toDate().difference(DateTime.now()).inSeconds;
            duration.value = diff > 0 ? diff : 0;

            // FIX: Force PageView to strictly sync to the active page upon resuming
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (pageController.hasClients) {
                pageController.jumpToPage(activePage.value);
              }
            });
          }
        }
      } else {
        timer?.cancel();
        loading.value = true;
        AppSnackbar.error(context, 'Data ujian Anda dihapus oleh pengawas.');
        Future.delayed(const Duration(seconds: 1), () {
          if (context.mounted) context.pop();
        });
      }
    });
  }

  Future<void> getExamDuration() async {
    if (activeExamResult.value?.status == ExamResultStatus.pending) return;

    final internetTime = await AppService.getInternetTime();
    if (internetTime == null) {
      AppSnackbar.error(context, 'No internet connection');
      context.pop();
      return;
    }

    final endTime = activeExamResult.value?.endAt?.toDate();
    if (endTime == null) return;

    if (internetTime.isAfter(endTime) && activeExamResult.value?.isPaused == false) {
      AppSnackbar.error(context, 'Exam has ended');
      await submitExam(force: true);
      return;
    }

    final difference = endTime.difference(internetTime);
    duration.value = difference.inSeconds;

    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (loading.value) return;

      if (activeExamResult.value?.isPaused == true) {
        duration.value = activeExamResult.value?.remainingSeconds ?? duration.value;
      } else {
        duration.value--;
        activeExamResult.value?.remainingSeconds = duration.value;

        if (duration.value < 1) {
          timer?.cancel();
          submitExam();
        }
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
      activePage.value = 0; // Pastikan page di set ke 0 jika id tidak ada (reset mode)
    }

    // Perbaikan keamanan inisialisasi awal UI
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (pageController.hasClients) {
        pageController.jumpToPage(activePage.value);
      }
    });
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

    // Animate transisi secara aman ke soal berikutnya
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (pageController.hasClients) {
        pageController.animateToPage(
          page,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    });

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
      debugPrint('Silent error on save: $e');
    }
  }

  void setSuspiciousAttempt() async {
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
              padding: const EdgeInsets.all(20),
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Text(
                    'Suspicious Activity Detected!',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.redAccent),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'You did suspicious activity in this exam. If you repeat this activity again, your data will be submitted automatically or you will be disqualified',
                    style: TextStyle(fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 15),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.grey.shade300),
                    onPressed: () {
                      context.pop();
                      setSuspiciousAttempt();
                    },
                    child: const Text('Sorry', style: TextStyle(color: Colors.white)),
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
    // Hindari bentrok jika sedang memproses loading / reset.
    if ((loading.value || activeExamResult.value?.status == ExamResultStatus.pending) && force == false) return;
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
            // 1. MCQ Single Answer - Sama persis dengan correct answer
            final questionAnswerList = [...(question.mcqAnswers ?? [])];
            final userAnswerList = [...(answer.mcqAnswer)];
            if (userAnswerList.length != 1 || questionAnswerList.length != 1) {
              answer.mark = 0;
              answer.isCorrect = false;
            } else if (questionAnswerList.first == userAnswerList.first) {
              totalMark += question.mark!;
              answer.mark = question.mark!;
              answer.isCorrect = true;
            } else {
              answer.mark = 0;
              answer.isCorrect = false;
            }
          } else if (question.questionType == QuestionType.mcqMultipleAnswer) {
            // 2. MCQ Multiple Answer - Persentase & Tidak ada negative marking
            if ((question.mcqAnswers ?? []).isEmpty || (question.mcqOptions ?? []).isEmpty) {
              answer.mark = 0;
              answer.isCorrect = false;
            } else {
              final correctAnswers = [...(question.mcqAnswers ?? [])];
              final userAnswers = [...(answer.mcqAnswer)];

              int correctCount = 0;
              for (var ua in userAnswers) {
                if (correctAnswers.contains(ua)) {
                  correctCount++;
                }
              }

              // Kalkulasi persentase dari jumlah jawaban yang benar, tanpa penalti salah.
              double percentage = correctCount / correctAnswers.length;
              if (percentage > 1.0) percentage = 1.0; // Cap at 100% just in case

              answer.mark = (percentage * question.mark!).clamp(0.0, question.mark!);
              totalMark += answer.mark;
              answer.isCorrect = (answer.mark == question.mark!); // Dianggap true hanya jika benar semua (100%)
            }
          } else if (question.questionType == QuestionType.crossWord) {
            // 3. CrossWord - Persentase dari total jawaban grid (Tidak bergantung pada urutan)

            // Format semua kunci jawaban menjadi huruf kecil dan tanpa spasi berlebih
            final questionAnswerList = (question.crosswordAnswers ?? []).map((e) => e.toString().trim().toLowerCase()).toList();

            // Format jawaban siswa
            final userAnswerList = (answer.crosswordAnswer).map((e) => e.toString().trim().toLowerCase()).toList();

            if (questionAnswerList.isEmpty) {
              answer.mark = 0;
              answer.isCorrect = false;
            } else {
              int correctCount = 0;
              int totalCrosswordAnswers = questionAnswerList.length;

              // Cukup loop jawaban siswa dan cek apakah ada di kunci jawaban
              // Karena UI sudah melarang input ganda di slot yang sama
              for (var ua in userAnswerList) {
                if (ua.isNotEmpty && questionAnswerList.contains(ua)) {
                  correctCount++;
                }
              }

              double percentage = correctCount / totalCrosswordAnswers;
              if (percentage > 1.0) percentage = 1.0; // Mencegah nilai lebih dari 100%

              answer.mark = percentage * question.mark!;
              totalMark += answer.mark;
              answer.isCorrect = (answer.mark == question.mark!); // True jika 100%
            }
          } else if (question.questionType == QuestionType.subjective) {
            // 4. Subjective - Cek auto validate
            if (question.subjectiveAutoValidate ?? false) {
              if ((question.subjectivePossibleAnswers ?? []).isEmpty) {
                answer.mark = 0;
                answer.isCorrect = false;
              } else {
                final userAnswerText = answer.subjectiveAnswer.trim().toLowerCase();
                final possibleAnswers = question.subjectivePossibleAnswers!.map((e) => e.trim().toLowerCase()).toList();

                final isCorrect = possibleAnswers.contains(userAnswerText);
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
