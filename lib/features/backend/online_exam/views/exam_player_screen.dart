import 'dart:math' as math;
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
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
import 'package:universal_platform/universal_platform.dart';

import '../../../../shared_components/backend/widget/static_watermark_painter.dart';
import '../controllers/exam_player_controller.dart';
import '../helpers/proctoring_helper.dart';

// =======================================================================
// 1. CUSTOM PAINTER UNTUK BOUNDING BOX AI PROCTORING (ZERO WIDGET REBUILD)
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
// 2. FIXED-WIDTH TIMER PILL WITH 3D ANIMATED HOURGLASS ON CANVAS
//    (ZERO WIDTH JITTER & ZERO PARENT REBUILDS)
// =======================================================================
class _Animated3DHourglassTimer extends StatefulWidget {
  final ValueListenable<int> durationListenable;
  final int totalSeconds;
  final VoidCallback onTap;

  const _Animated3DHourglassTimer({
    required this.durationListenable,
    required this.totalSeconds,
    required this.onTap,
  });

  @override
  State<_Animated3DHourglassTimer> createState() => _Animated3DHourglassTimerState();
}

class _Animated3DHourglassTimerState extends State<_Animated3DHourglassTimer> with SingleTickerProviderStateMixin {
  late final AnimationController _hourglassCtrl;

  @override
  void initState() {
    super.initState();
    _hourglassCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void dispose() {
    _hourglassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color defaultPrimary = AppTheme.primaryGradient.colors.first;

    return ValueListenableBuilder<int>(
      valueListenable: widget.durationListenable,
      builder: (context, remaining, _) {
        final int safeRemaining = remaining.clamp(0, 864000);
        final double safeTotal = widget.totalSeconds > 0 ? widget.totalSeconds.toDouble() : 3600.0;
        final double progress = (safeRemaining / safeTotal).clamp(0.0, 1.0);

        final bool isCritical = safeRemaining < 60;
        final bool isUrgent = safeRemaining < 300;
        final bool hasHours = safeRemaining >= 3600;

        final Color timerColor = isCritical ? AppTheme.red : (isUrgent ? AppTheme.orange : defaultPrimary);

        final String formatted = AppHelper.formatCountDown(safeRemaining);

        // Fixed container width & fixed text slot width so the timer pill NEVER changes size each second
        final double fixedContainerWidth = hasHours ? 106.0 : 86.0;
        final double fixedTextWidth = hasHours ? 62.0 : 42.0;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: fixedContainerWidth,
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: timerColor.withOpacity(0.10),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: timerColor.withOpacity(0.22)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RepaintBoundary(
                    child: SizedBox(
                      width: 16,
                      height: 18,
                      child: CustomPaint(
                        painter: _Timer3DHourglassCanvasPainter(
                          animation: _hourglassCtrl,
                          progress: progress,
                          color: timerColor,
                          isUrgent: isUrgent,
                          isCritical: isCritical,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: fixedTextWidth,
                    child: Text(
                      formatted,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: timerColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        height: 1.1,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Timer3DHourglassCanvasPainter extends CustomPainter {
  final Animation<double> animation;
  final double progress;
  final Color color;
  final bool isUrgent;
  final bool isCritical;

  _Timer3DHourglassCanvasPainter({
    required this.animation,
    required this.progress,
    required this.color,
    required this.isUrgent,
    required this.isCritical,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final double rawT = animation.value;
    // 0.0..0.80 -> sand flows down with subtle 3D Y-rotation sway;
    // 0.80..1.00 -> smooth 180-degree 3D hourglass flip
    final bool isFlipping = rawT > 0.80;
    final double flowPhase = isFlipping ? 1.0 : (rawT / 0.80).clamp(0.0, 1.0);
    final double flipProgress = isFlipping ? Curves.easeInOutCubic.transform(((rawT - 0.80) / 0.20).clamp(0.0, 1.0)) : 0.0;

    final double flipAngle = flipProgress * math.pi;
    final double swayY = math.sin(rawT * 2 * math.pi) * 0.28;

    final Offset center = Offset(size.width / 2, size.height / 2);
    final double halfW = size.width * 0.42 * (1.0 - 0.12 * swayY.abs());
    final double halfH = size.height * 0.44;

    canvas.save();
    canvas.translate(center.dx, center.dy);

    // Apply 3D perspective vertical/rotational flip during flip phase
    final double cosFlip = math.cos(flipAngle);
    final double sinFlip = math.sin(flipAngle);
    canvas.rotate(flipAngle);

    // 3D elliptical cap thickness (expands slightly when tilted in 3D)
    final double capRx = halfW;
    final double capRy = (1.6 + 1.4 * sinFlip.abs()).clamp(1.5, 3.0);

    // 1. Draw Upper & Lower Sand Volumes inside the 3D Hourglass Bulbs
    // Blend visual cycle flow with overall exam progress
    final double topSandRatio = ((1.0 - flowPhase) * 0.85 + 0.15 * progress).clamp(0.08, 0.92);
    final double bottomSandRatio = (flowPhase * 0.88 + 0.12 * (1.0 - progress)).clamp(0.08, 0.92);

    final Paint sandPaint = Paint()
      ..color = color.withOpacity(0.85)
      ..style = PaintingStyle.fill;

    // Upper bulb sand cone (draining toward neck at (0,0))
    if (topSandRatio > 0.05) {
      final double sandTopY = -halfH * topSandRatio;
      final double sandTopW = halfW * topSandRatio * 0.88;
      final Path topSand = Path()
        ..moveTo(-sandTopW, sandTopY)
        ..lineTo(sandTopW, sandTopY)
        ..lineTo(0, -0.6)
        ..close();
      canvas.drawPath(topSand, sandPaint);

      // 3D top surface ellipse of the upper sand
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, sandTopY), width: sandTopW * 2, height: capRy * topSandRatio),
        Paint()..color = color,
      );
    }

    // Lower bulb sand mound (accumulating at the bottom cap)
    if (bottomSandRatio > 0.05) {
      final double sandHeight = halfH * bottomSandRatio * 0.85;
      final double sandTopY = halfH - sandHeight;
      final double sandTopW = halfW * (1.0 - bottomSandRatio * 0.55);
      final Path bottomSand = Path()
        ..moveTo(-halfW * 0.9, halfH)
        ..quadraticBezierTo(0, sandTopY - 1.5, halfW * 0.9, halfH)
        ..lineTo(sandTopW * 0.4, halfH)
        ..close();
      canvas.drawPath(bottomSand, sandPaint);

      // 3D base ellipse of the lower sand
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, halfH - 0.5), width: halfW * 1.75, height: capRy * 0.9),
        sandPaint,
      );
    }

    // Falling sand stream in the center neck (when not flipping)
    if (!isFlipping) {
      final Paint streamPaint = Paint()
        ..color = color.withOpacity(0.75)
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round;

      final double dashOffset = (rawT * 18) % 3.0;
      canvas.drawLine(Offset(0, -0.5), Offset(0, halfH - 1.2), streamPaint);
      canvas.drawCircle(Offset(0, (dashOffset / 3.0) * (halfH * 0.7)), 0.9, Paint()..color = Colors.white.withOpacity(0.7));
    }

    // 2. Draw 3D Glass Bulb Walls (Left & Right S-Curves with Specular Highlight)
    final Paint glassStroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Path leftWall = Path()
      ..moveTo(-capRx, -halfH)
      ..cubicTo(-capRx, -halfH * 0.35, -1.2, -halfH * 0.12, -1.0, 0)
      ..cubicTo(-1.2, halfH * 0.12, -capRx, halfH * 0.35, -capRx, halfH);

    final Path rightWall = Path()
      ..moveTo(capRx, -halfH)
      ..cubicTo(capRx, -halfH * 0.35, 1.2, -halfH * 0.12, 1.0, 0)
      ..cubicTo(1.2, halfH * 0.12, capRx, halfH * 0.35, capRx, halfH);

    canvas.drawPath(leftWall, glassStroke);
    canvas.drawPath(rightWall, glassStroke);

    // 3. Draw 3D Top & Bottom Elliptical Caps
    final Paint capFill = Paint()
      ..color = color.withOpacity(0.22 + 0.15 * cosFlip.abs())
      ..style = PaintingStyle.fill;

    final Rect topCapRect = Rect.fromCenter(center: Offset(0, -halfH), width: capRx * 2.1, height: capRy);
    final Rect bottomCapRect = Rect.fromCenter(center: Offset(0, halfH), width: capRx * 2.1, height: capRy);

    canvas.drawOval(topCapRect, capFill);
    canvas.drawOval(topCapRect, glassStroke);
    canvas.drawOval(bottomCapRect, capFill);
    canvas.drawOval(bottomCapRect, glassStroke);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Timer3DHourglassCanvasPainter oldDelegate) => oldDelegate.progress != progress || oldDelegate.color != color || oldDelegate.isUrgent != isUrgent || oldDelegate.isCritical != isCritical;
}

// =======================================================================
// 3. 3D ANIMATED CANVAS WARNING OVERLAY GRAPHIC (FOCUS / PAUSE / ALERT)
// =======================================================================
class _Animated3DWarningOverlayCanvas extends StatefulWidget {
  final Color color;
  final double size;
  final bool isPauseMode;

  const _Animated3DWarningOverlayCanvas({
    required this.color,
    this.size = 110,
    this.isPauseMode = false,
  });

  @override
  State<_Animated3DWarningOverlayCanvas> createState() => _Animated3DWarningOverlayCanvasState();
}

class _Animated3DWarningOverlayCanvasState extends State<_Animated3DWarningOverlayCanvas> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          painter: _Warning3DPerspectiveCanvasPainter(
            animation: _controller,
            color: widget.color,
            isPauseMode: widget.isPauseMode,
          ),
        ),
      ),
    );
  }
}

class _Warning3DPerspectiveCanvasPainter extends CustomPainter {
  final Animation<double> animation;
  final Color color;
  final bool isPauseMode;

  _Warning3DPerspectiveCanvasPainter({
    required this.animation,
    required this.color,
    required this.isPauseMode,
  }) : super(repaint: animation);

  static const List<List<double>> _octaVertices = [
    [0.0, -1.0, 0.0],
    [1.0, 0.0, 0.0],
    [0.0, 0.0, 1.0],
    [-1.0, 0.0, 0.0],
    [0.0, 0.0, -1.0],
    [0.0, 1.0, 0.0],
  ];

  static const List<List<int>> _octaEdges = [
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

  static const List<List<int>> _octaFaces = [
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
    final double radius = size.width * 0.32;

    // 1. Expanding 3D Radar Ripple Waves
    for (int w = 0; w < 2; w++) {
      final double wavePhase = ((animation.value * 1.5) + (w * 0.5)) % 1.0;
      final double waveR = radius * (0.8 + 0.7 * wavePhase);
      canvas.drawCircle(
        center,
        waveR,
        Paint()
          ..color = color.withOpacity((1.0 - wavePhase) * 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }

    // Soft radial glow behind the 3D crystal
    canvas.drawCircle(
      center,
      radius * 1.05,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withOpacity(0.20),
            color.withOpacity(0.0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.05)),
    );

    // 2. Two Intersecting 3D Tilted Orbital Scanner Rings
    for (int r = 0; r < 2; r++) {
      final Path orbit = Path();
      const int steps = 40;
      final double tiltAngle = (r == 0 ? 0.55 : -0.55);
      final double cosTilt = math.cos(tiltAngle);
      final double sinTilt = math.sin(tiltAngle);
      final double spin = t * (r == 0 ? 0.7 : -0.5);

      for (int i = 0; i <= steps; i++) {
        final double a = (i / steps) * 2 * math.pi + spin;
        final double x0 = math.cos(a) * 1.25;
        final double z0 = math.sin(a) * 1.25;
        final double y0 = math.sin(a * 2) * 0.12;

        final double rx = x0 * cosTilt - y0 * sinTilt;
        final double ry = x0 * sinTilt + y0 * cosTilt;
        final Offset pt = _project(rx, ry, z0, center, radius);

        if (i == 0) {
          orbit.moveTo(pt.dx, pt.dy);
        } else {
          orbit.lineTo(pt.dx, pt.dy);
        }
      }

      canvas.drawPath(
        orbit,
        Paint()
          ..color = color.withOpacity(0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      );
    }

    // 3. Transform & Project 3D Octahedron Core
    final double rotY = t;
    final double rotX = math.sin(t * 0.5) * 0.42;
    final double cosY = math.cos(rotY);
    final double sinY = math.sin(rotY);
    final double cosX = math.cos(rotX);
    final double sinX = math.sin(rotX);

    final List<List<double>> transformed = [];
    final List<Offset> projected = [];

    for (final v in _octaVertices) {
      final double x1 = v[0] * cosY - v[2] * sinY;
      final double z1 = v[0] * sinY + v[2] * cosY;
      final double y1 = v[1];

      final double y2 = y1 * cosX - z1 * sinX;
      final double z2 = y1 * sinX + z1 * cosX;

      transformed.add([x1, y2, z2]);
      projected.add(_project(x1, y2, z2, center, radius));
    }

    // Depth-sort 3D faces (Painter's Algorithm)
    final List<MapEntry<int, double>> faceDepths = [];
    for (int i = 0; i < _octaFaces.length; i++) {
      final f = _octaFaces[i];
      final double avgZ = (transformed[f[0]][2] + transformed[f[1]][2] + transformed[f[2]][2]) / 3.0;
      faceDepths.add(MapEntry(i, avgZ));
    }
    faceDepths.sort((a, b) => b.value.compareTo(a.value));

    for (final entry in faceDepths) {
      final f = _octaFaces[entry.key];
      final Path p = Path()
        ..moveTo(projected[f[0]].dx, projected[f[0]].dy)
        ..lineTo(projected[f[1]].dx, projected[f[1]].dy)
        ..lineTo(projected[f[2]].dx, projected[f[2]].dy)
        ..close();

      final double shade = ((1.0 - entry.value) * 0.5).clamp(0.06, 0.24);
      canvas.drawPath(
        p,
        Paint()
          ..color = color.withOpacity(shade)
          ..style = PaintingStyle.fill,
      );
    }

    // Draw 3D Wireframe Edges & Vertex Nodes
    final Paint wirePaint = Paint()
      ..color = color.withOpacity(0.88)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8;

    for (final e in _octaEdges) {
      canvas.drawLine(projected[e[0]], projected[e[1]], wirePaint);
    }

    for (final pt in projected) {
      canvas.drawCircle(pt, 2.2, Paint()..color = color);
    }

    // Center Symbol (Pause Bars or Focus Core)
    if (isPauseMode) {
      final Paint barPaint = Paint()
        ..color = Colors.white
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.0;
      canvas.drawLine(Offset(center.dx - 4, center.dy - 6), Offset(center.dx - 4, center.dy + 6), barPaint);
      canvas.drawLine(Offset(center.dx + 4, center.dy - 6), Offset(center.dx + 4, center.dy + 6), barPaint);
    } else {
      canvas.drawCircle(center, 4.0, Paint()..color = Colors.white.withOpacity(0.9));
    }
  }

  @override
  bool shouldRepaint(covariant _Warning3DPerspectiveCanvasPainter oldDelegate) => oldDelegate.color != color || oldDelegate.isPauseMode != isPauseMode;
}

// =======================================================================
// 4. ULTRA-THIN TIMER PROGRESS LINE PAINTER (ZERO WIDGET REBUILD)
// =======================================================================
class _TimerProgressLinePainter extends CustomPainter {
  final ValueListenable<int> durationListenable;
  final int totalSeconds;
  final bool isDark;

  _TimerProgressLinePainter({
    required this.durationListenable,
    required this.totalSeconds,
    required this.isDark,
  }) : super(repaint: durationListenable);

  @override
  void paint(Canvas canvas, Size size) {
    final int remaining = durationListenable.value.clamp(0, 864000);
    final double safeTotal = totalSeconds > 0 ? totalSeconds.toDouble() : 3600.0;
    final double progress = (remaining / safeTotal).clamp(0.0, 1.0);
    final bool isUrgent = remaining < 300;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade200,
    );

    final double barW = (size.width * progress).clamp(0.0, size.width);
    if (barW <= 0.5) return;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, barW, size.height),
      Paint()..color = isUrgent ? AppTheme.red : AppTheme.green,
    );
  }

  @override
  bool shouldRepaint(covariant _TimerProgressLinePainter oldDelegate) => oldDelegate.durationListenable != durationListenable || oldDelegate.totalSeconds != totalSeconds || oldDelegate.isDark != isDark;
}

// =======================================================================
// 5. SUBTLE 3D SPATIAL PRESS WRAPPER (CLEAN UI + 3D TOUCH FEEL)
// =======================================================================
class _Clean3DFeelButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const _Clean3DFeelButton({
    required this.child,
    this.onTap,
  });

  @override
  State<_Clean3DFeelButton> createState() => _Clean3DFeelButtonState();
}

class _Clean3DFeelButtonState extends State<_Clean3DFeelButton> {
  final ValueNotifier<bool> _pressedNotifier = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _pressedNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap != null ? (_) => _pressedNotifier.value = true : null,
      onTapUp: widget.onTap != null
          ? (_) {
              _pressedNotifier.value = false;
              widget.onTap!();
            }
          : null,
      onTapCancel: widget.onTap != null ? () => _pressedNotifier.value = false : null,
      behavior: HitTestBehavior.opaque,
      child: ValueListenableBuilder<bool>(
        valueListenable: _pressedNotifier,
        child: widget.child,
        builder: (context, isPressed, child) {
          return AnimatedScale(
            scale: isPressed ? 0.96 : 1.0,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOutCubic,
            child: child,
          );
        },
      ),
    );
  }
}

// =======================================================================
// 6. MODERN & COMPACT QUESTION OVERVIEW + STUDENT SIDE SHEET
// =======================================================================
enum _QuestionFilterType { all, answered, review, unanswered }

class _CompactQuestionOverviewSheet extends StatefulWidget {
  final ExamPlayerController controller;
  final ValueChanged<int> onSelectQuestion;

  const _CompactQuestionOverviewSheet({
    required this.controller,
    required this.onSelectQuestion,
  });

  @override
  State<_CompactQuestionOverviewSheet> createState() => _CompactQuestionOverviewSheetState();
}

class _CompactQuestionOverviewSheetState extends State<_CompactQuestionOverviewSheet> {
  final ValueNotifier<_QuestionFilterType> _activeFilterNotifier = ValueNotifier<_QuestionFilterType>(_QuestionFilterType.all);

  @override
  void dispose() {
    _activeFilterNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = AppTheme.primaryGradient.colors.first;
    final user = widget.controller.user.value;

    return ValueListenableBuilder<_QuestionFilterType>(
      valueListenable: _activeFilterNotifier,
      builder: (context, activeFilter, _) {
        return Obx(() {
          final _ = widget.controller.listAnswer.length;
          final questions = widget.controller.questionIds;
          final int total = questions.length;
          final int answeredCount = widget.controller.answeredQuestionCount;
          final int reviewCount = widget.controller.reviewQuestionCount;
          final int unansweredCount = math.max(0, total - answeredCount);
          final int currentPage = widget.controller.activePage.value;

          // Filter indices based on selected filter tab
          final List<int> filteredIndices = [];
          for (int i = 0; i < total; i++) {
            final ans = widget.controller.getAnswerForQuestion(questions[i]);
            final bool isAns = widget.controller.isQuestionAnswered(ans);
            final bool isRev = ans?.inReview ?? false;

            switch (activeFilter) {
              case _QuestionFilterType.all:
                filteredIndices.add(i);
                break;
              case _QuestionFilterType.answered:
                if (isAns) filteredIndices.add(i);
                break;
              case _QuestionFilterType.review:
                if (isRev) filteredIndices.add(i);
                break;
              case _QuestionFilterType.unanswered:
                if (!isAns) filteredIndices.add(i);
                break;
            }
          }

          final double answeredRatio = total > 0 ? (answeredCount / total).clamp(0.0, 1.0) : 0.0;

          return Container(
            height: double.infinity,
            color: Theme.of(context).cardColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Compact Header + Close Button
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 12, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(EvaIcons.gridOutline, size: 17, color: primaryColor),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate("question_overview"),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              '${widget.controller.answeredQuestionCount} / $total ${AppHelper.translate("answered_label")}',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.green.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${(answeredRatio * 100).toInt()}%',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.green,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          EvaIcons.close,
                          size: 20,
                          color: Theme.of(context).iconTheme.color?.withOpacity(0.55),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Compact Student Identity Strip
                if (user != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.035) : const Color(0xFFF6F8FC),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: primaryColor.withOpacity(0.12),
                              image: (user.image != null && user.image!.isNotEmpty) ? DecorationImage(image: NetworkImage(user.image!), fit: BoxFit.cover) : null,
                            ),
                            child: (user.image == null || user.image!.isEmpty)
                                ? Center(
                                    child: Text(
                                      (user.name ?? 'S').substring(0, 1).toUpperCase(),
                                      style: TextStyle(
                                        color: primaryColor,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              user.name ?? AppHelper.translate("student_label"),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              AppHelper.translate("id", args: [user.regId ?? '-']),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.65),
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // 3. Sleek Progress Bar + Compact Interactive Filter Tabs
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: answeredRatio,
                          minHeight: 4,
                          backgroundColor: isDark ? Colors.white.withOpacity(0.06) : Colors.grey.shade200,
                          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.green),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            _buildFilterChip(
                              label: AppHelper.translate("all"),
                              count: total,
                              isSelected: activeFilter == _QuestionFilterType.all,
                              accentColor: primaryColor,
                              isDark: isDark,
                              onTap: () => _activeFilterNotifier.value = _QuestionFilterType.all,
                            ),
                            const SizedBox(width: 6),
                            _buildFilterChip(
                              label: AppHelper.translate("done_label"),
                              count: answeredCount,
                              isSelected: activeFilter == _QuestionFilterType.answered,
                              accentColor: AppTheme.green,
                              isDark: isDark,
                              onTap: () => _activeFilterNotifier.value = _QuestionFilterType.answered,
                            ),
                            const SizedBox(width: 6),
                            _buildFilterChip(
                              label: AppHelper.translate("review_label"),
                              count: reviewCount,
                              isSelected: activeFilter == _QuestionFilterType.review,
                              accentColor: AppTheme.orange,
                              isDark: isDark,
                              onTap: () => _activeFilterNotifier.value = _QuestionFilterType.review,
                            ),
                            const SizedBox(width: 6),
                            _buildFilterChip(
                              label: AppHelper.translate("unanswered_label"),
                              count: unansweredCount,
                              isSelected: activeFilter == _QuestionFilterType.unanswered,
                              accentColor: Colors.grey,
                              isDark: isDark,
                              onTap: () => _activeFilterNotifier.value = _QuestionFilterType.unanswered,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.12)),

                // 4. Compact 6-Column Modern Question Grid
                Expanded(
                  child: filteredIndices.isEmpty
                      ? Center(
                          child: Text(
                            AppHelper.translate("no_data_found"),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Theme.of(context).hintColor,
                            ),
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                          physics: const BouncingScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 6,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 1.05,
                          ),
                          itemCount: filteredIndices.length,
                          itemBuilder: (context, idx) {
                            final int index = filteredIndices[idx];
                            final String questionId = questions[index];
                            final answer = widget.controller.getAnswerForQuestion(questionId);
                            final bool isCurrent = currentPage == index;
                            final bool isAnswered = widget.controller.isQuestionAnswered(answer);
                            final bool isReview = answer?.inReview ?? false;

                            final Color statusColor = isReview ? AppTheme.orange : (isAnswered ? AppTheme.green : Colors.grey.shade400);

                            final Color bgColor = isCurrent ? primaryColor : ((isAnswered || isReview) ? statusColor.withOpacity(isDark ? 0.14 : 0.10) : (isDark ? Colors.white.withOpacity(0.04) : const Color(0xFFF6F8FC)));

                            final Color borderColor = isCurrent ? primaryColor : ((isAnswered || isReview) ? statusColor.withOpacity(0.35) : (isDark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.06)));

                            final Color textColor = isCurrent ? Colors.white : ((isAnswered || isReview) ? statusColor : (isDark ? Colors.white70 : Colors.black87));

                            return _Clean3DFeelButton(
                              onTap: () => widget.onSelectQuestion(index),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: bgColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: borderColor, width: isCurrent ? 1.4 : 1.0),
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Text(
                                      '${index + 1}',
                                      style: TextStyle(
                                        color: textColor,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                    if (isReview || isAnswered)
                                      Positioned(
                                        top: 4,
                                        right: 4,
                                        child: Container(
                                          width: 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: isCurrent ? Colors.white : statusColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),

                // 5. Compact Bottom Legend Bar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withOpacity(0.02) : const Color(0xFFF9FAFC),
                    border: Border(
                      top: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.12)),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildCompactLegend(AppTheme.green, AppHelper.translate("done_label"), context),
                      _buildCompactLegend(AppTheme.orange, AppHelper.translate("review_label"), context),
                      _buildCompactLegend(Colors.grey.shade400, AppHelper.translate("unanswered_label"), context),
                    ],
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  Widget _buildFilterChip({
    required String label,
    required int count,
    required bool isSelected,
    required Color accentColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withOpacity(isDark ? 0.20 : 0.12) : (isDark ? Colors.white.withOpacity(0.04) : const Color(0xFFF4F6FA)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? accentColor.withOpacity(0.45) : (isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05)),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? accentColor : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected ? accentColor.withOpacity(0.20) : (isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05)),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? accentColor : (isDark ? Colors.white60 : Colors.black54),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactLegend(Color color, String label, BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).textTheme.bodySmall?.color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// =======================================================================
// EXAM PLAYER SCREEN (CLEAN MODERN MINIMALIST + 3D SWIPE & HOURGLASS TIMER)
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

class _ExamPlayerScreenState extends State<ExamPlayerScreen> with SingleTickerProviderStateMixin {
  late final ExamPlayerController controller;

  // --- STATE UNTUK INTERACTIVE 3D SWIPE & FEEL ---
  late final AnimationController _swapAnimController;
  final ValueNotifier<Offset> _dragOffset = ValueNotifier<Offset>(Offset.zero);

  String get _controllerTag => widget.examResultId ?? widget.examId;

  @override
  void initState() {
    super.initState();
    _swapAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );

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
      controller.initCameraPosition(media.size.width, media.padding.top + 8);
    });
  }

  @override
  void dispose() {
    _swapAnimController.dispose();
    _dragOffset.dispose();
    Get.delete<ExamPlayerController>(tag: _controllerTag);
    super.dispose();
  }

  Future<void> _animateCardSwapTo(int targetPage, {required bool isForward}) async {
    if (_swapAnimController.isAnimating) return;
    final int total = controller.questionIds.length;
    if (targetPage < 0 || targetPage >= total || targetPage == controller.activePage.value) {
      _animateResetDrag();
      return;
    }

    FocusScope.of(context).unfocus();
    final double screenW = MediaQuery.of(context).size.width;
    final Offset startOffset = _dragOffset.value;
    final Offset exitOffset = Offset(isForward ? -screenW * 0.85 : screenW * 0.85, -10.0);

    Animation<Offset> anim = Tween<Offset>(begin: startOffset, end: exitOffset).animate(
      CurvedAnimation(parent: _swapAnimController, curve: Curves.easeInCubic),
    );
    void listener() => _dragOffset.value = anim.value;
    anim.addListener(listener);
    await _swapAnimController.forward(from: 0.0);
    anim.removeListener(listener);

    controller.changePage(targetPage);

    // Subtle 3D entrance settle from opposite side
    _dragOffset.value = Offset(isForward ? 32.0 : -32.0, 5.0);
    Animation<Offset> enterAnim = Tween<Offset>(begin: _dragOffset.value, end: Offset.zero).animate(
      CurvedAnimation(parent: _swapAnimController, curve: Curves.easeOutCubic),
    );
    void enterListener() => _dragOffset.value = enterAnim.value;
    enterAnim.addListener(enterListener);
    _swapAnimController.duration = const Duration(milliseconds: 190);
    await _swapAnimController.forward(from: 0.0);
    enterAnim.removeListener(enterListener);
    _swapAnimController.duration = const Duration(milliseconds: 260);
    _dragOffset.value = Offset.zero;
  }

  Future<void> _animateResetDrag() async {
    if (_dragOffset.value == Offset.zero) return;
    final Offset startOffset = _dragOffset.value;
    Animation<Offset> anim = Tween<Offset>(begin: startOffset, end: Offset.zero).animate(
      CurvedAnimation(parent: _swapAnimController, curve: Curves.easeOutBack),
    );
    void listener() => _dragOffset.value = anim.value;
    anim.addListener(listener);
    await _swapAnimController.forward(from: 0.0);
    anim.removeListener(listener);
    _dragOffset.value = Offset.zero;
  }

  void _onCardHorizontalDragUpdate(DragUpdateDetails details) {
    if (_swapAnimController.isAnimating) return;
    final int page = controller.activePage.value;
    final int total = controller.questionIds.length;
    double dx = details.primaryDelta ?? 0.0;

    if ((page == 0 && _dragOffset.value.dx + dx > 0) || (page >= total - 1 && _dragOffset.value.dx + dx < 0)) {
      dx *= 0.25;
    }
    final double nextX = (_dragOffset.value.dx + dx).clamp(-360.0, 360.0);
    final double nextY = (nextX.abs() * 0.035).clamp(0.0, 14.0);
    _dragOffset.value = Offset(nextX, nextY);
  }

  void _onCardHorizontalDragEnd(DragEndDetails details) {
    if (_swapAnimController.isAnimating) return;
    final double vx = details.primaryVelocity ?? 0.0;
    final double dx = _dragOffset.value.dx;
    final int page = controller.activePage.value;
    final int total = controller.questionIds.length;

    const double distanceThreshold = 75.0;
    const double velocityThreshold = 420.0;

    if ((dx < -distanceThreshold || vx < -velocityThreshold) && page + 1 < total) {
      _animateCardSwapTo(page + 1, isForward: true);
    } else if ((dx > distanceThreshold || vx > velocityThreshold) && page > 0) {
      _animateCardSwapTo(page - 1, isForward: false);
    } else {
      _animateResetDrag();
    }
  }

  // =======================================================================
  // --- BUILD UTAMA ---
  // =======================================================================
  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Widget mainScaffold = Scaffold(
      backgroundColor: isDark ? const Color(0xFF111318) : const Color(0xFFF4F6FA),
      appBar: _buildAppBar(context, isDesktop: isDesktop, isDark: isDark),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    isDesktop ? 24 : 14,
                    12,
                    isDesktop ? 24 : 14,
                    12,
                  ),
                  child: RepaintBoundary(
                    child: _buildSwapCardDeck(isDark: isDark, isDesktop: isDesktop),
                  ),
                ),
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
                top: 12,
                left: isDesktop ? desktopContentPadding : 16,
                right: isDesktop ? desktopContentPadding : 16,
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
          _SplitScreenMetricsObserver(controller: controller),

          Obx(
            () => LoadingOverlay(
              isLoading: controller.loading.value || controller.isSubmitting.value,
              color: Theme.of(context).scaffoldBackgroundColor,
              progressIndicator: const LoadingAnimationWidget(),
              child: mainScaffold,
            ),
          ),

          // 1. Smooth Blur Focus Shield (with 3D Animated Canvas Warning)
          _buildFocusBlurShield(isDark),

          // 2. Kamera Proctoring
          _buildCameraOverlay(),

          // 3. Overlay Pause dari Pengawas (with 3D Animated Canvas)
          _buildPauseOverlay(isDark),
        ],
      ),
    );
  }

  // =======================================================================
  // --- KOMPONEN APP BAR MODERN MINIMALIST + FIXED-WIDTH 3D HOURGLASS TIMER ---
  // =======================================================================
  PreferredSizeWidget _buildAppBar(
    BuildContext context, {
    required bool isDesktop,
    required bool isDark,
  }) {
    final isMobile = !isDesktop;
    final primaryColor = AppTheme.primaryGradient.colors.first;

    return AppBar(
      backgroundColor: Theme.of(context).cardColor,
      elevation: 0,
      surfaceTintColor: Theme.of(context).cardColor,
      centerTitle: false,
      automaticallyImplyLeading: false,
      titleSpacing: isDesktop ? 24 : 16,
      title: Obx(() {
        final page = controller.activePage.value;
        final total = controller.questionIds.length;
        final question = controller.questionMap[controller.currentQuestion.value];
        final String typeLabel = QuestionModel.questionTypeText(question?.questionType) ?? '';
        final double? mark = question?.mark;

        return Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${(page + 1).toString().padLeft(2, '0')} / ${total.toString().padLeft(2, '0')}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: primaryColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      typeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (mark != null && mark > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${mark % 1 == 0 ? mark.toInt() : mark} ${AppHelper.translate("pts_short")}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      }),
      actions: [
        // Clear Connection & Cloud Sync Status Pill Badge (tap to retry sync)
        Obx(() {
          final isSyncing = controller.isSyncingAnswer.value;
          final hasPending = controller.hasPendingSync.value;
          final pendingCount = controller.pendingSyncCount.value;

          final Color badgeColor = isSyncing ? AppTheme.blue : (hasPending ? AppTheme.orange : AppTheme.green);
          final IconData badgeIcon = isSyncing ? EvaIcons.syncOutline : (hasPending ? EvaIcons.cloudUploadOutline : EvaIcons.checkmarkCircle2Outline);
          final String badgeLabel = isSyncing ? 'Menyimpan...' : (hasPending ? (pendingCount > 0 ? 'Menunggu Sinyal ($pendingCount)' : 'Menunggu Sinyal') : 'Tersimpan');
          final String tooltipMsg = isSyncing ? AppHelper.translate("syncing_answers") : (hasPending ? AppHelper.translate("saved_locally_pending_sync") : AppHelper.translate("all_answers_synced"));

          return Center(
            child: Tooltip(
              message: tooltipMsg,
              child: InkWell(
                onTap: hasPending && !isSyncing ? () => controller.saveAnswer() : null,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  height: 28,
                  margin: const EdgeInsets.only(right: 6),
                  padding: EdgeInsets.symmetric(horizontal: isMobile ? 7 : 10),
                  decoration: BoxDecoration(
                    color: badgeColor.withOpacity(isDark ? 0.16 : 0.11),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: badgeColor.withOpacity(0.35), width: 0.8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(badgeIcon, size: 14, color: badgeColor),
                      const SizedBox(width: 4),
                      Text(
                        badgeLabel,
                        style: TextStyle(
                          fontSize: isMobile ? 10.5 : 11.5,
                          fontWeight: FontWeight.w600,
                          color: badgeColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),

        // Fixed-Width 3D Animated Hourglass Canvas Timer (Zero width jitter!)
        Center(
          child: RepaintBoundary(
            child: Obx(() {
              return _Animated3DHourglassTimer(
                durationListenable: controller.durationNotifier,
                totalSeconds: controller.totalDurationSeconds,
                onTap: _showExamDetailsSheet,
              );
            }),
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: EdgeInsets.only(right: isDesktop ? 20 : 12),
          child: InkWell(
            onTap: _showExamDetailsSheet,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              height: 32,
              padding: isMobile ? const EdgeInsets.symmetric(horizontal: 8) : const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.06) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.08) : Colors.grey.shade200,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(EvaIcons.infoOutline, size: 16, color: Theme.of(context).iconTheme.color),
                  if (!isMobile) ...[
                    const SizedBox(width: 5),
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
        preferredSize: const Size.fromHeight(3),
        child: RepaintBoundary(
          child: Obx(() {
            return SizedBox(
              width: double.infinity,
              height: 3,
              child: CustomPaint(
                painter: _TimerProgressLinePainter(
                  durationListenable: controller.durationNotifier,
                  totalSeconds: controller.totalDurationSeconds,
                  isDark: isDark,
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  // =======================================================================
  // --- KOMPONEN AREA SOAL: CLEAN CARD + 3D PERSPECTIVE SWIPE DECK ---
  // =======================================================================
  Widget _buildSwapCardDeck({required bool isDark, required bool isDesktop}) {
    return Obx(() {
      if (controller.loading.value || controller.questionIds.isEmpty || controller.questionMap.isEmpty) {
        return const Center(child: LoadingAnimationWidget());
      }

      final questions = controller.questionIds;
      final int currentIndex = controller.activePage.value.clamp(0, questions.length - 1);
      final String activeQuestionId = questions[currentIndex];
      final QuestionModel? activeQuestion = controller.questionMap[activeQuestionId];

      if (activeQuestion == null) {
        return const Center(child: LoadingAnimationWidget());
      }

      final int remainingCardsAfter = (questions.length - 1 - currentIndex).clamp(0, 2);
      final bool isCrossword = activeQuestion.questionType == QuestionType.crossWord;

      return ValueListenableBuilder<Offset>(
        valueListenable: _dragOffset,
        builder: (context, dragOffset, child) {
          final double dragX = dragOffset.dx;
          final double dragY = dragOffset.dy;
          final double dragProgress = (dragX.abs() / 250.0).clamp(0.0, 1.0);

          final double rotateY = (-dragX * 0.00062).clamp(-0.22, 0.22);
          final double rotateZ = (dragX * 0.00032).clamp(-0.10, 0.10);
          final double rotateX = (dragY * 0.0012).clamp(-0.06, 0.06);

          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Background Card Layer 2 (deepest in 3D stack)
              if (remainingCardsAfter >= 2)
                Positioned.fill(
                  top: 14 - (4 * dragProgress),
                  bottom: 0,
                  child: Transform.scale(
                    scale: 0.94 + (0.02 * dragProgress),
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? Theme.of(context).cardColor.withOpacity(0.45) : Theme.of(context).cardColor.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                        ),
                      ),
                    ),
                  ),
                ),

              // Background Card Layer 1 (next card preview in 3D stack)
              if (remainingCardsAfter >= 1)
                Positioned.fill(
                  top: 7 - (4 * dragProgress),
                  bottom: 4,
                  child: Transform.scale(
                    scale: 0.97 + (0.03 * dragProgress),
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? Theme.of(context).cardColor.withOpacity(0.75) : Theme.of(context).cardColor.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.06),
                        ),
                      ),
                    ),
                  ),
                ),

              // Active Foreground Question Card (Interactive 3D Perspective Swap Card)
              Positioned.fill(
                bottom: remainingCardsAfter > 0 ? 8 : 0,
                child: GestureDetector(
                  onHorizontalDragUpdate: isCrossword ? null : _onCardHorizontalDragUpdate,
                  onHorizontalDragEnd: isCrossword ? null : _onCardHorizontalDragEnd,
                  behavior: HitTestBehavior.translucent,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..translate(dragX, dragY)
                      ..rotateY(rotateY)
                      ..rotateX(rotateX)
                      ..rotateZ(rotateZ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.07),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(isDark ? 0.25 : (0.04 + 0.03 * dragProgress)),
                            blurRadius: 24 + (8 * dragProgress),
                            offset: Offset(-dragX * 0.05, 8 + (5 * dragProgress)),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: KeyedSubtree(
          key: ValueKey<String>(activeQuestion.id),
          child: _buildQuestionItem(activeQuestion),
        ),
      );
    });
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
  // --- KOMPONEN OVERLAY (3D ANIMATED CANVAS FOCUS SHIELD, KAMERA, PAUSE) ---
  // =======================================================================
  Widget _buildFocusBlurShield(bool isDark) {
    final Widget warningContent = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Animated3DWarningOverlayCanvas(
          color: AppTheme.red,
          size: 112,
          isPauseMode: false,
        ),
        const SizedBox(height: 18),
        Text(
          AppHelper.translate("screen_focus_interrupted"),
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
    );

    return ValueListenableBuilder<bool>(
      valueListenable: controller.isUserFocusedNotifier,
      child: warningContent,
      builder: (context, isFocused, cachedWarning) {
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: isFocused ? 0.0 : 1.0),
          duration: Duration(milliseconds: isFocused ? 200 : 110),
          curve: isFocused ? Curves.easeInCubic : Curves.easeOutCubic,
          child: cachedWarning,
          builder: (context, animValue, staticChild) {
            if (animValue <= 0.001) return const SizedBox.shrink();

            final double blurSigma = 13.0 * animValue;
            final double bgOpacity = (isDark ? 0.30 : 0.40) * animValue;

            return Positioned.fill(
              child: RepaintBoundary(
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
                          child: staticChild,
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

      return Positioned.fill(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: controller.isCameraExpandedNotifier,
                  child: cachedCameraCore,
                  builder: (context, isExpanded, cameraChild) {
                    final double camW = isExpanded ? 120.0 : 44.0;
                    final double camH = isExpanded ? 180.0 : 64.0;
                    final double maxLeft = math.max(8.0, constraints.maxWidth - camW - 8.0);
                    final double maxTop = math.max(8.0, constraints.maxHeight - camH - 8.0);

                    final Widget cameraBox = GestureDetector(
                      onPanUpdate: (details) {
                        final Offset current = controller.camPosNotifier.value;
                        final double nextLeft = (current.dx.clamp(8.0, maxLeft) + details.delta.dx).clamp(8.0, maxLeft);
                        final double nextTop = (current.dy.clamp(8.0, maxTop) + details.delta.dy).clamp(8.0, maxTop);
                        controller.camPosNotifier.value = Offset(nextLeft, nextTop);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        width: camW,
                        height: camH,
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(isExpanded ? 14 : 8),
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
                                borderRadius: BorderRadius.circular(isExpanded ? 14 : 8),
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
                                behavior: HitTestBehavior.opaque,
                                onTap: controller.toggleCameraExpanded,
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
                                    size: isExpanded ? 18 : 12,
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
                      child: cameraBox,
                      builder: (context, pos, draggableCameraWidget) {
                        return Positioned(
                          left: pos.dx.clamp(8.0, maxLeft),
                          top: pos.dy.clamp(8.0, maxTop),
                          child: draggableCameraWidget!,
                        );
                      },
                    );
                  },
                ),
              ],
            );
          },
        ),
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
                child: const Icon(EvaIcons.messageCircleOutline, color: Colors.blue, size: 22),
              ),
              const SizedBox(width: 14),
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
                    _Animated3DWarningOverlayCanvas(
                      color: AppTheme.orange,
                      size: 100,
                      isPauseMode: true,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      AppHelper.translate("exam_paused"),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      proctorMessage.isNotEmpty ? proctorMessage : AppHelper.translate("exam_paused_by_proctor_desc"),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: isDark ? Colors.grey.shade300 : Colors.grey.shade600,
                        height: 1.5,
                        fontSize: 13,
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
  // --- KOMPONEN BOTTOM BAR MODERN MINIMALIST ---
  // =======================================================================
  Widget _buildBottomBar({required bool isDesktop, required bool isDark}) {
    return Obx(() {
      if (controller.questionIds.isEmpty || controller.exam.value == null) {
        return const SizedBox(height: 64, child: LoadingAnimationWidget());
      }

      final actionGradient = AppTheme.primaryGradient;
      final primaryColor = actionGradient.colors.first;

      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          border: Border(
            top: BorderSide(
              color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06),
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? desktopContentPadding : 16,
              vertical: 10,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Left tools: Review Flag + Overview Grid with answered badge
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Obx(() {
                        final page = controller.activePage.value;
                        final questions = controller.questionIds;
                        final _ = controller.listAnswer.length;
                        final activeQuestionId = (page >= 0 && page < questions.length) ? questions[page] : '';
                        final answer = controller.getAnswerForQuestion(activeQuestionId);
                        final isReviewing = answer?.inReview ?? false;

                        return _buildToolButton(
                          icon: isReviewing ? EvaIcons.flag : EvaIcons.flagOutline,
                          label: isDesktop ? AppHelper.translate("mark_for_review") : null,
                          isActive: isReviewing,
                          activeColor: AppTheme.orange,
                          onTap: controller.review,
                          tooltip: AppHelper.translate("mark_for_review"),
                        );
                      }),
                      const SizedBox(width: 8),
                      Obx(() {
                        final int answered = controller.answeredCountRx.value;
                        final int total = controller.questionIds.length;

                        return _buildToolButton(
                          icon: EvaIcons.gridOutline,
                          label: '$answered/$total',
                          isActive: false,
                          activeColor: primaryColor,
                          onTap: () => SideSheet.right(
                            context: context,
                            width: 340,
                            body: (sheetContext) => _buildQuestionsSideSheet(sheetContext),
                          ),
                          tooltip: AppHelper.translate("question_overview"),
                        );
                      }),
                    ],
                  ),
                  const SizedBox(width: 8),

                  // Right controls: Previous + Next / Finish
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
                            isDesktop
                                ? OutlinedButton.icon(
                                    onPressed: () => _animateCardSwapTo(page - 1, isForward: false),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: isDark ? Colors.grey.shade200 : Colors.grey.shade800,
                                      side: BorderSide(
                                        color: isDark ? Colors.white.withOpacity(0.12) : Colors.grey.shade300,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 11,
                                      ),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    icon: const Icon(EvaIcons.arrowIosBack, size: 16),
                                    label: Text(
                                      AppHelper.translate("previous_label"),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                    ),
                                  )
                                : _buildToolButton(
                                    icon: EvaIcons.arrowIosBack,
                                    isActive: false,
                                    activeColor: primaryColor,
                                    onTap: () => _animateCardSwapTo(page - 1, isForward: false),
                                    tooltip: AppHelper.translate("previous_label"),
                                  ),
                          if (!isFirstPage) const SizedBox(width: 8),
                          if (!isLast)
                            _Clean3DFeelButton(
                              onTap: () => _animateCardSwapTo(page + 1, isForward: true),
                              child: Container(
                                height: 42,
                                width: isDesktop ? null : 42,
                                padding: isDesktop ? const EdgeInsets.symmetric(horizontal: 18) : EdgeInsets.zero,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  gradient: actionGradient,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: isDesktop
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            AppHelper.translate("next_label"),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          const Icon(EvaIcons.arrowIosForward, color: Colors.white, size: 16),
                                        ],
                                      )
                                    : const Icon(EvaIcons.arrowIosForward, color: Colors.white, size: 18),
                              ),
                            )
                          else
                            Obx(() {
                              final canSubmit = controller.isSubmitUnlockedRx.value;
                              final isSubmitting = controller.isSubmitting.value;
                              return _Clean3DFeelButton(
                                onTap: (canSubmit && !isSubmitting) ? _showSubmitDialog : null,
                                child: Container(
                                  height: 42,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isDesktop ? 18 : 14,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: canSubmit ? AppTheme.green : Colors.grey.shade400,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (canSubmit) ...[
                                        Text(
                                          AppHelper.translate("submit"),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(
                                          EvaIcons.checkmarkCircle2,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                      ] else
                                        ValueListenableBuilder<int>(
                                          valueListenable: controller.durationNotifier,
                                          builder: (_, __, ___) {
                                            return Text(
                                              AppHelper.formatCountDown(
                                                controller.secondsUntilSubmitAllowed,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                                fontFeatures: [FontFeature.tabularFigures()],
                                              ),
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                        ],
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildToolButton({
    required IconData icon,
    String? label,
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
            height: 42,
            padding: EdgeInsets.symmetric(horizontal: label != null ? 12 : 11),
            decoration: BoxDecoration(
              color: isActive ? activeColor.withOpacity(0.12) : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isActive ? activeColor.withOpacity(0.4) : (isDark ? Colors.white.withOpacity(0.08) : Colors.grey.shade200),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: isActive ? activeColor : (isDark ? Colors.grey.shade300 : Colors.grey.shade700),
                  size: 18,
                ),
                if (label != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isActive ? activeColor : (isDark ? Colors.grey.shade300 : Colors.grey.shade700),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =======================================================================
  // --- SIDE SHEET (COMPACT GRID), BOTTOM SHEET INFO, & DIALOG SUBMIT ---
  // =======================================================================
  Widget _buildQuestionsSideSheet(BuildContext sheetContext) {
    return _CompactQuestionOverviewSheet(
      controller: controller,
      onSelectQuestion: (int index) {
        final int prev = controller.activePage.value;
        Navigator.of(sheetContext).pop();
        if (index != prev) {
          _animateCardSwapTo(index, isForward: index > prev);
        }
      },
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
        final bool isDark = Theme.of(context).brightness == Brightness.dark;
        return DraggableScrollableSheet(
          initialChildSize: 0.52,
          minChildSize: 0.38,
          maxChildSize: 0.88,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _buildStudentInfo(context, isDark: isDark),
                  const SizedBox(height: 18),
                  Text(
                    exam.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Compact 3-Column Exam Stats Grid
                  Row(
                    children: [
                      Expanded(
                        child: _compactDetailTile(
                          context,
                          label: AppHelper.translate("duration_label"),
                          value: "${exam.durationMinutes} ${AppHelper.translate("minutes_short")}",
                          icon: EvaIcons.clockOutline,
                          color: AppTheme.orange,
                          isDark: isDark,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _compactDetailTile(
                          context,
                          label: AppHelper.translate("passing_boundary"),
                          value: "${exam.passingGrade}",
                          icon: EvaIcons.awardOutline,
                          color: AppTheme.green,
                          isDark: isDark,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _compactDetailTile(
                          context,
                          label: AppHelper.translate("questions_label"),
                          value: "${controller.displayQuestionCount}",
                          icon: EvaIcons.questionMarkCircleOutline,
                          color: AppTheme.blue,
                          isDark: isDark,
                        ),
                      ),
                    ],
                  ),
                  if (exam.description?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 20),
                    Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.15)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Icon(
                          EvaIcons.bookOpenOutline,
                          size: 18,
                          color: Theme.of(context).textTheme.titleMedium?.color,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate("instructions_label"),
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      exam.description!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        height: 1.5,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStudentInfo(BuildContext context, {required bool isDark}) {
    final user = controller.user.value;
    if (user == null) return const SizedBox.shrink();
    final primaryColor = AppTheme.primaryGradient.colors.first;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.035) : const Color(0xFFF6F8FC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primaryColor.withOpacity(0.12),
              border: Border.all(color: primaryColor.withOpacity(0.22)),
              image: (user.image != null && user.image!.isNotEmpty) ? DecorationImage(image: NetworkImage(user.image!), fit: BoxFit.cover) : null,
            ),
            child: (user.image == null || user.image!.isEmpty)
                ? Center(
                    child: Text(
                      (user.name ?? 'S').substring(0, 1).toUpperCase(),
                      style: TextStyle(
                        color: primaryColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name ?? AppHelper.translate("student_label"),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  AppHelper.translate("id", args: [user.regId ?? '-']),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.65),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _compactDetailTile(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.035) : const Color(0xFFF6F8FC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          const SizedBox(height: 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.grey,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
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
// DIALOG KONFIRMASI SUBMIT UJIAN TERISOLASI (AMAN DARI DISPOSED CONTROLLER)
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
      final String expected = (widget.controller.exam.value?.endToken ?? '').trim();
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool requiresToken = widget.controller.requiresEndToken;
    final int answered = widget.controller.answeredQuestionCount;
    final int total = widget.controller.questionIds.length;
    final int unanswered = math.max(0, total - answered);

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
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.04) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text(
                        '$answered / $total',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppTheme.green,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppHelper.translate("answered_label"),
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                  Container(width: 1, height: 24, color: Colors.grey.withOpacity(0.3)),
                  Column(
                    children: [
                      Text(
                        '$unanswered',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: unanswered > 0 ? AppTheme.orange : Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppHelper.translate("unanswered_label"),
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                ],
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
                            fillColor: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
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

/// Mengisolasi langganan `MediaQuery` untuk deteksi Split-Screen/Floating Window
/// agar animasi keyboard (Essay / End Token) hanya me-rebuild widget kosong ini,
/// bukan seluruh Scaffold ujian.
class _SplitScreenMetricsObserver extends StatefulWidget {
  final ExamPlayerController controller;

  const _SplitScreenMetricsObserver({required this.controller});

  @override
  State<_SplitScreenMetricsObserver> createState() => _SplitScreenMetricsObserverState();
}

class _SplitScreenMetricsObserverState extends State<_SplitScreenMetricsObserver> {
  @override
  Widget build(BuildContext context) {
    if (UniversalPlatform.isAndroid || UniversalPlatform.isIOS) {
      final mediaQuery = MediaQuery.of(context);
      final Size screenSize = mediaQuery.size;
      final bool isKeyboardOpen = mediaQuery.viewInsets.bottom > 80;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.controller.reportScreenSize(screenSize, isKeyboardOpen: isKeyboardOpen);
      });
    }
    return const SizedBox.shrink();
  }
}
