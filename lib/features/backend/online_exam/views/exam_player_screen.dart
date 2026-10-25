import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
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
      final Color boxColor = isViolationItem ? const Color(0xFFE56A63) : const Color(0xFF4A90E2);

      final double left = (detection.rect.left * size.width).clamp(0.0, size.width);
      final double top = (detection.rect.top * size.height).clamp(0.0, size.height);
      final double right = ((detection.rect.left + detection.rect.width) * size.width).clamp(0.0, size.width);
      final double bottom = ((detection.rect.top + detection.rect.height) * size.height).clamp(0.0, size.height);

      final rect = Rect.fromLTRB(left, top, right, bottom);

      _boxPaint.color = boxColor;
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)), _boxPaint);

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

      _textPainter.paint(canvas, Offset(labelLeft + 8, labelTop + 4));
    }
  }

  @override
  bool shouldRepaint(covariant BoundingBoxPainter oldDelegate) => oldDelegate.detectionsListenable != detectionsListenable;
}

// =======================================================================
// ⚡ EXAM PLAYER SCREEN (MURNI FOKUS PADA UI)
// =======================================================================
class ExamPlayerScreen extends StatefulWidget {
  final String examId;
  final String? examResultId;
  final String classroomId;
  final String examEventId;
  final String? initialFaceProofUrl;
  final Function(ExamResultModel)? onExamSubmitted;

  const ExamPlayerScreen({
    super.key,
    required this.examId,
    required this.examResultId,
    required this.classroomId,
    required this.examEventId,
    this.initialFaceProofUrl,
    this.onExamSubmitted,
  });

  @override
  State<ExamPlayerScreen> createState() => _ExamPlayerScreenState();
}

class _ExamPlayerScreenState extends State<ExamPlayerScreen> {
  late final ExamPlayerController controller;

  String get _controllerTag => widget.examResultId ?? widget.examId;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      ExamPlayerController(
        examId: widget.examId,
        examResultId: widget.examResultId,
        classroomId: widget.classroomId,
        examEventId: widget.examEventId,
        initialFaceProofUrl: widget.initialFaceProofUrl,
        context: context,
        onExamSubmitted: widget.onExamSubmitted,
      ),
      tag: _controllerTag,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final media = MediaQuery.of(context);
      controller.initCameraPosition(media.size.width, media.padding.top);
    });
  }

  @override
  void dispose() {
    Get.delete<ExamPlayerController>(tag: _controllerTag);
    super.dispose();
  }

  // =======================================================================
  // --- BUILD UTAMA ---
  // =======================================================================
  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Widget mainScaffold = Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: _buildAppBar(context, isDesktop: isDesktop, isDark: isDark),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? desktopContentPadding : kSpacing,
                vertical: kSpacing,
              ),
              child: RepaintBoundary(
                child: _buildQuestionArea(),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: StaticWatermarkPainter(
                      text: controller.watermarkText,
                      isDark: isDark,
                    ),
                  ),
                ),
              ),
            ),
            Obx(() {
              final isPaused = controller.isExamPaused.value;
              final msg = controller.proctorMessage.value;
              if (isPaused || msg.isEmpty) return const SizedBox.shrink();

              return Positioned(
                top: kSpacing,
                left: isDesktop ? desktopContentPadding : kSpacing,
                right: isDesktop ? desktopContentPadding : kSpacing,
                child: _buildFloatingMessage(msg, isDark),
              );
            }),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(isDesktop: isDesktop, isDark: isDark),
    );

    return WillPopScope(
      onWillPop: () async => false,
      child: Stack(
        children: [
          Obx(
            () => LoadingOverlay(
              isLoading: controller.loading.value || controller.isSubmitting.value,
              color: Theme.of(context).scaffoldBackgroundColor,
              progressIndicator: const LoadingAnimationWidget(),
              child: mainScaffold,
            ),
          ),

          // 1. Smooth Blur Focus Shield
          _buildFocusBlurShield(isDark),

          // 2. Kamera Proctoring
          _buildCameraOverlay(),

          // 3. Overlay Pause dari Pengawas
          _buildPauseOverlay(isDark),
        ],
      ),
    );
  }

  // =======================================================================
  // --- KOMPONEN APP BAR ---
  // =======================================================================
  PreferredSizeWidget _buildAppBar(
    BuildContext context, {
    required bool isDesktop,
    required bool isDark,
  }) {
    final isMobile = !isDesktop;

    return AppBar(
      backgroundColor: Theme.of(context).cardColor,
      elevation: 0,
      surfaceTintColor: Theme.of(context).cardColor,
      centerTitle: false,
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.deepBlue.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(EvaIcons.questionMark, size: 18, color: AppTheme.deepBlue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Obx(() {
              final page = controller.activePage.value;
              final total = controller.questionIds.length;
              final question = controller.questionMap[controller.currentQuestion.value];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Q ${page + 1} / $total',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).textTheme.titleLarge?.color,
                    ),
                  ),
                  Text(
                    QuestionModel.questionTypeText(question?.questionType) ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
      actions: [
        Center(
          child: RepaintBoundary(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(EvaIcons.clockOutline, size: 16, color: AppTheme.red),
                  const SizedBox(width: 4),
                  Obx(
                    () => Text(
                      AppHelper.formatCountDown(controller.duration.value),
                      style: const TextStyle(
                        color: AppTheme.red,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: InkWell(
            onTap: _showExamDetailsSheet,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: isMobile ? const EdgeInsets.all(8) : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(isMobile ? 50 : 20),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade300,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(EvaIcons.infoOutline, size: 18, color: Theme.of(context).iconTheme.color),
                  if (!isMobile) ...[
                    const SizedBox(width: 4),
                    Text(
                      AppHelper.translate("info_label"),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(4),
        child: RepaintBoundary(
          child: Obx(() {
            final int remainingSeconds = controller.duration.value;
            double totalSeconds = (controller.exam.value?.durationMinutes ?? 0) * 60.0;
            if (totalSeconds == 0) totalSeconds = 1;
            final double progressPercent = (remainingSeconds / totalSeconds).clamp(0.0, 1.0);
            final bool isUrgent = remainingSeconds < 300;

            return LinearPercentIndicator(
              padding: EdgeInsets.zero,
              linearGradient: isUrgent ? LinearGradient(colors: [AppTheme.red, AppTheme.orange]) : const LinearGradient(colors: [Color(0xFF2CBF6C), Color(0xFF6EDD30)]),
              backgroundColor: Colors.transparent,
              percent: progressPercent,
              lineHeight: 4,
              animation: false,
            );
          }),
        ),
      ),
    );
  }

  // =======================================================================
  // --- KOMPONEN AREA SOAL ---
  // =======================================================================
  Widget _buildQuestionArea() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Obx(() {
          if (controller.loading.value || controller.questionIds.isEmpty || controller.questionMap.isEmpty) {
            return const Center(child: LoadingAnimationWidget());
          }

          final questions = controller.questionIds;
          return PageView.builder(
            key: const PageStorageKey('exam_page_view'),
            controller: controller.pageController,
            physics: const NeverScrollableScrollPhysics(),
            allowImplicitScrolling: false,
            itemCount: questions.length,
            itemBuilder: (context, index) {
              final questionId = questions[index];
              final question = controller.questionMap[questionId];
              if (question == null) return const Center(child: LoadingAnimationWidget());
              return RepaintBoundary(
                child: _buildQuestionItem(question),
              );
            },
          );
        }),
      ),
    );
  }

  Widget _buildQuestionItem(QuestionModel question) {
    if (question.questionType == QuestionType.mcqMultipleAnswer || question.questionType == QuestionType.mcqSingleAnswer) {
      return McqQuestionExamPlayer(
        key: ValueKey(question.id),
        controller: controller,
        question: question,
      );
    } else if (question.questionType == QuestionType.crossWord) {
      return CrosswordQuestionExamPlayer(
        key: ValueKey(question.id),
        controller: controller,
        question: question,
      );
    } else if (question.questionType == QuestionType.subjective) {
      return SubjectiveQuestionExamPlayer(
        key: ValueKey(question.id),
        controller: controller,
        question: question,
      );
    }
    return const SizedBox.shrink();
  }

  // =======================================================================
  // --- KOMPONEN OVERLAY (SMOOTH BLUR FOCUS, KAMERA AI, PESAN, & PAUSE) ---
  // =======================================================================
  Widget _buildFocusBlurShield(bool isDark) {
    return ValueListenableBuilder<bool>(
      valueListenable: controller.isUserFocusedNotifier,
      builder: (context, isFocused, _) {
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: isFocused ? 0.0 : 1.0),
          duration: Duration(milliseconds: isFocused ? 280 : 380),
          curve: isFocused ? Curves.easeInCubic : Curves.easeOutCubic,
          builder: (context, animValue, _) {
            if (animValue <= 0.001) return const SizedBox.shrink();

            final double blurSigma = 12.0 * animValue;
            final double bgOpacity = (isDark ? 0.25 : 0.35) * animValue;

            return Positioned.fill(
              child: AbsorbPointer(
                absorbing: !isFocused,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                    child: Container(
                      color: (isDark ? Colors.black : Colors.white).withOpacity(bgOpacity),
                      alignment: Alignment.center,
                      child: Opacity(
                        opacity: animValue.clamp(0.0, 1.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              EvaIcons.eyeOffOutline,
                              size: 48,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              "Fokus Layar Terputus",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : Colors.black87,
                                decoration: TextDecoration.none,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ValueListenableBuilder<String>(
                              valueListenable: controller.focusWarningReasonNotifier,
                              builder: (context, reason, _) {
                                if (reason.isEmpty) return const SizedBox.shrink();
                                return Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 40),
                                  child: Text(
                                    reason,
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.5,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? Colors.white70 : Colors.black54,
                                      decoration: TextDecoration.none,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCameraOverlay() {
    return Obx(() {
      final camCtrl = controller.cameraController;
      if (!controller.isProctoringActive.value || controller.isSubmitting.value || controller.isExamPaused.value || controller.loading.value || camCtrl == null || !camCtrl.value.isInitialized) {
        return const SizedBox.shrink();
      }

      final double previewW = camCtrl.value.previewSize?.height ?? 320;
      final double previewH = camCtrl.value.previewSize?.width ?? 480;

      final Widget cachedCameraCore = Screenshot(
        controller: controller.screenshotController,
        child: SizedBox(
          width: previewW,
          height: previewH,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: CameraPreview(camCtrl)),
              RepaintBoundary(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: BoundingBoxPainter(
                      detectionsListenable: controller.detectionsNotifier,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      return ValueListenableBuilder<Offset>(
        valueListenable: controller.camPosNotifier,
        child: GestureDetector(
          onPanUpdate: (details) {
            controller.camPosNotifier.value += details.delta;
          },
          child: ValueListenableBuilder<bool>(
            valueListenable: controller.isCameraExpandedNotifier,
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
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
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
                        onTap: () => controller.isCameraExpandedNotifier.value = !isExpanded,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.5),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isExpanded ? Icons.close_fullscreen : Icons.open_in_full,
                            color: Colors.white,
                            size: isExpanded ? 20 : 12,
                          ),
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
    });
  }

  Widget _buildFloatingMessage(String message, bool isDark) {
    return Obx(() {
      if (controller.isMessageMinimized.value) {
        return Align(
          alignment: Alignment.topRight,
          child: Material(
            color: Colors.blue.shade600,
            borderRadius: BorderRadius.circular(30),
            elevation: 6,
            shadowColor: Colors.blue.withOpacity(0.4),
            child: InkWell(
              borderRadius: BorderRadius.circular(30),
              onTap: () => controller.isMessageMinimized.value = false,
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
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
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
                        Expanded(
                          child: Text(
                            AppHelper.translate("message_from_supervisor"),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Tooltip(
                          message: "Sembunyikan pesan",
                          child: InkWell(
                            onTap: () => controller.isMessageMinimized.value = true,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(EvaIcons.minus, color: Colors.blue, size: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      message,
                      style: TextStyle(
                        color: isDark ? Colors.blue.shade100 : Colors.blue.shade900,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildPauseOverlay(bool isDark) {
    return Obx(() {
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
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 20,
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
                        color: Colors.orange.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        EvaIcons.pauseCircleOutline,
                        size: 64,
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      AppHelper.translate("exam_paused"),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      proctorMessage.isNotEmpty ? proctorMessage : "Pengawas menghentikan sementara ujian Anda. Waktu ujian telah dibekukan.\nSilakan tunggu instruksi selanjutnya.",
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: isDark ? Colors.grey.shade300 : Colors.grey.shade600,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  // =======================================================================
  // --- KOMPONEN BOTTOM BAR ---
  // =======================================================================
  Widget _buildBottomBar({required bool isDesktop, required bool isDark}) {
    return Obx(() {
      if (controller.questionIds.isEmpty || controller.exam.value == null) {
        return const SizedBox(height: 60, child: LoadingAnimationWidget());
      }

      final actionGradient = AppTheme.primaryGradient;

      return Container(
        padding: EdgeInsets.only(
          left: isDesktop ? desktopContentPadding : 16,
          right: isDesktop ? desktopContentPadding : 16,
          top: 12,
          bottom: 12 + MediaQuery.of(context).padding.bottom,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              offset: const Offset(0, -5),
              blurRadius: 20,
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Obx(() {
                  final page = controller.activePage.value;
                  final questions = controller.questionIds;
                  final activeQuestionId = (page >= 0 && page < questions.length) ? questions[page] : '';
                  final answer = controller.getAnswerForQuestion(activeQuestionId);
                  final isReviewing = answer?.inReview ?? false;

                  return _buildToolButton(
                    icon: isReviewing ? EvaIcons.eye : EvaIcons.eyeOffOutline,
                    isActive: isReviewing,
                    activeColor: AppTheme.orange,
                    onTap: controller.review,
                    tooltip: "Mark for Review",
                  );
                }),
                const SizedBox(width: 10),
                _buildToolButton(
                  icon: EvaIcons.gridOutline,
                  isActive: false,
                  activeColor: AppTheme.deepBlue,
                  onTap: () => SideSheet.right(
                    context: context,
                    width: 320,
                    body: (sheetContext) => _buildQuestionsSideSheet(sheetContext),
                  ),
                  tooltip: "Overview",
                ),
              ],
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Obx(() {
                final page = controller.activePage.value;
                final totalQuestions = controller.questionIds.length;
                final isFirstPage = page == 0;
                final isLast = page + 1 >= totalQuestions;

                return Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!isFirstPage)
                      Flexible(
                        child: TextButton.icon(
                          onPressed: controller.previous,
                          style: TextButton.styleFrom(
                            foregroundColor: isDark ? Colors.grey.shade300 : Colors.grey.shade600,
                            padding: EdgeInsets.symmetric(
                              horizontal: isDesktop ? 12 : 8,
                              vertical: 12,
                            ),
                          ),
                          icon: const Icon(EvaIcons.arrowIosBack, size: 18),
                          label: Text(
                            AppHelper.translate("previous_label"),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    if (!isFirstPage) const SizedBox(width: 8),
                    if (!isLast)
                      Flexible(
                        child: InkWell(
                          onTap: controller.next,
                          borderRadius: BorderRadius.circular(30),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              gradient: actionGradient,
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.blue.withOpacity(0.3),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    AppHelper.translate("next_label"),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(EvaIcons.arrowIosForward, color: Colors.white, size: 18),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: Obx(() {
                          final canSubmit = controller.canSubmit;
                          final isSubmitting = controller.isSubmitting.value;
                          return InkWell(
                            onTap: (canSubmit && !isSubmitting) ? _showSubmitDialog : null,
                            borderRadius: BorderRadius.circular(30),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: canSubmit ? null : Colors.grey.shade400,
                                gradient: canSubmit ? actionGradient : null,
                                borderRadius: BorderRadius.circular(30),
                                boxShadow: canSubmit
                                    ? [
                                        BoxShadow(
                                          color: AppTheme.blue.withOpacity(0.3),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ]
                                    : [],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      canSubmit
                                          ? 'Finish'
                                          : AppHelper.formatCountDown(
                                              controller.secondsUntilSubmitAllowed,
                                            ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  if (canSubmit) ...[
                                    const SizedBox(width: 8),
                                    const Icon(EvaIcons.checkmarkCircle2, color: Colors.white, size: 18),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                  ],
                );
              }),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildToolButton({
    required IconData icon,
    required bool isActive,
    required Color activeColor,
    required VoidCallback onTap,
    String? tooltip,
  }) {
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
              border: Border.all(
                color: isActive ? activeColor.withOpacity(0.3) : (isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade200),
              ),
            ),
            child: Icon(
              icon,
              color: isActive ? activeColor : (isDark ? Colors.grey.shade300 : Colors.grey.shade500),
              size: 22,
            ),
          ),
        ),
      ),
    );
  }

  // =======================================================================
  // --- SIDE SHEET, BOTTOM SHEET INFO, & DIALOG SUBMIT ---
  // =======================================================================
  Widget _buildQuestionsSideSheet(BuildContext sheetContext) {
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
                  Expanded(
                    child: Text(
                      AppHelper.translate("question_overview"),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: Icon(
                      EvaIcons.close,
                      color: Theme.of(sheetContext).iconTheme.color?.withOpacity(0.5),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Theme.of(sheetContext).dividerColor),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1,
                ),
                itemCount: controller.questionIds.length,
                itemBuilder: (context, index) {
                  final questionId = controller.questionIds[index];
                  final answer = controller.getAnswerForQuestion(questionId);
                  final isCurrent = controller.activePage.value == index;
                  final statusColor = controller.getQuestionStatusColor(answer);
                  final isDark = Theme.of(sheetContext).brightness == Brightness.dark;

                  return InkWell(
                    onTap: () {
                      controller.changePage(index);
                      Navigator.of(sheetContext).pop();
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isCurrent ? Theme.of(context).primaryColor : (answer == null ? (isDark ? Colors.grey.shade800 : Colors.grey.shade100) : statusColor.withOpacity(0.1)),
                        borderRadius: BorderRadius.circular(16),
                        border: isCurrent
                            ? null
                            : Border.all(
                                color: answer == null ? (isDark ? Colors.grey.shade700 : Colors.grey.shade300) : statusColor.withOpacity(0.3),
                                width: 1,
                              ),
                        boxShadow: isCurrent
                            ? [
                                BoxShadow(
                                  color: Theme.of(context).primaryColor.withOpacity(0.4),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : [],
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          color: isCurrent ? Colors.white : (answer == null ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600) : statusColor),
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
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
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).textTheme.bodySmall?.color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  void _showExamDetailsSheet() {
    final exam = controller.exam.value;
    if (exam == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildStudentInfo(context),
                  const SizedBox(height: 24),
                  Text(
                    exam.title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (exam.description?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 8),
                    Text(
                      exam.description!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                    ),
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
                        _detailItem(
                          context,
                          "Duration",
                          "${exam.durationMinutes} mins",
                          EvaIcons.clockOutline,
                          AppTheme.orange,
                        ),
                        _detailItem(
                          context,
                          "Pass Grade",
                          "${exam.passingGrade}",
                          EvaIcons.awardOutline,
                          AppTheme.green,
                        ),
                        _detailItem(
                          context,
                          "Questions",
                          "${controller.displayQuestionCount}",
                          EvaIcons.questionMarkCircleOutline,
                          AppTheme.blue,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Divider(color: Theme.of(context).dividerColor),
                  const SizedBox(height: 16),
                  if (exam.description?.isNotEmpty ?? false) ...[
                    Row(
                      children: [
                        Icon(
                          EvaIcons.bookOpenOutline,
                          size: 20,
                          color: Theme.of(context).textTheme.titleMedium?.color,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate("instructions_label"),
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      exam.description!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        height: 1.5,
                        fontSize: 13,
                      ),
                    ),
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
    final user = controller.user.value;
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
                    style: const TextStyle(
                      color: AppTheme.deepBlue,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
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
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'ID: ${user.regId ?? '-'}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.8),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detailItem(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey, fontSize: 11),
        ),
      ],
    );
  }

  Future<void> _showSubmitDialog() async {
    if (!mounted || controller.submitAlertDialogOpen.value || controller.isSubmitting.value) return;
    FocusScope.of(context).unfocus();
    controller.submitAlertDialogOpen.value = true;

    try {
      final String? action = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => _ExamSubmitConfirmationDialog(
          controller: controller,
        ),
      );

      controller.submitAlertDialogOpen.value = false;
      if (!mounted) return;

      if (action == 'SCAN_QR') {
        controller.openScannerForEndToken(onInvalidToken: _showSubmitDialog);
      } else if (action == 'SUBMIT') {
        await controller.submitExam();
      }
    } finally {
      controller.submitAlertDialogOpen.value = false;
    }
  }
}

// =======================================================================
// ⚡ DIALOG KONFIRMASI SUBMIT UJIAN TERISOLASI (AMAN DARI DISPOSED CONTROLLER)
// =======================================================================
class _ExamSubmitConfirmationDialog extends StatefulWidget {
  final ExamPlayerController controller;

  const _ExamSubmitConfirmationDialog({
    required this.controller,
  });

  @override
  State<_ExamSubmitConfirmationDialog> createState() => _ExamSubmitConfirmationDialogState();
}

class _ExamSubmitConfirmationDialogState extends State<_ExamSubmitConfirmationDialog> {
  late final TextEditingController _tokenController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _tokenController = TextEditingController();
  }

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  void _handleConfirm() {
    final bool requiresToken = widget.controller.requiresEndToken;
    if (requiresToken) {
      final String input = _tokenController.text.trim();
      final String expected = (widget.controller.exam.value?.endToken ?? '').trim();
      if (input != expected) {
        setState(() {
          _errorText = 'Invalid End Token';
        });
        return;
      }
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop('SUBMIT');
  }

  void _handleOpenScanner() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop('SCAN_QR');
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool requiresToken = widget.controller.requiresEndToken;

    return AlertDialog(
      backgroundColor: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.green.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(EvaIcons.checkmarkCircle2, color: AppTheme.green),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              AppHelper.translate('finish_exam').toTitleCase(),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).textTheme.titleLarge?.color,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('are_you_sure_want_finish_this_exam').toTitleCase(),
              style: TextStyle(
                color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                height: 1.5,
              ),
            ),
            if (requiresToken) ...[
              const SizedBox(height: 20),
              Text(
                AppHelper.translate("end_token_required"),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tokenController,
                      onChanged: (_) {
                        if (_errorText != null) {
                          setState(() => _errorText = null);
                        }
                      },
                      onSubmitted: (_) => _handleConfirm(),
                      decoration: InputDecoration(
                        hintText: AppHelper.translate("enter_end_token"),
                        errorText: _errorText,
                        filled: true,
                        fillColor: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  InkWell(
                    onTap: _handleOpenScanner,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.qr_code_scanner, color: Colors.white, size: 24),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.all(20),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.of(context).pop();
          },
          child: Text(
            AppHelper.translate('cancel').toSentenceCase(),
            style: TextStyle(
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.green,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: _handleConfirm,
          child: Text(AppHelper.translate('yes_submit').toSentenceCase()),
        ),
      ],
    );
  }
}
