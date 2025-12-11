import 'dart:ui';

extension ExRect on Rect {
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'left': left,
      'top': top,
      'right': right,
      'bottom': bottom,
    };
  }
}

Rect jsonToRect(Map<String, dynamic> data) {
  // Apply safe double parsing for all four components of the Rect
  return Rect.fromLTRB(
    double.tryParse(data['left'].toString()) ?? 0.0,
    double.tryParse(data['top'].toString()) ?? 0.0,
    double.tryParse(data['right'].toString()) ?? 0.0,
    double.tryParse(data['bottom'].toString()) ?? 0.0,
  );
}
