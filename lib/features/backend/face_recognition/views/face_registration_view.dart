import 'dart:math';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/face_registration_controller.dart';

class FaceRegistrationView extends StatefulWidget {
  final bool isAdmin; // 🔹 Parameter penanda Admin
  const FaceRegistrationView({super.key, this.isAdmin = false});

  @override
  State<FaceRegistrationView> createState() => _FaceRegistrationViewState();
}

class _FaceRegistrationViewState extends State<FaceRegistrationView> {
  late FaceRegistrationController ctrl;

  @override
  void initState() {
    super.initState();
    ctrl = Get.put(FaceRegistrationController());

    ever(ctrl.currentStep, (RegStep step) {
      if (step == RegStep.success) {
        if (mounted) {
          Navigator.of(context).pop(ctrl.finalResult);
        }
      } else if (step == RegStep.failed) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(ctrl.errorMessage ?? "Terjadi kesalahan"),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              margin: const EdgeInsets.all(20),
            ),
          );
          Navigator.of(context).pop({'success': false});
        }
      }
    });
  }

  @override
  void dispose() {
    Get.delete<FaceRegistrationController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Obx(() {
        if (!ctrl.isReady.value) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const LoadingAnimationWidget(),
                const SizedBox(height: 16),
                Text(
                  ctrl.statusMessage.value,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                if (ctrl.hasError.value) ...[
                  const SizedBox(height: 24),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE56A63)),
                    onPressed: () => Navigator.pop(context, {'success': false}),
                    child: Text(AppHelper.translate("back_id"), style: TextStyle(color: Colors.white)),
                  ),
                ],
              ],
            ),
          );
        }

        final size = MediaQuery.of(context).size;

        // Proporsi Oval
        final double ovalWidth = size.width * 0.75;
        final double ovalHeight = ovalWidth * 1.35;

        return Stack(
          fit: StackFit.expand,
          children: [
            // 1. Kamera Belakang (Atau Depan)
            _buildCameraPreview(ctrl),

            // 2. Overlay Hitam Transparan dengan Lubang OVAL WAJAH
            Positioned.fill(
              child: CustomPaint(
                painter: OvalHoleOverlayPainter(
                  ovalWidth: ovalWidth,
                  ovalHeight: ovalHeight,
                  overlayColor: Colors.black.withOpacity(0.75),
                ),
              ),
            ),

            // 3. Oval Progress Ring (Frame Wajah)
            Positioned.fill(
              child: CustomPaint(
                painter: OvalProgressPainter(
                  progress: ctrl.livenessProgress.value,
                  ovalWidth: ovalWidth,
                  ovalHeight: ovalHeight,
                  ringColor: const Color(0xFFE56A63),
                  backgroundColor: Colors.white.withOpacity(0.2),
                ),
              ),
            ),

            // 4. Instruksi Modern & Glowing Progress Bar
            Positioned(
              bottom: 40,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.15)),
                  boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _getIconForStep(ctrl.currentStep.value),
                          color: const Color(0xFFE56A63),
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            ctrl.statusMessage.value,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // 🔹 GLOWING PROGRESS BAR
                    Container(
                      height: 6,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final Color barColor = const Color(0xFFE56A63);

                          return Align(
                            alignment: Alignment.centerLeft,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeOutCubic,
                              width: constraints.maxWidth * ctrl.livenessProgress.value,
                              decoration: BoxDecoration(
                                color: barColor,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: [
                                  BoxShadow(
                                    color: barColor.withOpacity(0.6),
                                    blurRadius: 8,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 5. Tombol Batal Standar
            Positioned(
              top: MediaQuery.of(context).padding.top + 16,
              left: 16,
              child: GestureDetector(
                onTap: () => Navigator.pop(context, {'success': false}),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.4),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withOpacity(0.2)),
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 20),
                ),
              ),
            ),

            // 🔹 6. Tombol Switch Camera (HANYA MUNCUL JIKA ADMIN)
            if (widget.isAdmin)
              Positioned(
                top: MediaQuery.of(context).padding.top + 16,
                right: 16,
                child: GestureDetector(
                  onTap: () => ctrl.switchCamera(), // 🔹 Panggil fungsi tukar kamera
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.4),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white.withOpacity(0.2)),
                    ),
                    child: const Icon(Remix.camera_switch_line, color: Colors.white, size: 20),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _buildCameraPreview(FaceRegistrationController ctrl) {
    final width = MediaQuery.of(context).size.width;
    final controller = ctrl.cameraService.cameraController;
    if (controller == null) return const SizedBox.shrink();
    return Transform.scale(
      scale: 1.0,
      child: AspectRatio(
        aspectRatio: MediaQuery.of(context).size.aspectRatio,
        child: OverflowBox(
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.fitHeight,
            child: SizedBox(width: width, height: width * controller.value.aspectRatio, child: CameraPreview(controller)),
          ),
        ),
      ),
    );
  }

  IconData _getIconForStep(RegStep step) {
    switch (step) {
      case RegStep.positioning:
        return Icons.face_retouching_natural;
      case RegStep.smiling:
        return Icons.sentiment_satisfied_alt;
      case RegStep.blinking:
        return Icons.visibility;
      case RegStep.holding:
        return Icons.portrait;
      case RegStep.processing:
        return Icons.memory;
      default:
        return Icons.face;
    }
  }
}

// ===========================================================================
// KELAS PELUKIS KUSTOM (CUSTOM PAINTERS)
// ===========================================================================

class OvalHoleOverlayPainter extends CustomPainter {
  final double ovalWidth;
  final double ovalHeight;
  final Color overlayColor;

  OvalHoleOverlayPainter({required this.ovalWidth, required this.ovalHeight, required this.overlayColor});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);

    final Offset center = Offset(size.width / 2, size.height * 0.45);
    final holeRect = Rect.fromCenter(center: center, width: ovalWidth, height: ovalHeight);

    final Path backgroundPath = Path()..addRect(rect);
    final Path holePath = Path()..addOval(holeRect);

    final Path combinedPath = Path.combine(PathOperation.difference, backgroundPath, holePath);

    final Paint paint = Paint()
      ..color = overlayColor
      ..style = PaintingStyle.fill;

    canvas.drawPath(combinedPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class OvalProgressPainter extends CustomPainter {
  final double progress;
  final double ovalWidth;
  final double ovalHeight;
  final Color ringColor;
  final Color backgroundColor;

  OvalProgressPainter({
    required this.progress,
    required this.ovalWidth,
    required this.ovalHeight,
    required this.ringColor,
    required this.backgroundColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height * 0.45);

    final rect = Rect.fromCenter(center: center, width: ovalWidth + 4, height: ovalHeight + 4);

    final Paint bgPaint = Paint()
      ..color = backgroundColor
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;
    canvas.drawOval(rect, bgPaint);

    final Paint progressPaint = Paint()
      ..color = ringColor
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const double startAngle = -pi / 2;
    final double sweepAngle = 2 * pi * progress;

    if (progress > 0) {
      canvas.drawArc(rect, startAngle, sweepAngle, false, progressPaint);
    }
  }

  @override
  bool shouldRepaint(covariant OvalProgressPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
