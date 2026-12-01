import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

import '../controllers/fast_face_verification_controller.dart';

class FastFaceVerificationView extends StatefulWidget {
  final List<double> referenceEmbedding;
  final bool useFrontCamera; // 👈 Parameter baru

  const FastFaceVerificationView({
    super.key,
    required this.referenceEmbedding,
    this.useFrontCamera = true, // Default tetap kamera depan
  });

  @override
  State<FastFaceVerificationView> createState() => _FastFaceVerificationViewState();
}

class _FastFaceVerificationViewState extends State<FastFaceVerificationView> {
  late FastFaceVerificationController ctrl;

  @override
  void initState() {
    super.initState();
    ctrl = Get.put(
      FastFaceVerificationController(
        referenceEmbedding: widget.referenceEmbedding,
        initialUseFrontCamera: widget.useFrontCamera, // 👈 Passing param ke controller
      ),
    );

    // MENDENGARKAN HASIL LALU AUTO-POP
    ever(ctrl.verificationStatus, (FastVerifStatus status) async {
      if (status == FastVerifStatus.success) {
        ctrl.statusMessage.value = "Identitas Valid!";
        await Future.delayed(const Duration(milliseconds: 150));
        if (mounted) Navigator.of(context).pop({'isMatch': true});
      } else if (status == FastVerifStatus.failed) {
        ctrl.statusMessage.value = "Wajah tidak dikenali!";
        await Future.delayed(const Duration(milliseconds: 300));
        if (mounted) Navigator.of(context).pop({'isMatch': false});
      }
    });
  }

  @override
  void dispose() {
    Get.delete<FastFaceVerificationController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Obx(() {
        if (!ctrl.isReady.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        final isSuccess = ctrl.verificationStatus.value == FastVerifStatus.success;
        final isFailed = ctrl.verificationStatus.value == FastVerifStatus.failed;
        Color borderColor = isSuccess ? Colors.green : (isFailed ? Colors.redAccent : Colors.blueAccent);

        return Stack(
          fit: StackFit.expand,
          children: [
            // 📸 KAMERA PREVIEW
            _buildCameraPreview(ctrl),

            // 📸 BOUNDING BOX WAJAH (REAL-TIME)
            if (ctrl.currentFace.value != null && ctrl.imageSize.value != null)
              Positioned.fill(
                child: CustomPaint(
                  painter: FaceBoundingBoxPainter(
                    face: ctrl.currentFace.value!,
                    imageSize: ctrl.imageSize.value!,
                    isMatched: isSuccess,
                    isFrontCamera: ctrl.isFrontCamera.value, // 👈 Kirim status orientasi kamera
                  ),
                ),
              ),

            // 📸 STATUS TEKS
            Positioned(
              bottom: 60,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSuccess ? Remix.check_line : (isFailed ? Remix.close_line : Remix.scan_2_line),
                          color: borderColor,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          ctrl.statusMessage.value,
                          style: TextStyle(color: borderColor, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 📸 TOMBOL BATAL MANUAL
            Positioned(
              top: MediaQuery.of(context).padding.top + 16,
              left: 16,
              child: GestureDetector(
                onTap: () => Navigator.pop(context, {'isMatch': false}),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.4), shape: BoxShape.circle),
                  child: const Icon(Icons.close, color: Colors.white, size: 20),
                ),
              ),
            ),

            // 📸 TOMBOL SWITCH KAMERA 👈
            Positioned(
              top: MediaQuery.of(context).padding.top + 16,
              right: 16,
              child: GestureDetector(
                onTap: () => ctrl.toggleCamera(),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.4), shape: BoxShape.circle),
                  child: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 20),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildCameraPreview(FastFaceVerificationController ctrl) {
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

// 📸 PAINTER UNTUK MENGGAMBAR KOTAK
class FaceBoundingBoxPainter extends CustomPainter {
  final Face face;
  final Size imageSize;
  final bool isMatched;
  final bool isFrontCamera; // 👈 Parameter baru

  FaceBoundingBoxPainter({
    required this.face,
    required this.imageSize,
    required this.isMatched,
    required this.isFrontCamera,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = isMatched ? Colors.green : const Color(0xFFE56A63);

    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    final Rect rect = face.boundingBox;
    double left, right;

    // 👈 LOGIKA BARU: Jika kamera depan, gambar di-mirror. Jika belakang, normal.
    if (isFrontCamera) {
      left = size.width - (rect.right * scaleX);
      right = size.width - (rect.left * scaleX);
    } else {
      left = rect.left * scaleX;
      right = rect.right * scaleX;
    }

    final double top = rect.top * scaleY;
    final double bottom = rect.bottom * scaleY;

    canvas.drawRRect(RRect.fromLTRBR(left, top, right, bottom, const Radius.circular(12)), paint);
  }

  @override
  bool shouldRepaint(covariant FaceBoundingBoxPainter oldDelegate) {
    // Pastikan painter digambar ulang jika kamera berubah
    return oldDelegate.face.boundingBox != face.boundingBox || oldDelegate.isMatched != isMatched || oldDelegate.isFrontCamera != isFrontCamera;
  }
}
