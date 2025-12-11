import 'operation_step.dart';

class RelativeCubicTo extends OperationStep {
  const RelativeCubicTo(
    this.x1,
    this.y1,
    this.x2,
    this.y2,
    this.x3,
    this.y3,
  );

  factory RelativeCubicTo.fromJson(Map<String, dynamic> data) {
    return RelativeCubicTo(
      double.tryParse(data['x1']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['y1']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['x2']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['y2']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['x3']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['y3']?.toString() ?? '') ?? 0.0,
    );
  }

  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final double x3;
  final double y3;

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'type': 'relativeCubicTo',
      'x1': x1,
      'y1': y1,
      'x2': x2,
      'y2': y2,
      'x3': x3,
      'y3': y3,
    };
  }
}
