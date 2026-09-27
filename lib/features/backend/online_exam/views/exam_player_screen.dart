import 'package:camera/camera.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:kiosk_mode/kiosk_mode.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:no_screenshot/no_screenshot.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/online_exam/components/crossword_question_exam_player.dart';
import 'package:skulhub/features/backend/online_exam/components/mcq_question_exam_player.dart';
import 'package:skulhub/features/backend/online_exam/components/subjective_question_exam_player.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

import '../../../../controller/institution_setting_controller.dart';
import '../../../../shared_components/backend/widget/static_watermark_painter.dart';
import '../controllers/exam_player_controller.dart';
import '../helpers/proctoring_helper.dart';

// =======================================================================
// ⚡ CUSTOM PAINTER UNTUK BOUNDING BOX (ZERO WIDGET REBUILD)
// =======================================================================
class BoundingBoxPainter extends CustomPainter {
  final ValueListenable<List<DetectionResult>> detectionsListenable;

  final Paint _boxPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;

  final Paint _bgPaint = Paint();
  final TextPainter _textPainter = TextPainter(textDirection: TextDirection.ltr);

  BoundingBoxPainter({required this.detectionsListenable}) : super(repaint: detectionsListenable);

  @override
  void paint(Canvas canvas, Size size) {
    final detections = detectionsListenable.value;
    if (detections.isEmpty) return;

    for (var detection in detections) {
      final isViolationItem = ['cell phone', 'remote', 'mouse', 'laptop'].contains(detection.label);
      final Color boxColor = isViolationItem
          ? const Color(0xFFE56A63) // Soft Red
          : const Color(0xFF4A90E2); // Soft Blue

      final double left = (detection.rect.left * size.width).clamp(0.0, size.width);
      final double top = (detection.rect.top * size.height).clamp(0.0, size.height);
      final double right = ((detection.rect.left + detection.rect.width) * size.width).clamp(0.0, size.width);
      final double bottom = ((detection.rect.top + detection.rect.height) * size.height).clamp(0.0, size.height);

      final rect = Rect.fromLTRB(left, top, right, bottom);

      // 1. Gambar kotak
      _boxPaint.color = boxColor;
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)), _boxPaint);

      // 2. Setup teks
      _textPainter.text = TextSpan(
        text: '${detection.label.toUpperCase()} ${(detection.confidence * 100).toInt()}%',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      );
      _textPainter.layout();

      // 3. Background label (anti-clip di batas atas/kanan kamera)
      final double labelHeight = _textPainter.height + 8;
      final double labelWidth = _textPainter.width + 16;
      final double labelTop = (rect.top - labelHeight) < 0 ? rect.top + 4 : (rect.top - labelHeight);
      final double labelLeft = rect.left.clamp(0.0, (size.width - labelWidth).clamp(0.0, size.width));

      final labelBgRect = Rect.fromLTWH(labelLeft, labelTop, labelWidth, labelHeight);

      _bgPaint.color = boxColor.withOpacity(0.95);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          labelBgRect,
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
          bottomLeft: const Radius.circular(0),
          bottomRight: const Radius.circular(6),
        ),
        _bgPaint,
      );

      // 4. Lukis teks di atas background
      _textPainter.paint(canvas, Offset(labelLeft + 8, labelTop + 4));
    }
  }

  @override
  bool shouldRepaint(covariant BoundingBoxPainter oldDelegate) => oldDelegate.detectionsListenable != detectionsListenable;
}

class ExamPlayerScreen extends StatefulWidget {
  final String examId;
  final String? examResultId;
  final String classroomId;
  final String examEventId;
  final Function(ExamResultModel)? onExamSubmitted;

  const ExamPlayerScreen({
    super.key,
    required this.examId,
    required this.examResultId,
    required this.classroomId,
    required this.examEventId,
    this.onExamSubmitted,
  });

  @override
  State<ExamPlayerScreen> createState() => _ExamPlayerScreenState();
}

class _ExamPlayerScreenState extends State<ExamPlayerScreen> with WidgetsBindingObserver {
  late final ExamPlayerController controller;
  final ScreenshotController screenshotController = ScreenshotController();

  ProctoringHelper? _proctoringHelper;
  CameraController? _cameraController;

  bool _isProctoringActive = false;
  bool _isProcessingFrame = false;
  int _frameCount = 0;

  // Gunakan ValueNotifier untuk update berfrekuensi tinggi (drag 60fps & deteksi AI)
  final ValueNotifier<Offset> _camPosNotifier = ValueNotifier<Offset>(Offset.zero);
  final ValueNotifier<bool> _isCameraExpandedNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<List<DetectionResult>> _detectionsNotifier = ValueNotifier<List<DetectionResult>>([]);

  final RxBool _isMessageMinimized = false.obs;
  String _lastMessage = "";

  final _noScreenshot = NoScreenshot.instance;

  @override
  void initState() {
    super.initState();
    _noScreenshot.screenshotOff();
    WidgetsBinding.instance.addObserver(this);

    controller = Get.put(
      ExamPlayerController(
        examId: widget.examId,
        examResultId: widget.examResultId,
        classroomId: widget.classroomId,
        examEventId: widget.examEventId,
        context: context,
        onExamSubmitted: widget.onExamSubmitted,
      ),
      tag: widget.examResultId ?? widget.examId,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      const double cameraWidth = 80.0;
      final double screenWidth = MediaQuery.of(context).size.width;
      final double topPadding = MediaQuery.of(context).padding.top;
      final double centerX = (screenWidth / 2) - (cameraWidth / 2);
      final double topY = topPadding;
      _camPosNotifier.value = Offset(centerX, topY);

      if (!controller.loading.value && !_isProctoringActive) {
        _initProctoringIfNeeded();
      }
    });

    ever(controller.loading, (bool isLoading) {
      if (!isLoading && !_isProctoringActive) {
        _initProctoringIfNeeded();
      }
    });
  }

  void _initProctoringIfNeeded() async {
    if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) return;

    final isAiEnabled = controller.exam.value?.enableAiProctoring ?? false;
    if (!isAiEnabled) return;

    var permissionStatus = await Permission.camera.status;
    if (!permissionStatus.isGranted) {
      permissionStatus = await Permission.camera.request();
    }

    if (!permissionStatus.isGranted) {
      if (mounted) _showPermissionDeniedDialog();
      return;
    }

    try {
      final cameras = await availableCameras();
      final frontCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: UniversalPlatform.isAndroid ? ImageFormatGroup.yuv420 : ImageFormatGroup.bgra8888,
      );

      await _cameraController!.initialize();
    } catch (e) {
      debugPrint("Gagal menginisialisasi kamera: $e");
      return;
    }

    final schoolId = Get.find<InstitutionSettingController>().schoolSetting.value?.id ?? 'UNKNOWN_SCHOOL';

    _proctoringHelper = ProctoringHelper(
      schoolId: schoolId,
      examId: widget.examId,
      examResultId: widget.examResultId ?? controller.activeExamResult.value?.id ?? '',
      onDetectionsUpdated: (detections) {
        if (detections.isNotEmpty || _detectionsNotifier.value.isNotEmpty) {
          _detectionsNotifier.value = detections;
        }
      },
      capturePhotoCallback: () async {
        try {
          if (_cameraController != null && _cameraController!.value.isInitialized) {
            await _cameraController!.stopImageStream();
            await Future.delayed(const Duration(milliseconds: 150));
            final Uint8List? screenshotBytes = await screenshotController.capture();
            _startAiStream();
            return screenshotBytes;
          }
        } catch (e) {
          debugPrint("Gagal mengambil bukti foto: $e");
          _startAiStream();
        }
        return null;
      },
      onViolationDetected: (type, title, message, photoUrl) {
        controller.showWarningDialog(
          type,
          title,
          message,
          isAiViolation: true,
          photoUrl: photoUrl,
          onDialogClosed: () {
            _proctoringHelper?.resume();
          },
        );
      },
    );

    await _proctoringHelper!.initialize();

    if (mounted) {
      setState(() {
        _isProctoringActive = true;
      });
      _startAiStream();
    }
  }

  void _startAiStream() {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    _cameraController!.startImageStream((CameraImage image) async {
      if (_isProcessingFrame || _proctoringHelper?.isPaused == true || controller.loading.value) return;

      _frameCount++;
      if (_frameCount % 4 != 0) return;

      _isProcessingFrame = true;
      try {
        await _proctoringHelper!.processCameraFrame(image);
      } catch (e) {
        debugPrint("Error AI Processing: $e");
      } finally {
        _isProcessingFrame = false;
      }
    });
  }

  void _showPermissionDeniedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(EvaIcons.cameraOutline, color: AppTheme.red, size: 28),
              const SizedBox(width: 10),
              Text(AppHelper.translate("camera_access_denied"), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: const Text(
            "Ujian ini menggunakan sistem Pengawasan AI berstandar tinggi. Anda wajib memberikan izin akses kamera untuk dapat melanjutkan ujian.\n\nJika Anda memilih 'Jangan Pernah Tanya Lagi', Anda harus membukanya secara manual di Pengaturan HP Anda.",
            style: TextStyle(height: 1.5, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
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
                Navigator.pop(context);
                _initProctoringIfNeeded();
              },
              child: Text(AppHelper.translate("recheck_permissions"), style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _noScreenshot.screenshotOn();
    WidgetsBinding.instance.removeObserver(this);
    Get.delete<ExamPlayerController>(tag: widget.examResultId ?? widget.examId);

    _proctoringHelper?.dispose();

    if (_cameraController != null) {
      _cameraController!.stopImageStream().catchError((_) {});
      _cameraController!.dispose();
    }

    _camPosNotifier.dispose();
    _isCameraExpandedNotifier.dispose();
    _detectionsNotifier.dispose();

    if (UniversalPlatform.isAndroid || UniversalPlatform.isIOS) {
      stopKioskMode().catchError((e) => debugPrint('Error stopping kiosk mode on dispose: $e'));
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed && _isProctoringActive) {
      final status = await Permission.camera.status;

      if (!status.isGranted) {
        setState(() {
          _isProctoringActive = false;
        });

        _proctoringHelper?.isPaused = true;

        controller.showWarningDialog(
          "CAMERA_REVOKED",
          "Pelanggaran Fatal",
          AppHelper.translate("camera_permission_revoked_mid_exam"),
          isAiViolation: true,
        );

        _initProctoringIfNeeded();
      }
    }
  }

  void _showExamDetails() {
    final exam = controller.exam.value;
    if (exam == null) return;

    final int configuredCount = exam.numberOfQuestions ?? 0;
    final int actualAddedCount = (exam.questions ?? []).length;
    final int displayCount = actualAddedCount > configuredCount ? configuredCount : actualAddedCount;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildStudentInfo(context),
                  const SizedBox(height: 24),
                  Text(
                    exam.title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  if (exam.description?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 8),
                    Text(exam.description!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey)),
                  ],
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _detailItem(context, "Duration", "${exam.durationMinutes} mins", EvaIcons.clockOutline, AppTheme.orange),
                        _detailItem(context, "Pass Grade", "${exam.passingGrade}", EvaIcons.awardOutline, AppTheme.green),
                        _detailItem(context, "Questions", "$displayCount", EvaIcons.questionMarkCircleOutline, AppTheme.blue),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Divider(color: Theme.of(context).dividerColor),
                  const SizedBox(height: 16),
                  if (exam.description?.isNotEmpty ?? false) ...[
                    Row(
                      children: [
                        Icon(EvaIcons.bookOpenOutline, size: 20, color: Theme.of(context).textTheme.titleMedium?.color),
                        const SizedBox(width: 8),
                        Text(AppHelper.translate("instructions_label"), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(exam.description!, style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.5, fontSize: 13)),
                    const SizedBox(height: 16),
                  ],
                  const SizedBox(height: 40),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStudentInfo(BuildContext context) {
    final userController = Get.find<UserController>();
    final user = userController.userData.value;

    if (user == null) return const SizedBox.shrink();

    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.deepBlue.withOpacity(0.1),
            border: Border.all(color: AppTheme.deepBlue.withOpacity(0.2)),
            image: (user.image != null && user.image!.isNotEmpty) ? DecorationImage(image: NetworkImage(user.image!), fit: BoxFit.cover) : null,
          ),
          child: (user.image == null || user.image!.isEmpty)
              ? Center(
                  child: Text(
                    (user.name ?? 'S').substring(0, 1).toUpperCase(),
                    style: const TextStyle(color: AppTheme.deepBlue, fontWeight: FontWeight.bold, fontSize: 20),
                  ),
                )
              : null,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.name ?? 'Student',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 15),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                child: Text(
                  'ID: ${user.regId ?? '-'}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.8)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detailItem(BuildContext context, String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 8),
        Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey, fontSize: 11)),
      ],
    );
  }

  Widget viewQuestion(QuestionModel question) {
    if (question.questionType == QuestionType.mcqMultipleAnswer || question.questionType == QuestionType.mcqSingleAnswer) {
      return McqQuestionExamPlayer(key: ValueKey(question.id), controller: controller, question: question);
    } else if (question.questionType == QuestionType.crossWord) {
      return CrosswordQuestionExamPlayer(key: ValueKey(question.id), controller: controller, question: question);
    } else if (question.questionType == QuestionType.subjective) {
      return SubjectiveQuestionExamPlayer(key: ValueKey(question.id), controller: controller, question: question);
    }
    return const SizedBox();
  }

  Widget questionsSideSheet(BuildContext sheetContext) {
    return Obx(
      () => Container(
        height: double.infinity,
        color: Theme.of(sheetContext).cardColor,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
              child: Row(
                children: [
                  Text(AppHelper.translate("question_overview"), style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: Icon(EvaIcons.close, color: Theme.of(sheetContext).iconTheme.color?.withOpacity(0.5)),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Theme.of(sheetContext).dividerColor),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1),
                itemCount: controller.questionIds.length,
                itemBuilder: (context, index) {
                  final questionId = controller.questionIds[index];
                  final answer = controller.listAnswer.firstWhereOrNull((element) => element.questionId == questionId);
                  final isCurrent = controller.activePage.value == index;
                  final statusColor = getQuestionStatusColor(answer);
                  final isDark = Theme.of(sheetContext).brightness == Brightness.dark;

                  return InkWell(
                    onTap: () {
                      controller.changePage(index);
                      Navigator.pop(sheetContext);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isCurrent ? Theme.of(context).primaryColor : (answer == null ? (isDark ? Colors.grey.shade800 : Colors.grey.shade100) : statusColor.withOpacity(0.1)),
                        borderRadius: BorderRadius.circular(16),
                        border: isCurrent ? null : Border.all(color: answer == null ? (isDark ? Colors.grey.shade700 : Colors.grey.shade300) : statusColor.withOpacity(0.3), width: 1),
                        boxShadow: isCurrent ? [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 4))] : [],
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(color: isCurrent ? Colors.white : (answer == null ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600) : statusColor), fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(sheetContext).scaffoldBackgroundColor,
                border: Border(top: BorderSide(color: Theme.of(sheetContext).dividerColor)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildLegendPill(AppTheme.green, "Done", sheetContext),
                  _buildLegendPill(AppTheme.orange, "Review", sheetContext),
                  _buildLegendPill(Colors.grey.shade400, "Left", sheetContext),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendPill(Color color, String label, BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Color getQuestionStatusColor(ExamResultAnswerModel? answer) {
    if (answer == null) return Colors.grey.shade600;
    if (answer.inReview) return AppTheme.orange;
    if ((answer.mcqAnswer).isNotEmpty) return AppTheme.green;
    if ((answer.crosswordAnswer).isNotEmpty) return AppTheme.green;
    if ((answer.subjectiveAnswer) != '' || (answer.answerFile) != '') return AppTheme.green;
    return Colors.grey.shade600;
  }

  Widget _buildFloatingMessage(String message, bool isDark) {
    if (_isMessageMinimized.value) {
      return Align(
        alignment: Alignment.topRight,
        child: Material(
          color: Colors.blue.shade600,
          borderRadius: BorderRadius.circular(30),
          elevation: 6,
          shadowColor: Colors.blue.withOpacity(0.4),
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: () => _isMessageMinimized.value = false,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Icon(EvaIcons.messageCircleOutline, color: Colors.white, size: 20),
            ),
          ),
        ),
      );
    }
    return Material(
      elevation: 8,
      shadowColor: Colors.blue.withOpacity(0.2),
      borderRadius: BorderRadius.circular(16),
      color: isDark ? const Color(0xFF1E3A8A) : Colors.blue.shade50,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.blue.withOpacity(0.3), width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.blue.withOpacity(0.2), shape: BoxShape.circle),
              child: const Icon(EvaIcons.messageCircleOutline, color: Colors.blue, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate("message_from_supervisor"),
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontSize: 13),
                      ),
                      Tooltip(
                        message: "Sembunyikan pesan",
                        child: InkWell(
                          onTap: () => _isMessageMinimized.value = true,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
                            child: const Icon(EvaIcons.minus, color: Colors.blue, size: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(message, style: TextStyle(color: isDark ? Colors.blue.shade100 : Colors.blue.shade900, fontSize: 13, height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ⚡ AREA SOAL TERISOLASI: Hanya rebuild saat daftar ID soal dimuat
  Widget _buildQuestionArea() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Obx(() {
          final questions = controller.questionIds;
          if (questions.isEmpty) {
            return const Center(child: LoadingAnimationWidget());
          }
          return PageView.builder(
            key: const PageStorageKey('exam_page_view'),
            controller: controller.pageController,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: questions.length,
            itemBuilder: (context, index) {
              final questionId = questions[index];
              final question = controller.questionMap[questionId];
              if (question == null) return const Center(child: LoadingAnimationWidget());
              return viewQuestion(question);
            },
          );
        }),
      ),
    );
  }

  // ⚡ BOTTOM BAR DENGAN REACTIVE GRANULAR
  Widget buildBottomBar() {
    return Obx(() {
      if (controller.questionIds.isEmpty || controller.exam.value == null) {
        return const SizedBox(height: 60, child: LoadingAnimationWidget());
      }

      final isDark = Theme.of(context).brightness == Brightness.dark;
      final actionGradient = AppTheme.primaryGradient;

      return Container(
        padding: EdgeInsets.only(
          left: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : 24,
          right: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : 24,
          top: 12,
          bottom: 12 + MediaQuery.of(context).padding.bottom,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), offset: const Offset(0, -5), blurRadius: 20)],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                // Hanya tombol review yang memantau perubahan status review
                Obx(() {
                  final page = controller.activePage.value;
                  final questions = controller.questionIds;
                  final activeQuestionId = (page >= 0 && page < questions.length) ? questions[page] : '';
                  final answer = controller.listAnswer.firstWhereOrNull((element) => element.questionId == activeQuestionId);
                  final isReviewing = answer?.inReview ?? false;

                  return _buildToolButton(
                    icon: isReviewing ? EvaIcons.eye : EvaIcons.eyeOffOutline,
                    isActive: isReviewing,
                    activeColor: AppTheme.orange,
                    onTap: controller.review,
                    tooltip: "Mark for Review",
                  );
                }),
                const SizedBox(width: 12),
                _buildToolButton(
                  icon: EvaIcons.gridOutline,
                  isActive: false,
                  activeColor: AppTheme.deepBlue,
                  onTap: () => SideSheet.right(context: context, width: 320, body: (sheetContext) => questionsSideSheet(sheetContext)),
                  tooltip: "Overview",
                ),
              ],
            ),
            // Hanya tombol navigasi yang memantau activePage & canSubmit
            Obx(() {
              final page = controller.activePage.value;
              final totalQuestions = controller.questionIds.length;
              final isFirstPage = page == 0;
              final isLast = page + 1 >= totalQuestions;

              return Row(
                children: [
                  if (!isFirstPage)
                    TextButton.icon(
                      onPressed: controller.previous,
                      style: TextButton.styleFrom(
                        foregroundColor: isDark ? Colors.grey.shade300 : Colors.grey.shade600,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      ),
                      icon: const Icon(EvaIcons.arrowIosBack, size: 18),
                      label: Text(AppHelper.translate("previous_label"), style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  const SizedBox(width: 8),
                  if (!isLast)
                    InkWell(
                      onTap: controller.next,
                      borderRadius: BorderRadius.circular(30),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          gradient: actionGradient,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [BoxShadow(color: AppTheme.blue.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppHelper.translate("next_label"),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(width: 8),
                            const Icon(EvaIcons.arrowIosForward, color: Colors.white, size: 18),
                          ],
                        ),
                      ),
                    )
                  else
                    Builder(
                      builder: (context) {
                        final canSubmit = controller.canSubmit;
                        return InkWell(
                          onTap: canSubmit ? () => _showSubmitDialog() : null,
                          borderRadius: BorderRadius.circular(30),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: canSubmit ? null : Colors.grey.shade400,
                              gradient: canSubmit ? actionGradient : null,
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: canSubmit ? [BoxShadow(color: AppTheme.blue.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))] : [],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  canSubmit ? 'Finish' : AppHelper.formatCountDown(controller.secondsUntilSubmitAllowed),
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                if (canSubmit) ...[const SizedBox(width: 8), const Icon(EvaIcons.checkmarkCircle2, color: Colors.white, size: 18)],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              );
            }),
          ],
        ),
      );
    });
  }

  Widget _buildToolButton({required IconData icon, required bool isActive, required Color activeColor, required VoidCallback onTap, String? tooltip}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: isActive ? activeColor.withOpacity(0.1) : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade50),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isActive ? activeColor.withOpacity(0.3) : (isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade200)),
            ),
            child: Icon(icon, color: isActive ? activeColor : (isDark ? Colors.grey.shade300 : Colors.grey.shade500), size: 22),
          ),
        ),
      ),
    );
  }

  void _openScannerForEndToken() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => Scaffold(
              appBar: AppBar(title: Text(AppHelper.translate("scan_end_token"))),
              body: MobileScanner(
                onDetect: (capture) {
                  final List<Barcode> barcodes = capture.barcodes;
                  for (final barcode in barcodes) {
                    if (barcode.rawValue != null) {
                      Navigator.pop(context, barcode.rawValue);
                      break;
                    }
                  }
                },
              ),
            ),
          ),
        )
        .then((scannedValue) {
          if (scannedValue != null) {
            if (scannedValue == controller.exam.value?.endToken) {
              controller.submitExam();
            } else {
              AppSnackbar.error(context, 'Invalid End Token');
              _showSubmitDialog();
            }
          }
        });
  }

  Future<void> _showSubmitDialog() async {
    controller.submitAlertDialogOpen.value = true;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool requiresToken = controller.exam.value?.endToken != null && controller.exam.value!.endToken!.isNotEmpty;
    final TextEditingController tokenController = TextEditingController();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: AppTheme.green.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(EvaIcons.checkmarkCircle2, color: AppTheme.green),
            ),
            const SizedBox(width: 12),
            Text(
              AppHelper.translate('finish_exam').toTitleCase(),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).textTheme.titleLarge?.color),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppHelper.translate('are_you_sure_want_finish_this_exam').toTitleCase(), style: TextStyle(color: isDark ? Colors.grey.shade300 : Colors.grey.shade700, height: 1.5)),
            if (requiresToken) ...[
              const SizedBox(height: 20),
              Text(AppHelper.translate("end_token_required"), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: tokenController,
                      decoration: InputDecoration(
                        hintText: AppHelper.translate("enter_end_token"),
                        filled: true,
                        fillColor: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  InkWell(
                    onTap: () {
                      context.pop();
                      _openScannerForEndToken();
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Theme.of(context).primaryColor, borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.qr_code_scanner, color: Colors.white, size: 24),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        actionsPadding: const EdgeInsets.all(20),
        actions: [
          TextButton(
            child: Text(
              AppHelper.translate('cancel').toSentenceCase(),
              style: TextStyle(color: isDark ? Colors.grey.shade400 : Colors.grey.shade600, fontWeight: FontWeight.bold),
            ),
            onPressed: () => context.pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.green,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(AppHelper.translate('yes_submit').toSentenceCase()),
            onPressed: () {
              if (requiresToken) {
                if (tokenController.text.trim() == controller.exam.value!.endToken) {
                  controller.submitExam();
                  context.pop();
                } else {
                  AppSnackbar.error(context, 'Invalid End Token');
                }
              } else {
                controller.submitExam();
                context.pop();
              }
            },
          ),
        ],
      ),
    );
    controller.submitAlertDialogOpen.value = false;
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = !ResponsiveBuilder.isDesktop(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    List<Widget> appBarActions = [
      Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: AppTheme.red.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(EvaIcons.clockOutline, size: 16, color: AppTheme.red),
              const SizedBox(width: 4),
              Obx(
                () => Text(
                  AppHelper.formatCountDown(controller.duration.value),
                  style: const TextStyle(color: AppTheme.red, fontWeight: FontWeight.w700, fontSize: 13, fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 8),
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: InkWell(
          onTap: _showExamDetails,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: isMobile ? const EdgeInsets.all(8) : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(isMobile ? 50 : 20),
              border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade300),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EvaIcons.infoOutline, size: 18, color: Theme.of(context).iconTheme.color),
                if (!isMobile) ...[
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate("info_label"),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodySmall?.color),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ];

    // Cache Scaffold agar tidak di-rebuild saat loading berubah
    final Widget mainScaffold = Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).cardColor,
        elevation: 0,
        surfaceTintColor: Theme.of(context).cardColor,
        centerTitle: false,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: AppTheme.deepBlue.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(EvaIcons.questionMark, size: 18, color: AppTheme.deepBlue),
            ),
            const SizedBox(width: 12),
            Obx(() {
              final page = controller.activePage.value;
              final total = controller.questionIds.length;
              final question = controller.questionMap[controller.currentQuestion.value];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Q ${page + 1} / $total',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: Theme.of(context).textTheme.titleLarge?.color),
                  ),
                  Text(
                    QuestionModel.questionTypeText(question?.questionType) ?? '',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                  ),
                ],
              );
            }),
          ],
        ),
        actions: appBarActions,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: Obx(() {
            int remainingSeconds = controller.duration.value;
            double totalSeconds = (controller.exam.value?.durationMinutes ?? 0) * 60.0;
            if (totalSeconds == 0) totalSeconds = 1;
            double progressPercent = remainingSeconds / totalSeconds;
            bool isUrgent = remainingSeconds < 300;
            LinearGradient safeGradient = const LinearGradient(colors: [Color(0xFF2CBF6C), Color(0xFF6EDD30)]);
            LinearGradient urgentGradient = LinearGradient(colors: [AppTheme.red, AppTheme.orange]);

            return LinearPercentIndicator(
              padding: EdgeInsets.zero,
              linearGradient: isUrgent ? urgentGradient : safeGradient,
              backgroundColor: Colors.transparent,
              percent: progressPercent.clamp(0.0, 1.0),
              lineHeight: 4,
              animation: false, // Matikan animasi tiap detik agar hemat GPU
            );
          }),
        ),
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                vertical: kSpacing,
              ),
              child: _buildQuestionArea(),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: Builder(
                    builder: (context) {
                      final user = Get.find<UserController>().userData.value;
                      final watermarkText = "${user?.regId ?? 'ID'} - ${user?.name?.toUpperCase() ?? 'STUDENT'}";
                      return CustomPaint(
                        painter: StaticWatermarkPainter(text: watermarkText, isDark: isDark),
                      );
                    },
                  ),
                ),
              ),
            ),
            // Pesan Pengawas hanya rebuild saat pesan atau status pause berubah
            Obx(() {
              final isPaused = controller.isExamPaused.value;
              final proctorMessage = controller.proctorMessage.value;
              if (isPaused || proctorMessage.isEmpty) return const SizedBox.shrink();

              if (_lastMessage != proctorMessage) {
                _lastMessage = proctorMessage;
                WidgetsBinding.instance.addPostFrameCallback((_) => _isMessageMinimized.value = false);
              }
              return Positioned(
                top: kSpacing,
                left: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                right: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                child: _buildFloatingMessage(proctorMessage, isDark),
              );
            }),
          ],
        ),
      ),
      bottomNavigationBar: buildBottomBar(),
    );

    return WillPopScope(
      onWillPop: () async => false,
      child: Stack(
        children: [
          Obx(
            () => LoadingOverlay(
              isLoading: controller.loading.value,
              color: Theme.of(context).scaffoldBackgroundColor,
              progressIndicator: const LoadingAnimationWidget(),
              child: mainScaffold,
            ),
          ),

          // ========================================================
          // ⚡ UI KAMERA DENGAN CACHED CHILD & ZERO WIDGET REBUILD
          // ========================================================
          if (_isProctoringActive && _cameraController != null && _cameraController!.value.isInitialized)
            Obx(() {
              if (controller.isExamPaused.value || controller.loading.value) return const SizedBox.shrink();

              final double previewW = _cameraController!.value.previewSize?.height ?? 320;
              final double previewH = _cameraController!.value.previewSize?.width ?? 480;

              final Widget cachedCameraCore = Screenshot(
                controller: screenshotController,
                child: SizedBox(
                  width: previewW,
                  height: previewH,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(child: CameraPreview(_cameraController!)),
                      RepaintBoundary(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: BoundingBoxPainter(
                              detectionsListenable: _detectionsNotifier,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );

              return ValueListenableBuilder<Offset>(
                valueListenable: _camPosNotifier,
                child: GestureDetector(
                  onPanUpdate: (details) {
                    _camPosNotifier.value += details.delta;
                  },
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _isCameraExpandedNotifier,
                    child: cachedCameraCore,
                    builder: (context, isExpanded, cameraChild) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        width: isExpanded ? 120.0 : 40.0,
                        height: isExpanded ? 180.0 : 60.0,
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(isExpanded ? 12 : 5),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 2))],
                        ),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(isExpanded ? 12 : 5),
                                child: FittedBox(
                                  fit: BoxFit.cover,
                                  child: cameraChild,
                                ),
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: GestureDetector(
                                onTap: () => _isCameraExpandedNotifier.value = !isExpanded,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.5), shape: BoxShape.circle),
                                  child: Icon(isExpanded ? Icons.close_fullscreen : Icons.open_in_full, color: Colors.white, size: isExpanded ? 20 : 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                builder: (context, pos, draggableCameraWidget) {
                  return Positioned(
                    left: pos.dx,
                    top: pos.dy,
                    child: draggableCameraWidget!,
                  );
                },
              );
            }),

          // Overlay Pause terisolasi
          Obx(() {
            if (!controller.isExamPaused.value) return const SizedBox.shrink();
            final proctorMessage = controller.proctorMessage.value;

            return Positioned.fill(
              child: AbsorbPointer(
                absorbing: true,
                child: Container(
                  color: Colors.black.withOpacity(0.8),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(32),
                      margin: const EdgeInsets.symmetric(horizontal: 32),
                      constraints: const BoxConstraints(maxWidth: 400),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20, offset: const Offset(0, 10))],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
                            child: const Icon(EvaIcons.pauseCircleOutline, size: 64, color: Colors.orange),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            AppHelper.translate("exam_paused"),
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            proctorMessage.isNotEmpty ? proctorMessage : "Pengawas menghentikan sementara ujian Anda. Waktu ujian telah dibekukan.\nSilakan tunggu instruksi selanjutnya.",
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: isDark ? Colors.grey.shade300 : Colors.grey.shade600, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
