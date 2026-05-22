import 'dart:ui';

import 'package:universal_io/io.dart'; // Untuk File dan Directory
import 'package:universal_platform/universal_platform.dart'; // Untuk UniversalPlatform

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';
import 'package:path_provider/path_provider.dart';

class ProctoringHelper {
  // --- INSTANCE ML KIT ---
  FaceDetector? _faceDetector;
  ObjectDetector? _objectDetector;

  // --- STATE ---
  bool _isProcessingImage = false;
  bool _isInitialized = false;

  // --- COUNTER PELANGGARAN ---
  int _noFaceCounter = 0;
  int _multipleFaceCounter = 0;
  int _suspiciousMovementCounter = 0;
  int _phoneDetectedCounter = 0;

  final int _maxTolerance = 3;

  // --- CALLBACK UNTUK UI ---
  final Function(String title, String message) onViolationDetected;

  ProctoringHelper({required this.onViolationDetected});

  /// Inisialisasi model ML Kit (Hanya berjalan di Android & iOS)
  Future<void> initialize() async {
    // Pengecekan platform menggunakan UniversalPlatform sesuai instruksi
    if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) {
      debugPrint("ProctoringHelper: Pengawasan AI hanya didukung di Android & iOS.");
      return;
    }

    try {
      // 1. Setup Deteksi Wajah
      _faceDetector = FaceDetector(
        options: FaceDetectorOptions(performanceMode: FaceDetectorMode.fast),
      );

      // 2. Setup Deteksi Objek (Menggunakan File dari universal_io)
      final path = '${(await getApplicationSupportDirectory()).path}/assets/models/ssd_mobilenet.tflite';
      final file = File(path);

      if (!await file.exists()) {
        await file.parent.create(recursive: true);
        final byteData = await rootBundle.load('assets/models/ssd_mobilenet.tflite');
        await file.writeAsBytes(byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes));
      }

      // Menggunakan LocalObjectDetectorOptions kustom lokal
      _objectDetector = ObjectDetector(
        options: LocalObjectDetectorOptions(
          mode: DetectionMode.stream,
          classifyObjects: true,
          multipleObjects: true,
          modelPath: file.path,
        ),
      );

      _isInitialized = true;
      debugPrint("ProctoringHelper: Berhasil diinisialisasi.");
    } catch (e) {
      debugPrint("ProctoringHelper Error: Gagal memuat model ML - $e");
    }
  }

  /// Proses gambar dari stream kamera
  void processCameraImage(CameraImage image, CameraDescription cameraDescription) async {
    if (!_isInitialized || _isProcessingImage || _faceDetector == null || _objectDetector == null) return;

    _isProcessingImage = true;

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
        metadata: InputImageMetadata(
            size: imageSize,
            rotation: rotation,
            format: format,
            bytesPerRow: image.planes.first.bytesPerRow
        ),
      );

      final results = await Future.wait([
        _faceDetector!.processImage(inputImage),
        _objectDetector!.processImage(inputImage)
      ]);

      _analyzeCheating(results[0] as List<Face>, results[1] as List<DetectedObject>);

    } catch (e) {
      debugPrint('ProctoringHelper Error: Gagal memproses gambar - $e');
    } finally {
      // Throttling 1 detik agar tidak membebani performa perangkat mobile
      await Future.delayed(const Duration(milliseconds: 1000));
      _isProcessingImage = false;
    }
  }

  /// Logika Evaluasi Kecurangan
  void _analyzeCheating(List<Face> faces, List<DetectedObject> objects) {
    // 1. Deteksi HP / Kamera Terlebih Dahulu
    bool isPhoneDetected = false;
    for (var object in objects) {
      for (var label in object.labels) {
        final objectName = label.text.toLowerCase();
        if (objectName.contains('phone') || objectName.contains('camera')) {
          isPhoneDetected = true;
          break;
        }
      }
    }

    if (isPhoneDetected) {
      _phoneDetectedCounter++;
      if (_phoneDetectedCounter >= _maxTolerance) {
        _triggerViolation("Perangkat Terlarang", "Sistem mendeteksi Anda menggunakan HP/Kamera lain.");
        return;
      }
    } else {
      _phoneDetectedCounter = 0;
    }

    // 2. Deteksi Perilaku Wajah
    if (faces.isEmpty) {
      _noFaceCounter++;
      if (_noFaceCounter >= _maxTolerance) _triggerViolation("Wajah Tidak Ditemukan", "Pastikan wajah Anda berada di depan kamera.");
    } else if (faces.length > 1) {
      _multipleFaceCounter++;
      if (_multipleFaceCounter >= _maxTolerance) _triggerViolation("Multipel Wajah", "Ujian harus dikerjakan sendiri tanpa bantuan.");
    } else {
      _noFaceCounter = 0;
      _multipleFaceCounter = 0;

      final face = faces.first;
      // Deteksi gerakan miring leher melewati batas 30 derajat
      if ((face.headEulerAngleY ?? 0).abs() > 30 || (face.headEulerAngleX ?? 0).abs() > 30) {
        _suspiciousMovementCounter++;
        if (_suspiciousMovementCounter >= _maxTolerance) _triggerViolation("Pergerakan Mencurigakan", "Anda terlalu lama menoleh/menunduk. Fokus ke layar!");
      } else {
        _suspiciousMovementCounter = 0;
      }
    }
  }

  void _triggerViolation(String title, String message) {
    _resetCounters();
    onViolationDetected(title, message);
  }

  void _resetCounters() {
    _noFaceCounter = 0;
    _multipleFaceCounter = 0;
    _suspiciousMovementCounter = 0;
    _phoneDetectedCounter = 0;
  }

  void dispose() {
    _faceDetector?.close();
    _objectDetector?.close();
    _isInitialized = false;
  }
}