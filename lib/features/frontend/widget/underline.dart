import 'package:material_ui/material_ui.dart';

class DoubleCurvedTaperedUnderlinePainter extends CustomPainter {
  final Color color;

  DoubleCurvedTaperedUnderlinePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    Path path = Path();
    double taperWidth = size.width * 0.45; // 25% taper width
    double curveHeight = size.height * 0.6; // Controls curve smoothness

    // Start from bottom-left
    path.moveTo(0, size.height * 0.5);

    // Bottom left curve
    path.quadraticBezierTo(taperWidth * 0.2, size.height, taperWidth, size.height);

    // Bottom straight section
    path.lineTo(size.width - taperWidth, size.height);

    // Bottom right curve
    path.quadraticBezierTo(size.width - (taperWidth * 0.2), size.height, size.width, size.height * 0.5);

    // Top right curve
    path.quadraticBezierTo(size.width - (taperWidth * 0.2), 0, size.width - taperWidth, 0);

    // Top straight section
    path.lineTo(taperWidth, 0);

    // Top left curve
    path.quadraticBezierTo(taperWidth * 0.2, 0, 0, size.height * 0.5);

    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
