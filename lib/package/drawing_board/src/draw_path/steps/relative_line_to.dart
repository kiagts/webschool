import 'operation_step.dart';

class RelativeLineTo extends OperationStep {
  RelativeLineTo(this.dx, this.dy);

  factory RelativeLineTo.fromJson(Map<String, dynamic> data) {
    return RelativeLineTo(
      double.tryParse(data['dx'].toString()) ?? 0.0,
      double.tryParse(data['dy'].toString()) ?? 0.0,
    );
  }

  final double dx;
  final double dy;

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'type': 'relativeLineTo',
      'dx': dx,
      'dy': dy,
    };
  }
}
