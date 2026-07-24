import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/services.dart';

import '../services/face_recognition_services/ml_service.dart';
import 'frame_request.dart';

void kioskMatchWorkerEntry(SendPort mainSendPort) {
  final port = ReceivePort();
  mainSendPort.send(port.sendPort);

  MLService mlService = MLService();

  port.listen((message) async {
    if (message[0] is Uint8List) {
      final Uint8List modelBytes = message[0];
      await mlService.initializeFromBytes(modelBytes);
      BackgroundIsolateBinaryMessenger.ensureInitialized(message[1]!);
      return;
    }

    final FrameRequest request = message[0] as FrameRequest;
    final SendPort replyPort = message[1] as SendPort;

    try {
      if (request.face == null || request.image == null) {
        replyPort.send(FrameResponse(success: false, similarityScore: 0.0, msg: 'Tidak ada gambar/wajah'));
        return;
      }

      // 🔹 PERUBAHAN: Gunakan extractFaceData agar kita mendapat vektor DAN gambar JPG
      FaceData faceData = mlService.extractFaceData(
        request.image,
        request.face,
        sensorOrientation: request.sensorOrientation,
        lensDirection: request.lensDirection,
      );

      // Bandingkan
      double score = mlService.calculateCosineSimilarity(faceData.embedding, request.referenceEmbedding);

      // Kirim hasil kemiripan DAN Gambar Bukti ke Main Thread
      replyPort.send(
        FrameResponse(
          success: true,
          similarityScore: score,
          msg: 'Berhasil dihitung di latar belakang',
          imageBytes: faceData.imageBytes, // 🔹 KIRIM FOTO BUKTI
        ),
      );
    } catch (e) {
      replyPort.send(
        FrameResponse(success: false, similarityScore: 0.0, msg: e.toString()),
      );
    }
  });
}
