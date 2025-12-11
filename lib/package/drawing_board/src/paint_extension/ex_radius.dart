import 'dart:ui';

extension ExRadius on Radius {
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'x': x,
      'y': y,
    };
  }
}

/// Safely converts JSON map to Radius – never throws, works with int/String/null
Radius jsonToRadius(Map<String, dynamic> data) {
  return Radius.elliptical(
    double.tryParse(data['x']?.toString() ?? '') ?? 0.0,
    double.tryParse(data['y']?.toString() ?? '') ?? 0.0,
  );
}
