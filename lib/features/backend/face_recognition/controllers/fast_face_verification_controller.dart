import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'package:skulhub/utils/isolate/frame_request.dart';
import 'package:skulhub/utils/isolate/isolate_helper.dart';
import 'package:skulhub/utils/services/face_recognition_services/camera_service.dart';
import 'package:skulhub/utils/services/face_recognition_services/face_detector_service.dart';

enum FastVerifStatus { processing, success, failed }

class FastFaceVerificationController extends GetxController {
  final List<double> referenceEmbedding;
  final bool initialUseFrontCamera;

  FastFaceVerificationController({
    required this.referenceEmbedding,
    this.initialUseFrontCamera = true,
  });

  final CameraService cameraService = CameraService();
  late FaceDetectorService faceDetectorService;
  final IsolateHelper isolateHelper = IsolateHelper();

  var isReady = false.obs;
  var statusMessage = AppHelper.translate("scanning_face").obs;
  var verificationStatus = FastVerifStatus.processing.obs;

  late RxBool isFrontCamera;

  // STATE UNTUK BOUNDING BOX REAL-TIME
  var currentFace = Rxn<Face>();
  var imageSize = Rxn<Size>();

  bool _isProcessingFrame = false;
  int _failedMatchCount = 0;
  double finalScore = 0.0;

  @override
  void onInit() {
    super.onInit();
    isFrontCamera = initialUseFrontCamera.obs;
    faceDetectorService = FaceDetectorService(cameraService);
    _initializeSystem();
  }

  Future<void> _initializeSystem() async {
    try {
      await cameraService.initialize(front: isFrontCamera.value);
      faceDetectorService.initialize();

      final modelData = await rootBundle.load('assets/models/mobilefacenet.tflite');
      final interpreterBytes = modelData.buffer.asUint8List();
      await isolateHelper.init(
        interpreterBytes: interpreterBytes,
        rootIsolateToken: RootIsolateToken.instance!,
      );

      _updateImageSize();
      isReady.value = true;
      _startStream();
    } catch (e) {
      statusMessage.value = AppHelper.translate("camera_error", args: [e.toString()]);
    }
  }

  Future<void> toggleCamera() async {
    if (!isReady.value) return;

    isReady.value = false;
    await cameraService.stopImageStreamIfActive();

    isFrontCamera.value = !isFrontCamera.value;

    await cameraService.initialize(front: isFrontCamera.value);

    _updateImageSize();
    isReady.value = true;
    _startStream();
  }

  void _updateImageSize() {
    final previewSize = cameraService.cameraController!.value.previewSize!;
    imageSize.value = Size(previewSize.height, previewSize.width);
  }

  void _startStream() {
    cameraService.cameraController?.startImageStream((image) async {
      if (_isProcessingFrame || verificationStatus.value != FastVerifStatus.processing) return;
      _isProcessingFrame = true;

      try {
        final faces = await faceDetectorService.detectFacesFromImage(image);

        if (faces.isNotEmpty) {
          final face = faces.first;
          currentFace.value = face;

          final double yaw = face.headEulerAngleY ?? 0.0;
          final double pitch = face.headEulerAngleX ?? 0.0;

          if (yaw > -30 && yaw < 30 && pitch > -30 && pitch < 30) {
            final controller = cameraService.cameraController;
            if (controller == null) {
              _isProcessingFrame = false;
              return;
            }
            final description = controller.description;

            final response = await isolateHelper.sendAndWait(
              FrameRequest(
                image: image,
                face: face,
                referenceEmbedding: referenceEmbedding,
                sensorOrientation: description.sensorOrientation,
                lensDirection: description.lensDirection,
              ),
            );

            if (!response.success || response.similarityScore.isNaN || response.similarityScore <= 0.0) {
              _isProcessingFrame = false;
              return;
            }

            if (response.similarityScore >= 0.48) {
              finalScore = response.similarityScore * 100;
              await cameraService.stopImageStreamIfActive();
              verificationStatus.value = FastVerifStatus.success;
            } else {
              _failedMatchCount++;
              if (_failedMatchCount >= 14) {
                finalScore = response.similarityScore * 100;
                await cameraService.stopImageStreamIfActive();
                verificationStatus.value = FastVerifStatus.failed;
              }
            }
          }
        } else {
          currentFace.value = null;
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
