import 'dart:typed_data'; // 🔹 Tambahkan ini
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class FrameRequest {
  final CameraImage image;
  final Face face;
  final List<double> referenceEmbedding;
  final int sensorOrientation;
  final CameraLensDirection lensDirection;

  FrameRequest({
    required this.image,
    required this.face,
    required this.referenceEmbedding,
    required this.sensorOrientation,
    required this.lensDirection,
  });
}

class FrameResponse {
  final bool success;
  final double similarityScore;
  final String? msg;
  final Uint8List? imageBytes; // 🔹 TAMBAHAN: Untuk menyimpan hasil foto bukti (JPG)

  FrameResponse({
    required this.success,
    required this.similarityScore,
    this.msg,
    this.imageBytes, // 🔹 Inisialisasi
  });
}
