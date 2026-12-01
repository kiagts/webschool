import 'package:material_ui/material_ui.dart';

class StaticWatermarkPainter extends CustomPainter {
  final String text;
  final bool isDark;

  StaticWatermarkPainter({
    required this.text,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Styling teks: Ukuran kecil, normal (tidak tebal), dan opacity sangat rendah
    final textStyle = TextStyle(
      color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.08),
      fontSize: 11.0, // <-- Ukuran font diperkecil
      fontWeight: FontWeight.normal,
      letterSpacing: 1.0,
    );

    final textSpan = TextSpan(text: text, style: textStyle);
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    // Jarak antar teks dirapatkan karena font lebih kecil
    final double stepX = textPainter.width + 60;
    final double stepY = textPainter.height + 40;

    canvas.save();

    // Posisikan ke tengah lalu miringkan sedikit
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.35); // Kemiringan sekitar -20 derajat
    canvas.translate(-size.width * 1.5, -size.height * 1.5);

    // Gambar pola teks memenuhi layar
    for (double x = 0; x < size.width * 3; x += stepX) {
      for (double y = 0; y < size.height * 3; y += stepY) {
        textPainter.paint(canvas, Offset(x, y));
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant StaticWatermarkPainter oldDelegate) {
    // Hanya render ulang jika teks atau tema (gelap/terang) berubah
    return oldDelegate.text != text || oldDelegate.isDark != isDark;
  }
}
