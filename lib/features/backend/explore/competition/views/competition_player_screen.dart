import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/models/public_question/public_question_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../components/crossword_question_competition_player.dart';
import '../components/mcq_question_competition_player.dart';
import '../components/subjective_question_competition_player.dart';
import '../controllers/competition_player_controller.dart';
import '../helpers/competition_proctoring_helper.dart';

// =======================================================================
// ⚡ BOUNDING BOX PAINTER (ZERO WIDGET REBUILD)
// =======================================================================
class BoundingBoxPainter extends CustomPainter {
  final ValueListenable<List<CompetitionDetectionResult>> detectionsListenable;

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
// ⚡ COMPETITION PLAYER SCREEN (MURNI FOKUS PADA UI)
// =======================================================================
class CompetitionPlayerScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionPlayerScreen({
    super.key,
    required this.competitionId,
    required this.stageId,
  });

  @override
  State<CompetitionPlayerScreen> createState() => _CompetitionPlayerScreenState();
}

class _CompetitionPlayerScreenState extends State<CompetitionPlayerScreen> {
  late final CompetitionPlayerController controller;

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
    controller = Get.put(
      CompetitionPlayerController(
        competitionId: widget.competitionId,
        stageId: widget.stageId,
      ),
      tag: widget.stageId,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final media = MediaQuery.of(context);
      controller.initCameraPosition(media.size.width, media.padding.top);
    });
  }

  @override
  void dispose() {
    Get.delete<CompetitionPlayerController>(tag: widget.stageId);
    super.dispose();
  }

  // =======================================================================
  // --- BUILD UTAMA ---
  // =======================================================================
  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    final Widget mainScaffold = Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildAppBar(),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: Stack(
          children: [
            RepaintBoundary(
              child: _buildQuestionArea(isDesktop: isDesktop),
            ),
            Obx(() {
              final isPaused = controller.isExamPaused.value;
              final msg = controller.proctorMessage.value;
              if (isPaused || msg.isEmpty) return const SizedBox.shrink();

              return Positioned(
                top: 16,
                left: isDesktop ? 40 : 16,
                right: isDesktop ? 40 : 16,
                child: _buildFloatingMessage(msg, _isDark),
              );
            }),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(isDesktop),
    );

    return WillPopScope(
      onWillPop: () async => false,
      child: Material(
        type: MaterialType.transparency,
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
            _buildFocusBlurShield(),
            _buildCameraOverlay(),
            _buildPauseOverlay(),
            _buildSubmittingOverlay(),
          ],
        ),
      ),
    );
  }

  // =======================================================================
  // --- KOMPONEN APP BAR ---
  // =======================================================================
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _cardBg,
      elevation: 0,
      automaticallyImplyLeading: false,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _primarySoft.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Remix.radar_line, size: 18, color: _primarySoft),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Obx(() {
              if (controller.loading.value) return const SizedBox.shrink();
              final questions = controller.questionIds;
              final page = controller.activePage.value;
              final qId = (page >= 0 && page < questions.length) ? questions[page] : '';
              final qType = controller.questionMap[qId]?.questionType;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${AppHelper.translate("question")} ${page + 1} / ${questions.length}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  Text(
                    PublicQuestionModel.questionTypeText(qType) ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor),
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
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _redSoft.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.timer_line, size: 16, color: _redSoft),
                  const SizedBox(width: 6),
                  ValueListenableBuilder<int>(
                    valueListenable: controller.durationNotifier,
                    builder: (context, remainingSeconds, _) => Text(
                      controller.formatTime(remainingSeconds),
                      style: TextStyle(
                        color: _redSoft,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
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
            if (controller.loading.value) return const SizedBox.shrink();
            return ValueListenableBuilder<int>(
              valueListenable: controller.durationNotifier,
              builder: (context, remainingSeconds, _) {
                final double totalSeconds = controller.totalTimeSeconds.toDouble();
                final double progressPercent = remainingSeconds / (totalSeconds > 0 ? totalSeconds : 1);

                return LinearPercentIndicator(
                  padding: EdgeInsets.zero,
                  linearGradient: const LinearGradient(
                    colors: [Color(0xFF2CBF6C), Color(0xFF6EDD30)],
                  ),
                  backgroundColor: Colors.transparent,
                  percent: progressPercent.clamp(0.0, 1.0),
                  lineHeight: 4,
                  animation: false,
                );
              },
            );
          }),
        ),
      ),
    );
  }

  // =======================================================================
  // --- KOMPONEN AREA SOAL ---
  // =======================================================================
  Widget _buildQuestionArea({required bool isDesktop}) {
    return Obx(() {
      if (controller.loading.value || controller.questionIds.isEmpty || controller.questionMap.isEmpty) {
        if (!controller.loading.value && controller.questionIds.isEmpty) {
          return Center(
            child: Text(
              AppHelper.translate("no_questions_deployed"),
              style: TextStyle(color: Theme.of(context).disabledColor),
            ),
          );
        }
        return const Center(child: LoadingAnimationWidget());
      }

      final questions = controller.questionIds;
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
                boxShadow: [
                  if (!_isDark)
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: PageView.builder(
                  controller: controller.pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  allowImplicitScrolling: false,
                  itemCount: questions.length,
                  itemBuilder: (context, index) {
                    final qId = questions[index];
                    final question = controller.questionMap[qId];
                    if (question == null) return const Center(child: LoadingAnimationWidget());
                    return RepaintBoundary(
                      child: _buildQuestionComponent(question),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildQuestionComponent(PublicQuestionModel question) {
    switch (question.questionType) {
      case QuestionType.mcqSingleAnswer:
      case QuestionType.mcqMultipleAnswer:
        return McqQuestionCompetitionPlayer(
          key: ValueKey(question.id),
          question: question,
          controller: controller,
        );
      case QuestionType.subjective:
        return SubjectiveQuestionCompetitionPlayer(
          key: ValueKey(question.id),
          question: question,
          controller: controller,
        );
      case QuestionType.crossWord:
        return CrosswordQuestionCompetitionPlayer(
          key: ValueKey(question.id),
          question: question,
          controller: controller,
        );
      default:
        return Center(
          child: Text(
            AppHelper.translate("interface_protocol_missing"),
            style: const TextStyle(fontSize: 12),
          ),
        );
    }
  }

  // =======================================================================
  // --- KOMPONEN OVERLAY (SMOOTH BLUR FOCUS, KAMERA AI, PESAN, PAUSE & SUBMIT) ---
  // =======================================================================
  Widget _buildFocusBlurShield() {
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
            final double bgOpacity = (_isDark ? 0.25 : 0.35) * animValue;

            return Positioned.fill(
              child: AbsorbPointer(
                absorbing: !isFocused,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                    child: Container(
                      color: (_isDark ? Colors.black : Colors.white).withOpacity(bgOpacity),
                      alignment: Alignment.center,
                      child: Opacity(
                        opacity: animValue.clamp(0.0, 1.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              EvaIcons.eyeOffOutline,
                              size: 48,
                              color: _isDark ? Colors.white60 : Colors.black54,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              AppHelper.translate("terminal_focus_interrupted"),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: _isDark ? Colors.white : Colors.black87,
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
                                      color: _isDark ? Colors.white70 : Colors.black54,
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
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.5),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isExpanded ? Icons.close_fullscreen : Icons.open_in_full,
                            color: Colors.white,
                            size: isExpanded ? 18 : 12,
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
                          message: AppHelper.translate("hide_message"),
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
                        decoration: TextDecoration.none,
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

  Widget _buildPauseOverlay() {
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
                      proctorMessage.isNotEmpty ? proctorMessage : AppHelper.translate("proctor_paused_terminal_desc"),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _isDark ? Colors.grey.shade300 : Colors.grey.shade600,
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

  Widget _buildSubmittingOverlay() {
    return Obx(() {
      if (!controller.isSubmitting.value) return const SizedBox.shrink();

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
                          decoration: TextDecoration.none,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppHelper.translate("locking_terminal_syncing_results"),
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).disabledColor,
                          decoration: TextDecoration.none,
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
    });
  }

  // =======================================================================
  // --- KOMPONEN SIDE SHEET & BOTTOM BAR ---
  // =======================================================================
  Widget _buildQuestionsSideSheet(BuildContext sheetContext) {
    return Obx(
      () => Container(
        color: _cardBg,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      AppHelper.translate("data_fragments"),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Remix.close_line, size: 20),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: _borderColor),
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
                  final qId = controller.questionIds[index];
                  final answer = controller.getAnswerForQuestion(qId);
                  final isCurrent = controller.activePage.value == index;
                  final statusColor = controller.getQuestionStatusColor(
                    answer,
                    defaultColor: Theme.of(context).disabledColor,
                    reviewColor: _orangeSoft,
                  );

                  return InkWell(
                    onTap: () {
                      controller.changePage(index);
                      Navigator.of(sheetContext).pop();
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isCurrent ? _primarySoft : statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isCurrent ? _primarySoft : statusColor.withOpacity(0.4),
                        ),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          color: isCurrent ? Colors.white : statusColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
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

  Widget _buildBottomBar(bool isDesktop) {
    return Obx(() {
      if (controller.loading.value || controller.questionIds.isEmpty) {
        return const SizedBox.shrink();
      }

      return Container(
        padding: EdgeInsets.only(
          left: isDesktop ? 40 : 16,
          right: isDesktop ? 40 : 16,
          top: 12,
          bottom: 12 + MediaQuery.of(context).padding.bottom,
        ),
        decoration: BoxDecoration(
          color: _cardBg,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              offset: const Offset(0, -5),
              blurRadius: 20,
            ),
          ],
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
                  Obx(() {
                    final page = controller.activePage.value;
                    final questions = controller.questionIds;
                    final activeQId = (page >= 0 && page < questions.length) ? questions[page] : '';
                    final answer = controller.getAnswerForQuestion(activeQId);
                    final isReviewing = answer?.inReview ?? false;
                    final isSubmitting = controller.isSubmitting.value;

                    return _buildToolButton(
                      icon: isReviewing ? EvaIcons.eye : EvaIcons.eyeOffOutline,
                      isActive: isReviewing,
                      activeColor: _orangeSoft,
                      onTap: isSubmitting ? () {} : controller.review,
                    );
                  }),
                  const SizedBox(width: 10),
                  Obx(() {
                    final isSubmitting = controller.isSubmitting.value;
                    return _buildToolButton(
                      icon: EvaIcons.gridOutline,
                      isActive: false,
                      activeColor: _primarySoft,
                      onTap: isSubmitting
                          ? () {}
                          : () => SideSheet.right(
                              context: context,
                              width: 320,
                              body: (ctx) => _buildQuestionsSideSheet(ctx),
                            ),
                    );
                  }),
                ],
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Obx(() {
                  final page = controller.activePage.value;
                  final totalQuestions = controller.questionIds.length;
                  final isFirstPage = page == 0;
                  final isLastPage = page + 1 >= totalQuestions;
                  final isSubmitting = controller.isSubmitting.value;

                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (!isFirstPage)
                        isDesktop
                            ? SizedBox(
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
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              )
                            : _buildToolButton(
                                icon: EvaIcons.arrowIosBack,
                                isActive: false,
                                activeColor: _primarySoft,
                                onTap: isSubmitting ? () {} : controller.previous,
                              ),
                      if (!isFirstPage) const SizedBox(width: 8),
                      if (!isLastPage)
                        SizedBox(
                          height: 42,
                          width: isDesktop ? null : 42,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primarySoft,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: isDesktop ? const EdgeInsets.symmetric(horizontal: 24) : EdgeInsets.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: isSubmitting ? null : controller.next,
                            child: isDesktop
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        AppHelper.translate("next"),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 11,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(EvaIcons.arrowIosForward, size: 16),
                                    ],
                                  )
                                : const Icon(EvaIcons.arrowIosForward, size: 18),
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
                              padding: EdgeInsets.symmetric(horizontal: isDesktop ? 22 : 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: isSubmitting ? null : _showSubmitWarningDialog,
                            child: isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.2,
                                    ),
                                  )
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        AppHelper.translate("submit"),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(EvaIcons.checkmarkCircle2, size: 16),
                                    ],
                                  ),
                          ),
                        ),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildToolButton({
    required IconData icon,
    required bool isActive,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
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
            border: Border.all(
              color: isActive ? activeColor.withOpacity(0.4) : Theme.of(context).dividerColor.withOpacity(0.2),
            ),
          ),
          child: Icon(
            icon,
            color: isActive ? activeColor : Theme.of(context).disabledColor,
            size: 20,
          ),
        ),
      ),
    );
  }

  Future<void> _showSubmitWarningDialog() async {
    if (!mounted || controller.submitAlertDialogOpen.value || controller.isSubmitting.value) return;
    FocusScope.of(context).unfocus();
    controller.submitAlertDialogOpen.value = true;

    try {
      final String? action = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => _SubmitConfirmationDialog(
          controller: controller,
          cardBg: _cardBg,
          primarySoft: _primarySoft,
          isDark: _isDark,
        ),
      );

      controller.submitAlertDialogOpen.value = false;
      if (!mounted) return;

      if (action == 'SCAN_QR') {
        controller.openScannerForEndToken(onInvalidToken: _showSubmitWarningDialog);
      } else if (action == 'SUBMIT') {
        await controller.submitExam();
      }
    } finally {
      controller.submitAlertDialogOpen.value = false;
    }
  }
}

// =======================================================================
// ⚡ DIALOG KONFIRMASI SUBMIT TERISOLASI (AMAN DARI DISPOSED CONTROLLER)
// =======================================================================
class _SubmitConfirmationDialog extends StatefulWidget {
  final CompetitionPlayerController controller;
  final Color cardBg;
  final Color primarySoft;
  final bool isDark;

  const _SubmitConfirmationDialog({
    required this.controller,
    required this.cardBg,
    required this.primarySoft,
    required this.isDark,
  });

  @override
  State<_SubmitConfirmationDialog> createState() => _SubmitConfirmationDialogState();
}

class _SubmitConfirmationDialogState extends State<_SubmitConfirmationDialog> {
  late final TextEditingController _tokenController;
  final ValueNotifier<String?> _errorTextNotifier = ValueNotifier<String?>(null);

  @override
  void initState() {
    super.initState();
    _tokenController = TextEditingController();
  }

  @override
  void dispose() {
    _errorTextNotifier.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _handleConfirm() {
    final bool requiresToken = widget.controller.requiresEndToken;
    if (requiresToken) {
      final String input = _tokenController.text.trim();
      final String expected = (widget.controller.stage.value?.endToken ?? '').trim();
      if (input != expected) {
        _errorTextNotifier.value = AppHelper.translate("invalid_end_token");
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
    final bool requiresToken = widget.controller.requiresEndToken;

    return AlertDialog(
      backgroundColor: widget.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(EvaIcons.checkmarkCircle2, color: Color(0xFF10B981)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              AppHelper.translate("transmit_data_confirm"),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: widget.isDark ? Colors.white : const Color(0xFF0F172A),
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
              AppHelper.translate("ensure_all_fragments_answered"),
              style: TextStyle(
                color: widget.isDark ? Colors.grey.shade300 : Colors.grey.shade700,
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
                    child: ValueListenableBuilder<String?>(
                      valueListenable: _errorTextNotifier,
                      builder: (context, errorText, _) {
                        return TextField(
                          controller: _tokenController,
                          onChanged: (_) {
                            if (_errorTextNotifier.value != null) {
                              _errorTextNotifier.value = null;
                            }
                          },
                          onSubmitted: (_) => _handleConfirm(),
                          decoration: InputDecoration(
                            hintText: AppHelper.translate("enter_end_token"),
                            errorText: errorText,
                            filled: true,
                            fillColor: widget.isDark ? Colors.grey.shade800 : Colors.grey.shade100,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  InkWell(
                    onTap: _handleOpenScanner,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: widget.primarySoft,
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
            AppHelper.translate("review"),
            style: TextStyle(
              color: widget.isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: _handleConfirm,
          child: Text(AppHelper.translate("confirm")),
        ),
      ],
    );
  }
}
