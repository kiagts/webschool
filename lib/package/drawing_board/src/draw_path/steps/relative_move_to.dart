import 'operation_step.dart';

class RelativeMoveTo extends OperationStep {
  const RelativeMoveTo(this.dx, this.dy);

  factory RelativeMoveTo.fromJson(Map<String, dynamic> data) {
    return RelativeMoveTo(
      double.tryParse(data['dx']?.toString() ?? '') ?? 0.0,
      double.tryParse(data['dy']?.toString() ?? '') ?? 0.0,
    );
  }

  final double dx;
  final double dy;

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'type': 'relativeMoveTo',
      'dx': dx,
      'dy': dy,
    };
  }
}
