import 'package:material_ui/material_ui.dart';

class RevealDottedLine extends StatefulWidget {
  final double dashLength;
  final double dashGapLength;
  final double lineThickness;
  final Color dashColor;
  final Duration duration;
  final Axis direction;

  const RevealDottedLine({
    super.key,
    required this.dashLength,
    required this.dashGapLength,
    required this.lineThickness,
    required this.dashColor,
    this.duration = const Duration(seconds: 2),
    this.direction = Axis.horizontal,
  });

  @override
  _RevealDottedLineState createState() => _RevealDottedLineState();
}

class _RevealDottedLineState extends State<RevealDottedLine> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..forward();

    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        double maxLength = widget.direction == Axis.horizontal ? constraints.maxWidth : constraints.maxHeight;

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Align(
              alignment: widget.direction == Axis.horizontal ? Alignment.centerLeft : Alignment.topCenter,
              child: CustomPaint(
                size: widget.direction == Axis.horizontal ? Size(maxLength * _animation.value, widget.lineThickness) : Size(widget.lineThickness, maxLength * _animation.value),
                painter: DottedLinePainter(
                  dashLength: widget.dashLength,
                  dashGapLength: widget.dashGapLength,
                  lineThickness: widget.lineThickness,
                  dashColor: widget.dashColor,
                  direction: widget.direction,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class DottedLinePainter extends CustomPainter {
  final double dashLength;
  final double dashGapLength;
  final double lineThickness;
  final Color dashColor;
  final Axis direction;

  DottedLinePainter({
    required this.dashLength,
    required this.dashGapLength,
    required this.lineThickness,
    required this.dashColor,
    required this.direction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = dashColor
      ..strokeWidth = lineThickness
      ..strokeCap = StrokeCap.butt; // 🔥 Sharp edges (No rounded ends)

    double currentPosition = 0;
    while (currentPosition < (direction == Axis.horizontal ? size.width : size.height)) {
      if (direction == Axis.horizontal) {
        canvas.drawLine(
          Offset(currentPosition, size.height / 2),
          Offset(currentPosition + dashLength, size.height / 2),
          paint,
        );
      } else {
        canvas.drawLine(
          Offset(size.width / 2, currentPosition),
          Offset(size.width / 2, currentPosition + dashLength),
          paint,
        );
      }
      currentPosition += dashLength + dashGapLength;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
