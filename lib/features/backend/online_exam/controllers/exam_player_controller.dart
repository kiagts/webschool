import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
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

// =======================================================================
// 3D ANIMATED CANVAS WARNING BADGE (FOR VIOLATION & ALERT OVERLAYS)
// =======================================================================
class _Violation3DCanvasBadge extends StatefulWidget {
  final Color color;
  final double size;

  const _Violation3DCanvasBadge({
    required this.color,
    this.size = 88,
  });

  @override
  State<_Violation3DCanvasBadge> createState() => _Violation3DCanvasBadgeState();
}

class _Violation3DCanvasBadgeState extends State<_Violation3DCanvasBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          painter: _Violation3DOctahedronPainter(
            animation: _animCtrl,
            color: widget.color,
          ),
        ),
      ),
    );
  }
}

class _Violation3DOctahedronPainter extends CustomPainter {
  final Animation<double> animation;
  final Color color;

  _Violation3DOctahedronPainter({
    required this.animation,
    required this.color,
  }) : super(repaint: animation);

  static const List<List<double>> _vertices = [
    [0.0, -1.0, 0.0], // 0: Top
    [1.0, 0.0, 0.0], // 1: Right
    [0.0, 0.0, 1.0], // 2: Front
    [-1.0, 0.0, 0.0], // 3: Left
    [0.0, 0.0, -1.0], // 4: Back
    [0.0, 1.0, 0.0], // 5: Bottom
  ];

  static const List<List<int>> _edges = [
    [0, 1],
    [0, 2],
    [0, 3],
    [0, 4],
    [5, 1],
    [5, 2],
    [5, 3],
    [5, 4],
    [1, 2],
    [2, 3],
    [3, 4],
    [4, 1],
  ];

  static const List<List<int>> _faces = [
    [0, 1, 2],
    [0, 2, 3],
    [0, 3, 4],
    [0, 4, 1],
    [5, 2, 1],
    [5, 3, 2],
    [5, 4, 3],
    [5, 1, 4],
  ];

  Offset _project(double x, double y, double z, Offset center, double scale) {
    const double fov = 3.2;
    final double perspective = fov / (fov + z);
    return Offset(
      center.dx + x * scale * perspective,
      center.dy + y * scale * perspective,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double t = animation.value * 2 * math.pi;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width * 0.34;

    // 1. Expanding 3D Perspective Radar Pulse Ring
    final double pulseProgress = (animation.value * 2.0) % 1.0;
    final double pulseRadius = radius * (0.85 + 0.55 * pulseProgress);
    canvas.drawCircle(
      center,
      pulseRadius,
      Paint()
        ..color = color.withOpacity((1.0 - pulseProgress) * 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Soft ambient core glow
    canvas.drawCircle(
      center,
      radius * 0.95,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withOpacity(0.22),
            color.withOpacity(0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 0.95)),
    );

    // 2. Outer 3D Tilted Gyroscope Orbit Ring
    final Path orbitPath = Path();
    const int segments = 36;
    for (int i = 0; i <= segments; i++) {
      final double angle = (i / segments) * 2 * math.pi;
      double ox = math.cos(angle) * 1.22;
      double oy = math.sin(angle) * 0.42;
      double oz = math.sin(angle) * 1.10;

      // Rotate orbit in 3D
      final double cosZ = math.cos(t * 0.5);
      final double sinZ = math.sin(t * 0.5);
      final double rx = ox * cosZ - oy * sinZ;
      final double ry = ox * sinZ + oy * cosZ;

      final Offset pt = _project(rx, ry, oz, center, radius);
      if (i == 0) {
        orbitPath.moveTo(pt.dx, pt.dy);
      } else {
        orbitPath.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.drawPath(
      orbitPath,
      Paint()
        ..color = color.withOpacity(0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // 3. Rotate 3D Octahedron Vertices
    final double rotY = t;
    final double rotX = math.sin(t * 0.5) * 0.38;
    final double cosY = math.cos(rotY);
    final double sinY = math.sin(rotY);
    final double cosX = math.cos(rotX);
    final double sinX = math.sin(rotX);

    final List<List<double>> transformed = [];
    final List<Offset> projected = [];

    for (final v in _vertices) {
      // Y-axis rotation
      final double x1 = v[0] * cosY - v[2] * sinY;
      final double z1 = v[0] * sinY + v[2] * cosY;
      final double y1 = v[1];

      // X-axis rotation
      final double y2 = y1 * cosX - z1 * sinX;
      final double z2 = y1 * sinX + z1 * cosX;

      transformed.add([x1, y2, z2]);
      projected.add(_project(x1, y2, z2, center, radius));
    }

    // 4. Draw translucent 3D faces sorted by depth
    final List<MapEntry<int, double>> faceOrder = [];
    for (int i = 0; i < _faces.length; i++) {
      final f = _faces[i];
      final double avgZ = (transformed[f[0]][2] + transformed[f[1]][2] + transformed[f[2]][2]) / 3.0;
      faceOrder.add(MapEntry(i, avgZ));
    }
    faceOrder.sort((a, b) => b.value.compareTo(a.value)); // Painter's algorithm (back to front)

    for (final entry in faceOrder) {
      final f = _faces[entry.key];
      final Path facePath = Path()
        ..moveTo(projected[f[0]].dx, projected[f[0]].dy)
        ..lineTo(projected[f[1]].dx, projected[f[1]].dy)
        ..lineTo(projected[f[2]].dx, projected[f[2]].dy)
        ..close();

      final double depthShade = ((1.0 - entry.value) * 0.5).clamp(0.05, 0.22);
      canvas.drawPath(
        facePath,
        Paint()
          ..color = color.withOpacity(depthShade)
          ..style = PaintingStyle.fill,
      );
    }

    // 5. Draw 3D Wireframe Edges
    final Paint edgePaint = Paint()
      ..color = color.withOpacity(0.85)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8;

    for (final e in _edges) {
      canvas.drawLine(projected[e[0]], projected[e[1]], edgePaint);
    }

    // 6. Glowing Exclamation Core inside the 3D Octahedron
    final Paint corePaint = Paint()
      ..color = Colors.white
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    canvas.drawLine(
      Offset(center.dx, center.dy - 6),
      Offset(center.dx, center.dy + 2),
      corePaint,
    );
    canvas.drawCircle(
      Offset(center.dx, center.dy + 7),
      1.6,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _Violation3DOctahedronPainter oldDelegate) => oldDelegate.color != color;
}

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

  /// O(1) fast lookup cache for answers by questionId to avoid O(N) scans on every build.
  final Map<String, ExamResultAnswerModel> _answerByQuestionIdCache = <String, ExamResultAnswerModel>{};

  final questionIds = RxList<String>([]);
  final isExamPaused = RxBool(false);
  final proctorMessage = RxString('');
  final isMessageMinimized = RxBool(false);

  final activePage = RxInt(0);
  final currentQuestion = RxString('');
  final duration = RxInt(0);

  /// High-frequency ValueNotifier for 3D Animated Canvas Timer & Progress Bar (0 widget rebuilds per second).
  final ValueNotifier<int> durationNotifier = ValueNotifier<int>(0);

  /// Precomputed counts & flags so UI badges/buttons never rebuild on every timer tick.
  final RxInt answeredCountRx = 0.obs;
  final RxInt reviewCountRx = 0.obs;
  final RxBool isSubmitUnlockedRx = true.obs;

  final qDuration = RxInt(0);
  final qProgressValue = RxDouble(0);
  final loading = RxBool(false);
  final isSubmitting = RxBool(false);
  final warningDialogOpen = RxBool(false);
  final submitAlertDialogOpen = RxBool(false);

  // --- STATE SINKRONISASI ANTI-LAG (LOCAL-FIRST) ---
  final isSyncingAnswer = RxBool(false);
  final hasPendingSync = RxBool(false);
  final pendingSyncCount = 0.obs;
  bool _isSavingInFlight = false;
  bool _needsAnotherSave = false;

  // --- SPLIT-SCREEN & FLOATING WINDOW DETECTION ---
  double _baselineShortSide = 0.0;
  double _baselineLongSide = 0.0;
  bool _isSplitScreenActive = false;
  DateTime? _lastSplitScreenViolationAt;
  bool _isTimerInitialized = false;
  Duration _timeOffset = Duration.zero;

  DateTime get trueTimeNow => DateTime.now().add(_timeOffset);

  // --- SINGLE WORKING (KUNCI 1 PERANGKAT AKTIF) ---
  String _myDeviceId = '';
  String _myDeviceInfo = '';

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
  bool _hasUploadedSessionFaceProof = false;
  DateTime? _lastFrameProcessedAt;
  bool _cameraPosInitialized = false;
  bool _isCameraManuallyExpanded = false;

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
  Timer? _retrySyncTimer;
  StreamSubscription<firestore.DocumentSnapshot>? examResultSubscription;

  // =======================================================================
  // --- GETTERS & HELPERS UNTUK UI (OPTIMIZED O(1) SPEED) ---
  // =======================================================================
  int get totalDurationSeconds {
    final int mins = activeExamResult.value?.durationMinutes ?? exam.value?.durationMinutes ?? 60;
    return (mins > 0 ? mins : 60) * 60;
  }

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
    if (questionIds.isNotEmpty) return questionIds.length;
    final currentExam = exam.value;
    if (currentExam == null) return 0;
    final int configuredCount = currentExam.numberOfQuestions ?? 0;
    final int actualAddedCount = (currentExam.questions ?? []).length;
    return (configuredCount > 0 && actualAddedCount > configuredCount) ? configuredCount : actualAddedCount;
  }

  int get answeredQuestionCount => answeredCountRx.value;

  int get reviewQuestionCount => reviewCountRx.value;

  String get watermarkText {
    final currentUser = user.value;
    return "${currentUser?.regId ?? 'ID'} - ${currentUser?.name?.toUpperCase() ?? 'STUDENT'}";
  }

  /// Syncs the O(1) map cache and precomputes answered/review counts in a single pass.
  void _syncAnswerCacheAndCounts() {
    _answerByQuestionIdCache.clear();
    for (int i = 0; i < listAnswer.length; i++) {
      final ans = listAnswer[i];
      if (ans.questionId.isNotEmpty) {
        _answerByQuestionIdCache[ans.questionId] = ans;
      }
    }
    int ansCount = 0;
    int revCount = 0;
    for (int i = 0; i < questionIds.length; i++) {
      final qId = questionIds[i];
      final ans = _answerByQuestionIdCache[qId];
      if (ans != null) {
        if (isQuestionAnswered(ans)) ansCount++;
        if (ans.inReview) revCount++;
      }
    }
    if (answeredCountRx.value != ansCount) answeredCountRx.value = ansCount;
    if (reviewCountRx.value != revCount) reviewCountRx.value = revCount;
  }

  ExamResultAnswerModel? getAnswerForQuestion(String questionId) {
    if (questionId.isEmpty) return null;
    final cached = _answerByQuestionIdCache[questionId];
    if (cached != null) return cached;
    for (int i = 0; i < listAnswer.length; i++) {
      if (listAnswer[i].questionId == questionId) {
        _answerByQuestionIdCache[questionId] = listAnswer[i];
        return listAnswer[i];
      }
    }
    return null;
  }

  bool isQuestionAnswered(ExamResultAnswerModel? answer) {
    if (answer == null) return false;
    if (answer.mcqAnswer.isNotEmpty) return true;
    if (answer.crosswordAnswer.isNotEmpty) return true;
    if (answer.subjectiveAnswer.trim().isNotEmpty || answer.answerFile.trim().isNotEmpty) return true;
    return false;
  }

  Color getQuestionStatusColor(ExamResultAnswerModel? answer) {
    if (answer == null) return Colors.grey.shade500;
    if (answer.inReview) return AppTheme.orange;
    if (isQuestionAnswered(answer)) return AppTheme.green;
    return Colors.grey.shade500;
  }

  bool _computeCanSubmitForRemaining(int remainingSeconds) {
    final allowedMinutes = exam.value?.submissionAllowedInLastMinutes;
    if (allowedMinutes == null || allowedMinutes == 0) return true;
    return remainingSeconds <= (allowedMinutes * 60);
  }

  void _updateDurationSeconds(int seconds) {
    final int clamped = seconds >= 0 ? seconds : 0;
    duration.value = clamped;
    if (durationNotifier.value != clamped) {
      durationNotifier.value = clamped;
    }
    final bool unlocked = _computeCanSubmitForRemaining(clamped);
    if (isSubmitUnlockedRx.value != unlocked) {
      isSubmitUnlockedRx.value = unlocked;
    }
  }

  void toggleCameraExpanded() {
    final bool next = !isCameraExpandedNotifier.value;
    _isCameraManuallyExpanded = next;
    isCameraExpandedNotifier.value = next;
  }

  void _setFocusShieldState(bool isFocused, String reason) {
    if (focusWarningReasonNotifier.value != reason) {
      focusWarningReasonNotifier.value = reason;
    }
    if (isUserFocusedNotifier.value != isFocused) {
      isUserFocusedNotifier.value = isFocused;
      // Saat layar blur (!isFocused), otomatis perbesar kamera agar siswa melihat posisinya.
      // Saat kembali fokus (isFocused), kembalikan ke pilihan manual siswa (_isCameraManuallyExpanded)
      // sehingga kamera yang sudah diperbesar siswa TIDAK mengecil sendiri.
      final bool targetExpanded = isFocused ? _isCameraManuallyExpanded : true;
      if (isCameraExpandedNotifier.value != targetExpanded) {
        isCameraExpandedNotifier.value = targetExpanded;
      }
    }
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

  /// Safely refreshes [listAnswer] and O(1) cache without throwing if called during widget dispose/build phase.
  void _safeRefreshAnswers() {
    _syncAnswerCacheAndCounts();
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle || phase == SchedulerPhase.postFrameCallbacks) {
      listAnswer.refresh();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!isClosed) {
          _syncAnswerCacheAndCounts();
          listAnswer.refresh();
        }
      });
    }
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
    _retrySyncTimer?.cancel();
    examResultSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    pageController.dispose();

    _disposeProctoringAndCamera();
    durationNotifier.dispose();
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
          AppHelper.translate("fatal_violation"),
          AppHelper.translate("camera_permission_revoked_mid_exam"),
          isAiViolation: true,
        );

        _initProctoringIfNeeded();
        return;
      }
    }

    if (!(exam.value?.enableSuspiciousProtection ?? false)) return;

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

      // Tutup celah: jika dialog peringatan sengaja dibiarkan terbuka lalu siswa tetap pindah aplikasi,
      // pelanggaran APP_SWITCH tetap dicatat dan langsung force-submit bila toleransi terlampaui.
      if (warningDialogOpen.value) {
        final shouldForceSubmit = await _recordSuspiciousAttemptAndCheckForceSubmit();
        if (shouldForceSubmit) {
          warningDialogOpen.value = false;
          await submitExam(force: true);
        }
        return;
      }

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

      final uploadTask = await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg')).timeout(const Duration(seconds: 8));
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      debugPrint("Failed to upload background face verification proof: $e");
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
      debugPrint("Failed to initialize camera: $e");
      _handleProctoringInitFailed(
        'Kamera gagal diaktifkan sehingga AI Proctoring tidak dapat berjalan. Pastikan tidak ada aplikasi lain yang memakai kamera lalu coba lagi.',
      );
      return;
    }

    final schoolId = Get.find<InstitutionSettingController>().schoolSetting.value?.id ?? 'UNKNOWN_SCHOOL';

    List<double> referenceEmbedding = [];
    if (exam.value?.needsFaceVerification == true) {
      try {
        final faceDoc = await dbRefs.userFacesRef.doc(user.value?.id).get().timeout(const Duration(seconds: 4));
        if (faceDoc.exists) {
          final faceData = UserFaceModel.fromFirestore(faceDoc);
          if (faceData.embedding != null && faceData.embedding!.isNotEmpty) {
            referenceEmbedding = faceData.embedding!;
          }
        }
      } catch (e) {
        debugPrint("Error loading Face Embedding for Background Proctoring: $e");
      }
    }

    proctoringHelper = ProctoringHelper(
      schoolId: schoolId,
      examId: examId,
      examResultId: examResultId ?? activeExamResult.value?.id ?? '',
      sensorOrientation: frontCamera.sensorOrientation,
      lensDirection: frontCamera.lensDirection,
      referenceEmbedding: referenceEmbedding,
      hasInitialSessionProof: initialFaceProofUrl != null || _hasUploadedSessionFaceProof,
      onBackgroundFaceVerified: (Uint8List imageBytes) {
        if (_hasUploadedSessionFaceProof || initialFaceProofUrl != null) return;
        final currentUser = user.value;
        final resultId = activeExamResult.value?.id;
        if (currentUser == null || resultId == null) return;

        _hasUploadedSessionFaceProof = true;
        _uploadFaceProof(imageBytes, currentUser.id!).then((uploadedUrl) {
          if (uploadedUrl != null) {
            activeExamResult.value?.faceVerificationUrls.add(uploadedUrl);
            dbRefs.examResultsRef
                .doc(resultId)
                .update({
                  'faceVerificationUrls': firestore.FieldValue.arrayUnion([uploadedUrl]),
                })
                .catchError((_) {});
          }
        });
      },
      onFocusStateChanged: (isFocused, reason) {
        if (_isSplitScreenActive && isFocused) return;
        _setFocusShieldState(isFocused, reason);
      },
      onDetectionsUpdated: (detections) {
        if (detections.isNotEmpty || detectionsNotifier.value.isNotEmpty) {
          detectionsNotifier.value = detections;
        }
      },
      capturePhotoCallback: () async {
        try {
          if (cameraController != null && cameraController!.value.isInitialized) {
            return await screenshotController.capture(
              delay: Duration.zero,
              pixelRatio: 1.0,
            );
          }
        } catch (e) {
          debugPrint("Failed to capture evidence photo: $e");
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

    // FAIL-CLOSED PROCTORING: jika model AI gagal dimuat, blokir pengerjaan ujian
    if (!proctoringHelper!.isInitialized) {
      _disposeProctoringAndCamera();
      _handleProctoringInitFailed(
        'Sistem AI Proctoring gagal dimuat di perangkat ini. Ujian tidak dapat dilanjutkan tanpa pengawasan kamera aktif.',
      );
      return;
    }

    if (!isClosed && !isSubmitting.value && context.mounted) {
      isProctoringActive.value = true;
      if (!_isSplitScreenActive) {
        _setFocusShieldState(true, '');
      }
      _startAiStream();
    }
  }

  /// FAIL-CLOSED: buramkan layar soal & tampilkan dialog wajib saat kamera/AI Proctoring gagal aktif.
  void _handleProctoringInitFailed(String reason) {
    isProctoringActive.value = false;
    _setFocusShieldState(false, reason);

    if (!context.mounted || isSubmitting.value || isClosed) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(EvaIcons.shieldOffOutline, color: AppTheme.red, size: 26),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'AI Proctoring Wajib Aktif',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Text(
            reason,
            style: const TextStyle(height: 1.5, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                _safePopExamScreen();
              },
              child: const Text('Keluar Ujian'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.deepBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                _initProctoringIfNeeded();
              },
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  /// DETEKSI SPLIT-SCREEN & FLOATING WINDOW (Android/iOS):
  /// Memantau penyusutan ukuran jendela > 25% dibanding layar normal (mengabaikan keyboard & aman rotasi).
  void reportScreenSize(Size size, {required bool isKeyboardOpen}) {
    if (isClosed || loading.value || isSubmitting.value || _isScanningToken) return;
    if (!(exam.value?.enableSuspiciousProtection ?? false)) return;
    if (size.width <= 0 || size.height <= 0) return;

    final double shortSide = math.min(size.width, size.height);
    final double longSide = math.max(size.width, size.height);

    // Rekam ukuran layar normal terbesar (hanya saat keyboard tertutup)
    if (!isKeyboardOpen) {
      if (shortSide > _baselineShortSide) _baselineShortSide = shortSide;
      if (longSide > _baselineLongSide) _baselineLongSide = longSide;
    }

    if (_baselineShortSide <= 0 || _baselineLongSide <= 0 || isKeyboardOpen) return;

    final bool shrunkSignificantly = shortSide < (_baselineShortSide * 0.75) || longSide < (_baselineLongSide * 0.75);

    if (shrunkSignificantly) {
      _isSplitScreenActive = true;
      _setFocusShieldState(
        false,
        'Mode layar terbagi (Split-Screen / Floating App) tidak diperbolehkan saat ujian. Kembalikan ke layar penuh.',
      );

      final now = DateTime.now();
      if (_lastSplitScreenViolationAt == null || now.difference(_lastSplitScreenViolationAt!).inSeconds >= 4) {
        _lastSplitScreenViolationAt = now;
        if (warningDialogOpen.value) {
          unawaited(
            _recordSuspiciousAttemptAndCheckForceSubmit().then((shouldForce) {
              if (shouldForce) {
                warningDialogOpen.value = false;
                submitExam(force: true);
              }
            }),
          );
        } else {
          showWarningDialog(
            'SPLIT_SCREEN',
            AppHelper.translate("suspicious_activity"),
            'Terdeteksi mode Split-Screen atau Floating Window. Kembalikan aplikasi ujian ke layar penuh.',
          );
        }
      }
    } else if (_isSplitScreenActive && shortSide >= (_baselineShortSide * 0.85) && longSide >= (_baselineLongSide * 0.85)) {
      _isSplitScreenActive = false;
      _setFocusShieldState(true, '');
    }
  }

  void _startAiStream() {
    if (cameraController == null || !cameraController!.value.isInitialized) return;

    cameraController!.startImageStream((CameraImage image) async {
      if (_isProcessingFrame || proctoringHelper?.isPaused == true || loading.value || isSubmitting.value || _isScanningToken) {
        return;
      }

      final now = DateTime.now();
      final int minIntervalMs = (proctoringHelper?.isElevatedWatchActive == true) ? 150 : 300;
      if (_lastFrameProcessedAt != null && now.difference(_lastFrameProcessedAt!).inMilliseconds < minIntervalMs) {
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
          content: Text(
            AppHelper.translate("camera_permission_required_desc"),
            style: const TextStyle(height: 1.5, fontSize: 13),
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
  // --- INISIALISASI DATA UJIAN (MAXIMIZED PARALLEL SPEED) ---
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
      await dbRefs.examResultsRef
          .doc(activeExamResult.value!.id)
          .update({
            'violationLogs': firestore.FieldValue.arrayUnion([newLog.toMap()]),
          })
          .timeout(const Duration(seconds: 4));
    } catch (e) {
      debugPrint("Deferred violation log sync: $e");
    }
  }

  void _stopKioskModeIfNeeded() {
    if (UniversalPlatform.isAndroid || UniversalPlatform.isIOS) {
      if (exam.value?.kioskMode == true) {
        stopKioskMode().catchError((e) => debugPrint('Error stopping kiosk mode: $e'));
      }
    }
  }

  /// Fetches questions in parallel batches of 10 so even slow connections load all questions in 1 round-trip.
  Future<List<QuestionModel>> _fetchQuestionsFast(List<String> ids) async {
    if (ids.isEmpty) return [];
    final List<String> uniqueIds = ids.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (uniqueIds.isEmpty) return [];

    final List<Future<List<QuestionModel>>> futures = [];
    for (int i = 0; i < uniqueIds.length; i += 10) {
      final chunk = uniqueIds.skip(i).take(10).toList();
      futures.add(
        dbRefs.questionRef.where(firestore.FieldPath.documentId, whereIn: chunk).get().then((snap) => snap.docs.map((d) => QuestionModel.fromFirestore(d)).toList()).catchError((_) async {
          return await FirebaseService.getItemsByListId<QuestionModel>(
            collectionRef: dbRefs.questionRef,
            listIds: chunk,
            fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
          );
        }),
      );
    }

    final results = await Future.wait(futures);
    return results.expand((list) => list).toList();
  }

  Future<void> initData() async {
    loading.value = true;
    try {
      if (user.value?.id == null) {
        AppSnackbar.error(context, AppHelper.translate("user_id_not_found"));
        await Future.delayed(const Duration(seconds: 2));
        if (context.mounted) context.pop();
        return;
      }

      // Parallelize exam document fetch, internet time calibration, device identity, and examResultDoc (if known)
      final userCtrl = Get.find<UserController>();
      final List<Future<dynamic>> initialTasks = [
        dbRefs.onlineExamRef.doc(examId).get(),
        // Wajib UTC agar offset tidak terpengaruh timezone HP siswa.
        AppService.getInternetTime(returnUtc: true).timeout(const Duration(seconds: 2), onTimeout: () => null),
        userCtrl.ensureDeviceId(),
        userCtrl.ensureDeviceInfo(),
        if (examResultId != null) dbRefs.examResultsRef.doc(examResultId).get(),
      ];

      final initFutures = await Future.wait(initialTasks);

      final examDoc = initFutures[0] as firestore.DocumentSnapshot<Map<String, dynamic>>;
      final DateTime? fetchedInternetTime = initFutures[1] as DateTime?;
      _myDeviceId = (initFutures[2] as String).trim();
      _myDeviceInfo = (initFutures[3] as String).trim();
      final firestore.DocumentSnapshot<Map<String, dynamic>>? preFetchedResultDoc = examResultId != null ? initFutures[4] as firestore.DocumentSnapshot<Map<String, dynamic>> : null;

      if (fetchedInternetTime != null) {
        _timeOffset = fetchedInternetTime.difference(DateTime.now());
      }
      final DateTime now = trueTimeNow;

      if (!examDoc.exists) {
        AppSnackbar.error(context, AppHelper.translate("exam_does_not_exist"));
        await Future.delayed(const Duration(seconds: 2));
        if (context.mounted) context.pop();
        return;
      }

      exam.value = OnlineExamModel.fromFirestore(examDoc);

      // FAIL-CLOSED PROCTORING: jika ujian mewajibkan AI Proctoring, tolak masuk dari Web/Desktop
      if (exam.value?.enableAiProctoring == true && !UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) {
        loading.value = false;
        AppSnackbar.error(
          context,
          'Ujian ini mewajibkan AI Proctoring dan hanya dapat dikerjakan melalui aplikasi Android atau iOS.',
        );
        await Future.delayed(const Duration(seconds: 2));
        if (context.mounted) context.pop();
        return;
      }

      if (UniversalPlatform.isAndroid || UniversalPlatform.isIOS) {
        if (exam.value?.kioskMode == true) {
          startKioskMode().catchError((e) => debugPrint('Failed to start Kiosk Mode: $e'));
        }
      }

      final startTime = exam.value?.classSchedules[classroomId]?.start;
      final endTime = exam.value?.classSchedules[classroomId]?.end;

      if (startTime == null || endTime == null || now.isBefore(startTime) || now.isAfter(endTime)) {
        AppSnackbar.error(context, AppHelper.translate("exam_not_available_at_this_time"));
        await Future.delayed(const Duration(seconds: 2));
        if (context.mounted) context.pop();
        return;
      }

      bool isNewlyCreatedSession = false;

      if (examResultId != null) {
        final examResultDoc = preFetchedResultDoc ?? await dbRefs.examResultsRef.doc(examResultId).get();
        if (!examResultDoc.exists) {
          AppSnackbar.error(context, AppHelper.translate("exam_result_not_found"));
          await Future.delayed(const Duration(seconds: 2));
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
          _answerByQuestionIdCache.clear();
          activePage.value = 0;

          unawaited(
            dbRefs.examResultsRef
                .doc(activeExamResult.value!.id)
                .update({
                  'status': examResultStatusRequest(ExamResultStatus.working),
                  'startAt': resetStart,
                  'endAt': resetEnd,
                  'remainingSeconds': durationMinutes * 60,
                  'timeSpentSeconds': 0,
                  'isPaused': false,
                  'answers': [],
                  'currentQuestionId': firstQuestionId.isNotEmpty ? firstQuestionId : firestore.FieldValue.delete(),
                  'faceVerificationUrls': currentFaceUrls,
                  'deviceId': _myDeviceId,
                  'deviceInfo': _myDeviceInfo,
                  'isLogin': true,
                })
                .timeout(const Duration(seconds: 3), onTimeout: () {})
                .catchError((_) {}),
          );
        } else if (initialFaceProofUrl != null && activeExamResult.value != null && !activeExamResult.value!.faceVerificationUrls.contains(initialFaceProofUrl!)) {
          activeExamResult.value!.faceVerificationUrls.add(initialFaceProofUrl!);
          _hasUploadedSessionFaceProof = true;
          unawaited(
            dbRefs.examResultsRef
                .doc(activeExamResult.value!.id)
                .update({
                  'faceVerificationUrls': firestore.FieldValue.arrayUnion([initialFaceProofUrl!]),
                })
                .timeout(const Duration(seconds: 3), onTimeout: () {})
                .catchError((_) {}),
          );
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
          if (initialFaceProofUrl != null && !activeExamResult.value!.faceVerificationUrls.contains(initialFaceProofUrl!)) {
            activeExamResult.value!.faceVerificationUrls.add(initialFaceProofUrl!);
            _hasUploadedSessionFaceProof = true;
            unawaited(
              dbRefs.examResultsRef
                  .doc(activeExamResult.value!.id)
                  .update({
                    'faceVerificationUrls': firestore.FieldValue.arrayUnion([initialFaceProofUrl!]),
                  })
                  .timeout(const Duration(seconds: 3), onTimeout: () {})
                  .catchError((_) {}),
            );
          }
        } else {
          if (existingResults.length >= maxAttempts) {
            AppSnackbar.error(context, AppHelper.translate("max_exam_attempts_reached"));
            await Future.delayed(const Duration(seconds: 2));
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
            final classList = await AcademyService.getClassroomByListId([classroomId]).timeout(const Duration(seconds: 2), onTimeout: () => []);
            if (classList.isNotEmpty) {
              fetchedClassroomName = classList.first.name ?? '';
            }
          } catch (e) {
            debugPrint('Failed to load classroom name: $e');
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
            deviceId: _myDeviceId,
            deviceInfo: _myDeviceInfo,
            isLogin: true,
            faceVerificationUrls: initialFaceProofUrl != null ? [initialFaceProofUrl!] : [],
          );
          isNewlyCreatedSession = true;

          unawaited(
            dbRefs.examResultsRef.doc(activeExamResult.value!.id).set(activeExamResult.value!.toFirestore()).timeout(const Duration(seconds: 3), onTimeout: () {}).catchError((_) {}),
          );
        }
      }

      if (activeExamResult.value?.status == ExamResultStatus.submitted || activeExamResult.value?.status == ExamResultStatus.auto_submitted || activeExamResult.value?.status == ExamResultStatus.suspended) {
        timer?.cancel();
        loading.value = false;
        AppSnackbar.error(context, AppHelper.translate("exam_already_finished_cannot_access"));
        await Future.delayed(const Duration(seconds: 2));
        if (context.mounted) context.pop();
        return;
      }

      // SINGLE WORKING LOCK: untuk sesi yang sudah ada, verifikasi & kunci 1 perangkat via transaction
      if (!isNewlyCreatedSession && activeExamResult.value != null && _myDeviceId.isNotEmpty) {
        final lockCheck = await _acquireSingleDeviceLock(activeExamResult.value!.id);
        if (!lockCheck.allowed) {
          loading.value = false;
          AppSnackbar.error(
            context,
            AppHelper.translate(
              "session_locked_on_other_device",
              args: [lockCheck.lockedDeviceInfo ?? AppHelper.translate("unknown_label")],
            ),
          );
          await Future.delayed(const Duration(seconds: 2));
          if (context.mounted) context.pop();
          return;
        }
      }

      final List<String> rawQuestionIds = activeExamResult.value?.questions.map((e) => e.toString()).where((id) => id.isNotEmpty).toList() ?? [];

      final listQuestion = await _fetchQuestionsFast(rawQuestionIds);

      if (listQuestion.isEmpty) {
        AppSnackbar.error(context, AppHelper.translate("exam_has_no_questions"));
        await Future.delayed(const Duration(seconds: 2));
        if (context.mounted) context.pop();
        return;
      }

      final String sessionSeedBase = activeExamResult.value?.id ?? '${user.value?.id ?? ''}_$examId';
      final Map<String, QuestionModel> tempMap = {};
      for (final q in listQuestion) {
        // Acak urutan opsi pilihan ganda (A/B/C/D) secara deterministik per sesi siswa
        // (seed = examResultId + questionId) agar konsisten saat resume tapi berbeda antar siswa.
        if ((q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) && q.mcqOptions != null && q.mcqOptions!.length > 1) {
          final int seed = _stableSeed('$sessionSeedBase::${q.id}');
          q.mcqOptions!.shuffle(math.Random(seed));
        }
        tempMap[q.id] = q;
      }
      questionMap.assignAll(tempMap);

      final List<String> validQuestionIds = rawQuestionIds.where((id) => tempMap.containsKey(id)).toList();
      questionIds.assignAll(validQuestionIds.isNotEmpty ? validQuestionIds : tempMap.keys.toList());

      isExamPaused.value = activeExamResult.value?.isPaused ?? false;
      proctorMessage.value = activeExamResult.value?.proctorMessage ?? '';
      listAnswer.assignAll(activeExamResult.value?.answers ?? []);
      _syncAnswerCacheAndCounts();

      await getExamDuration(initialInternetTime: now);
      _listenToExamUpdates();

      getCurrentQuestion();
      viewQuestionAction();

      loading.value = false;
      _initProctoringIfNeeded();
    } catch (e) {
      AppSnackbar.error(context, '${AppHelper.translate("error_initializing_exam")}: $e');
      loading.value = false;
      await Future.delayed(const Duration(seconds: 2));
      if (context.mounted) context.pop();
    }
  }

  // =======================================================================
  // --- DIALOG PERINGATAN (DENGAN 3D ANIMATED CANVAS), SCANNER, & SUBMIT ---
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
              if (context.mounted) AppSnackbar.error(context, AppHelper.translate("invalid_end_token"));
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
        AppSnackbar.error(context, AppHelper.translate("invalid_end_token"));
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
      message: AppHelper.translate("student_left_application"),
      timestamp: firestore.Timestamp.now(),
    );
    activeExamResult.value?.violationLogs.add(newLog);

    if (quizTolerance < 1) {
      dbRefs.examResultsRef
          .doc(activeExamResult.value!.id)
          .update({
            'violationLogs': firestore.FieldValue.arrayUnion([newLog.toMap()]),
          })
          .catchError((e) => debugPrint("Failed to save violation log: $e"));
      return false;
    }

    final int nextAttempts = userAttempted + 1;
    activeExamResult.value?.suspiciousAttempts = nextAttempts;

    dbRefs.examResultsRef
        .doc(activeExamResult.value!.id)
        .update({
          'suspiciousAttempts': nextAttempts,
          'violationLogs': firestore.FieldValue.arrayUnion([newLog.toMap()]),
        })
        .catchError((e) => debugPrint("Failed to save APP_SWITCH violation log: $e"));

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

    dbRefs.examResultsRef
        .doc(activeExamResult.value!.id)
        .update({
          'aiSuspiciousAttempts': nextAttempts,
          'violationLogs': firestore.FieldValue.arrayUnion([newLog.toMap()]),
        })
        .catchError((e) => debugPrint("Failed to save AI violation log: $e"));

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
                      color: Colors.black.withOpacity(0.10),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 3D Animated Canvas Octahedron & Radar Pulse Warning Badge
                    _Violation3DCanvasBadge(color: AppTheme.red, size: 88),
                    const SizedBox(height: 16),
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
  // --- SINKRONISASI FIRESTORE, TIMER, & NAVIGASI SOAL (ZERO-LAG) ---
  // =======================================================================
  void _listenToExamUpdates() {
    if (activeExamResult.value?.id == null) return;
    examResultSubscription = dbRefs.examResultsRef.doc(activeExamResult.value!.id).snapshots().listen((snapshot) {
      if (isSubmitting.value) return;
      if (snapshot.metadata.hasPendingWrites) return;

      if (snapshot.exists) {
        final updated = ExamResultModel.fromFirestore(snapshot);
        final currentStatus = activeExamResult.value?.status;

        if ((updated.status == ExamResultStatus.submitted || updated.status == ExamResultStatus.auto_submitted || updated.status == ExamResultStatus.suspended) && currentStatus != updated.status) {
          timer?.cancel();
          _saveDebounceTimer?.cancel();
          _retrySyncTimer?.cancel();
          examResultSubscription?.cancel();
          _disposeProctoringAndCamera();
          loading.value = true;

          final ExamResultModel finalResult = updated;
          final bool hasUnsyncedLocalAnswers = _hasLocalAnswersMissingOnServer(updated.answers);

          Future<void> finishAndExit() async {
            if (hasUnsyncedLocalAnswers) {
              await _flushLocalAnswersAfterForceStop(finalResult);
            }
            activeExamResult.value = finalResult;

            String kickMessage = finalResult.status == ExamResultStatus.suspended ? AppHelper.translate("exam_suspended_by_proctor") : AppHelper.translate("exam_finished_by_proctor");

            if (context.mounted) {
              AppSnackbar.error(
                context,
                finalResult.proctorMessage.isNotEmpty ? finalResult.proctorMessage : kickMessage,
              );
            }

            if (onExamSubmitted != null) onExamSubmitted!(finalResult);
            Future.delayed(const Duration(seconds: 1), _safePopExamScreen);
          }

          unawaited(finishAndExit());
          return;
        }

        if (updated.status == ExamResultStatus.pending && currentStatus != updated.status) {
          timer?.cancel();
          _saveDebounceTimer?.cancel();
          _retrySyncTimer?.cancel();
          examResultSubscription?.cancel();
          _disposeProctoringAndCamera();
          loading.value = true;
          AppSnackbar.error(
            context,
            updated.proctorMessage.isNotEmpty ? updated.proctorMessage : AppHelper.translate("exam_reset_by_proctor"),
          );
          Future.delayed(const Duration(seconds: 1), _safePopExamScreen);
          return;
        }

        // SINGLE WORKING ENFORCEMENT: jika pengawas mereset sesi perangkat (isLogin=false / deviceId kosong)
        // atau perangkat lain mengambil alih, keluarkan sesi lokal ini secara aman.
        if (updated.status == ExamResultStatus.working && _myDeviceId.isNotEmpty) {
          final String serverDeviceId = (updated.deviceId ?? '').trim();
          final bool deviceWasReset = !updated.isLogin || serverDeviceId.isEmpty;
          final bool takenByOtherDevice = serverDeviceId.isNotEmpty && serverDeviceId != _myDeviceId;

          if (deviceWasReset || takenByOtherDevice) {
            timer?.cancel();
            _saveDebounceTimer?.cancel();
            _retrySyncTimer?.cancel();
            examResultSubscription?.cancel();
            _disposeProctoringAndCamera();
            loading.value = true;

            final String msg = takenByOtherDevice
                ? AppHelper.translate(
                    "session_locked_on_other_device",
                    args: [updated.deviceInfo ?? AppHelper.translate("unknown_label")],
                  )
                : AppHelper.translate("device_session_reset_success");

            if (context.mounted) {
              AppSnackbar.error(context, msg);
            }
            Future.delayed(const Duration(seconds: 1), _safePopExamScreen);
            return;
          }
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

          if (updated.endAt != null && !updated.isPaused) {
            final diff = updated.endAt!.toDate().difference(trueTimeNow).inSeconds;
            _updateDurationSeconds(diff > 0 ? diff : 0);
          }

          if (wasPaused && !updated.isPaused) {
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
        _retrySyncTimer?.cancel();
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
    final DateTime internetTime = initialInternetTime ?? trueTimeNow;

    DateTime? endTime = activeExamResult.value?.endAt?.toDate();
    if (endTime == null) {
      final int fallbackMinutes = activeExamResult.value?.durationMinutes ?? exam.value?.durationMinutes ?? 60;
      endTime = internetTime.add(Duration(minutes: fallbackMinutes));
      activeExamResult.value?.endAt = firestore.Timestamp.fromDate(endTime);
    }

    if (internetTime.isAfter(endTime) && !isExamPaused.value) {
      AppSnackbar.error(context, AppHelper.translate("exam_has_ended"));
      await submitExam(force: true);
      return;
    }

    final difference = endTime.difference(internetTime);
    _updateDurationSeconds(difference.inSeconds > 0 ? difference.inSeconds : 1);
    _isTimerInitialized = true;

    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (loading.value || isSubmitting.value) return;
      if (isExamPaused.value) {
        _updateDurationSeconds(activeExamResult.value?.remainingSeconds ?? duration.value);
      } else {
        final int nextVal = duration.value - 1;
        _updateDurationSeconds(nextVal);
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
    if (!_answerByQuestionIdCache.containsKey(activeQuestionId)) {
      final newEntry = ExamResultAnswerModel(questionId: activeQuestionId, mcqAnswer: []);
      listAnswer.add(newEntry);
      _answerByQuestionIdCache[activeQuestionId] = newEntry;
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

  /// Instantaneous, 100% local-first question navigation. Never waits on network calls.
  void changePage(int page) {
    if (questionIds.isEmpty) return;
    if (page >= questionIds.length || page < 0 || page == activePage.value) return;
    if (_isTimerInitialized && duration.value < 1 && !loading.value && !isExamPaused.value) {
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
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void selectMcqOption({required McqOptionModel option, required QuestionModel question}) {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      final newAns = ExamResultAnswerModel(questionId: question.id, mcqAnswer: [option.id]);
      listAnswer.add(newAns);
      _answerByQuestionIdCache[question.id] = newAns;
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
            if (context.mounted) {
              AppSnackbar.error(context, AppHelper.translate("maximum_selections_reached"));
            }
            return;
          }
        }
        answer.mcqAnswer = updated.toSet().toList();
      }
      listAnswer[index] = answer;
      _answerByQuestionIdCache[question.id] = answer;
    }
    _safeRefreshAnswers();
    _scheduleSaveAnswer();
  }

  /// Safe to call even from widget dispose() because [_safeRefreshAnswers] defers UI notification if tree is locked.
  void selectSubjectiveAnswer({
    required String subjectiveAnswer,
    required String subjectiveFile,
    required QuestionModel question,
  }) {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      final newAns = ExamResultAnswerModel(
        questionId: question.id,
        mcqAnswer: [],
        subjectiveAnswer: subjectiveAnswer,
        answerFile: subjectiveFile,
      );
      listAnswer.add(newAns);
      _answerByQuestionIdCache[question.id] = newAns;
    } else {
      ExamResultAnswerModel answer = listAnswer[index];
      if (answer.subjectiveAnswer == subjectiveAnswer && answer.answerFile == subjectiveFile) {
        return;
      }
      answer.subjectiveAnswer = subjectiveAnswer;
      answer.answerFile = subjectiveFile;
      listAnswer[index] = answer;
      _answerByQuestionIdCache[question.id] = answer;
    }
    _safeRefreshAnswers();
    _scheduleSaveAnswer();
  }

  void selectCrosswordAnswer({
    required List<dynamic> answer,
    required String grid,
    required QuestionModel question,
  }) {
    int index = listAnswer.indexWhere((element) => element.questionId == question.id);
    if (index == -1) {
      final newAns = ExamResultAnswerModel(
        questionId: question.id,
        mcqAnswer: [],
        crosswordAnswer: List<dynamic>.from(answer),
        crosswordGrid: grid,
      );
      listAnswer.add(newAns);
      _answerByQuestionIdCache[question.id] = newAns;
    } else {
      ExamResultAnswerModel ans = listAnswer[index];
      if (ans.crosswordGrid == grid && listEquals(ans.crosswordAnswer, answer)) {
        return;
      }
      ans.crosswordAnswer = List<dynamic>.from(answer);
      ans.crosswordGrid = grid;
      listAnswer[index] = ans;
      _answerByQuestionIdCache[question.id] = ans;
    }
    _safeRefreshAnswers();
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
      _answerByQuestionIdCache[activeQuestionId] = answer;
    } else {
      final newAns = ExamResultAnswerModel(
        questionId: activeQuestionId,
        mcqAnswer: [],
        inReview: true,
      );
      listAnswer.add(newAns);
      _answerByQuestionIdCache[activeQuestionId] = newAns;
    }
    _safeRefreshAnswers();
    _scheduleSaveAnswer();
  }

  /// FNV-1a 32-bit hash deterministik lintas sesi/perangkat untuk seed acak opsi jawaban.
  int _stableSeed(String input) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < input.length; i++) {
      hash ^= input.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  void _scheduleSaveAnswer() {
    hasPendingSync.value = true;
    pendingSyncCount.value = pendingSyncCount.value + 1;
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = Timer(const Duration(milliseconds: 500), () {
      saveAnswer();
    });
  }

  /// Coalesced, non-blocking background Firestore sync with automatic retry on slow networks.
  Future<void> saveAnswer() async {
    _saveDebounceTimer?.cancel();
    if (activeExamResult.value?.id == null || isSubmitting.value || isClosed) return;

    if (_isSavingInFlight) {
      _needsAnotherSave = true;
      return;
    }

    _isSavingInFlight = true;
    isSyncingAnswer.value = true;
    final int pendingAtStart = pendingSyncCount.value;

    try {
      final currentAnswersSnapshot = listAnswer.toList();
      final currentQId = currentQuestion.value;
      final currentRemaining = duration.value;

      activeExamResult.value?.answers = currentAnswersSnapshot;
      activeExamResult.value?.currentQuestionId = currentQId;

      await dbRefs.examResultsRef
          .doc(activeExamResult.value!.id)
          .update({
            'answers': currentAnswersSnapshot.map((e) => e.toMap()).toList(),
            'currentQuestionId': currentQId,
            'remainingSeconds': currentRemaining,
          })
          .timeout(const Duration(seconds: 5));

      final int remainingPending = pendingSyncCount.value - pendingAtStart;
      pendingSyncCount.value = remainingPending > 0 ? remainingPending : 0;
      hasPendingSync.value = pendingSyncCount.value > 0;
      if (!hasPendingSync.value) {
        _retrySyncTimer?.cancel();
      }
    } catch (e) {
      debugPrint('Background answer sync delayed (queued in local cache): $e');
      hasPendingSync.value = true;
      _retrySyncTimer?.cancel();
      _retrySyncTimer = Timer(const Duration(seconds: 6), () {
        if (!isClosed && !isSubmitting.value && hasPendingSync.value) {
          saveAnswer();
        }
      });
    } finally {
      _isSavingInFlight = false;
      if (!isClosed) {
        isSyncingAnswer.value = false;
      }
      if (_needsAnotherSave && !isClosed && !isSubmitting.value) {
        _needsAnotherSave = false;
        saveAnswer();
      }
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

  bool _hasLocalAnswersMissingOnServer(List<ExamResultAnswerModel> serverAnswers) {
    final Map<String, ExamResultAnswerModel> serverMap = {
      for (final a in serverAnswers) a.questionId: a,
    };
    for (final localAns in listAnswer) {
      if (!isQuestionAnswered(localAns)) continue;
      final serverAns = serverMap[localAns.questionId];
      if (serverAns == null || !isQuestionAnswered(serverAns)) {
        return true;
      }
    }
    return hasPendingSync.value && listAnswer.any(isQuestionAnswered);
  }

  List<ExamResultAnswerModel> _mergeAnswers(
    List<ExamResultAnswerModel> serverAnswers,
    List<ExamResultAnswerModel> localAnswers,
  ) {
    final Map<String, ExamResultAnswerModel> merged = {
      for (final a in serverAnswers) a.questionId: a,
    };
    for (final localAns in localAnswers) {
      final existing = merged[localAns.questionId];
      if (existing == null || isQuestionAnswered(localAns)) {
        merged[localAns.questionId] = localAns;
      }
    }
    return merged.values.toList();
  }

  ({
    List<ExamResultAnswerModel> answers,
    double totalMark,
    double maxTotalMark,
    double markPercentage,
    ExamPassingStatus passingStatus,
    bool isValidated,
  })
  _gradeMergedAnswers(List<ExamResultAnswerModel> inputAnswers, {int? passingGradeOverride}) {
    double maxTotalMark = 0;
    double totalMark = 0;
    bool isValidated = true;

    final List<ExamResultAnswerModel> workingAnswers = List<ExamResultAnswerModel>.from(inputAnswers);
    final Map<String, ExamResultAnswerModel> answerByQuestionId = {
      for (final a in workingAnswers) a.questionId: a,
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
        workingAnswers.add(
          ExamResultAnswerModel(
            questionId: questionId,
            mcqAnswer: [],
            mark: 0,
            maxMark: question.mark!,
          ),
        );
      }
    }

    final double rawPct = (maxTotalMark == 0) ? 0.0 : (totalMark / maxTotalMark) * 100.0;
    final double markPercentage = double.tryParse('$rawPct') ?? 0.0;
    final int passingGrade = passingGradeOverride ?? activeExamResult.value?.passingGrade ?? 0;
    final ExamPassingStatus passingStatus = markPercentage >= passingGrade ? ExamPassingStatus.passed : ExamPassingStatus.failed;

    return (
      answers: workingAnswers,
      totalMark: totalMark,
      maxTotalMark: maxTotalMark,
      markPercentage: markPercentage,
      passingStatus: passingStatus,
      isValidated: isValidated,
    );
  }

  Future<void> _flushLocalAnswersAfterForceStop(ExamResultModel targetResult) async {
    final String resultId = targetResult.id;
    if (resultId.isEmpty) return;

    try {
      final docRef = dbRefs.examResultsRef.doc(resultId);
      final localSnapshot = listAnswer.toList();

      final committed = await dbRefs.examResultsRef.firestore
          .runTransaction((tx) async {
            // 1. READ dulu
            final freshDoc = await tx.get(docRef);
            if (!freshDoc.exists) return null;

            final serverResult = ExamResultModel.fromFirestore(freshDoc);
            final merged = _mergeAnswers(serverResult.answers, localSnapshot);
            final graded = _gradeMergedAnswers(merged, passingGradeOverride: serverResult.passingGrade);

            // 2. WRITE setelah semua read selesai
            tx.update(docRef, {
              'answers': graded.answers.map((e) => e.toMap()).toList(),
              'totalMark': graded.totalMark,
              'maxMark': graded.maxTotalMark,
              'markPercentage': graded.markPercentage,
              'passingStatus': examPassingStatusRequest(graded.passingStatus),
              'isValidated': graded.isValidated,
              'isGraded': graded.isValidated,
            });

            return graded;
          })
          .timeout(const Duration(seconds: 10));

      // Mutasi state lokal hanya setelah transaksi benar-benar commit
      if (committed != null) {
        targetResult.answers = committed.answers;
        targetResult.totalMark = committed.totalMark;
        targetResult.maxMark = committed.maxTotalMark;
        targetResult.markPercentage = committed.markPercentage;
        targetResult.passingStatus = committed.passingStatus;
        targetResult.isValidated = committed.isValidated;
        targetResult.isGraded = committed.isValidated;
      }

      hasPendingSync.value = false;
      pendingSyncCount.value = 0;
    } catch (e) {
      debugPrint('Failed to flush unsynced local answers after force stop: $e');
    }
  }

  void _showSubmitRetryDialog({required bool force, required String errorDetail}) {
    if (!context.mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(EvaIcons.wifiOffOutline, color: AppTheme.red, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppHelper.translate("failed_to_submit_exam"),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Text(
            'Jawaban Anda masih aman di perangkat ini, tetapi belum berhasil terkirim ke server karena koneksi internet lambat/terputus.\n\nPastikan sinyal stabil lalu tekan "Coba Kirim Ulang".',
            style: const TextStyle(height: 1.5, fontSize: 13),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.deepBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                submitExam(force: force);
              },
              child: const Text('Coba Kirim Ulang'),
            ),
          ],
        ),
      ),
    );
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
    _retrySyncTimer?.cancel();
    examResultSubscription?.cancel();
    _disposeProctoringAndCamera();

    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route is! PopupRoute);
    }

    try {
      final resultModel = activeExamResult.value;
      if (resultModel == null || resultModel.id.isEmpty) {
        throw Exception(AppHelper.translate("exam_result_not_found"));
      }

      final internetTime = await AppService.getInternetTime(returnUtc: true).timeout(const Duration(seconds: 3), onTimeout: () => null) ?? trueTimeNow;
      final docRef = dbRefs.examResultsRef.doc(resultModel.id);
      final localAnswersSnapshot = listAnswer.toList();

      final committed = await dbRefs.examResultsRef.firestore
          .runTransaction((tx) async {
            // 1. READ dulu
            final snap = await tx.get(docRef);
            final ExamResultModel? serverResult = snap.exists ? ExamResultModel.fromFirestore(snap) : null;

            final mergedAnswers = _mergeAnswers(serverResult?.answers ?? const [], localAnswersSnapshot);
            final graded = _gradeMergedAnswers(
              mergedAnswers,
              passingGradeOverride: serverResult?.passingGrade ?? resultModel.passingGrade,
            );

            final startAtDate = (serverResult?.startAt ?? resultModel.startAt ?? firestore.Timestamp.now()).toDate();
            final difference = internetTime.difference(startAtDate);
            final spentTime = difference.inSeconds > 0 ? difference.inSeconds : 0;

            final ExamResultStatus finalStatus = (serverResult?.status == ExamResultStatus.suspended) ? ExamResultStatus.suspended : (force ? ExamResultStatus.auto_submitted : ExamResultStatus.submitted);

            final firestore.Timestamp finishTimestamp = firestore.Timestamp.fromDate(internetTime);
            final Map<String, dynamic> updatePayload = {
              'answers': graded.answers.map((e) => e.toMap()).toList(),
              'totalMark': graded.totalMark,
              'maxMark': graded.maxTotalMark,
              'markPercentage': graded.markPercentage,
              'passingStatus': examPassingStatusRequest(graded.passingStatus),
              'finishAt': finishTimestamp,
              'timeSpentSeconds': spentTime,
              'status': examResultStatusRequest(finalStatus),
              'isValidated': graded.isValidated,
              'isGraded': graded.isValidated,
              'isPaused': false,
              'isLogin': false,
              'remainingSeconds': 0,
            };

            // 2. WRITE setelah semua read selesai
            if (!snap.exists) {
              final Map<String, dynamic> fullPayload = Map<String, dynamic>.from(resultModel.toFirestore())..addAll(updatePayload);
              tx.set(docRef, fullPayload);
            } else {
              tx.update(docRef, updatePayload);
            }

            return (
              graded: graded,
              finishTimestamp: finishTimestamp,
              spentTime: spentTime,
              finalStatus: finalStatus,
            );
          })
          .timeout(const Duration(seconds: 15));

      // Mutasi state lokal hanya setelah transaksi benar-benar commit ke server
      resultModel.answers = committed.graded.answers;
      resultModel.totalMark = committed.graded.totalMark;
      resultModel.maxMark = committed.graded.maxTotalMark;
      resultModel.markPercentage = committed.graded.markPercentage;
      resultModel.passingStatus = committed.graded.passingStatus;
      resultModel.finishAt = committed.finishTimestamp;
      resultModel.timeSpentSeconds = committed.spentTime;
      resultModel.status = committed.finalStatus;
      resultModel.isValidated = committed.graded.isValidated;
      resultModel.isGraded = committed.graded.isValidated;
      resultModel.isPaused = false;
      resultModel.isLogin = false;
      resultModel.remainingSeconds = 0;

      hasPendingSync.value = false;
      pendingSyncCount.value = 0;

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
        AppSnackbar.error(context, '${AppHelper.translate("failed_to_submit_exam")}: $e');
        _showSubmitRetryDialog(force: force, errorDetail: e.toString());
      }
    }
  }

  /// SINGLE WORKING LOCK: verifikasi & kunci 1 perangkat aktif secara atomik lewat Firestore transaction
  /// (read dulu -> cek apakah sedang terkunci di perangkat lain -> write jika kosong/perangkat sama).
  Future<({bool allowed, String? lockedDeviceInfo})> _acquireSingleDeviceLock(String resultId) async {
    if (resultId.isEmpty || _myDeviceId.isEmpty) {
      return (allowed: true, lockedDeviceInfo: null);
    }
    try {
      final docRef = dbRefs.examResultsRef.doc(resultId);
      return await dbRefs.examResultsRef.firestore
          .runTransaction<({bool allowed, String? lockedDeviceInfo})>((tx) async {
            // 1. READ dulu
            final snap = await tx.get(docRef);
            if (!snap.exists) {
              return (allowed: true, lockedDeviceInfo: null);
            }

            final serverResult = ExamResultModel.fromFirestore(snap);
            final String savedDevice = (serverResult.deviceId ?? '').trim();

            if (serverResult.isLogin && savedDevice.isNotEmpty && savedDevice != _myDeviceId) {
              return (allowed: false, lockedDeviceInfo: serverResult.deviceInfo);
            }

            // 2. WRITE setelah read selesai
            tx.update(docRef, {
              'deviceId': _myDeviceId,
              'deviceInfo': _myDeviceInfo,
              'isLogin': true,
            });

            return (allowed: true, lockedDeviceInfo: null);
          })
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('Single device lock check fallback (slow/offline): $e');
      // Jika offline total saat resume, cek berdasarkan snapshot lokal yang sudah dimuat
      final current = activeExamResult.value;
      final savedDevice = (current?.deviceId ?? '').trim();
      if (current != null && current.isLogin && savedDevice.isNotEmpty && savedDevice != _myDeviceId) {
        return (allowed: false, lockedDeviceInfo: current.deviceInfo);
      }
      return (allowed: true, lockedDeviceInfo: null);
    }
  }
}
