import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'package:skulhub/utils/isolate/frame_request.dart';
import 'package:skulhub/utils/isolate/isolate_helper.dart';
import 'package:skulhub/utils/services/face_recognition_services/camera_service.dart';
import 'package:skulhub/utils/services/face_recognition_services/face_detector_service.dart';

enum LivenessStep { positioning, smiling, blinking, holding, done }

enum VerifStatus { idle, processing, success, failed }

class FaceVerificationController extends GetxController {
  final List<double> referenceEmbedding;

  FaceVerificationController({required this.referenceEmbedding});

  final CameraService cameraService = CameraService();
  late FaceDetectorService faceDetectorService;
  final IsolateHelper isolateHelper = IsolateHelper();

  // --- Observables State UI ---
  var isReady = false.obs;
  var statusMessage = AppHelper.translate("preparing_camera").obs;
  var verificationStatus = VerifStatus.idle.obs;
  var hasError = false.obs;

  var currentFace = Rxn<Face>();
  var imageSize = Rxn<Size>();

  // --- State Internal ---
  bool _isProcessingFrame = false;
  bool _isIsolateBusy = false;
  int _failedMatchCount = 0;
  int _holdingFrameCount = 0;
  int _missingFaceFrames = 0;

  // STATE CONCURRENT & FOTO BUKTI
  int? _lockedTrackingId;
  var livenessStep = LivenessStep.positioning.obs;
  var livenessProgress = 0.0.obs;
  bool isIdentityMatched = false;
  double finalScore = 0.0;
  Uint8List? proofImageBytes;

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

      statusMessage.value = AppHelper.translate("loading_background_ai_engine");

      final modelData = await rootBundle.load('assets/models/mobilefacenet.tflite');
      final interpreterBytes = modelData.buffer.asUint8List();
      final rootIsolateToken = RootIsolateToken.instance!;

      await isolateHelper.init(
        interpreterBytes: interpreterBytes,
        rootIsolateToken: rootIsolateToken,
      );

      final previewSize = cameraService.cameraController!.value.previewSize!;
      imageSize.value = Size(previewSize.height, previewSize.width);

      isReady.value = true;
      startVerificationStream();
    } catch (e) {
      hasError.value = true;
      statusMessage.value = AppHelper.translate("failed_to_load_system", args: [e.toString()]);
    }
  }

  void startVerificationStream() {
    _resetVerificationState();
    verificationStatus.value = VerifStatus.processing;

    cameraService.cameraController?.startImageStream((image) async {
      if (_isProcessingFrame || verificationStatus.value == VerifStatus.success || verificationStatus.value == VerifStatus.failed) {
        return;
      }

      _isProcessingFrame = true;

      try {
        final detectedFaces = await faceDetectorService.detectFacesFromImage(image);

        if (detectedFaces.isEmpty) {
          _missingFaceFrames++;
          // Hanya reset jika wajah benar-benar keluar dari kamera cukup lama (> 12 frame),
          // agar tidak mudah ke-reset saat siswa berkedip atau goyang sedikit.
          if (_missingFaceFrames > 12) {
            _resetVerificationState();
          }
          _isProcessingFrame = false;
          return;
        }

        _missingFaceFrames = 0;
        final face = detectedFaces.first;
        currentFace.value = face;

        // Update trackingId secara adaptif jika hanya ada 1 wajah di kamera,
        // namun jika trackingId berubah drastis dan belum selesai liveness, hanya ulangi kecocokan identitas tanpa mereset step liveness dari 0.
        if (_lockedTrackingId == null && face.trackingId != null) {
          _lockedTrackingId = face.trackingId;
        } else if (_lockedTrackingId != null && face.trackingId != null && face.trackingId != _lockedTrackingId) {
          _lockedTrackingId = face.trackingId;
          if (detectedFaces.length > 1) {
            isIdentityMatched = false;
          }
        }

        // 1. TUGAS BACKGROUND (ISOLATE): MENCOCOKKAN IDENTITAS
        if (!isIdentityMatched && !_isIsolateBusy) {
          if (livenessStep.value != LivenessStep.blinking) {
            _processIdentityMatch(image, face);
          }
        }

        // 2. TUGAS FOREGROUND (UI): MEMINTA LIVENESS
        if (livenessStep.value != LivenessStep.done) {
          _processLiveness(face);
        }

        // 3. KELULUSAN
        if (isIdentityMatched && livenessStep.value == LivenessStep.done) {
          await cameraService.stopImageStreamIfActive();
          verificationStatus.value = VerifStatus.success;
        }
      } catch (e) {
        debugPrint("Verifikasi Error: $e");
      }

      _isProcessingFrame = false;
    });
  }

  void _processLiveness(Face face) {
    final double yaw = face.headEulerAngleY ?? 0.0;
    final double pitch = face.headEulerAngleX ?? 0.0;

    switch (livenessStep.value) {
      case LivenessStep.positioning:
        if (yaw > -24 && yaw < 24 && pitch > -24 && pitch < 24) {
          livenessStep.value = LivenessStep.smiling;
          _updateUIInstruction();
        }
        break;

      case LivenessStep.smiling:
        // Lebih responsif terhadap senyum ringan (0.35)
        if (face.smilingProbability != null && face.smilingProbability! > 0.35) {
          livenessStep.value = LivenessStep.blinking;
          _updateUIInstruction();
        }
        break;

      case LivenessStep.blinking:
        // Kedipan natural cepat sering berada di kisaran 0.20 - 0.35
        final double leftEye = face.leftEyeOpenProbability ?? 1.0;
        final double rightEye = face.rightEyeOpenProbability ?? 1.0;
        if ((leftEye < 0.35 && rightEye < 0.35) || leftEye < 0.22 || rightEye < 0.22) {
          livenessStep.value = LivenessStep.holding;
          _updateUIInstruction();
        }
        break;

      case LivenessStep.holding:
        if (yaw > -22 && yaw < 22 && (face.leftEyeOpenProbability == null || face.leftEyeOpenProbability! > 0.45) && (face.rightEyeOpenProbability == null || face.rightEyeOpenProbability! > 0.45)) {
          _holdingFrameCount++;
          if (_holdingFrameCount >= 2) {
            livenessStep.value = LivenessStep.done;
            _updateUIInstruction();
          }
        } else {
          statusMessage.value = AppHelper.translate("hold_steady_moment");
        }
        break;

      case LivenessStep.done:
        break;
    }
  }

  void _updateUIInstruction() {
    if (livenessStep.value == LivenessStep.positioning) {
      livenessProgress.value = 0.0;
      statusMessage.value = AppHelper.translate("position_your_face_on_screen");
    } else if (livenessStep.value == LivenessStep.smiling) {
      livenessProgress.value = 0.25;
      statusMessage.value = AppHelper.translate("good_smile_slightly");
    } else if (livenessStep.value == LivenessStep.blinking) {
      livenessProgress.value = 0.50;
      statusMessage.value = AppHelper.translate("hold_please_blink");
    } else if (livenessStep.value == LivenessStep.holding) {
      livenessProgress.value = 0.75;
      statusMessage.value = AppHelper.translate("perfect_open_eyes_hold_face");
    } else if (livenessStep.value == LivenessStep.done) {
      livenessProgress.value = 1.0;
      if (!isIdentityMatched) {
        statusMessage.value = AppHelper.translate("liveness_success_verifying_identity");
      }
    }
  }

  Future<void> _processIdentityMatch(CameraImage image, Face face) async {
    _isIsolateBusy = true;

    try {
      final controller = cameraService.cameraController;
      if (controller == null) return;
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
        return;
      }

      if (response.similarityScore * 100 > finalScore) {
        finalScore = response.similarityScore * 100;
      }

      // Threshold 0.50: ramah bagi siswa dengan variasi pencahayaan/kamera depan, namun tetap aman dari joki
      if (response.similarityScore >= 0.50) {
        isIdentityMatched = true;
        finalScore = response.similarityScore * 100;
        proofImageBytes = response.imageBytes;
      } else {
        _failedMatchCount++;
        if (_failedMatchCount >= 22) {
          await cameraService.stopImageStreamIfActive();
          verificationStatus.value = VerifStatus.failed;
        }
      }
    } catch (e) {
      debugPrint("Isolate Error: $e");
    } finally {
      _isIsolateBusy = false;
    }
  }

  void _resetVerificationState() {
    isIdentityMatched = false;
    _failedMatchCount = 0;
    _holdingFrameCount = 0;
    _missingFaceFrames = 0;
    _lockedTrackingId = null;
    finalScore = 0.0;
    livenessStep.value = LivenessStep.positioning;
    livenessProgress.value = 0.0;
    currentFace.value = null;
    proofImageBytes = null;
    statusMessage.value = AppHelper.translate("position_your_face_on_screen");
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
