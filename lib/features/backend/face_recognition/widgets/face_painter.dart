import 'package:material_ui/material_ui.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class FacePainter extends CustomPainter {
  FacePainter({required this.imageSize, required this.face});

  final Size imageSize;
  final Face? face;

  @override
  void paint(Canvas canvas, Size size) {
    if (face == null) return;

    Paint paint;

    // Jika wajah menoleh lebih dari 10 derajat, kotak jadi merah (Peringatan)
    if (face!.headEulerAngleY! > 10 || face!.headEulerAngleY! < -10) {
      paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = const Color(0xFFE56A63); // Soft Red
    } else {
      // Wajah lurus menatap kamera
      paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = Colors.greenAccent;
    }

    double scaleX = size.width / imageSize.width;
    double scaleY = size.height / imageSize.height;

    canvas.drawRRect(
      _scaleRect(
        rect: face!.boundingBox,
        imageSize: imageSize,
        widgetSize: size,
        scaleX: scaleX,
        scaleY: scaleY,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(FacePainter oldDelegate) {
    return oldDelegate.imageSize != imageSize || oldDelegate.face != face;
  }
}

RRect _scaleRect({
  required Rect rect,
  required Size imageSize,
  required Size widgetSize,
  double scaleX = 1,
  double scaleY = 1,
}) {
  return RRect.fromLTRBR(
    (widgetSize.width - rect.left.toDouble() * scaleX),
    rect.top.toDouble() * scaleY,
    widgetSize.width - rect.right.toDouble() * scaleX,
    rect.bottom.toDouble() * scaleY,
    const Radius.circular(12), // Radius melengkung modern
  );
}
