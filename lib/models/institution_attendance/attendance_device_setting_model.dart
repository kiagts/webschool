import 'package:cloud_firestore/cloud_firestore.dart';

class AttendanceDeviceSettingModel {
  final String institutionId;

  // Barcode / QR Code
  final bool enableBarcode;

  // Facial Recognition
  final bool enableFacial;

  // Fingerprint ZKTeco (Global Status)
  final bool enableFingerprint;

  // Geofencing (Polygonal)
  final bool enableGeofence;

  /// List of points forming the polygon: [{'lat': -6.20, 'lng': 106.81}, ...]
  final List<Map<String, double>> polygonArea;

  final Timestamp? updatedAt;

  AttendanceDeviceSettingModel({
    required this.institutionId,
    this.enableBarcode = true,
    this.enableFacial = false,
    this.enableFingerprint = false,
    this.enableGeofence = false,
    this.polygonArea = const [],
    this.updatedAt,
  });

  factory AttendanceDeviceSettingModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    // Parsing Polygon Area
    List<Map<String, double>> parsedPolygon = [];
    if (data['polygon_area'] != null) {
      for (var point in (data['polygon_area'] as List)) {
        parsedPolygon.add({
          'lat': (point['lat'] ?? 0.0).toDouble(),
          'lng': (point['lng'] ?? 0.0).toDouble(),
        });
      }
    }

    return AttendanceDeviceSettingModel(
      institutionId: data['institution_id'] ?? '',
      enableBarcode: data['enable_barcode'] ?? true,
      enableFacial: data['enable_facial'] ?? false,
      enableFingerprint: data['enable_fingerprint'] ?? false,
      enableGeofence: data['enable_geofence'] ?? false,
      polygonArea: parsedPolygon,
      updatedAt: data['updated_at'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'institution_id': institutionId,
      'enable_barcode': enableBarcode,
      'enable_facial': enableFacial,
      'enable_fingerprint': enableFingerprint,
      'enable_geofence': enableGeofence,
      'polygon_area': polygonArea,
      'updated_at': updatedAt ?? Timestamp.now(),
    };
  }
}
