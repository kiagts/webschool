import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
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

  StreamSubscription<QuerySnapshot>? _resultsSubscription;
  Timer? _scheduleTicker;

  // Time calibration offset so we don't make repeated slow network time calls
  Duration _timeOffset = Duration.zero;
  bool _isTimeCalibrated = false;

  DateTime get calibratedNow => DateTime.now().add(_timeOffset);

  bool get isStudent => user.value?.role == 'student';
  bool get isTeacherOrAdmin => ['admin', 'principal', 'teacher'].contains(user.value?.role);

  @override
  void onInit() {
    super.onInit();
    if (activity.type != ActivityType.quiz) {
      errorMessage.value = 'Invalid activity type';
      AppSnackbar.error(context, errorMessage.value);
      return;
    }

    _initializeQuizDetail();

    // Periodically re-check schedule window transitions (start / end time)
    _scheduleTicker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (isStudent) {
        validateQuizAvailability(useCachedTime: true);
      }
    });
  }

  @override
  void onClose() {
    _resultsSubscription?.cancel();
    _scheduleTicker?.cancel();
    token.dispose();
    super.onClose();
  }

  Future<void> _initializeQuizDetail() async {
    isFetchingQuizResults.value = true;
    await _calibrateInternetTime();
    _listenToQuizResults();
  }

  Future<void> _calibrateInternetTime() async {
    if (_isTimeCalibrated) return;
    try {
      final internetTime = await AppService.getInternetTime();
      if (internetTime != null) {
        _timeOffset = internetTime.difference(DateTime.now());
        _isTimeCalibrated = true;
      }
    } catch (e) {
      debugPrint('Failed to calibrate time in QuizDetailController: $e');
    }
  }

  /// Real-time stream listener:
  /// - For students: listens to their own attempts in this classroom & activity
  /// - For teachers/admins: listens to all class attempts for live overview stats
  void _listenToQuizResults() {
    final currentUserId = user.value?.id;
    if (currentUserId == null || currentUserId.isEmpty) {
      errorMessage.value = 'User ID not found';
      isFetchingQuizResults.value = false;
      return;
    }

    _resultsSubscription?.cancel();

    Query query = dbRefs.quizResultRef.where('classroomId', isEqualTo: classroomId).where('activityId', isEqualTo: activity.id).where('programId', isEqualTo: programId);

    if (isStudent) {
      query = query.where('userId', isEqualTo: currentUserId);
    }

    _resultsSubscription = query.snapshots().listen(
      (snapshot) {
        final results = snapshot.docs.where((doc) => doc.exists).map((doc) => QuizResultModel.fromFirestore(doc)).toList();

        // Sort oldest to newest for student attempt numbering (#1, #2, ...)
        results.sort(
          (a, b) => (a.startAt ?? Timestamp.now()).compareTo(b.startAt ?? Timestamp.now()),
        );

        quizResults.assignAll(results);
        isFetchingQuizResults.value = false;

        if (isStudent) {
          validateQuizAvailability(useCachedTime: true);
        }
      },
      onError: (Object e) {
        debugPrint('Error listening to quizResults in QuizDetailController: $e');
        errorMessage.value = 'Gagal memuat data kuis: $e';
        isFetchingQuizResults.value = false;
      },
    );
  }

  /// Manual refresh fallback (kept for API compatibility)
  Future<void> fetchQuizResults() async {
    await _calibrateInternetTime();
    _listenToQuizResults();
  }

  DateTime? get scheduleStartTime => activity.classSchedules?[classroomId]?['startTime']?.toDate();

  DateTime? get scheduleEndTime => activity.classSchedules?[classroomId]?['endTime']?.toDate();

  bool get isScheduleActive {
    final now = calibratedNow;
    final start = scheduleStartTime;
    final end = scheduleEndTime;
    if (start == null || end == null) return false;
    return now.isAfter(start) && now.isBefore(end);
  }

  bool get isScheduleUpcoming {
    final now = calibratedNow;
    final start = scheduleStartTime;
    if (start == null) return false;
    return now.isBefore(start);
  }

  bool get isScheduleEnded {
    final now = calibratedNow;
    final end = scheduleEndTime;
    if (end == null) return false;
    return now.isAfter(end);
  }

  /// Returns any active (pending / in-progress) attempt for the student
  QuizResultModel? get activeAttempt {
    for (final res in quizResults.reversed) {
      if (res.status == QuizResultStatus.pending || res.status == QuizResultStatus.progress) {
        return res;
      }
    }
    return null;
  }

  bool hasPendingOrInProgressQuiz() => activeAttempt != null;

  Future<void> validateQuizAvailability({bool useCachedTime = false}) async {
    if (user.value?.id == null) {
      errorMessage.value = 'User ID not found';
      canStartQuiz.value = false;
      return;
    }

    if (!useCachedTime && !_isTimeCalibrated) {
      await _calibrateInternetTime();
    }

    final maxAttempts = activity.quizNumberOfAttempt ?? 1;
    final attemptCount = quizResults.length;
    final hasActive = hasPendingOrInProgressQuiz();
    final withinWindow = isScheduleActive;

    // If maxAttempts <= 0, treat as unlimited; otherwise enforce attemptCount < maxAttempts
    final underAttemptLimit = maxAttempts <= 0 || attemptCount < maxAttempts;

    canStartQuiz.value = underAttemptLimit && !hasActive && withinWindow;

    if (!withinWindow) {
      errorMessage.value = 'Quiz is not available at this time.';
    } else {
      errorMessage.value = '';
    }
  }

  Future<void> triggerStartQuiz() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      if (!_isTimeCalibrated) {
        final internetTime = await AppService.getInternetTime();
        if (internetTime == null) {
          AppSnackbar.error(context, 'No Internet Connection');
          return;
        }
        _timeOffset = internetTime.difference(DateTime.now());
        _isTimeCalibrated = true;
      }

      final now = calibratedNow;
      final startTime = scheduleStartTime;
      final endTime = scheduleEndTime;

      if (startTime != null && now.isBefore(startTime)) {
        AppSnackbar.error(context, 'Quiz is not yet started');
        return;
      }

      if (endTime != null && now.isAfter(endTime)) {
        AppSnackbar.error(context, 'Quiz is already ended');
        return;
      }

      await checkUserAttempt();
    } catch (e) {
      AppSnackbar.error(context, e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> triggerResumeQuiz(String quizResultId) async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      // Check in-memory list first for instant response, then fallback to direct doc read
      QuizResultModel? quizResult = quizResults.firstWhereOrNull((r) => r.id == quizResultId);

      if (quizResult == null) {
        final docSnapshot = await dbRefs.quizResultRef.doc(quizResultId).get();
        if (!docSnapshot.exists) {
          AppSnackbar.error(context, 'Quiz result not found');
          return;
        }
        quizResult = QuizResultModel.fromFirestore(docSnapshot);
      }

      if (quizResult.status == QuizResultStatus.pending || quizResult.status == QuizResultStatus.progress) {
        _navigateToQuizTaking(quizResult.id!);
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
    // 1. Check if ANY existing attempt is still pending or in progress
    final existingActive = activeAttempt;
    if (existingActive != null && existingActive.id != null) {
      _navigateToQuizTaking(existingActive.id!);
      return;
    }

    // 2. Verify against Firestore in case another device created an attempt
    final querySnapshot = await dbRefs.quizResultRef.where('userId', isEqualTo: user.value?.id ?? '').where('activityId', isEqualTo: activity.id).where('classroomId', isEqualTo: classroomId).where('programId', isEqualTo: programId).get();

    final remoteResults = querySnapshot.docs.where((doc) => doc.exists).map((doc) => QuizResultModel.fromFirestore(doc)).toList();

    // Check if any remote attempt is still unfinished
    final unfinishedRemote = remoteResults.firstWhereOrNull(
      (r) => r.status == QuizResultStatus.pending || r.status == QuizResultStatus.progress,
    );

    if (unfinishedRemote != null && unfinishedRemote.id != null) {
      _navigateToQuizTaking(unfinishedRemote.id!);
      return;
    }

    // 3. Enforce max attempts limit
    final maxAttempts = activity.quizNumberOfAttempt ?? 1;
    if (maxAttempts > 0 && remoteResults.length >= maxAttempts) {
      AppSnackbar.error(
        context,
        'You have reached the maximum number of attempts.',
      );
      return;
    }

    await setNewQuizResult();
  }

  Future<void> setNewQuizResult() async {
    final DocumentReference ref = dbRefs.quizResultRef.doc();
    if (!_isTimeCalibrated) {
      await _calibrateInternetTime();
    }
    final DateTime startTime = calibratedNow;
    final DateTime endTime = startTime.add(Duration(minutes: activity.quizDuration ?? 0));
    final Timestamp startTimestamp = Timestamp.fromDate(startTime);
    final Timestamp endTimestamp = Timestamp.fromDate(endTime);

    // Safe, O(N) question selection without infinite loop risk
    final rawPool = (activity.quizQuestions ?? []).map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    // Deduplicate question IDs to prevent infinite loop when sampling
    final uniquePool = rawPool.toSet().toList();
    final requestedCount = activity.quizNumberOfQuestion ?? uniquePool.length;
    final targetCount = math.min(uniquePool.length, math.max(0, requestedCount));

    List<String> selectedQuestions;
    if (activity.quizRandomQuestion ?? false) {
      final shuffled = [...uniquePool]..shuffle(math.Random());
      selectedQuestions = shuffled.take(targetCount).toList();
    } else {
      selectedQuestions = uniquePool.take(targetCount).toList();
    }

    // Determine Running Year (e.g., "2025-2026")
    String currentRunningYear = '';
    if (Get.isRegistered<InstitutionSettingController>()) {
      currentRunningYear = Get.find<InstitutionSettingController>().schoolSetting.value?.runningYear ?? '';
    }

    if (currentRunningYear.isEmpty || !currentRunningYear.contains('-')) {
      final int currentYear = startTime.year;
      if (startTime.month < 7) {
        currentRunningYear = '${currentYear - 1}-$currentYear';
      } else {
        currentRunningYear = '$currentYear-${currentYear + 1}';
      }
    }

    final QuizResultModel data = QuizResultModel(
      id: ref.id,
      activityId: activity.id,
      classroomId: classroomId,
      programId: programId,
      userId: user.value?.id,
      duration: activity.quizDuration,
      startAt: startTimestamp,
      endAt: endTimestamp,
      status: QuizResultStatus.pending,
      questions: selectedQuestions,
      passingGrade: activity.quizPassingGrade,
      questionTimer: activity.quizQuestionTimer,
      runningYear: currentRunningYear,
    );

    await ref.set(data.toFirestore(), SetOptions(merge: true));
    _navigateToQuizTaking(ref.id);
  }

  void _navigateToQuizTaking(String quizResultId) {
    AppRoutes.pushGlobalScreen(
      child: QuizTakingScreen(
        activityId: activity.id,
        quizResultId: quizResultId,
        classroomId: classroomId,
        programId: programId,
        onQuizSubmitted: (QuizResultModel updatedResult) {
          final idx = quizResults.indexWhere((result) => result.id == updatedResult.id);
          if (idx != -1) {
            quizResults[idx] = updatedResult;
          } else {
            quizResults.add(updatedResult);
          }
          quizResults.sort(
            (a, b) => (a.startAt ?? Timestamp.now()).compareTo(b.startAt ?? Timestamp.now()),
          );
          validateQuizAvailability(useCachedTime: true);
        },
      ),
    );
  }
}
