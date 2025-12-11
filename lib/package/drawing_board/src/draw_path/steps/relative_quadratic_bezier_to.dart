import 'operation_step.dart';

class RelativeQuadraticBezierTo extends OperationStep {
  const RelativeQuadraticBezierTo(this.x1, this.y1, this.x2, this.y2);

  factory RelativeQuadraticBezierTo.fromJson(Map<String, dynamic> data) {
    return RelativeQuadraticBezierTo(
      double.tryParse(data['x1']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['y1']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['x2']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['y2']?.toString() ?? '') ?? 0.0,
    );
  }

  final double x1;
  final double y1;
  final double x2;
  final double y2;

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'type': 'relativeQuadraticBezierTo',
      'x1': x1,
      'y1': y1,
      'x2': x2,
      'y2': y2,
    };
  }
}
