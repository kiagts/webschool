import 'dart:async';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:kiosk_mode/kiosk_mode.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:no_screenshot/no_screenshot.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_face_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

import '../../../../config/themes/app_theme.dart';
import '../../../../constans/app_constants.dart';
import '../helpers/proctoring_helper.dart';

class ExamPlayerController extends GetxController with WidgetsBindingObserver {
  final String examId;
  final String? examResultId;
  final String classroomId;
  final String examEventId;
  final String? initialFaceProofUrl;
  final BuildContext context;
  final Function(ExamResultModel)? onExamSubmitted;

  ExamPlayerController({
    required this.examId,
    required this.examResultId,
    required this.classroomId,
    required this.examEventId,
    this.initialFaceProofUrl,
    required this.context,
    this.onExamSubmitted,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final userCtrl = Get.find<UserController>();
  final user = Get.find<UserController>().userData;
  final _noScreenshot = NoScreenshot.instance;

  // =======================================================================
  // --- STATE UJIAN & SOAL ---
  // =======================================================================
  final activeExamResult = Rxn<ExamResultModel>();
  final exam = Rxn<OnlineExamModel>();
  final listAnswer = RxList<ExamResultAnswerModel>([]);
  final questionMap = RxMap<String, QuestionModel>();

  final questionIds = RxList<String>([]);
  final isExamPaused = RxBool(false);
  final proctorMessage = RxString('');
  final isMessageMinimized = RxBool(false);

  final activePage = RxInt(0);
  final currentQuestion = RxString('');
  final duration = RxInt(0);
  final qDuration = RxInt(0);
  final qProgressValue = RxDouble(0);
  final loading = RxBool(false);
  final isSubmitting = RxBool(false);
  final warningDialogOpen = RxBool(false);
  final submitAlertDialogOpen = RxBool(false);

  // =======================================================================
  // --- STATE KAMERA, AI PROCTORING, & FOKUS WAJAH (ML KIT) ---
  // =======================================================================
  final ScreenshotController screenshotController = ScreenshotController();
  ProctoringHelper? proctoringHelper;
  CameraController? cameraController;

  final RxBool isProctoringActive = false.obs;
  bool _isProcessingFrame = false;
  bool _isRequestingPermission = false;
  bool _isScanningToken = false;
  DateTime? _lastFrameProcessedAt;
  bool _cameraPosInitialized = false;

  final ValueNotifier<Offset> camPosNotifier = ValueNotifier<Offset>(Offset.zero);
  final ValueNotifier<bool> isCameraExpandedNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<List<DetectionResult>> detectionsNotifier = ValueNotifier<List<DetectionResult>>([]);

  final ValueNotifier<bool> isUserFocusedNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<String> focusWarningReasonNotifier = ValueNotifier<String>('');

  DateTime? _lastControllerViolationTime;

  PageController pageController = PageController();
  Timer? timer;
  Timer? questionTimer;
  Timer? _saveDebounceTimer;
  StreamSubscription<firestore.DocumentSnapshot>? examResultSubscription;

  // =======================================================================
  // --- GETTERS & HELPERS UNTUK UI ---
  // =======================================================================
  bool get canSubmit {
    final allowedMinutes = exam.value?.submissionAllowedInLastMinutes;
    if (allowedMinutes == null || allowedMinutes == 0) return true;
    final allowedSeconds = allowedMinutes * 60;
    return duration.value <= allowedSeconds;
  }

  int get secondsUntilSubmitAllowed {
    final allowedMinutes = exam.value?.submissionAllowedInLastMinutes;
    if (allowedMinutes == null || allowedMinutes == 0) return 0;
    final allowedSeconds = allowedMinutes * 60;
    final diff = duration.value - allowedSeconds;
    return diff > 0 ? diff : 0;
  }

  bool get requiresEndToken => exam.value?.endToken != null && exam.value!.endToken!.isNotEmpty;

  int get displayQuestionCount {
    final currentExam = exam.value;
    if (currentExam == null) return 0;
    final int configuredCount = currentExam.numberOfQuestions ?? 0;
    final int actualAddedCount = (currentExam.questions ?? []).length;
    return actualAddedCount > configuredCount ? configuredCount : actualAddedCount;
  }

  String get watermarkText {
    final currentUser = user.value;
    return "${currentUser?.regId ?? 'ID'} - ${currentUser?.name?.toUpperCase() ?? 'STUDENT'}";
  }

  ExamResultAnswerModel? getAnswerForQuestion(String questionId) {
    if (questionId.isEmpty) return null;
    for (int i = 0; i < listAnswer.length; i++) {
      if (listAnswer[i].questionId == questionId) {
        return listAnswer[i];
      }
    }
    return null;
  }

  Color getQuestionStatusColor(ExamResultAnswerModel? answer) {
    if (answer == null) return Colors.grey.shade600;
    if (answer.inReview) return AppTheme.orange;
    if (answer.mcqAnswer.isNotEmpty) return AppTheme.green;
    if (answer.crosswordAnswer.isNotEmpty) return AppTheme.green;
    if (answer.subjectiveAnswer.isNotEmpty || answer.answerFile.isNotEmpty) return AppTheme.green;
    return Colors.grey.shade600;
  }

  void initCameraPosition(double screenWidth, double topPadding) {
    if (_cameraPosInitialized) return;
    _cameraPosInitialized = true;
    const double cameraWidth = 80.0;
    camPosNotifier.value = Offset((screenWidth / 2) - (cameraWidth / 2), topPadding);
  }

  void _safePopExamScreen() {
    if (!context.mounted) return;
    Navigator.of(context).popUntil((route) => route is! PopupRoute);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted && context.canPop()) {
        context.pop();
      }
    });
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

    initData();
  }

  @override
  void onClose() {
    _noScreenshot.screenshotOn();
    timer?.cancel();
    questionTimer?.cancel();
    _saveDebounceTimer?.cancel();
    examResultSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    pageController.dispose();

    _disposeProctoringAndCamera();
    camPosNotifier.dispose();
    isCameraExpandedNotifier.dispose();
    detectionsNotifier.dispose();
    isUserFocusedNotifier.dispose();
    focusWarningReasonNotifier.dispose();

    _stopKioskModeIfNeeded();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.detached) return;
    if (loading.value || isSubmitting.value || _isRequestingPermission || _isScanningToken) return;

    if (state == AppLifecycleState.resumed && isProctoringActive.value) {
      final status = await Permission.camera.status;
      if (!status.isGranted) {
        isProctoringActive.value = false;
        proctoringHelper?.isPaused = true;

        showWarningDialog(
          "CAMERA_REVOKED",
          "Pelanggaran Fatal",
          AppHelper.translate("camera_permission_revoked_mid_exam"),
          isAiViolation: true,
        );

        _initProctoringIfNeeded();
        return;
      }
    }

    if (!(exam.value?.enableSuspiciousProtection ?? false) || warningDialogOpen.value) return;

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
        AppHelper.translate("suspicious_activity"),
        AppHelper.translate("exam_integrity_warning_long"),
      );
    }
  }

  // =======================================================================
  // --- FUNGSI UNTUK MENGUNGGAH BUKTI RE-VERIFIKASI WAJAH BACKGROUND ---
  // =======================================================================
  Future<String?> _uploadFaceProof(Uint8List bytes, String studentId) async {
    try {
      final fileName = 'bg_face_verif_${studentId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child('exam_proofs/$examId/$fileName');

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

    final isAiEnabled = exam.value?.enableAiProctoring ?? false;
    if (!isAiEnabled) return;

    var permissionStatus = await Permission.camera.status;
    if (!permissionStatus.isGranted) {
      _isRequestingPermission = true;
      permissionStatus = await Permission.camera.request();
      _isRequestingPermission = false;
    }

    if (!permissionStatus.isGranted) {
      if (context.mounted) _showPermissionDeniedDialog();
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

    final schoolId = Get.find<InstitutionSettingController>().schoolSetting.value?.id ?? 'UNKNOWN_SCHOOL';

    List<double> referenceEmbedding = [];
    if (exam.value?.needsFaceVerification == true) {
      try {
        final faceDoc = await dbRefs.userFacesRef.doc(user.value?.id).get();
        if (faceDoc.exists) {
          final faceData = UserFaceModel.fromFirestore(faceDoc);
          if (faceData.embedding != null && faceData.embedding!.isNotEmpty) {
            referenceEmbedding = faceData.embedding!;
          }
        }
      } catch (e) {
        debugPrint("Error memuat Face Embedding untuk Background Proctoring: $e");
      }
    }

    proctoringHelper = ProctoringHelper(
      schoolId: schoolId,
      examId: examId,
      examResultId: examResultId ?? activeExamResult.value?.id ?? '',
      sensorOrientation: frontCamera.sensorOrientation,
      lensDirection: frontCamera.lensDirection,
      referenceEmbedding: referenceEmbedding,
      onBackgroundFaceVerified: (Uint8List imageBytes) {
        final currentUser = user.value;
        final resultId = activeExamResult.value?.id;
        if (currentUser == null || resultId == null) return;

        _uploadFaceProof(imageBytes, currentUser.id!).then((uploadedUrl) {
          if (uploadedUrl != null) {
            activeExamResult.value?.faceVerificationUrls.add(uploadedUrl);

            dbRefs.examResultsRef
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
            return await screenshotController.capture(
              delay: Duration.zero,
              pixelRatio: 1.2,
            );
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
          onDialogClosed: () {
            proctoringHelper?.resume();
          },
        );
      },
    );

    await proctoringHelper!.initialize();

    if (!isClosed && !isSubmitting.value && context.mounted) {
      isProctoringActive.value = true;
      _startAiStream();
    }
  }

  void _startAiStream() {
    if (cameraController == null || !cameraController!.value.isInitialized) return;

    cameraController!.startImageStream((CameraImage image) async {
      if (_isProcessingFrame || proctoringHelper?.isPaused == true || loading.value || isSubmitting.value || _isScanningToken) {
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
        debugPrint("Error AI Processing: $e");
      } finally {
        _isProcessingFrame = false;
      }
    });
  }

  void _disposeProctoringAndCamera() {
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
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(EvaIcons.cameraOutline, color: AppTheme.red, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppHelper.translate("camera_access_denied"),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: const Text(
            "Ujian ini menggunakan sistem Pengawasan AI berstandar tinggi. Anda wajib memberikan izin akses kamera untuk dapat melanjutkan ujian.\n\nJika Anda memilih 'Jangan Pernah Tanya Lagi', Anda harus membukanya secara manual di Pengaturan HP Anda.",
            style: TextStyle(height: 1.5, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                openAppSettings();
              },
              child: Text(AppHelper.translate("open_settings")),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.deepBlue,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                _initProctoringIfNeeded();
              },
              child: Text(
                AppHelper.translate("recheck_permissions"),
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =======================================================================
  // --- INISIALISASI DATA UJIAN ---
  // =======================================================================
  Future<void> _logViolation(String type, String message, {String? photoUrl}) async {
    final newLog = ExamViolationLogModel(
      type: type,
      message: message,
      timestamp: firestore.Timestamp.now(),
      photoUrl: photoUrl,
    );

    activeExamResult.value?.violationLogs.add(newLog);

    try {
      await dbRefs.examResultsRef.doc(activeExamResult.value!.id).update({
        'violationLogs': firestore.FieldValue.arrayUnion([newLog.toMap()]),
      });
    } catch (e) {
      debugPrint("Gagal menyimpan log pelanggaran: $e");
    }
  }

  void _stopKioskModeIfNeeded() {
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
        if (context.mounted) context.pop();
        return;
      }

      final examDoc = await dbRefs.onlineExamRef.doc(examId).get();
      if (!examDoc.exists) {
        AppSnackbar.error(context, AppHelper.translate("exam_does_not_exist"));
        await Future.delayed(const Duration(seconds: 3));
        if (context.mounted) context.pop();
        return;
      }

      exam.value = OnlineExamModel.fromFirestore(examDoc);

      if (UniversalPlatform.isAndroid || UniversalPlatform.isIOS) {
        if (exam.value?.kioskMode == true) {
          startKioskMode().catchError((e) => debugPrint('Failed to start Kiosk Mode: $e'));
        }
      }

      final now = await AppService.getInternetTime() ?? DateTime.now();
      final startTime = exam.value?.classSchedules[classroomId]?.start;
      final endTime = exam.value?.classSchedules[classroomId]?.end;

      if (startTime == null || endTime == null || now.isBefore(startTime) || now.isAfter(endTime)) {
        AppSnackbar.error(context, AppHelper.translate("exam_not_available_at_this_time"));
        await Future.delayed(const Duration(seconds: 3));
        if (context.mounted) context.pop();
        return;
      }

      if (examResultId != null) {
        final examResultDoc = await dbRefs.examResultsRef.doc(examResultId).get();
        if (!examResultDoc.exists) {
          AppSnackbar.error(context, AppHelper.translate("exam_result_not_found"));
          await Future.delayed(const Duration(seconds: 3));
          if (context.mounted) context.pop();
          return;
        }
        activeExamResult.value = ExamResultModel.fromFirestore(examResultDoc);

        if (activeExamResult.value?.status == ExamResultStatus.pending) {
          final durationMinutes = exam.value?.durationMinutes ?? 60;
          final resetStart = firestore.Timestamp.fromDate(now);
          final resetEnd = firestore.Timestamp.fromDate(now.add(Duration(minutes: durationMinutes)));
          final firstQuestionId = activeExamResult.value!.questions.isNotEmpty ? activeExamResult.value!.questions.first.toString() : '';

          List<String> currentFaceUrls = List.from(activeExamResult.value!.faceVerificationUrls);
          if (initialFaceProofUrl != null) {
            currentFaceUrls.add(initialFaceProofUrl!);
          }

          activeExamResult.value!.status = ExamResultStatus.working;
          activeExamResult.value!.startAt = resetStart;
          activeExamResult.value!.endAt = resetEnd;
          activeExamResult.value!.remainingSeconds = durationMinutes * 60;
          activeExamResult.value!.timeSpentSeconds = 0;
          activeExamResult.value!.isPaused = false;
          activeExamResult.value!.answers = [];
          activeExamResult.value!.currentQuestionId = firstQuestionId;
          activeExamResult.value!.faceVerificationUrls = currentFaceUrls;

          listAnswer.clear();
          activePage.value = 0;

          await dbRefs.examResultsRef.doc(activeExamResult.value!.id).update({
            'status': examResultStatusRequest(ExamResultStatus.working),
            'startAt': resetStart,
            'endAt': resetEnd,
            'remainingSeconds': durationMinutes * 60,
            'timeSpentSeconds': 0,
            'isPaused': false,
            'answers': [],
            'currentQuestionId': firstQuestionId.isNotEmpty ? firstQuestionId : firestore.FieldValue.delete(),
            'faceVerificationUrls': currentFaceUrls,
          });
        }
      } else {
        final maxAttempts = exam.value?.maxAttempts ?? 1;
        final querySnapshot = await dbRefs.examResultsRef.where('studentId', isEqualTo: user.value!.id).where('classroomId', isEqualTo: classroomId).where('examId', isEqualTo: examId).where('examEventId', isEqualTo: examEventId).get();
        final existingResults = querySnapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();
        final activeResult = existingResults.firstWhereOrNull(
          (r) => r.status == ExamResultStatus.working || r.status == ExamResultStatus.paused || r.status == ExamResultStatus.pending,
        );

        if (activeResult != null) {
          activeExamResult.value = activeResult;
        } else {
          if (existingResults.length >= maxAttempts) {
            AppSnackbar.error(context, 'Maximum exam attempts reached');
            await Future.delayed(const Duration(seconds: 3));
            if (context.mounted) context.pop();
            return;
          }

          final durationMinutes = exam.value?.durationMinutes ?? 60;
          List<dynamic> finalQuestions = List.from(exam.value?.questions ?? []);

          if (exam.value?.isRandomQuestion == true) {
            finalQuestions.shuffle();
          }

          final int? limit = exam.value?.numberOfQuestions;
          if (limit != null && limit > 0 && limit < finalQuestions.length) {
            finalQuestions = finalQuestions.sublist(0, limit);
          }

          String fetchedClassroomName = '';
          try {
            final classList = await AcademyService.getClassroomByListId([classroomId]);
            if (classList.isNotEmpty) {
              fetchedClassroomName = classList.first.name ?? '';
            }
          } catch (e) {
            debugPrint('Gagal memuat nama kelas: $e');
          }

          activeExamResult.value = ExamResultModel(
            id: dbRefs.examResultsRef.doc().id,
            runningYear: Get.find<InstitutionSettingController>().schoolSetting.value?.runningYear ?? '',
            studentId: user.value!.id ?? '',
            studentName: user.value!.name ?? '',
            studentImage: user.value!.image ?? '',
            classroomId: classroomId,
            classroomName: fetchedClassroomName,
            examId: examId,
            examEventId: examEventId,
            questions: finalQuestions,
            answers: [],
            status: ExamResultStatus.working,
            startAt: firestore.Timestamp.fromDate(now),
            endAt: firestore.Timestamp.fromDate(now.add(Duration(minutes: durationMinutes))),
            durationMinutes: durationMinutes,
            passingGrade: exam.value?.passingGrade ?? 60,
            suspiciousAttempts: 0,
            aiSuspiciousAttempts: 0,
            violationLogs: [],
            faceVerificationUrls: initialFaceProofUrl != null ? [initialFaceProofUrl!] : [],
          );
          await dbRefs.examResultsRef.doc(activeExamResult.value!.id).set(activeExamResult.value!.toFirestore());
        }
      }

      if (activeExamResult.value?.status == ExamResultStatus.submitted || activeExamResult.value?.status == ExamResultStatus.auto_submitted) {
        timer?.cancel();
        loading.value = false;
        AppSnackbar.error(context, 'Ujian ini telah selesai dan tidak dapat diakses lagi.');
        await Future.delayed(const Duration(seconds: 2));
        if (context.mounted) context.pop();
        return;
      }

      final List<String> qIds = activeExamResult.value?.questions.map((e) => e.toString()).toList() ?? [];

      final listQuestion = await FirebaseService.getItemsByListId<QuestionModel>(
        collectionRef: dbRefs.questionRef,
        listIds: qIds,
        fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
      );

      if (listQuestion.isEmpty) {
        AppSnackbar.error(context, AppHelper.translate("exam_has_no_questions"));
        await Future.delayed(const Duration(seconds: 3));
        if (context.mounted) context.pop();
        return;
      }

      final Map<String, QuestionModel> tempMap = {};
      for (final q in listQuestion) {
        tempMap[q.id] = q;
      }
      questionMap.assignAll(tempMap);

      questionIds.assignAll(qIds);
      isExamPaused.value = activeExamResult.value?.isPaused ?? false;
      proctorMessage.value = activeExamResult.value?.proctorMessage ?? '';
      listAnswer.assignAll(activeExamResult.value?.answers ?? []);

      await getExamDuration(initialInternetTime: now);
      _listenToExamUpdates();

      getCurrentQuestion();
      viewQuestionAction();

      loading.value = false;
      _initProctoringIfNeeded();
    } catch (e) {
      AppSnackbar.error(context, 'Error initializing exam: $e');
      loading.value = false;
      await Future.delayed(const Duration(seconds: 3));
      if (context.mounted) context.pop();
    }
  }

  // =======================================================================
  // --- DIALOG PERINGATAN, SCANNER TOKEN, & SUBMIT ---
  // =======================================================================
  void openScannerForEndToken({required VoidCallback onInvalidToken}) {
    if (!context.mounted) return;
    _isScanningToken = true;
    proctoringHelper?.isPaused = true;
    bool hasPoppedScanner = false;

    Navigator.of(context)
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
            if (scannedValue.trim() == (exam.value?.endToken ?? '').trim()) {
              submitExam();
            } else {
              proctoringHelper?.resume();
              if (context.mounted) AppSnackbar.error(context, 'Invalid End Token');
              onInvalidToken();
            }
          } else {
            proctoringHelper?.resume();
          }
        });
  }

  void confirmSubmitWithToken(String inputToken, BuildContext dialogContext) {
    if (requiresEndToken) {
      if (inputToken.trim() == (exam.value?.endToken ?? '').trim()) {
        FocusScope.of(dialogContext).unfocus();
        Navigator.of(dialogContext).pop('SUBMIT');
        Future.microtask(() => submitExam());
      } else {
        AppSnackbar.error(context, 'Invalid End Token');
      }
    } else {
      FocusScope.of(dialogContext).unfocus();
      Navigator.of(dialogContext).pop('SUBMIT');
      Future.microtask(() => submitExam());
    }
  }

  Future<bool> _recordSuspiciousAttemptAndCheckForceSubmit() async {
    final quizTolerance = exam.value?.suspiciousTolerance ?? 0;
    final userAttempted = activeExamResult.value?.suspiciousAttempts ?? 0;

    final newLog = ExamViolationLogModel(
      type: 'APP_SWITCH',
      message: 'Siswa keluar dari aplikasi.',
      timestamp: firestore.Timestamp.now(),
    );
    activeExamResult.value?.violationLogs.add(newLog);

    if (quizTolerance < 1) {
      try {
        await dbRefs.examResultsRef.doc(activeExamResult.value!.id).update({
          'violationLogs': firestore.FieldValue.arrayUnion([newLog.toMap()]),
        });
      } catch (e) {
        debugPrint("Gagal menyimpan log pelanggaran: $e");
      }
      return false;
    }

    final int nextAttempts = userAttempted + 1;
    activeExamResult.value?.suspiciousAttempts = nextAttempts;

    try {
      await dbRefs.examResultsRef.doc(activeExamResult.value!.id).update({
        'suspiciousAttempts': nextAttempts,
        'violationLogs': firestore.FieldValue.arrayUnion([newLog.toMap()]),
      });
    } catch (e) {
      debugPrint("Gagal menyimpan log pelanggaran APP_SWITCH: $e");
    }

    return nextAttempts > quizTolerance;
  }

  Future<bool> _recordAiSuspiciousAttemptAndCheckForceSubmit(
    String type,
    String message, {
    String? photoUrl,
  }) async {
    final aiTolerance = exam.value?.aiProctoringTolerance ?? 0;
    final userAiAttempted = activeExamResult.value?.aiSuspiciousAttempts ?? 0;
    final int nextAttempts = userAiAttempted + 1;

    final newLog = ExamViolationLogModel(
      type: type,
      message: message,
      timestamp: firestore.Timestamp.now(),
      photoUrl: photoUrl,
    );
    activeExamResult.value?.violationLogs.add(newLog);
    activeExamResult.value?.aiSuspiciousAttempts = nextAttempts;

    try {
      await dbRefs.examResultsRef.doc(activeExamResult.value!.id).update({
        'aiSuspiciousAttempts': nextAttempts,
        'violationLogs': firestore.FieldValue.arrayUnion([newLog.toMap()]),
      });
    } catch (e) {
      debugPrint("Gagal menyimpan log pelanggaran AI: $e");
    }

    return nextAttempts > aiTolerance;
  }

  Future<void> showWarningDialog(
    String type,
    String title,
    String message, {
    bool isAiViolation = false,
    String? photoUrl,
    VoidCallback? onDialogClosed,
  }) async {
    if (warningDialogOpen.value || isSubmitting.value || !context.mounted) {
      if (onDialogClosed != null) {
        Future.delayed(const Duration(seconds: 3), onDialogClosed);
      }
      return;
    }
    warningDialogOpen.value = true;

    final bool willExceedTolerance;
    if (isAiViolation) {
      final int aiTolerance = exam.value?.aiProctoringTolerance ?? 0;
      final int nextAiAttempts = (activeExamResult.value?.aiSuspiciousAttempts ?? 0) + 1;
      willExceedTolerance = nextAiAttempts > aiTolerance;
    } else {
      final int quizTolerance = exam.value?.suspiciousTolerance ?? 0;
      final int nextAttempts = (activeExamResult.value?.suspiciousAttempts ?? 0) + 1;
      willExceedTolerance = quizTolerance >= 1 && nextAttempts > quizTolerance;
    }

    // Jika sudah melebihi batas toleransi, jangan buka AppModal.show agar tidak bertumpuk;
    // langsung catat pelanggaran dan lakukan force submit.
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

    if (isAiViolation) {
      _recordAiSuspiciousAttemptAndCheckForceSubmit(type, message, photoUrl: photoUrl);
    } else {
      _recordSuspiciousAttemptAndCheckForceSubmit();
    }

    await AppModal.show(
      context: context,
      builder: (dialogCtx) {
        return WillPopScope(
          onWillPop: () async => false,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
            child: Container(
              color: Theme.of(dialogCtx).scaffoldBackgroundColor.withOpacity(0.4),
              alignment: Alignment.center,
              child: Container(
                padding: const EdgeInsets.all(24),
                margin: const EdgeInsets.all(kSpacing),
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
                        color: AppTheme.red.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(EvaIcons.alertTriangleOutline, size: 40, color: AppTheme.red),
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
                          backgroundColor: AppTheme.red,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () async {
                          Navigator.of(dialogCtx).pop();
                          await Future.delayed(const Duration(seconds: 3));
                          warningDialogOpen.value = false;
                          if (onDialogClosed != null) {
                            onDialogClosed();
                          }
                        },
                        child: Text(
                          AppHelper.translate("i_understand_id"),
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
        );
      },
    );
  }

  // =======================================================================
  // --- SINKRONISASI FIRESTORE, TIMER, & NAVIGASI SOAL ---
  // =======================================================================
  void _listenToExamUpdates() {
    if (activeExamResult.value?.id == null) return;
    examResultSubscription = dbRefs.examResultsRef.doc(activeExamResult.value!.id).snapshots().listen((snapshot) {
      if (isSubmitting.value) return;

      if (snapshot.exists) {
        final updated = ExamResultModel.fromFirestore(snapshot);
        final currentStatus = activeExamResult.value?.status;

        if ((updated.status == ExamResultStatus.submitted || updated.status == ExamResultStatus.auto_submitted || updated.status == ExamResultStatus.suspended) && currentStatus != updated.status) {
          activeExamResult.value = updated;
          timer?.cancel();
          _saveDebounceTimer?.cancel();
          examResultSubscription?.cancel();
          _disposeProctoringAndCamera();
          loading.value = true;

          String kickMessage = updated.status == ExamResultStatus.suspended ? "Ujian Anda telah dihentikan paksa (Suspended) oleh Pengawas." : "Ujian diselesaikan oleh pengawas.";

          AppSnackbar.error(
            context,
            updated.proctorMessage.isNotEmpty ? updated.proctorMessage : kickMessage,
          );

          if (onExamSubmitted != null) onExamSubmitted!(updated);
          Future.delayed(const Duration(seconds: 1), _safePopExamScreen);
          return;
        }

        if (updated.status == ExamResultStatus.pending && currentStatus != updated.status) {
          timer?.cancel();
          _saveDebounceTimer?.cancel();
          examResultSubscription?.cancel();
          _disposeProctoringAndCamera();
          loading.value = true;
          AppSnackbar.error(
            context,
            updated.proctorMessage.isNotEmpty ? updated.proctorMessage : 'Ujian Anda telah di-reset oleh pengawas. Silakan masuk kembali.',
          );
          Future.delayed(const Duration(seconds: 1), _safePopExamScreen);
          return;
        }

        bool wasPaused = isExamPaused.value;
        if (isExamPaused.value != updated.isPaused) {
          isExamPaused.value = updated.isPaused;
        }
        if (proctorMessage.value != updated.proctorMessage) {
          proctorMessage.value = updated.proctorMessage;
        }

        if (currentStatus != updated.status || wasPaused != updated.isPaused || activeExamResult.value?.endAt != updated.endAt) {
          activeExamResult.value?.status = updated.status;
          activeExamResult.value?.isPaused = updated.isPaused;
          activeExamResult.value?.proctorMessage = updated.proctorMessage;
          activeExamResult.value?.endAt = updated.endAt;

          if (wasPaused && !updated.isPaused && updated.endAt != null) {
            final diff = updated.endAt!.toDate().difference(DateTime.now()).inSeconds;
            duration.value = diff > 0 ? diff : 0;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (pageController.hasClients) {
                pageController.jumpToPage(activePage.value);
              }
            });
          }
        }
      } else {
        timer?.cancel();
        _saveDebounceTimer?.cancel();
        examResultSubscription?.cancel();
        _disposeProctoringAndCamera();
        loading.value = true;
        AppSnackbar.error(context, AppHelper.translate("exam_data_deleted_by_proctor"));
        Future.delayed(const Duration(seconds: 1), _safePopExamScreen);
      }
    });
  }

  Future<void> getExamDuration({DateTime? initialInternetTime}) async {
    if (activeExamResult.value?.status == ExamResultStatus.pending) return;
    final internetTime = initialInternetTime ?? await AppService.getInternetTime() ?? DateTime.now();

    final endTime = activeExamResult.value?.endAt?.toDate();
    if (endTime == null) return;
    if (internetTime.isAfter(endTime) && !isExamPaused.value) {
      AppSnackbar.error(context, AppHelper.translate("exam_has_ended"));
      await submitExam(force: true);
      return;
    }
    final difference = endTime.difference(internetTime);
    duration.value = difference.inSeconds;
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (loading.value || isSubmitting.value) return;
      if (isExamPaused.value) {
        duration.value = activeExamResult.value?.remainingSeconds ?? duration.value;
      } else {
        duration.value--;
        activeExamResult.value?.remainingSeconds = duration.value;
        if (duration.value < 1) {
          timer?.cancel();
          submitExam(force: true);
        }
      }
    });
  }

  void viewQuestionAction() {
    if (activePage.value < 0 || activePage.value >= questionIds.length) return;
    final activeQuestionId = questionIds[activePage.value];
    final question = questionMap[activeQuestionId];
    if (question == null) return;
    final index = listAnswer.indexWhere((element) => element.questionId == activeQuestionId);
    if (index == -1) {
      listAnswer.add(ExamResultAnswerModel(questionId: activeQuestionId, mcqAnswer: []));
    }
  }

  void getCurrentQuestion() {
    if (questionIds.isEmpty) return;
    final current = activeExamResult.value?.currentQuestionId;
    if (current != null && current.isNotEmpty && questionIds.contains(current)) {
      activePage.value = questionIds.indexOf(current);
      currentQuestion.value = current;
    } else {
      currentQuestion.value = questionIds[0];
      activePage.value = 0;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (pageController.hasClients) pageController.jumpToPage(activePage.value);
    });
  }

  void changePage(int page) {
    if (page >= questionIds.length || page < 0 || page == activePage.value) return;
    if (duration.value < 1 && !loading.value) {
      submitExam(force: true);
      return;
    }
    activePage.value = page;
    currentQuestion.value = questionIds[page];
    viewQuestionAction();
    _scheduleSaveAnswer();
    if (pageController.hasClients) {
      pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void selectMcqOption({required McqOptionModel option, required QuestionModel question}) {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      listAnswer.add(ExamResultAnswerModel(questionId: question.id, mcqAnswer: [option.id]));
    } else {
      ExamResultAnswerModel answer = listAnswer[index];
      if (question.questionType == QuestionType.mcqSingleAnswer) {
        if (answer.mcqAnswer.length == 1 && answer.mcqAnswer.first == option.id) return;
        answer.mcqAnswer = [option.id];
      } else if (question.questionType == QuestionType.mcqMultipleAnswer) {
        final updated = List<dynamic>.from(answer.mcqAnswer);
        if (updated.contains(option.id)) {
          updated.remove(option.id);
        } else {
          int maxSelections = question.mcqAnswers?.length ?? question.mcqOptions!.length;
          if (updated.length < maxSelections) {
            updated.add(option.id);
          } else {
            if (context.mounted) AppSnackbar.error(context, 'Maximum selections reached');
            return;
          }
        }
        answer.mcqAnswer = updated.toSet().toList();
      }
      listAnswer[index] = answer;
    }
    _scheduleSaveAnswer();
  }

  void selectSubjectiveAnswer({
    required String subjectiveAnswer,
    required String subjectiveFile,
    required QuestionModel question,
  }) {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      listAnswer.add(
        ExamResultAnswerModel(
          questionId: question.id,
          mcqAnswer: [],
          subjectiveAnswer: subjectiveAnswer,
          answerFile: subjectiveFile,
        ),
      );
    } else {
      ExamResultAnswerModel answer = listAnswer[index];
      if (answer.subjectiveAnswer == subjectiveAnswer && answer.answerFile == subjectiveFile) {
        return;
      }
      answer.subjectiveAnswer = subjectiveAnswer;
      answer.answerFile = subjectiveFile;
      listAnswer[index] = answer;
    }
    _scheduleSaveAnswer();
  }

  void selectCrosswordAnswer({
    required List<dynamic> answer,
    required String grid,
    required QuestionModel question,
  }) {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      listAnswer.add(
        ExamResultAnswerModel(
          questionId: question.id,
          mcqAnswer: [],
          crosswordAnswer: List<dynamic>.from(answer),
          crosswordGrid: grid,
        ),
      );
    } else {
      ExamResultAnswerModel ans = listAnswer[index];
      if (ans.crosswordGrid == grid && listEquals(ans.crosswordAnswer, answer)) {
        return;
      }
      ans.crosswordAnswer = List<dynamic>.from(answer);
      ans.crosswordGrid = grid;
      listAnswer[index] = ans;
    }
    _scheduleSaveAnswer();
  }

  void next() {
    if (activePage.value + 1 < questionIds.length) changePage(activePage.value + 1);
  }

  void previous() {
    if (activePage.value > 0) changePage(activePage.value - 1);
  }

  void review() {
    if (questionIds.isEmpty) return;
    final activeQuestionId = questionIds[activePage.value];
    final index = listAnswer.indexWhere((element) => element.questionId == activeQuestionId);
    if (index != -1) {
      final answer = listAnswer[index];
      answer.inReview = !answer.inReview;
      listAnswer[index] = answer;
    } else {
      listAnswer.add(
        ExamResultAnswerModel(
          questionId: activeQuestionId,
          mcqAnswer: [],
          inReview: true,
        ),
      );
    }
    _scheduleSaveAnswer();
  }

  void _scheduleSaveAnswer() {
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = Timer(const Duration(milliseconds: 600), () {
      saveAnswer();
    });
  }

  Future<void> saveAnswer() async {
    _saveDebounceTimer?.cancel();
    if (activeExamResult.value?.id == null || isSubmitting.value) return;
    try {
      activeExamResult.value?.answers = listAnswer.toList();
      activeExamResult.value?.currentQuestionId = currentQuestion.value;
      await dbRefs.examResultsRef.doc(activeExamResult.value!.id).update({
        'answers': listAnswer.map((e) => e.toMap()).toList(),
        'currentQuestionId': currentQuestion.value,
        'remainingSeconds': duration.value,
      });
    } catch (e) {
      debugPrint('Silent error on save: $e');
    }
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

  Future<void> submitExam({bool force = false}) async {
    if (isSubmitting.value) return;
    if ((loading.value || activeExamResult.value?.status == ExamResultStatus.pending) && force == false) {
      return;
    }

    isSubmitting.value = true;
    loading.value = true;
    timer?.cancel();
    questionTimer?.cancel();
    _saveDebounceTimer?.cancel();
    examResultSubscription?.cancel();
    _disposeProctoringAndCamera();

    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route is! PopupRoute);
    }

    try {
      double maxTotalMark = 0;
      double totalMark = 0;
      ExamPassingStatus passingStatus;
      bool isValidated = true;

      final Map<String, ExamResultAnswerModel> answerByQuestionId = {
        for (final a in listAnswer) a.questionId: a,
      };

      for (final questionId in questionIds) {
        final answer = answerByQuestionId[questionId];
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
            } else if (questionAnswerList.first == userAnswerList.first) {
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
              int correctCount = 0;
              for (var ua in userAnswers) {
                if (correctAnswers.contains(ua)) correctCount++;
              }
              double percentage = correctCount / correctAnswers.length;
              if (percentage > 1.0) percentage = 1.0;
              answer.mark = (percentage * question.mark!).clamp(0.0, question.mark!);
              totalMark += answer.mark;
              answer.isCorrect = (answer.mark == question.mark!);
            }
          } else if (question.questionType == QuestionType.crossWord) {
            final questionAnswerList = (question.crosswordAnswers ?? []).map((e) => e.toString().trim().toLowerCase()).toList();
            final userAnswerList = (answer.crosswordAnswer).map((e) => e.toString().trim().toLowerCase()).toList();
            if (questionAnswerList.isEmpty) {
              answer.mark = 0;
              answer.isCorrect = false;
            } else {
              int correctCount = 0;
              int totalCrosswordAnswers = questionAnswerList.length;
              for (var ua in userAnswerList) {
                if (ua.isNotEmpty && questionAnswerList.contains(ua)) correctCount++;
              }
              double percentage = correctCount / totalCrosswordAnswers;
              if (percentage > 1.0) percentage = 1.0;
              answer.mark = percentage * question.mark!;
              totalMark += answer.mark;
              answer.isCorrect = (answer.mark == question.mark!);
            }
          } else if (question.questionType == QuestionType.subjective) {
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
          listAnswer.add(
            ExamResultAnswerModel(
              questionId: questionId,
              mcqAnswer: [],
              mark: 0,
              maxMark: question.mark!,
            ),
          );
        }
      }

      final markPercentage = (maxTotalMark == 0) ? 0 : (totalMark / maxTotalMark) * 100;
      passingStatus = markPercentage >= (activeExamResult.value?.passingGrade ?? 0) ? ExamPassingStatus.passed : ExamPassingStatus.failed;

      final internetTime = await AppService.getInternetTime() ?? DateTime.now();

      final difference = internetTime.difference(
        (activeExamResult.value?.startAt ?? firestore.Timestamp.now()).toDate(),
      );
      final spentTime = difference.inSeconds;

      activeExamResult.value?.answers = listAnswer.toList();
      activeExamResult.value?.totalMark = totalMark;
      activeExamResult.value?.maxMark = maxTotalMark;
      activeExamResult.value?.markPercentage = double.tryParse('$markPercentage') ?? 0;
      activeExamResult.value?.passingStatus = passingStatus;
      activeExamResult.value?.finishAt = firestore.Timestamp.fromDate(internetTime);
      activeExamResult.value?.timeSpentSeconds = spentTime;
      activeExamResult.value?.status = force ? ExamResultStatus.auto_submitted : ExamResultStatus.submitted;
      activeExamResult.value?.isValidated = isValidated;
      activeExamResult.value?.isGraded = isValidated;

      await dbRefs.examResultsRef.doc(activeExamResult.value!.id).set(activeExamResult.value!.toFirestore(), firestore.SetOptions(merge: true));

      if (onExamSubmitted != null && activeExamResult.value != null) {
        onExamSubmitted!(activeExamResult.value!);
      }

      warningDialogOpen.value = false;
      submitAlertDialogOpen.value = false;
      _safePopExamScreen();
    } catch (e) {
      isSubmitting.value = false;
      loading.value = false;
      if (context.mounted) {
        AppSnackbar.error(context, 'Failed to submit exam: $e');
      }
    }
  }
}
