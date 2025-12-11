import 'operation_step.dart';

class RelativeConicTo extends OperationStep {
  const RelativeConicTo(
    this.x1,
    this.y1,
    this.x2,
    this.y2,
    this.w,
  );

  factory RelativeConicTo.fromJson(Map<String, dynamic> data) {
    return RelativeConicTo(
      double.tryParse(data['x1']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['y1']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['x2']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['y2']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['w']?.toString() ?? '') ?? 1.0, // same as ConicTo – weight defaults to 1.0
    );
  }

  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final double w; // conic weight

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'type': 'relativeConicTo',
      'x1': x1,
      'y1': y1,
      'x2': x2,
      'y2': y2,
      'w': w,
    };
  }
}
