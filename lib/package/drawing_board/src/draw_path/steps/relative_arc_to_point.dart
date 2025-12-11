import 'dart:ui';
import '../../paint_extension/ex_offset.dart';
import '../../paint_extension/ex_radius.dart';
import 'operation_step.dart';

class RelativeArcToPoint extends OperationStep {
  const RelativeArcToPoint(
    this.arcEndDelta,
    this.radius,
    this.rotation,
    this.largeArc,
    this.clockwise,
  );

  factory RelativeArcToPoint.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic>? endDeltaMap = data['arcEndDelta'] as Map<String, dynamic>?;
    final Map<String, dynamic>? radiusMap = data['radius'] as Map<String, dynamic>?;

    return RelativeArcToPoint(
      endDeltaMap != null ? jsonToOffset(endDeltaMap) : Offset.zero,
      radiusMap != null ? jsonToRadius(radiusMap) : Radius.zero,
      double.tryParse(data['rotation']?.toString() ?? '') ?? 0.0,
      data['largeArc'] as bool? ?? false,
      data['clockwise'] as bool? ?? false,
    );
  }

  final Offset arcEndDelta;
  final Radius radius;
  final double rotation;
  final bool largeArc;
  final bool clockwise;

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'type': 'relativeArcToPoint',
      'arcEndDelta': arcEndDelta.toJson(),
      'radius': radius.toJson(),
      'rotation': rotation,
      'largeArc': largeArc,
      'clockwise': clockwise,
    };
  }
}
