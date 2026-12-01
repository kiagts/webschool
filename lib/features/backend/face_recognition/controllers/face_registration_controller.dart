import 'package:camera/camera.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'package:skulhub/utils/services/face_recognition_services/camera_service.dart';
import 'package:skulhub/utils/services/face_recognition_services/face_detector_service.dart';
import 'package:skulhub/utils/services/face_recognition_services/ml_service.dart';

// 🔹 ENUM DIPERBARUI: Menggunakan 'holding' untuk kestabilan gambar
enum RegStep { positioning, smiling, blinking, holding, processing, success, failed }

class FaceRegistrationController extends GetxController {
  final CameraService cameraService = CameraService();
  final MLService mlService = MLService();
  late FaceDetectorService faceDetectorService;

  // --- Observables State ---
  var isReady = false.obs;
  var currentStep = RegStep.positioning.obs;
  var statusMessage = AppHelper.translate("preparing_ai").obs;
  var livenessProgress = 0.0.obs;
  var hasError = false.obs;

  // Hasil Ekstraksi
  Map<String, dynamic>? finalResult;
  String? errorMessage;

  bool _isProcessingFrame = false;
  bool _isTransitioning = false;
  int _holdingFrameCount = 0;

  // 🔹 KUNCI ANTI-SWAP UNTUK REGISTRASI
  int? _lockedTrackingId;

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
      await mlService.initialize();

      isReady.value = true;
      _resetState();

      _startRegistrationStream();
    } catch (e) {
      hasError.value = true;
      statusMessage.value = AppHelper.translate("camera_ai_error", args: [e.toString()]);
    }
  }

  void _resetState() {
    currentStep.value = RegStep.positioning;
    livenessProgress.value = 0.0;
    _lockedTrackingId = null;
    _holdingFrameCount = 0;
    statusMessage.value = AppHelper.translate("position_face_in_oval");
  }

  void _startRegistrationStream() {
    cameraService.cameraController?.startImageStream((image) async {
      if (_isProcessingFrame || _isTransitioning || currentStep.value == RegStep.processing || currentStep.value == RegStep.success) return;
      _isProcessingFrame = true;

      try {
        final detectedFaces = await faceDetectorService.detectFacesFromImage(image);

        if (detectedFaces.isEmpty) {
          _isProcessingFrame = false;
          return; // Abaikan frame kosong karena lag
        }

        final face = detectedFaces.first;

        // ===============================================================
        // 🚨 KUNCI ANTI-SWAP: VALIDASI TRACKING ID SAAT MENDAFTAR
        // ===============================================================
        if (_lockedTrackingId == null && face.trackingId != null) {
          _lockedTrackingId = face.trackingId;
        } else if (_lockedTrackingId != null && face.trackingId != _lockedTrackingId) {
          // Ada wajah yang ditukar di tengah proses pendaftaran!
          _resetState();
          statusMessage.value = AppHelper.translate("face_swap_detected_restarting");
          _isProcessingFrame = false;
          return;
        }

        // ===============================================================
        // EVALUASI LIVENESS & STABILITAS GAMBAR
        // ===============================================================
        switch (currentStep.value) {
          case RegStep.positioning:
            if (face.headEulerAngleY! > -10 && face.headEulerAngleY! < 10 && face.headEulerAngleX! > -10 && face.headEulerAngleX! < 10) {
              _moveToNextStep(RegStep.smiling, AppHelper.translate("good_smile_slightly_short"), 0.25);
            } else {
              statusMessage.value = AppHelper.translate("look_straight_position_center");
            }
            break;

          case RegStep.smiling:
            if (face.smilingProbability != null && face.smilingProbability! > 0.5) {
              _moveToNextStep(RegStep.blinking, AppHelper.translate("hold_now_blink"), 0.50);
            }
            break;

          case RegStep.blinking:
            if (face.leftEyeOpenProbability != null && face.leftEyeOpenProbability! < 0.2 && face.rightEyeOpenProbability != null && face.rightEyeOpenProbability! < 0.2) {
              _moveToNextStep(RegStep.holding, AppHelper.translate("perfect_open_eyes_hold_position"), 0.75);
            }
            break;

          case RegStep.holding:
            // 🔹 MEMASTIKAN FOTO PENDAFTARAN SANGAT TAJAM DAN MATA TERBUKA
            if (face.headEulerAngleY! > -10 &&
                face.headEulerAngleY! < 10 &&
                (face.leftEyeOpenProbability == null || face.leftEyeOpenProbability! > 0.7) &&
                (face.rightEyeOpenProbability == null || face.rightEyeOpenProbability! > 0.7) &&
                (face.smilingProbability == null || face.smilingProbability! < 0.3)) {
              _holdingFrameCount++;
              // Wajib diam selama 5 frame untuk menghindari motion blur
              if (_holdingFrameCount >= 5) {
                livenessProgress.value = 1.0;
                statusMessage.value = AppHelper.translate("saving_biometric_data");
                currentStep.value = RegStep.processing;

                await _extractFaceAndFinish(image, face);
              }
            } else {
              _holdingFrameCount = 0; // Reset jika goyang/merem
              statusMessage.value = AppHelper.translate("hold_keep_eyes_open_still");
            }
            break;

          default:
            break;
        }
      } catch (e) {
        debugPrint("Registrasi Error: $e");
      }

      _isProcessingFrame = false;
    });
  }

  Future<void> _moveToNextStep(RegStep nextStep, String instruction, double nextProgress) async {
    _isTransitioning = true;
    livenessProgress.value = nextProgress;
    statusMessage.value = instruction;
    currentStep.value = nextStep;

    // 🔹 WAKTU TRANSISI DIPERCEPAT DARI 1500ms MENJADI 600ms AGAR SNAPPY
    await Future.delayed(const Duration(milliseconds: 600));
    _isTransitioning = false;
  }

  Future<void> _extractFaceAndFinish(CameraImage image, Face face) async {
    await cameraService.stopImageStreamIfActive();

    try {
      // 🔹 Ambil deskripsi kamera aktif
      final controller = cameraService.cameraController;
      if (controller == null) throw Exception("CameraController null");

      final description = controller.description;

      final faceData = mlService.extractFaceData(
        image,
        face,
        sensorOrientation: description.sensorOrientation, // 🔹 Dinamis dari sensor
        lensDirection: description.lensDirection, // 🔹 Dinamis dari jenis kamera
      );

      finalResult = {
        'success': true,
        'embedding': faceData.embedding,
        'imageBytes': faceData.imageBytes,
      };

      currentStep.value = RegStep.success;
    } catch (e) {
      errorMessage = "AI Error: $e";
      currentStep.value = RegStep.failed;
    }
  }

  // ===============================================================
  // 🔹 FUNGSI GANTI KAMERA (KHUSUS ADMIN)
  // ===============================================================
  Future<void> switchCamera() async {
    // Jangan izinkan ganti kamera jika sedang memproses atau transisi
    if (!isReady.value || _isTransitioning || currentStep.value == RegStep.processing) return;

    try {
      isReady.value = false;
      statusMessage.value = AppHelper.translate("switching_camera_lens");

      final cameras = await availableCameras();
      if (cameras.length < 2) {
        statusMessage.value = AppHelper.translate("only_one_camera_available");
        isReady.value = true;
        return;
      }

      final currentController = cameraService.cameraController;
      if (currentController == null) return;

      // Cari tau lensa apa yang sedang dipakai, lalu cari kebalikannya
      final currentDirection = currentController.description.lensDirection;
      final targetDirection = currentDirection == CameraLensDirection.front ? CameraLensDirection.back : CameraLensDirection.front;

      final newCamera = cameras.firstWhere(
        (c) => c.lensDirection == targetDirection,
        orElse: () => cameras.first,
      );

      // 🔹 Panggil metode switch yang baru kita buat di CameraService
      await cameraService.switchCamera(newCamera);

      // Restart proses deteksi stream wajah
      _startRegistrationStream();

      _resetState();
      isReady.value = true;
    } catch (e) {
      statusMessage.value = AppHelper.translate("failed_to_switch_camera", args: [e.toString()]);
      isReady.value = true;
    }
  }

  @override
  void onClose() {
    cameraService.stopImageStreamIfActive();
    cameraService.dispose();
    faceDetectorService.dispose();
    super.onClose();
  }
}
