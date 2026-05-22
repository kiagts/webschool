import 'dart:io';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:universal_platform/universal_platform.dart';

class ProctoringHelper {
  FaceDetector? _faceDetector;
  CameraController? _cameraController;

  bool _isProcessingImage = false;
  bool _isInitialized = false;
  bool isPaused = false;
  DateTime? _lastProcessTime;

  final String schoolId;
  final String examId;
  final String examResultId;

  // --- COUNTERS ---
  int _noFaceCounter = 0;
  int _multipleFaceCounter = 0;
  int _lookLeftCounter = 0;
  int _lookRightCounter = 0;
  int _lookDownCounter = 0;
  int _lookUpCounter = 0;

  // ====================================================================
  // DYNAMIC TOLERANCE (1 Frame diproses setiap ~800ms)
  // ====================================================================
  final int _noFaceTolerance = 5; // ~4 detik wajah hilang
  final int _multipleFaceTolerance = 3; // ~2.4 detik muncul wajah lain
  final int _lookLeftRightTolerance = 6; // ~4.8 detik menoleh samping
  final int _lookUpTolerance = 12; // ~9.6 detik menengadah (berpikir)
  final int _lookDownTolerance = 25; // ~20 detik menunduk (coret-coret hitungan)
  // ====================================================================

  final Function(String type, String title, String message, String? photoUrl) onViolationDetected;

  ProctoringHelper({
    required this.schoolId,
    required this.examId,
    required this.examResultId,
    required this.onViolationDetected,
  });

  Future<void> initialize() async {
    if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) return;

    try {
      _faceDetector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: false,
          enableTracking: false,
          performanceMode: FaceDetectorMode.fast, // Mode cepat agar HP tidak panas
        ),
      );
      _isInitialized = true;
    } catch (e) {
      debugPrint("ProctoringHelper Error: $e");
    }
  }

  void resume() {
    isPaused = false;
    _resetCounters();
    debugPrint("ProctoringHelper: AI Resumed.");
  }

  void processCameraImage(CameraImage image, CameraDescription cameraDescription, CameraController controller) async {
    if (!_isInitialized || _isProcessingImage || _faceDetector == null || isPaused) return;

    _cameraController = controller;

    // Throttling: AI hanya bekerja 1x per 800 milidetik
    final now = DateTime.now();
    if (_lastProcessTime != null && now.difference(_lastProcessTime!).inMilliseconds < 800) {
      return;
    }

    _isProcessingImage = true;
    _lastProcessTime = now;

    try {
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final Size imageSize = Size(image.width.toDouble(), image.height.toDouble());
      final InputImageRotation rotation = InputImageRotationValue.fromRawValue(cameraDescription.sensorOrientation) ?? InputImageRotation.rotation0deg;
      final InputImageFormat format = InputImageFormatValue.fromRawValue(image.format.raw) ?? InputImageFormat.nv21;

      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(size: imageSize, rotation: rotation, format: format, bytesPerRow: image.planes.first.bytesPerRow),
      );

      final List<Face> faces = await _faceDetector!.processImage(inputImage);

      if (!isPaused) {
        _analyzeCheating(faces);
      }
    } catch (e) {
      debugPrint('ProctoringHelper Error: $e');
    } finally {
      _isProcessingImage = false;
    }
  }

  void _analyzeCheating(List<Face> faces) {
    if (faces.isEmpty) {
      _incrementCounter(type: "NO_FACE");
    } else if (faces.length > 1) {
      _incrementCounter(type: "MULTIPLE_FACES");
    } else {
      final face = faces.first;
      final double yaw = face.headEulerAngleY ?? 0.0;
      final double pitch = face.headEulerAngleX ?? 0.0;

      // Sudut toleransi diperlebar agar melihat layar bagian bawah tidak dianggap menunduk
      if (pitch < -28) {
        _incrementCounter(type: "LOOK_DOWN");
      } else if (pitch > 28) {
        _incrementCounter(type: "LOOK_UP");
      } else if (yaw < -28) {
        _incrementCounter(type: "LOOK_RIGHT");
      } else if (yaw > 28) {
        _incrementCounter(type: "LOOK_LEFT");
      } else {
        // Jika kembali melihat ke layar (lurus), reset semua hitungan dosa
        _resetCounters();
      }
    }
  }

  void _incrementCounter({required String type}) {
    // Reset counter lain agar tidak tumpang tindih
    if (type != "NO_FACE") _noFaceCounter = 0;
    if (type != "MULTIPLE_FACES") _multipleFaceCounter = 0;
    if (type != "LOOK_DOWN") _lookDownCounter = 0;
    if (type != "LOOK_UP") _lookUpCounter = 0;
    if (type != "LOOK_LEFT") _lookLeftCounter = 0;
    if (type != "LOOK_RIGHT") _lookRightCounter = 0;

    switch (type) {
      case "NO_FACE":
        _noFaceCounter++;
        if (_noFaceCounter >= _noFaceTolerance) _triggerViolation("NO_FACE", "Wajah Tidak Terdeteksi", "Wajah Anda keluar dari jangkauan kamera. Tetap berada di depan layar.");
        break;
      case "MULTIPLE_FACES":
        _multipleFaceCounter++;
        if (_multipleFaceCounter >= _multipleFaceTolerance) _triggerViolation("MULTIPLE_FACES", "Peringatan Joki", "Terdeteksi lebih dari satu wajah di kamera. Anda harus mengerjakan sendiri.");
        break;
      case "LOOK_DOWN":
        _lookDownCounter++;
        if (_lookDownCounter >= _lookDownTolerance) _triggerViolation("LOOK_DOWN", "Aktivitas Mencurigakan", "Anda terdeteksi menunduk sangat lama. Jika sedang menghitung, mohon sesekali tunjukkan wajah ke kamera.");
        break;
      case "LOOK_UP":
        _lookUpCounter++;
        if (_lookUpCounter >= _lookUpTolerance) _triggerViolation("LOOK_UP", "Aktivitas Mencurigakan", "Anda terdeteksi menengadah terlalu lama. Kembali fokuskan pandangan ke layar perangkat Anda.");
        break;
      case "LOOK_LEFT":
        _lookLeftCounter++;
        if (_lookLeftCounter >= _lookLeftRightTolerance) _triggerViolation("LOOK_LEFT", "Toleh Kiri Terdeteksi", "Anda menoleh ke arah kiri terlalu lama. Perhatian Anda harus tetap di layar ujian.");
        break;
      case "LOOK_RIGHT":
        _lookRightCounter++;
        if (_lookRightCounter >= _lookLeftRightTolerance) _triggerViolation("LOOK_RIGHT", "Toleh Kanan Terdeteksi", "Anda menoleh ke arah kanan terlalu lama. Perhatian Anda harus tetap di layar ujian.");
        break;
    }
  }

  Future<void> _triggerViolation(String type, String title, String message) async {
    isPaused = true;
    _resetCounters();

    String? photoUrl = await _captureEvidence(type);
    onViolationDetected(type, title, message, photoUrl);
  }

  Future<String?> _captureEvidence(String violationType) async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return null;

    try {
      await _cameraController!.stopImageStream();
      final XFile photo = await _cameraController!.takePicture();

      _cameraController!.startImageStream((CameraImage image) {
        if (!isPaused) {
          processCameraImage(image, _cameraController!.description, _cameraController!);
        }
      });

      final Directory tempDir = await getTemporaryDirectory();
      final String targetPath = '${tempDir.path}/violation_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final XFile? compressedImage = await FlutterImageCompress.compressAndGetFile(
        photo.path,
        targetPath,
        quality: 30,
        minWidth: 480,
        minHeight: 640,
      );

      if (compressedImage == null) return null;

      final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      final String uploadPath = 'exam_violations/$schoolId/$examId/${examResultId}_$timestamp.jpg';

      final TaskSnapshot? snapshot = await StorageService.uploadFileData(
        path: uploadPath,
        file: File(compressedImage.path),
      );

      if (snapshot != null) {
        final String downloadUrl = await snapshot.ref.getDownloadURL();
        File(photo.path).delete();
        File(compressedImage.path).delete();
        return downloadUrl;
      }

      return null;
    } catch (e) {
      debugPrint('ProctoringHelper: Gagal mengambil/mengupload bukti foto - $e');
      try {
        if (!_cameraController!.value.isStreamingImages) {
          _cameraController!.startImageStream((CameraImage image) {
            if (!isPaused) processCameraImage(image, _cameraController!.description, _cameraController!);
          });
        }
      } catch (_) {}

      return null;
    }
  }

  void _resetCounters() {
    _noFaceCounter = 0;
    _multipleFaceCounter = 0;
    _lookDownCounter = 0;
    _lookUpCounter = 0;
    _lookLeftCounter = 0;
    _lookRightCounter = 0;
  }

  void dispose() {
    _faceDetector?.close();
    _isInitialized = false;
  }
}
