import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import 'package:skulhub/utils/isolate/frame_request.dart';
import 'package:skulhub/utils/isolate/isolate_helper.dart';
import 'package:skulhub/utils/services/face_recognition_services/camera_service.dart';
import 'package:skulhub/utils/services/face_recognition_services/face_detector_service.dart';

enum FastVerifStatus { processing, success, failed }

class FastFaceVerificationController extends GetxController {
  final List<double> referenceEmbedding;
  FastFaceVerificationController({required this.referenceEmbedding});

  final CameraService cameraService = CameraService();
  late FaceDetectorService faceDetectorService;
  final IsolateHelper isolateHelper = IsolateHelper();

  var isReady = false.obs;
  var statusMessage = "Memindai wajah...".obs;
  var verificationStatus = FastVerifStatus.processing.obs;

  // 🔹 STATE UNTUK BOUNDING BOX REAL-TIME
  var currentFace = Rxn<Face>();
  var imageSize = Rxn<Size>();

  bool _isProcessingFrame = false;
  int _failedMatchCount = 0;
  double finalScore = 0.0;

  @override
  void onInit() {
    super.onInit();
    faceDetectorService = FaceDetectorService(cameraService);
    _initializeSystem();
  }

  Future<void> _initializeSystem() async {
    try {
      await cameraService.initialize();
      faceDetectorService.initialize();

      final modelData = await rootBundle.load('assets/models/mobilefacenet.tflite');
      final interpreterBytes = modelData.buffer.asUint8List();
      await isolateHelper.init(
        interpreterBytes: interpreterBytes,
        rootIsolateToken: RootIsolateToken.instance!,
      );

      // Ambil ukuran resolusi untuk menggambar Bounding Box
      final previewSize = cameraService.cameraController!.value.previewSize!;
      imageSize.value = Size(previewSize.height, previewSize.width);

      isReady.value = true;
      _startStream();
    } catch (e) {
      statusMessage.value = "Error kamera: $e";
    }
  }

  void _startStream() {
    cameraService.cameraController?.startImageStream((image) async {
      if (_isProcessingFrame || verificationStatus.value != FastVerifStatus.processing) return;
      _isProcessingFrame = true;

      try {
        final faces = await faceDetectorService.detectFacesFromImage(image);

        if (faces.isNotEmpty) {
          final face = faces.first;
          currentFace.value = face; // 👈 UPDATE POSISI KOTAK SECARA REAL-TIME

          if (face.headEulerAngleY! > -30 && face.headEulerAngleY! < 30 && face.headEulerAngleX! > -30 && face.headEulerAngleX! < 30) {
            final response = await isolateHelper.sendAndWait(FrameRequest(image: image, face: face, referenceEmbedding: referenceEmbedding));

            if (response.success && response.similarityScore >= 0.60) {
              finalScore = response.similarityScore * 100;
              await cameraService.stopImageStreamIfActive();
              verificationStatus.value = FastVerifStatus.success;
            } else {
              _failedMatchCount++;
              if (_failedMatchCount >= 7) {
                // Toleransi 15 frame sebelum gagal
                finalScore = response.similarityScore * 100;
                await cameraService.stopImageStreamIfActive();
                verificationStatus.value = FastVerifStatus.failed;
              }
            }
          }
        } else {
          currentFace.value = null; // Hilangkan kotak jika wajah tidak ada di frame
        }
      } catch (e) {
        debugPrint("AI Error: $e");
      }
      _isProcessingFrame = false;
    });
  }

  @override
  void onClose() {
    cameraService.stopImageStreamIfActive();
    cameraService.dispose();
    faceDetectorService.dispose();
    isolateHelper.dispose();
    super.onClose();
  }
}
