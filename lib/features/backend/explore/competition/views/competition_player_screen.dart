import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:no_screenshot/no_screenshot.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:screenshot/screenshot.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:skulhub/models/public_question/public_question_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:universal_platform/universal_platform.dart';

import '../components/crossword_question_competition_player.dart';
import '../components/mcq_question_competition_player.dart';
import '../components/subjective_question_competition_player.dart';
import '../helpers/proctoring_helper.dart';
import '../controllers/competition_player_controller.dart';

// ==========================================
// 🔹 BOUNDING BOX PAINTER
// ==========================================
class BoundingBoxPainter extends CustomPainter {
  final List<DetectionResult> detections;

  BoundingBoxPainter({required this.detections});

  @override
  void paint(Canvas canvas, Size size) {
    for (var detection in detections) {
      final isViolationItem = ['cell phone', 'remote', 'mouse', 'laptop'].contains(detection.label);
      final Color boxColor = isViolationItem ? const Color(0xFFE56A63) : const Color(0xFF4A90E2);

      final rect = Rect.fromLTWH(
        detection.rect.left * size.width,
        detection.rect.top * size.height,
        detection.rect.width * size.width,
        detection.rect.height * size.height,
      );

      final paint = Paint()
        ..color = boxColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;

      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)), paint);

      final textSpan = TextSpan(
        text: '${detection.label.toUpperCase()} ${(detection.confidence * 100).toInt()}%',
        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5),
      );

      final textPainter = TextPainter(text: textSpan, textDirection: TextDirection.ltr)..layout();
      final labelBgRect = Rect.fromLTWH(rect.left, rect.top - textPainter.height - 4, textPainter.width + 8, textPainter.height + 4);

      final bgPaint = Paint()..color = boxColor.withOpacity(0.95);
      canvas.drawRect(labelBgRect, bgPaint);
      textPainter.paint(canvas, Offset(rect.left + 4, rect.top - textPainter.height - 2));
    }
  }

  @override
  bool shouldRepaint(covariant BoundingBoxPainter oldDelegate) => true;
}

class CompetitionPlayerScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionPlayerScreen({super.key, required this.competitionId, required this.stageId});

  @override
  State<CompetitionPlayerScreen> createState() => _CompetitionPlayerScreenState();
}

class _CompetitionPlayerScreenState extends State<CompetitionPlayerScreen> with WidgetsBindingObserver {
  late final CompetitionPlayerController controller;

  // 🔹 PROCTORING STATES
  final ScreenshotController screenshotController = ScreenshotController();
  ProctoringHelper? _proctoringHelper;
  CameraController? _cameraController;
  final _noScreenshot = NoScreenshot.instance;

  bool _isProctoringActive = false;
  bool _isProcessingFrame = false;
  int _frameCount = 0;

  final Rx<Offset> _camPos = const Offset(0, 0).obs;
  final RxBool _isCameraExpanded = false.obs;
  final RxList<DetectionResult> _currentDetections = <DetectionResult>[].obs;

  final Color _primarySoft = const Color(0xFF6A82FB);
  final Color _redSoft = const Color(0xFFE56A63);
  final Color _orangeSoft = const Color(0xFFFF9966);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => _isDark ? const Color(0xFF262837) : Colors.white;
  Color get _scaffoldBg => _isDark ? const Color(0xFF1A1C28) : const Color(0xFFF4F7FC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);

  @override
  void initState() {
    super.initState();
    _noScreenshot.screenshotOff();
    WidgetsBinding.instance.addObserver(this);

    controller = Get.put(
      CompetitionPlayerController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: widget.stageId,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final double screenWidth = MediaQuery.of(context).size.width;
      final double topPadding = MediaQuery.of(context).padding.top;
      _camPos.value = Offset((screenWidth / 2) - 40, topPadding + 10);
    });

    ever(controller.loading, (bool isLoading) {
      if (!isLoading && !_isProctoringActive) {
        _initProctoringIfNeeded();
      }
    });
  }

  void _initProctoringIfNeeded() async {
    if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) return;

    final isAiEnabled = controller.stage.value?.enableAiObjectDetection ?? false;
    if (!isAiEnabled) return;

    var permissionStatus = await Permission.camera.status;
    if (!permissionStatus.isGranted) permissionStatus = await Permission.camera.request();

    if (!permissionStatus.isGranted) {
      if (mounted) _showPermissionDeniedDialog();
      return;
    }

    try {
      final cameras = await availableCameras();
      final frontCamera = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => cameras.first);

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

    _proctoringHelper = ProctoringHelper(
      schoolId: 'competition_global',
      examId: widget.competitionId,
      examResultId: controller.activeResult.value?.id ?? 'unknown',
      onDetectionsUpdated: (detections) => _currentDetections.assignAll(detections),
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
          onDialogClosed: () => _proctoringHelper?.resume(),
        );
      },
    );

    await _proctoringHelper!.initialize();

    if (mounted) {
      setState(() => _isProctoringActive = true);
      _startAiStream();
    }
  }

  void _startAiStream() {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;

    _cameraController!.startImageStream((CameraImage image) async {
      if (_isProcessingFrame || _proctoringHelper?.isPaused == true || controller.isSubmitting.value) return;

      _frameCount++;
      if (_frameCount % 4 != 0) return;

      _isProcessingFrame = true;
      try {
        await _proctoringHelper!.processCameraFrame(image);
      } catch (e) {
        debugPrint("AI Processing Error: $e");
      } finally {
        _isProcessingFrame = false;
      }
    });
  }

  void _stopProctoring() {
    _isProctoringActive = false;
    _proctoringHelper?.dispose();
    _proctoringHelper = null;
    if (_cameraController != null) {
      _cameraController!.stopImageStream().catchError((_) {});
      _cameraController!.dispose();
      _cameraController = null;
    }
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
              Icon(Remix.camera_off_line, color: _redSoft, size: 24),
              const SizedBox(width: 10),
              Text(AppHelper.translate("camera_denied"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(AppHelper.translate("ai_protocol_required"), style: const TextStyle(height: 1.5, fontSize: 13)),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                openAppSettings();
              },
              child: Text(AppHelper.translate("settings_id")),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _primarySoft,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.pop(context);
                _initProctoringIfNeeded();
              },
              child: Text(AppHelper.translate("recheck_id"), style: const TextStyle(color: Colors.white)),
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
    Get.delete<CompetitionPlayerController>(tag: widget.stageId);

    _stopProctoring();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed && _isProctoringActive) {
      final status = await Permission.camera.status;
      if (!status.isGranted) {
        setState(() => _isProctoringActive = false);
        _proctoringHelper?.isPaused = true;

        controller.showWarningDialog(
          "CAMERA_REVOKED",
          "Pelanggaran Fatal",
          "Anda mencabut izin kamera. Ini adalah pelanggaran serius terhadap integritas terminal.",
          isAiViolation: true,
        );
        _initProctoringIfNeeded();
      }
    }
  }

  String _formatTime(int totalSeconds) {
    int m = totalSeconds ~/ 60;
    int s = totalSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: _cardBg,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Obx(() {
          if (controller.loading.value) return const SizedBox.shrink();
          final qId = controller.activeResult.value?.questionIds[controller.activePage.value];
          final qType = controller.questionMap[qId]?.questionType;
          return Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(Remix.radar_line, size: 18, color: _primarySoft),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DATA ${controller.activePage.value + 1} / ${(controller.activeResult.value?.questionIds ?? []).length}',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _isDark ? Colors.white : Colors.black87),
                  ),
                  Text(PublicQuestionModel.questionTypeText(qType) ?? '', style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
                ],
              ),
            ],
          );
        }),
        actions: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 24),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: _redSoft.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.timer_line, size: 16, color: _redSoft),
                  const SizedBox(width: 6),
                  Obx(
                    () => Text(
                      _formatTime(controller.duration.value),
                      style: TextStyle(color: _redSoft, fontWeight: FontWeight.w700, fontSize: 13, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: Obx(() {
            if (controller.loading.value) return const SizedBox.shrink();
            int remainingSeconds = controller.duration.value;
            double totalSeconds = controller.activeResult.value?.totalTimeSeconds.toDouble() ?? 1;
            double progressPercent = remainingSeconds / totalSeconds;

            return LinearPercentIndicator(
              padding: EdgeInsets.zero,
              linearGradient: const LinearGradient(colors: [Color(0xFF2CBF6C), Color(0xFF6EDD30)]),
              backgroundColor: Colors.transparent,
              percent: progressPercent.clamp(0.0, 1.0),
              lineHeight: 4,
            );
          }),
        ),
      ),
      body: Stack(
        children: [
          Obx(() {
            if (controller.loading.value) return const Center(child: LoadingAnimationWidget());
            final questions = controller.activeResult.value?.questionIds ?? [];
            if (questions.isEmpty) {
              return Center(
                child: Text(AppHelper.translate("no_questions_deployed"), style: TextStyle(color: Theme.of(context).disabledColor)),
              );
            }

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Padding(
                  padding: EdgeInsets.all(isDesktop ? 24 : 10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _borderColor),
                      boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10))],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: PageView(
                        controller: controller.pageController,
                        physics: const NeverScrollableScrollPhysics(),
                        children: questions.map((qId) {
                          final question = controller.questionMap[qId];
                          if (question == null) return const Center(child: LoadingAnimationWidget());
                          return _buildQuestionComponent(question);
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),

          // 🔹 OVERLAY KAMERA AI
          if (_isProctoringActive && _cameraController != null && _cameraController!.value.isInitialized)
            Obx(
              () {
                if (controller.isSubmitting.value) return const SizedBox.shrink();
                final isExpanded = _isCameraExpanded.value;
                final double containerWidth = isExpanded ? 120.0 : 40.0;
                final double containerHeight = isExpanded ? 180.0 : 60.0;

                return Positioned(
                  left: _camPos.value.dx,
                  top: _camPos.value.dy,
                  child: GestureDetector(
                    onPanUpdate: (details) {
                      _camPos.value = Offset(_camPos.value.dx + details.delta.dx, _camPos.value.dy + details.delta.dy);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                      width: containerWidth,
                      height: containerHeight,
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
                                child: Screenshot(
                                  controller: screenshotController,
                                  child: SizedBox(
                                    width: _cameraController!.value.previewSize?.height ?? 320,
                                    height: _cameraController!.value.previewSize?.width ?? 480,
                                    child: Obx(
                                      () => CustomPaint(
                                        foregroundPainter: BoundingBoxPainter(detections: _currentDetections.toList()),
                                        child: CameraPreview(_cameraController!),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => _isCameraExpanded.toggle(),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(color: Colors.black.withOpacity(0.5), shape: BoxShape.circle),
                                child: Icon(isExpanded ? Icons.close_fullscreen : Icons.open_in_full, color: Colors.white, size: isExpanded ? 18 : 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),

          // 🔹 FROSTED GLASS BLUR OVERLAY (Tanpa warna hitam pekat, tidak kontras dengan bottombar)
          Obx(() {
            if (controller.isSubmitting.value) {
              return Positioned.fill(
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                    child: Container(
                      color: _isDark ? Colors.black.withOpacity(0.25) : Colors.white.withOpacity(0.35),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
                          margin: const EdgeInsets.symmetric(horizontal: 24),
                          constraints: const BoxConstraints(maxWidth: 360),
                          decoration: BoxDecoration(
                            color: _cardBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _isDark ? Colors.white.withOpacity(0.12) : _primarySoft.withOpacity(0.2),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(_isDark ? 0.35 : 0.08),
                                blurRadius: 30,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 36,
                                height: 36,
                                child: CircularProgressIndicator(
                                  color: _primarySoft,
                                  strokeWidth: 3,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                AppHelper.translate("transmit_data_confirm"),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: _isDark ? Colors.white : Colors.black87,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                "Mengunci terminal & menyinkronkan hasil...",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).disabledColor,
                                ),
                                textAlign: TextAlign.center,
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
            return const SizedBox.shrink();
          }),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(isDesktop),
    );
  }

  Widget _buildQuestionComponent(PublicQuestionModel question) {
    switch (question.questionType) {
      case QuestionType.mcqSingleAnswer:
      case QuestionType.mcqMultipleAnswer:
        return McqQuestionCompetitionPlayer(key: ValueKey(question.id), question: question, controller: controller);
      case QuestionType.subjective:
        return SubjectiveQuestionCompetitionPlayer(key: ValueKey(question.id), question: question, controller: controller);
      case QuestionType.crossWord:
        return CrosswordQuestionCompetitionPlayer(key: ValueKey(question.id), question: question, controller: controller);
      default:
        return Center(child: Text(AppHelper.translate("interface_protocol_missing"), style: const TextStyle(fontSize: 12)));
    }
  }

  Widget questionsSideSheet(BuildContext sheetContext) {
    return Obx(
      () => Container(
        color: _cardBg,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
              child: Row(
                children: [
                  Text(
                    AppHelper.translate("data_fragments"),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _isDark ? Colors.white : Colors.black87),
                  ),
                  const Spacer(),
                  IconButton(onPressed: () => Navigator.pop(sheetContext), icon: const Icon(Remix.close_line, size: 20)),
                ],
              ),
            ),
            Divider(height: 1, color: _borderColor),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1),
                itemCount: (controller.activeResult.value?.questionIds ?? []).length,
                itemBuilder: (context, index) {
                  final qId = controller.activeResult.value!.questionIds[index];
                  final answer = controller.listAnswer.firstWhereOrNull((e) => e.questionId == qId);
                  final isCurrent = controller.activePage.value == index;

                  Color statusColor = Theme.of(context).disabledColor;
                  if (answer != null) {
                    if (answer.inReview) {
                      statusColor = _orangeSoft;
                    } else if (answer.mcqAnswer.isNotEmpty || answer.subjectiveAnswer.isNotEmpty || answer.answerFile.isNotEmpty || answer.crosswordAnswer.isNotEmpty) {
                      statusColor = const Color(0xFF10B981);
                    }
                  }

                  return InkWell(
                    onTap: () {
                      controller.changePage(index);
                      Navigator.pop(sheetContext);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isCurrent ? _primarySoft : statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: isCurrent ? _primarySoft : statusColor.withOpacity(0.4)),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(color: isCurrent ? Colors.white : statusColor, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // 🔹 BOTTOM BAR DENGAN TINGGI TERKUNCI & WARNA SOLID
  // =========================================================================
  Widget _buildBottomBar(bool isDesktop) {
    return Obx(() {
      if (controller.loading.value) return const SizedBox.shrink();

      final activeQId = controller.activeResult.value!.questionIds[controller.activePage.value];
      final answer = controller.listAnswer.firstWhereOrNull((e) => e.questionId == activeQId);
      final isFirstPage = controller.activePage.value == 0;
      final isLastPage = controller.activePage.value + 1 >= controller.activeResult.value!.questionIds.length;
      final isReviewing = answer?.inReview ?? false;
      final isSubmitting = controller.isSubmitting.value;

      return Container(
        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 40 : 24, vertical: 8),
        decoration: BoxDecoration(
          color: _cardBg,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), offset: const Offset(0, -5), blurRadius: 20)],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildToolButton(
                    icon: isReviewing ? EvaIcons.eye : EvaIcons.eyeOffOutline,
                    isActive: isReviewing,
                    activeColor: _orangeSoft,
                    onTap: isSubmitting ? () {} : controller.review,
                  ),
                  const SizedBox(width: 12),
                  _buildToolButton(
                    icon: EvaIcons.gridOutline,
                    isActive: false,
                    activeColor: _primarySoft,
                    onTap: isSubmitting ? () {} : () => SideSheet.right(context: context, width: 320, body: (ctx) => questionsSideSheet(ctx)),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isFirstPage)
                    SizedBox(
                      height: 42,
                      child: TextButton.icon(
                        onPressed: isSubmitting ? null : controller.previous,
                        style: TextButton.styleFrom(
                          foregroundColor: Theme.of(context).disabledColor,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        icon: const Icon(EvaIcons.arrowIosBack, size: 16),
                        label: Text(
                          AppHelper.translate("prev"),
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 0.5),
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),

                  if (!isLastPage)
                    SizedBox(
                      height: 42,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primarySoft,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: isSubmitting ? null : controller.next,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppHelper.translate("next"),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 0.5),
                            ),
                            const SizedBox(width: 6),
                            const Icon(EvaIcons.arrowIosForward, size: 16),
                          ],
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 42,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          disabledBackgroundColor: const Color(0xFF10B981).withOpacity(0.7),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: isSubmitting ? null : () => _showSubmitWarning(),
                        child: isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.2,
                                ),
                              )
                            : Text(
                                AppHelper.translate("transmit"),
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11, letterSpacing: 0.5),
                              ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildToolButton({required IconData icon, required bool isActive, required Color activeColor, required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 40,
          width: 40,
          decoration: BoxDecoration(
            color: isActive ? activeColor.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isActive ? activeColor.withOpacity(0.4) : Theme.of(context).dividerColor.withOpacity(0.2)),
          ),
          child: Icon(icon, color: isActive ? activeColor : Theme.of(context).disabledColor, size: 20),
        ),
      ),
    );
  }

  void _showSubmitWarning() {
    showDialog(
      context: context,
      builder: (ctx) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 320,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _primarySoft.withOpacity(0.5)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.radar_line, color: _primarySoft, size: 40),
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate("transmit_data_confirm"),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppHelper.translate("ensure_all_fragments_answered"),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _isDark ? Colors.white : const Color(0xFF0F172A),
                          side: BorderSide(color: _isDark ? Colors.white24 : Colors.black26),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () => ctx.pop(),
                        child: Text(
                          AppHelper.translate("review"),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _isDark ? Colors.white70 : const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primarySoft,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () {
                          ctx.pop();
                          _stopProctoring();
                          controller.submitExam(context: context);
                        },
                        child: Text(
                          AppHelper.translate("confirm_upper"),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
