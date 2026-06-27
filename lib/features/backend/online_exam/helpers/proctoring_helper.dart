import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:universal_platform/universal_platform.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image/image.dart' as img;

import 'package:flutter_litert/flutter_litert.dart';
import 'package:skulhub/utils/services/storage_service.dart';

// =======================================================================
// --- DATA CLASS UNTUK BOUNDING BOX ---
// =======================================================================
class DetectionResult {
  final Rect rect;
  final String label;
  final double confidence;

  DetectionResult({
    required this.rect,
    required this.label,
    required this.confidence,
  });
}

class ProctoringHelper {
  bool _isInitialized = false;
  bool isPaused = false;

  final String schoolId;
  final String examId;
  final String examResultId;

  Interpreter? _yoloInterpreter;
  final int _inputSize = 640;

  final List<String> _yoloClasses = [
    'person',
    'bicycle',
    'car',
    'motorcycle',
    'airplane',
    'bus',
    'train',
    'truck',
    'boat',
    'traffic light',
    'fire hydrant',
    'stop sign',
    'parking meter',
    'bench',
    'bird',
    'cat',
    'dog',
    'horse',
    'sheep',
    'cow',
    'elephant',
    'bear',
    'zebra',
    'giraffe',
    'backpack',
    'umbrella',
    'handbag',
    'tie',
    'suitcase',
    'frisbee',
    'skis',
    'snowboard',
    'sports ball',
    'kite',
    'baseball bat',
    'baseball glove',
    'skateboard',
    'surfboard',
    'tennis racket',
    'bottle',
    'wine glass',
    'cup',
    'fork',
    'knife',
    'spoon',
    'bowl',
    'banana',
    'apple',
    'sandwich',
    'orange',
    'broccoli',
    'carrot',
    'hot dog',
    'pizza',
    'donut',
    'cake',
    'chair',
    'couch',
    'potted plant',
    'bed',
    'dining table',
    'toilet',
    'tv',
    'laptop',
    'mouse',
    'remote',
    'keyboard',
    'cell phone',
    'microwave',
    'oven',
    'toaster',
    'sink',
    'refrigerator',
    'book',
    'clock',
    'vase',
    'scissors',
    'teddy bear',
    'hair drier',
    'toothbrush',
  ];

  DateTime? _noFaceSince;
  DateTime? _multipleFaceSince;

  // Memori agar AI tidak gampang mereset pelanggaran karena kamera blur sesaat
  DateTime? _lastDeviceSeen;

  int _deviceDetectedCounter = 0;
  final int _deviceTolerance = 2; // Butuh 2 frame positif untuk memicu pelanggaran

  final Function(String type, String title, String message, String? photoUrl) onViolationDetected;
  final Future<Uint8List?> Function() capturePhotoCallback;
  final Function(List<DetectionResult> detections)? onDetectionsUpdated;

  // =======================================================================
  // 🚀 OPTIMASI MEMORI (FORMAT FLOAT32 [1, 84, 8400])
  // =======================================================================
  final Map<int, Object> _yoloOutputs = {0: List.generate(1, (_) => List.generate(84, (_) => List.filled(8400, 0.0)))};

  ProctoringHelper({
    required this.schoolId,
    required this.examId,
    required this.examResultId,
    required this.onViolationDetected,
    required this.capturePhotoCallback,
    this.onDetectionsUpdated,
  });

  Future<void> initialize() async {
    if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) return;

    try {
      _yoloInterpreter = await Interpreter.fromAsset('assets/models/yolo26n_int8.tflite');
      _isInitialized = true;
      debugPrint("✅ ProctoringHelper: YOLO (Float32 Architecture) Initialized Successfully");
    } catch (e) {
      debugPrint("❌ ProctoringHelper Error Initializing: $e");
    }
  }

  void resume() {
    isPaused = false;
    _resetCounters();
    debugPrint("▶️ ProctoringHelper: AI Resumed.");
  }

  // =======================================================================
  // --- INFERENSI FRAME ---
  // =======================================================================
  Future<void> processCameraFrame(CameraImage cameraImage) async {
    if (!_isInitialized || isPaused || _yoloInterpreter == null) return;

    try {
      Float32List inputTensor = await _prepareImage(cameraImage);
      _yoloInterpreter!.runForMultipleInputs([inputTensor], _yoloOutputs);

      List<List<List<double>>> output = _yoloOutputs[0] as List<List<List<double>>>;
      _parseYoloOutput(output[0]);
    } catch (e) {
      debugPrint("❌ Error Inferensi YOLO: $e");
    }
  }

  // =======================================================================
  // --- PARSER TEPAT SASARAN & ALGORITMA NMS ---
  // =======================================================================
  void _parseYoloOutput(List<List<double>> output) {
    List<DetectionResult> rawDetections = [];

    // 1. KUMPULKAN SEMUA DETEKSI MENTAH (RAW)
    for (int col = 0; col < 8400; col++) {
      double maxScore = 0;
      int classIdx = -1;

      for (int row = 4; row < 84; row++) {
        if (output[row][col] > maxScore) {
          maxScore = output[row][col];
          classIdx = row - 4;
        }
      }

      if (classIdx != -1 && classIdx < _yoloClasses.length) {
        String label = _yoloClasses[classIdx];

        // ⚠️ PEMISAHAN KEYAKINAN (CONFIDENCE)
        // AI hanya butuh yakin 30% untuk HP/Perangkat. Tapi untuk Wajah butuh 40%.
        bool isDevice = ['cell phone', 'remote'].contains(label);
        double minConfidence = isDevice ? 0.30 : 0.40;

        if (maxScore > minConfidence) {
          double rawX = output[0][col];
          double rawY = output[1][col];
          double rawW = output[2][col];
          double rawH = output[3][col];

          // AUTO-NORMALIZE:
          double nXCenter = rawX > 2.0 ? rawX / _inputSize : rawX;
          double nYCenter = rawY > 2.0 ? rawY / _inputSize : rawY;
          double nWidth = rawW > 2.0 ? rawW / _inputSize : rawW;
          double nHeight = rawH > 2.0 ? rawH / _inputSize : rawH;

          // Kalkulasi posisi kiri-atas untuk UI (dengan efek Mirroring Kamera Depan)
          double mirroredXCenter = 1.0 - nXCenter;
          double left = mirroredXCenter - (nWidth / 2);
          double top = nYCenter - (nHeight / 2);

          rawDetections.add(
            DetectionResult(
              rect: Rect.fromLTWH(left, top, nWidth, nHeight),
              label: label,
              confidence: maxScore,
            ),
          );
        }
      }
    }

    // 2. TERAPKAN NMS (MENGHAPUS KOTAK DUPLIKAT/KEMBAR)
    List<DetectionResult> finalDetections = _applyNMS(rawDetections, 0.45);

    // Update UI (Kirim kotak yang sudah diseleksi & rapi ke ExamPlayerScreen)
    onDetectionsUpdated?.call(finalDetections);

    // 3. EVALUASI PELANGGARAN BERDASARKAN KOTAK FINAL
    bool isDeviceDetectedInThisFrame = false;
    int personCount = 0;

    for (var detection in finalDetections) {
      double boxArea = detection.rect.width * detection.rect.height;

      // ⚠️ EVALUASI THRESHOLD: MENGABAIKAN BENDA & ORANG DI KEJAUHAN
      if (['cell phone', 'remote'].contains(detection.label)) {
        if (boxArea >= 0.15) {
          // Minimal area HP 15% layar -> Mengabaikan HP di kejauhan
          isDeviceDetectedInThisFrame = true;
        }
      } else if (detection.label == 'person') {
        if (boxArea >= 0.20) {
          // Minimal area manusia 20% layar -> Mengabaikan orang lewat di latar belakang
          personCount++;
        }
      }
    }

    _executeViolations(isDeviceDetectedInThisFrame, personCount);
  }

  // =======================================================================
  // --- ALGORITMA WASIT (NON-MAXIMUM SUPPRESSION) ---
  // =======================================================================
  List<DetectionResult> _applyNMS(List<DetectionResult> detections, double iouThreshold) {
    if (detections.isEmpty) return [];

    // Kelompokkan kotak berdasarkan label/jenis barang
    Map<String, List<DetectionResult>> grouped = {};
    for (var d in detections) {
      grouped.putIfAbsent(d.label, () => []).add(d);
    }

    List<DetectionResult> nmsResults = [];

    // Filter masing-masing jenis barang
    grouped.forEach((label, boxes) {
      boxes.sort((a, b) => b.confidence.compareTo(a.confidence));

      List<DetectionResult> selectedBoxes = [];

      for (var box in boxes) {
        bool shouldAdd = true;
        for (var selected in selectedBoxes) {
          if (_calculateIoU(box.rect, selected.rect) > iouThreshold) {
            shouldAdd = false; // Tumpang tindih parah, abaikan kotak ini
            break;
          }
        }
        if (shouldAdd) selectedBoxes.add(box);
      }
      nmsResults.addAll(selectedBoxes);
    });

    return nmsResults;
  }

  double _calculateIoU(Rect a, Rect b) {
    Rect intersection = a.intersect(b);
    if (intersection.width < 0 || intersection.height < 0) return 0.0; // Tidak tumpang tindih

    double areaIntersection = intersection.width * intersection.height;
    double areaA = a.width * a.height;
    double areaB = b.width * b.height;

    return areaIntersection / (areaA + areaB - areaIntersection);
  }

  // =======================================================================
  // --- EKSEKUSI PELANGGARAN ---
  // =======================================================================
  void _executeViolations(bool isDeviceDetectedInThisFrame, int personCount) {
    final now = DateTime.now(); // Deklarasi di atas agar bisa dipakai semua blok

    // ⚠️ LOGIKA PERANGKAT (DENGAN INGATAN ANTI-BLUR 5 DETIK)
    if (isDeviceDetectedInThisFrame) {
      _deviceDetectedCounter++;
      _lastDeviceSeen = now; // Catat waktu terakhir AI melihat HP
      debugPrint("📈 Counter Pelanggaran HP: $_deviceDetectedCounter / $_deviceTolerance");

      if (_deviceDetectedCounter >= _deviceTolerance) {
        _deviceDetectedCounter = 0;
        _lastDeviceSeen = null; // Bersihkan memori setelah menindak pelanggaran
        _triggerViolation("DEVICE_DETECTED", "Perangkat Terlarang", "Sistem mendeteksi keberadaan perangkat yang tidak diizinkan.");
      }
    } else {
      // AI HANYA akan me-reset counter ke 0 jika HP benar-benar tidak terlihat selama 5 detik penuh.
      if (_lastDeviceSeen != null && now.difference(_lastDeviceSeen!).inSeconds >= 5) {
        if (_deviceDetectedCounter > 0) {
          debugPrint("📉 Counter HP di-reset karena benda menghilang > 5 detik.");
        }
        _deviceDetectedCounter = 0;
        _lastDeviceSeen = null;
      }
    }

    // LOGIKA WAJAH MENGHILANG
    if (personCount == 0) {
      if (_noFaceSince == null) {
        _noFaceSince = now;
      } else if (now.difference(_noFaceSince!).inSeconds >= 120) {
        _triggerViolation("NO_FACE", "Wajah Tidak Terdeteksi", "Sistem kehilangan pelacakan wajah Anda.");
        _noFaceSince = null;
      }
    } else {
      _noFaceSince = null;
    }

    // LOGIKA JOKI (MULTIPLE FACES)
    if (personCount > 1) {
      if (_multipleFaceSince == null) {
        _multipleFaceSince = now;
      } else if (now.difference(_multipleFaceSince!).inSeconds >= 5) {
        _triggerViolation("MULTIPLE_FACES", "Aktivitas Mencurigakan", "Sistem mendeteksi kehadiran orang lain. Harap kerjakan ujian Anda sendiri.");
        _multipleFaceSince = null;
      }
    } else {
      _multipleFaceSince = null;
    }
  }

  Future<void> _triggerViolation(String type, String title, String message) async {
    isPaused = true;
    _resetCounters();
    String? photoUrl = await _captureEvidence(type);
    onViolationDetected(type, title, message, photoUrl);
  }

  // =======================================================================
  // --- PREPARASI INPUT TENSOR DENGAN FIX ROTASI KAMERA ---
  // =======================================================================
  Future<Float32List> _prepareImage(CameraImage cameraImage) async {
    img.Image? image;

    if (cameraImage.format.group == ImageFormatGroup.yuv420) {
      image = _convertYUV420ToImage(cameraImage);

      // FIX KAMERA MIRING (ANDROID)
      if (UniversalPlatform.isAndroid) {
        image = img.copyRotate(image, angle: 270);
      }
    } else if (cameraImage.format.group == ImageFormatGroup.bgra8888) {
      image = img.Image.fromBytes(width: cameraImage.width, height: cameraImage.height, bytes: cameraImage.planes[0].bytes.buffer, order: img.ChannelOrder.bgra);

      // FIX KAMERA MIRING (iOS)
      if (UniversalPlatform.isIOS) {
        image = img.copyRotate(image, angle: 90);
      }
    }

    if (image == null) throw Exception("Format gambar tidak didukung");

    img.Image resizedImage = img.copyResize(image, width: _inputSize, height: _inputSize);

    var convertedBytes = Float32List(1 * _inputSize * _inputSize * 3);
    var buffer = Float32List.view(convertedBytes.buffer);
    int pixelIndex = 0;

    for (var i = 0; i < _inputSize; i++) {
      for (var j = 0; j < _inputSize; j++) {
        var pixel = resizedImage.getPixel(j, i);
        buffer[pixelIndex++] = pixel.r / 255.0;
        buffer[pixelIndex++] = pixel.g / 255.0;
        buffer[pixelIndex++] = pixel.b / 255.0;
      }
    }
    return convertedBytes;
  }

  img.Image _convertYUV420ToImage(CameraImage image) {
    final int width = image.width;
    final int height = image.height;
    final int uvRowStride = image.planes[1].bytesPerRow;
    final int uvPixelStride = image.planes[1].bytesPerPixel ?? 2;

    final img.Image outImg = img.Image(width: width, height: height);

    for (int y = 0; y < height; y++) {
      int pY = y * image.planes[0].bytesPerRow;
      int pUV = (y >> 1) * uvRowStride;

      for (int x = 0; x < width; x++) {
        final int yValue = image.planes[0].bytes[pY];
        final int uValue = image.planes[1].bytes[pUV + (x >> 1) * uvPixelStride];
        final int vValue = image.planes[2].bytes[pUV + (x >> 1) * uvPixelStride];

        int r = (yValue + 1.402 * (vValue - 128)).toInt();
        int g = (yValue - 0.344136 * (uValue - 128) - 0.714136 * (vValue - 128)).toInt();
        int b = (yValue + 1.772 * (uValue - 128)).toInt();

        outImg.setPixelRgb(x, y, r.clamp(0, 255), g.clamp(0, 255), b.clamp(0, 255));
        pY++;
      }
    }
    return outImg;
  }

  Future<String?> _captureEvidence(String violationType) async {
    try {
      final Uint8List? imageBytes = await capturePhotoCallback();
      if (imageBytes == null) return null;

      final Directory tempDir = await getTemporaryDirectory();
      final String rawPath = '${tempDir.path}/raw_violation_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final File rawFile = File(rawPath);
      await rawFile.writeAsBytes(imageBytes);

      final String targetPath = '${tempDir.path}/violation_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final XFile? compressedImage = await FlutterImageCompress.compressAndGetFile(
        rawFile.path,
        targetPath,
        quality: 30,
        minWidth: 480,
        minHeight: 640,
      );

      if (compressedImage == null) return null;

      final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      final String uploadPath = 'exam_violations/$schoolId/$examId/${examResultId}_$timestamp.jpg';

      final TaskSnapshot? snapshot = await StorageService.uploadFileData(path: uploadPath, file: File(compressedImage.path));

      if (snapshot != null) {
        final String downloadUrl = await snapshot.ref.getDownloadURL();
        if (rawFile.existsSync()) rawFile.deleteSync();
        if (File(compressedImage.path).existsSync()) File(compressedImage.path).deleteSync();
        return downloadUrl;
      }
      return null;
    } catch (e) {
      debugPrint('❌ ProctoringHelper: Gagal mengambil/mengupload bukti foto - $e');
      return null;
    }
  }

  void _resetCounters() {
    _noFaceSince = null;
    _multipleFaceSince = null;
    _deviceDetectedCounter = 0;
    _lastDeviceSeen = null; // ⚠️ Jangan lupa kosongkan ingatan ini juga saat pause/reset
  }

  void dispose() {
    _isInitialized = false;
    isPaused = true;
    _yoloInterpreter?.close();
  }
}
