import 'package:material_ui/material_ui.dart';

extension ExOffset on Offset {
  Map<String, dynamic> toJson() {
    return <String, dynamic>{'dx': dx, 'dy': dy};
  }
}

Offset jsonToOffset(Map<String, dynamic> json) {
  // Safely parse the 'dx' and 'dy' values, defaulting to 0.0 if parsing fails
  final double dx = double.tryParse(json['dx'].toString()) ?? 0.0;
  final double dy = double.tryParse(json['dy'].toString()) ?? 0.0;

  return Offset(dx, dy);
}
