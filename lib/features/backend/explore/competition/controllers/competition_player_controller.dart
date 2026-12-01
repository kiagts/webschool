import 'dart:async';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:no_screenshot/no_screenshot.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_result_model.dart';
import 'package:skulhub/models/public_question/public_question_model.dart';
import 'package:skulhub/models/user/user_face_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

import '../helpers/competition_proctoring_helper.dart';

class CompetitionPlayerController extends GetxController with WidgetsBindingObserver {
  final String competitionId;
  final String stageId;

  CompetitionPlayerController({required this.competitionId, required this.stageId});

  final dbRefs = Get.find<FirestoreReferences>();
  final user = Get.find<UserController>().userData;
  final _noScreenshot = NoScreenshot.instance;

  // =======================================================================
  // --- STATE KOMPETISI & SOAL ---
  // =======================================================================
  final stage = Rxn<CompetitionStageModel>();
  final currentParticipant = Rxn<CompetitionParticipantModel>();
  final activeResult = Rxn<CompetitionStageResultModel>();

  final questionIds = RxList<String>([]);
  int totalTimeSeconds = 1;

  final questionMap = RxMap<String, PublicQuestionModel>();
  final listAnswer = RxList<StageResultAnswerModel>([]);

  final loading = RxBool(false);
  final isSubmitting = false.obs;

  final isExamPaused = false.obs;
  final proctorMessage = ''.obs;
  final isMessageMinimized = false.obs;

  final activePage = RxInt(0);
  final currentQuestionId = RxString('');
  final duration = RxInt(0);
  final ValueNotifier<int> durationNotifier = ValueNotifier<int>(0);
  final warningDialogOpen = RxBool(false);
  final submitAlertDialogOpen = RxBool(false);

  bool get requiresEndToken => stage.value?.endToken != null && stage.value!.endToken!.isNotEmpty;

  // =======================================================================
  // --- STATE KAMERA, AI PROCTORING, & FOKUS WAJAH (ML KIT) ---
  // =======================================================================
  final ScreenshotController screenshotController = ScreenshotController();
  CompetitionProctoringHelper? proctoringHelper;
  CameraController? cameraController;

  final RxBool isProctoringActive = false.obs;
  bool _isProcessingFrame = false;
  bool _isRequestingPermission = false;
  bool _isScanningToken = false;
  bool _hasUploadedSessionFaceProof = false;
  DateTime? _lastFrameProcessedAt;
  bool _cameraPosInitialized = false;

  final ValueNotifier<Offset> camPosNotifier = ValueNotifier<Offset>(Offset.zero);
  final ValueNotifier<bool> isCameraExpandedNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<List<CompetitionDetectionResult>> detectionsNotifier = ValueNotifier<List<CompetitionDetectionResult>>([]);

  final ValueNotifier<bool> isUserFocusedNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<String> focusWarningReasonNotifier = ValueNotifier<String>('');

  PageController pageController = PageController();
  Timer? timer;
  Timer? _saveDebounceTimer;
  bool _hasUnsavedChanges = false;
  StreamSubscription<firestore.DocumentSnapshot>? resultSubscription;

  DateTime? _lastControllerViolationTime;

  BuildContext? get _globalContext => AppRoutes.rootNavigatorKey.currentContext;

  // =======================================================================
  // --- HELPERS UNTUK UI ---
  // =======================================================================
  String formatTime(int totalSeconds) {
    final int clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final int m = clamped ~/ 60;
    final int s = clamped % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  StageResultAnswerModel? getAnswerForQuestion(String questionId) {
    if (questionId.isEmpty) return null;
    for (int i = 0; i < listAnswer.length; i++) {
      if (listAnswer[i].questionId == questionId) {
        return listAnswer[i];
      }
    }
    return null;
  }

  Color getQuestionStatusColor(
    StageResultAnswerModel? answer, {
    required Color defaultColor,
    required Color reviewColor,
  }) {
    if (answer == null) return defaultColor;
    if (answer.inReview) return reviewColor;
    if (answer.mcqAnswer.isNotEmpty || answer.subjectiveAnswer.isNotEmpty || answer.answerFile.isNotEmpty || answer.crosswordAnswer.isNotEmpty) {
      return const Color(0xFF10B981);
    }
    return defaultColor;
  }

  void initCameraPosition(double screenWidth, double topPadding) {
    if (_cameraPosInitialized) return;
    _cameraPosInitialized = true;
    camPosNotifier.value = Offset((screenWidth / 2) - 40, topPadding + 10);
  }

  // =======================================================================
  // --- LIFECYCLE CONTROLLER ---
  // =======================================================================
  @override
  void onInit() {
    super.onInit();
    _noScreenshot.screenshotOff();
    WidgetsBinding.instance.addObserver(this);

    ever(proctorMessage, (String msg) {
      if (msg.isNotEmpty) {
        isMessageMinimized.value = false;
      }
    });

    _initializeGame();
  }

  @override
  void onClose() {
    _noScreenshot.screenshotOn();
    timer?.cancel();
    _saveDebounceTimer?.cancel();
    resultSubscription?.cancel();
    pageController.dispose();
    WidgetsBinding.instance.removeObserver(this);

    stopProctoring();
    durationNotifier.dispose();
    camPosNotifier.dispose();
    isCameraExpandedNotifier.dispose();
    detectionsNotifier.dispose();
    isUserFocusedNotifier.dispose();
    focusWarningReasonNotifier.dispose();

    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.detached) return;
    if (loading.value || _isRequestingPermission || _isScanningToken || isSubmitting.value) return;

    if (state == AppLifecycleState.resumed && isProctoringActive.value) {
      final status = await Permission.camera.status;
      if (!status.isGranted) {
        isProctoringActive.value = false;
        proctoringHelper?.isPaused = true;

        showWarningDialog(
          "CAMERA_REVOKED",
          AppHelper.translate("fatal_violation"),
          AppHelper.translate("camera_permission_revoked_terminal"),
          isAiViolation: true,
        );
        _initProctoringIfNeeded();
        return;
      }
    }

    if (stage.value?.enableSuspiciousActivity != true || warningDialogOpen.value) return;

    bool lostFocus = false;
    if (kIsWeb) {
      if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
        lostFocus = true;
      }
    } else {
      if (state == AppLifecycleState.inactive || state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
        lostFocus = true;
      }
    }

    if (lostFocus) {
      final now = DateTime.now();
      if (_lastControllerViolationTime != null && now.difference(_lastControllerViolationTime!).inSeconds < 2) {
        return;
      }

      _lastControllerViolationTime = now;
      showWarningDialog(
        'APP_SWITCH',
        AppHelper.translate("suspicious_activity_title"),
        AppHelper.translate("mission_terminal_violation_warning"),
      );
    }
  }

  // =======================================================================
  // --- FUNGSI MENGUNGGAH BUKTI WAJAH BACKGROUND ---
  // =======================================================================
  Future<String?> _uploadFaceProof(Uint8List bytes, String participantId) async {
    try {
      final fileName = 'bg_face_verif_${participantId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child('competition_proofs/$competitionId/$stageId/$fileName');

      final uploadTask = await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      debugPrint("Gagal mengunggah bukti re-verifikasi wajah: $e");
      return null;
    }
  }

  // =======================================================================
  // --- INISIALISASI KAMERA & AI PROCTORING ---
  // =======================================================================
  Future<void> _initProctoringIfNeeded() async {
    if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) return;

    if (isProctoringActive.value || isSubmitting.value) return;

    final isAiEnabled = stage.value?.enableAiObjectDetection ?? false;
    if (!isAiEnabled) return;

    var permissionStatus = await Permission.camera.status;
    if (!permissionStatus.isGranted) {
      _isRequestingPermission = true;
      permissionStatus = await Permission.camera.request();
      _isRequestingPermission = false;
    }

    if (!permissionStatus.isGranted) {
      _showPermissionDeniedDialog();
      return;
    }

    CameraDescription? frontCamera;
    try {
      final cameras = await availableCameras();
      frontCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      cameraController = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: UniversalPlatform.isAndroid ? ImageFormatGroup.yuv420 : ImageFormatGroup.bgra8888,
      );

      await cameraController!.initialize();
    } catch (e) {
      debugPrint("Gagal menginisialisasi kamera: $e");
      return;
    }

    List<double> referenceEmbedding = [];

    if (stage.value?.needsFaceVerification == true) {
      try {
        final faceDoc = await dbRefs.userFacesRef.doc(user.value?.id).get();
        if (faceDoc.exists) {
          final faceData = UserFaceModel.fromFirestore(faceDoc);
          if (faceData.embedding != null && faceData.embedding!.isNotEmpty) {
            referenceEmbedding = faceData.embedding!;
          }
        }
      } catch (e) {
        debugPrint("Error memuat Face Embedding untuk Background Tracker: $e");
      }
    }

    proctoringHelper = CompetitionProctoringHelper(
      schoolId: 'competition_global',
      examId: competitionId,
      examResultId: activeResult.value?.id ?? 'unknown',
      sensorOrientation: frontCamera.sensorOrientation,
      lensDirection: frontCamera.lensDirection,
      referenceEmbedding: referenceEmbedding,
      hasInitialSessionProof: _hasUploadedSessionFaceProof,
      onBackgroundFaceVerified: (Uint8List imageBytes) {
        if (_hasUploadedSessionFaceProof) return;
        final currentUser = user.value;
        final resultId = activeResult.value?.id;
        if (currentUser == null || resultId == null) return;

        _hasUploadedSessionFaceProof = true;
        _uploadFaceProof(imageBytes, currentUser.id!).then((uploadedUrl) {
          if (uploadedUrl != null) {
            dbRefs
                .competitionStageResultRef(competitionId, stageId)
                .doc(resultId)
                .update({
                  'faceVerificationUrls': firestore.FieldValue.arrayUnion([uploadedUrl]),
                })
                .then((_) => debugPrint("✅ Bukti re-verifikasi wajah berhasil disimpan di Firestore."));
          }
        });
      },
      onFocusStateChanged: (isFocused, reason) {
        if (focusWarningReasonNotifier.value != reason) {
          focusWarningReasonNotifier.value = reason;
        }
        if (isUserFocusedNotifier.value != isFocused) {
          isUserFocusedNotifier.value = isFocused;
          // Otomatis perbesar preview kamera saat layar blur (tidak fokus / re-verifikasi wajah)
          // agar peserta dapat melihat posisi wajahnya sendiri dengan jelas.
          isCameraExpandedNotifier.value = !isFocused;
        }
      },
      onDetectionsUpdated: (detections) {
        if (detections.isNotEmpty || detectionsNotifier.value.isNotEmpty) {
          detectionsNotifier.value = detections;
        }
      },
      capturePhotoCallback: () async {
        try {
          if (cameraController != null && cameraController!.value.isInitialized) {
            await WidgetsBinding.instance.endOfFrame;
            return await screenshotController.capture(delay: Duration.zero, pixelRatio: 1.2);
          }
        } catch (e) {
          debugPrint("Gagal mengambil bukti foto: $e");
        }
        return null;
      },
      onViolationDetected: (type, title, message, photoUrl) {
        showWarningDialog(
          type,
          title,
          message,
          isAiViolation: true,
          photoUrl: photoUrl,
          onDialogClosed: () => proctoringHelper?.resume(),
        );
      },
    );

    await proctoringHelper!.initialize();

    if (!isClosed && !isSubmitting.value) {
      isProctoringActive.value = true;
      _startAiStream();
    }
  }

  void _startAiStream() {
    if (cameraController == null || !cameraController!.value.isInitialized) return;

    cameraController!.startImageStream((CameraImage image) async {
      if (_isProcessingFrame || proctoringHelper?.isPaused == true || isSubmitting.value || loading.value || _isScanningToken) {
        return;
      }

      final now = DateTime.now();
      if (_lastFrameProcessedAt != null && now.difference(_lastFrameProcessedAt!).inMilliseconds < 450) {
        return;
      }
      _lastFrameProcessedAt = now;

      _isProcessingFrame = true;
      try {
        await proctoringHelper!.processCameraFrame(image);
      } catch (e) {
        debugPrint("AI Processing Error: $e");
      } finally {
        _isProcessingFrame = false;
      }
    });
  }

  void stopProctoring() {
    isProctoringActive.value = false;
    isUserFocusedNotifier.value = true;
    proctoringHelper?.dispose();
    proctoringHelper = null;
    if (cameraController != null) {
      final cam = cameraController;
      cameraController = null;
      cam!.stopImageStream().catchError((_) {}).whenComplete(() {
        cam.dispose().catchError((_) {});
      });
    }
  }

  void _showPermissionDeniedDialog() {
    final ctx = _globalContext;
    if (ctx == null) return;

    showDialog(
      context: ctx,
      barrierDismissible: false,
      builder: (dialogCtx) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Remix.camera_off_line, color: Color(0xFFE56A63), size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppHelper.translate("camera_denied"),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Text(
            AppHelper.translate("ai_protocol_required"),
            style: const TextStyle(height: 1.5, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                openAppSettings();
              },
              child: Text(AppHelper.translate("settings_id")),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6A82FB),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                _initProctoringIfNeeded();
              },
              child: Text(
                AppHelper.translate("recheck_id"),
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =======================================================================
  // --- INISIALISASI GAME & SOAL KOMPETISI ---
  // =======================================================================
  Future<void> _initializeGame() async {
    loading.value = true;
    try {
      final results = await Future.wait([
        dbRefs.competitionStageRef(competitionId).doc(stageId).get(),
        dbRefs.competitionParticipantRef(competitionId).where('user_id', isEqualTo: user.value!.id).limit(1).get(),
        dbRefs.competitionStageResultRef(competitionId, stageId).where('userId', isEqualTo: user.value!.id).limit(1).get(),
      ]);

      final stageDoc = results[0] as firestore.DocumentSnapshot<Map<String, dynamic>>;
      final pSnap = results[1] as firestore.QuerySnapshot<Map<String, dynamic>>;
      final resQuery = results[2] as firestore.QuerySnapshot<Map<String, dynamic>>;

      stage.value = CompetitionStageModel.fromFirestore(stageDoc);
      currentParticipant.value = CompetitionParticipantModel.fromFirestore(pSnap.docs.first);

      if (resQuery.docs.isNotEmpty) {
        activeResult.value = CompetitionStageResultModel.fromFirestore(resQuery.docs.first);
        listAnswer.assignAll(activeResult.value?.answers ?? []);
      } else {
        throw Exception(AppHelper.translate("exam_session_not_found"));
      }

      final List<String> qIds = activeResult.value!.questionIds.map((e) => e.toString()).toList();
      totalTimeSeconds = activeResult.value!.totalTimeSeconds > 0 ? activeResult.value!.totalTimeSeconds : 1;

      final List<Future<firestore.QuerySnapshot>> chunkFutures = [];
      for (var i = 0; i < qIds.length; i += 10) {
        final chunk = qIds.sublist(i, i + 10 > qIds.length ? qIds.length : i + 10);
        chunkFutures.add(
          dbRefs.publicQuestionRef.where(firestore.FieldPath.documentId, whereIn: chunk).get(),
        );
      }

      final snapshots = await Future.wait(chunkFutures);
      final Map<String, PublicQuestionModel> tempMap = {};
      for (final snapshot in snapshots) {
        for (final doc in snapshot.docs) {
          final q = PublicQuestionModel.fromFirestore(doc);
          tempMap[q.id] = q;
        }
      }
      questionMap.assignAll(tempMap);
      questionIds.assignAll(qIds);

      isExamPaused.value = activeResult.value?.isPaused ?? false;
      proctorMessage.value = activeResult.value?.proctorMessage ?? '';

      duration.value = activeResult.value!.remainingSeconds;
      durationNotifier.value = duration.value;
      _startTimer();
      _listenToUpdates();
      _getCurrentQuestion();

      loading.value = false;
      _initProctoringIfNeeded();
    } catch (e) {
      loading.value = false;
      if (_globalContext != null) {
        AppSnackbar.error(
          _globalContext!,
          AppHelper.translate("initial_sequence_failed", args: [e.toString()]),
        );
        await Future.delayed(const Duration(seconds: 2));
        if (_globalContext!.canPop()) _globalContext!.pop();
      }
    }
  }

  void _startTimer() {
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (loading.value || isExamPaused.value || isSubmitting.value) return;

      duration.value--;
      durationNotifier.value = duration.value;

      if (duration.value % 15 == 0 && activeResult.value != null) {
        dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).update({'remainingSeconds': duration.value}).catchError((_) {});
      }

      if (duration.value < 1) {
        timer?.cancel();
        submitExam(force: true);
      }
    });
  }

  void _handleKickOut(String message) {
    timer?.cancel();
    _saveDebounceTimer?.cancel();
    resultSubscription?.cancel();
    stopProctoring();
    isSubmitting.value = false;
    loading.value = true;

    final ctx = _globalContext;
    if (ctx != null) {
      AppSnackbar.error(ctx, message);
      Future.delayed(const Duration(seconds: 1), () {
        if (ctx.mounted) {
          Navigator.of(ctx).popUntil((route) => route is! PopupRoute);
          if (ctx.canPop()) {
            ctx.pop();
          }
        }
      });
    }
  }

  void _listenToUpdates() {
    resultSubscription = dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).snapshots().listen((snapshot) {
      if (isSubmitting.value) return;

      if (!snapshot.exists) {
        _handleKickOut(AppHelper.translate("exam_data_deleted_by_proctor"));
        return;
      }

      final updated = CompetitionStageResultModel.fromFirestore(snapshot);
      final currentStatus = activeResult.value?.status;

      if (!isSubmitting.value && (updated.status == StageResultStatus.submitted || updated.status == StageResultStatus.auto_submitted || updated.status == StageResultStatus.suspended)) {
        String msg = updated.status == StageResultStatus.suspended ? AppHelper.translate("operation_suspended_by_commander") : AppHelper.translate("operation_completed_by_proctor");
        _handleKickOut(updated.proctorMessage.isNotEmpty ? updated.proctorMessage : msg);
        activeResult.value = updated;
        return;
      }

      if (updated.status == StageResultStatus.pending && currentStatus != updated.status) {
        _handleKickOut(updated.proctorMessage.isNotEmpty ? updated.proctorMessage : AppHelper.translate("session_reset_by_proctor_reenter"));
        return;
      }

      bool wasPaused = isExamPaused.value;
      if (isExamPaused.value != updated.isPaused) {
        isExamPaused.value = updated.isPaused;
      }
      if (proctorMessage.value != updated.proctorMessage) {
        proctorMessage.value = updated.proctorMessage;
      }

      final current = activeResult.value;
      if (current == null || current.status != updated.status || current.isPaused != updated.isPaused || current.endAt != updated.endAt) {
        activeResult.value = updated;
      } else {
        current.isPaused = updated.isPaused;
        current.status = updated.status;
        current.proctorMessage = updated.proctorMessage;
        current.endAt = updated.endAt;
      }

      if (wasPaused && !updated.isPaused && updated.endAt != null) {
        final diff = updated.endAt!.toDate().difference(DateTime.now()).inSeconds;
        duration.value = diff > 0 ? diff : 0;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (pageController.hasClients) {
            pageController.jumpToPage(activePage.value);
          }
        });
      }
    });
  }

  // =======================================================================
  // --- NAVIGASI & JAWABAN PESERTA ---
  // =======================================================================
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
    if (page >= questionIds.length || page < 0 || page == activePage.value) return;
    activePage.value = page;
    currentQuestionId.value = questionIds[page];
    _scheduleSaveAnswer();
    if (pageController.hasClients) {
      pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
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
    _scheduleSaveAnswer();
  }

  void _scheduleSaveAnswer() {
    _hasUnsavedChanges = true;
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = Timer(const Duration(milliseconds: 600), () {
      saveAnswer();
    });
  }

  Future<void> saveAnswer() async {
    _saveDebounceTimer?.cancel();
    if (activeResult.value == null || questionIds.isEmpty || isSubmitting.value) return;
    _hasUnsavedChanges = false;
    try {
      final int pageIdx = activePage.value.clamp(0, questionIds.length - 1);
      await dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).update({
        'answers': listAnswer.map((a) => a.toMap()).toList(),
        'currentQuestionId': questionIds[pageIdx],
        'remainingSeconds': duration.value,
      });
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
      if (ans.mcqAnswer.length == 1 && ans.mcqAnswer.first == optionId) return;
      ans.mcqAnswer = [optionId];
      listAnswer[index] = ans;
    }
    _scheduleSaveAnswer();
  }

  void answerMultipleMcq(String questionId, String optionId) {
    int index = listAnswer.indexWhere((e) => e.questionId == questionId);
    if (index == -1) {
      listAnswer.add(StageResultAnswerModel(questionId: questionId, mcqAnswer: [optionId]));
    } else {
      var ans = listAnswer[index];
      final updated = List<dynamic>.from(ans.mcqAnswer);
      if (updated.contains(optionId)) {
        updated.remove(optionId);
      } else {
        updated.add(optionId);
      }
      ans.mcqAnswer = updated;
      listAnswer[index] = ans;
    }
    _scheduleSaveAnswer();
  }

  void answerSubjective(String questionId, String text, {String fileUrl = ''}) {
    int index = listAnswer.indexWhere((e) => e.questionId == questionId);
    if (index == -1) {
      listAnswer.add(
        StageResultAnswerModel(
          questionId: questionId,
          subjectiveAnswer: text,
          answerFile: fileUrl,
        ),
      );
    } else {
      final ans = listAnswer[index];
      if (ans.subjectiveAnswer == text && ans.answerFile == fileUrl) return;
      ans.subjectiveAnswer = text;
      ans.answerFile = fileUrl;
      listAnswer[index] = ans;
    }
    _scheduleSaveAnswer();
  }

  void answerCrossword(String questionId, List<dynamic> answers, String grid) {
    int index = listAnswer.indexWhere((e) => e.questionId == questionId);
    if (index == -1) {
      listAnswer.add(
        StageResultAnswerModel(
          questionId: questionId,
          crosswordAnswer: List<dynamic>.from(answers),
          crosswordGrid: grid,
        ),
      );
    } else {
      final ans = listAnswer[index];
      if (ans.crosswordGrid == grid && listEquals(ans.crosswordAnswer, answers)) {
        return;
      }
      ans.crosswordAnswer = List<dynamic>.from(answers);
      ans.crosswordGrid = grid;
      listAnswer[index] = ans;
    }
    _scheduleSaveAnswer();
  }

  // =======================================================================
  // --- PELANGGARAN, DIALOG PERINGATAN, SCANNER END TOKEN & SUBMIT ---
  // =======================================================================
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

  Future<bool> _recordSuspiciousAttemptAndCheckForceSubmit() async {
    final tolerance = stage.value?.suspiciousTolerance ?? 0;
    final userAttempted = activeResult.value?.suspiciousAttempts ?? 0;
    final String logMsg = AppHelper.translate("operative_left_terminal_interface");

    if (tolerance < 1) {
      await _logViolation('APP_SWITCH', logMsg);
      return false;
    }

    final int nextAttempts = userAttempted + 1;
    activeResult.value?.suspiciousAttempts = nextAttempts;

    try {
      await dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).update({
        'suspiciousAttempts': nextAttempts,
        'violationLogs': firestore.FieldValue.arrayUnion([
          {
            'type': 'APP_SWITCH',
            'message': logMsg,
            'timestamp': firestore.Timestamp.now(),
          },
        ]),
      });
    } catch (e) {
      debugPrint("Gagal mencatat pelanggaran APP_SWITCH: $e");
    }

    return nextAttempts > tolerance;
  }

  Future<bool> _recordAiSuspiciousAttemptAndCheckForceSubmit(
    String type,
    String message, {
    String? photoUrl,
  }) async {
    final aiTolerance = stage.value?.aiObjectTolerance ?? 0;
    final userAiAttempted = activeResult.value?.suspiciousAttempts ?? 0;
    final int nextAttempts = userAiAttempted + 1;

    activeResult.value?.suspiciousAttempts = nextAttempts;

    try {
      await dbRefs.competitionStageResultRef(competitionId, stageId).doc(activeResult.value!.id).update({
        'suspiciousAttempts': nextAttempts,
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
      debugPrint("Gagal mencatat pelanggaran AI: $e");
    }

    return nextAttempts > aiTolerance;
  }

  void setSuspiciousAttempt() async {
    final shouldForceSubmit = await _recordSuspiciousAttemptAndCheckForceSubmit();
    if (shouldForceSubmit) {
      await submitExam(force: true);
    }
  }

  void setAiSuspiciousAttempt(String type, String message, {String? photoUrl}) async {
    final shouldForceSubmit = await _recordAiSuspiciousAttemptAndCheckForceSubmit(
      type,
      message,
      photoUrl: photoUrl,
    );
    if (shouldForceSubmit) {
      await submitExam(force: true);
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
    if (warningDialogOpen.value || isSubmitting.value || _globalContext == null) {
      if (onDialogClosed != null) {
        Future.delayed(const Duration(seconds: 3), onDialogClosed);
      }
      return;
    }
    warningDialogOpen.value = true;

    // Cek terlebih dahulu apakah pelanggaran ini melewati batas toleransi
    final int currentAttempts = activeResult.value?.suspiciousAttempts ?? 0;
    final int nextAttempts = currentAttempts + 1;
    final bool willExceedTolerance = isAiViolation ? nextAttempts > (stage.value?.aiObjectTolerance ?? 0) : ((stage.value?.suspiciousTolerance ?? 0) >= 1 && nextAttempts > (stage.value?.suspiciousTolerance ?? 0));

    // Jika sudah melebihi toleransi, jangan buka AppModal.show di atas/bawah dialog hasil;
    // langsung kunci ujian, catat pelanggaran, dan lakukan auto-submit.
    if (willExceedTolerance) {
      if (isAiViolation) {
        await _recordAiSuspiciousAttemptAndCheckForceSubmit(type, message, photoUrl: photoUrl);
      } else {
        await _recordSuspiciousAttemptAndCheckForceSubmit();
      }
      warningDialogOpen.value = false;
      await submitExam(force: true);
      return;
    }

    // Jika masih dalam batas toleransi, catat di background dan tampilkan dialog peringatan
    if (isAiViolation) {
      _recordAiSuspiciousAttemptAndCheckForceSubmit(type, message, photoUrl: photoUrl);
    } else {
      _recordSuspiciousAttemptAndCheckForceSubmit();
    }

    await AppModal.show(
      context: _globalContext!,
      builder: (dialogCtx) => WillPopScope(
        onWillPop: () async => false,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Container(
            color: Theme.of(dialogCtx).scaffoldBackgroundColor.withOpacity(0.4),
            alignment: Alignment.center,
            child: Container(
              padding: const EdgeInsets.all(24),
              margin: const EdgeInsets.all(24),
              constraints: const BoxConstraints(maxWidth: 400),
              decoration: BoxDecoration(
                color: Theme.of(dialogCtx).cardColor,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE56A63).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      EvaIcons.alertTriangleOutline,
                      size: 40,
                      color: Color(0xFFE56A63),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    style: Theme.of(dialogCtx).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    style: Theme.of(dialogCtx).textTheme.bodySmall?.copyWith(
                      color: Theme.of(dialogCtx).colorScheme.onSurface.withOpacity(0.6),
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
                        Navigator.of(dialogCtx).pop();
                        await Future.delayed(const Duration(seconds: 3));
                        warningDialogOpen.value = false;
                        if (onDialogClosed != null) onDialogClosed();
                      },
                      child: Text(
                        AppHelper.translate("i_understand"),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          letterSpacing: 0.5,
                        ),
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

  void openScannerForEndToken({required VoidCallback onInvalidToken}) {
    final ctx = _globalContext;
    if (ctx == null) return;

    _isScanningToken = true;
    proctoringHelper?.isPaused = true;
    bool hasPoppedScanner = false;

    Navigator.of(ctx)
        .push<String>(
          MaterialPageRoute(
            builder: (scannerCtx) => Scaffold(
              appBar: AppBar(title: Text(AppHelper.translate("scan_end_token"))),
              body: MobileScanner(
                onDetect: (capture) {
                  if (hasPoppedScanner) return;
                  for (final barcode in capture.barcodes) {
                    if (barcode.rawValue != null) {
                      hasPoppedScanner = true;
                      Navigator.of(scannerCtx).pop(barcode.rawValue);
                      break;
                    }
                  }
                },
              ),
            ),
          ),
        )
        .then((scannedValue) {
          _isScanningToken = false;
          if (scannedValue != null) {
            if (scannedValue.trim() == (stage.value?.endToken ?? '').trim()) {
              submitExam();
            } else {
              proctoringHelper?.resume();
              if (ctx.mounted) AppSnackbar.error(ctx, AppHelper.translate("invalid_end_token"));
              onInvalidToken();
            }
          } else {
            proctoringHelper?.resume();
          }
        });
  }

  void confirmSubmitWithToken(String inputToken, BuildContext dialogContext) {
    if (requiresEndToken) {
      if (inputToken.trim() == (stage.value?.endToken ?? '').trim()) {
        FocusScope.of(dialogContext).unfocus();
        Navigator.of(dialogContext).pop('SUBMIT');
        Future.microtask(() => submitExam());
      } else {
        AppSnackbar.error(_globalContext ?? dialogContext, AppHelper.translate("invalid_end_token"));
      }
    } else {
      FocusScope.of(dialogContext).unfocus();
      Navigator.of(dialogContext).pop('SUBMIT');
      Future.microtask(() => submitExam());
    }
  }

  Future<void> submitExam({bool force = false}) async {
    if (isSubmitting.value) return;
    isSubmitting.value = true;
    timer?.cancel();
    _saveDebounceTimer?.cancel();
    resultSubscription?.cancel();
    stopProctoring();

    // Tutup semua dialog/popup yang mungkin masih terbuka (mis. dialog peringatan/sidesheet)
    final ctxBeforeSubmit = _globalContext;
    if (ctxBeforeSubmit != null && ctxBeforeSubmit.mounted) {
      Navigator.of(ctxBeforeSubmit).popUntil((route) => route is! PopupRoute);
    }

    double obtainedScore = 0.0;
    double maxPossibleScore = 0.0;

    final Map<String, StageResultAnswerModel> answerByQuestionId = {
      for (final a in listAnswer) a.questionId: a,
    };

    for (var qId in questionIds) {
      final q = questionMap[qId];
      if (q == null) continue;

      final double questionMark = q.mark ?? 10.0;
      maxPossibleScore += questionMark;

      final answer = answerByQuestionId[qId];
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

      List<ParticipantStageLogModel> existingLogs = List<ParticipantStageLogModel>.from(currentParticipant.value?.stageLogs ?? []);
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

      // Matikan overlay loading "Mengunci terminal..." begitu data selesai tersimpan
      // dan tampilkan dialog hasil eksekusi.
      isSubmitting.value = false;

      _showExecutionResultDialog(
        status,
        finalScorePercentage,
        targetContext: _globalContext,
      );
    } catch (e) {
      debugPrint('Error submit: $e');
      isSubmitting.value = false;
      final ctx = _globalContext;
      if (ctx != null) {
        AppSnackbar.error(
          ctx,
          AppHelper.translate("failed_to_transmit_data", args: [e.toString()]),
        );
      }
    }
  }

  void _showExecutionResultDialog(
    ParticipantStageStatus status,
    double scorePercentage, {
    BuildContext? targetContext,
  }) {
    final ctx = targetContext ?? _globalContext;
    if (ctx == null || !ctx.mounted) return;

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
      message = AppHelper.translate("secured_score_message", args: [displayScore]);
    } else if (status == ParticipantStageStatus.failed) {
      color = const Color(0xFFE56A63);
      icon = EvaIcons.closeCircle;
      title = AppHelper.translate("mission_failed_caps");
      message = AppHelper.translate("secured_score_message", args: [displayScore]);
    } else {
      color = const Color(0xFFF59E0B);
      icon = EvaIcons.clockOutline;
      title = AppHelper.translate("awaiting_evaluation_caps");
      message = AppHelper.translate("secured_score_evaluating_message", args: [displayScore]);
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
                    BoxShadow(
                      color: color.withOpacity(0.15),
                      blurRadius: 40,
                      spreadRadius: 5,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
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
                          Navigator.of(dialogCtx).popUntil((route) => route is! PopupRoute);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (ctx.mounted && ctx.canPop()) {
                              ctx.pop();
                            }
                          });
                        },
                        child: Text(
                          AppHelper.translate("return_to_hub"),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            letterSpacing: 1.0,
                          ),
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
