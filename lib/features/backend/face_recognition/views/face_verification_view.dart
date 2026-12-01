import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/face_verification_controller.dart';

class FaceVerificationView extends StatefulWidget {
  final List<double> referenceEmbedding;
  const FaceVerificationView({super.key, required this.referenceEmbedding});

  @override
  State<FaceVerificationView> createState() => _FaceVerificationViewState();
}

class _FaceVerificationViewState extends State<FaceVerificationView> {
  late FaceVerificationController ctrl;

  @override
  void initState() {
    super.initState();
    ctrl = Get.put(FaceVerificationController(referenceEmbedding: widget.referenceEmbedding));

    // 🔹 MENDENGARKAN STATUS UNTUK MEMUNCULKAN DIALOG
    ever(ctrl.verificationStatus, (VerifStatus status) {
      if (status == VerifStatus.success) {
        _showResultDialog(
          title: AppHelper.translate("access_granted"),
          message: "Liveness Check & Identitas Valid.\nKecocokan Wajah: ${ctrl.finalScore.toStringAsFixed(1)}%",
          icon: Icons.check_circle_rounded,
          color: Colors.green,
          buttonText: "Lanjutkan",
          onButtonPressed: () {
            Navigator.of(context).pop(); // Tutup dialog

            // 🔹 KEMBALIKAN CALLBACK LENGKAP: isMatch, score, dan imageBytes
            Navigator.of(context).pop({'isMatch': true, 'score': ctrl.finalScore, 'imageBytes': ctrl.proofImageBytes});
          },
        );
      } else if (status == VerifStatus.failed) {
        _showResultDialog(
          title: AppHelper.translate("access_denied"),
          message: "Wajah tidak dikenali atau berbeda dari pemilik akun.\nKecocokan Maksimal: ${ctrl.finalScore.toStringAsFixed(1)}%",
          icon: Icons.cancel_rounded,
          color: Colors.redAccent,
          buttonText: AppHelper.translate("try_again"),
          onButtonPressed: () {
            Navigator.of(context).pop();
            ctrl.startVerificationStream();
          },
        );
      }
    });
  }

  void _showResultDialog({
    required String title,
    required String message,
    required IconData icon,
    required Color color,
    required String buttonText,
    required VoidCallback onButtonPressed,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          contentPadding: const EdgeInsets.all(24),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 70),
              const SizedBox(height: 16),
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 45,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  onPressed: onButtonPressed,
                  child: Text(
                    buttonText,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    Get.delete<FaceVerificationController>();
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
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                if (ctrl.hasError.value) ...[
                  const SizedBox(height: 24),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE56A63)),
                    onPressed: () => Navigator.pop(context, {'isMatch': false}),
                    child: Text(AppHelper.translate("cancel_id"), style: TextStyle(color: Colors.white)),
                  ),
                ],
              ],
            ),
          );
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            _buildCameraPreview(ctrl),

            if (ctrl.currentFace.value != null && ctrl.imageSize.value != null)
              Positioned.fill(
                child: CustomPaint(
                  painter: FaceBoundingBoxPainter(
                    face: ctrl.currentFace.value!,
                    imageSize: ctrl.imageSize.value!,
                    isMatched: ctrl.isIdentityMatched,
                  ),
                ),
              ),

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
                        const Icon(Icons.face_retouching_natural, color: Color(0xFFE56A63), size: 24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            ctrl.statusMessage.value,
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

                    Container(
                      height: 6,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final bool isDone = ctrl.isIdentityMatched && ctrl.livenessProgress.value == 1.0;
                          final Color barColor = isDone ? Colors.blueAccent : const Color(0xFFE56A63);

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

            Positioned(
              top: MediaQuery.of(context).padding.top + 16,
              left: 16,
              child: GestureDetector(
                onTap: () => Navigator.pop(context, {'isMatch': false}),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.4),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 20),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildCameraPreview(FaceVerificationController ctrl) {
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
}

class FaceBoundingBoxPainter extends CustomPainter {
  final Face face;
  final Size imageSize;
  final bool isMatched;

  FaceBoundingBoxPainter({required this.face, required this.imageSize, required this.isMatched});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = isMatched ? Colors.blueAccent : const Color(0xFFE56A63);

    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    final Rect rect = face.boundingBox;

    final double left = size.width - (rect.right * scaleX);
    final double right = size.width - (rect.left * scaleX);
    final double top = rect.top * scaleY;
    final double bottom = rect.bottom * scaleY;

    canvas.drawRRect(RRect.fromLTRBR(left, top, right, bottom, const Radius.circular(12)), paint);
  }

  @override
  bool shouldRepaint(covariant FaceBoundingBoxPainter oldDelegate) {
    return oldDelegate.face.boundingBox != face.boundingBox || oldDelegate.isMatched != isMatched;
  }
}
