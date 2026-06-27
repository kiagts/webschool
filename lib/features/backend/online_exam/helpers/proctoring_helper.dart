import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:universal_platform/universal_platform.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image/image.dart' as img; // Untuk konversi gambar kamera

// 🔹 IMPORT LITER UNTUK YOLO
import 'package:flutter_litert/flutter_litert.dart';

// Sesuaikan import ini dengan struktur folder Anda
import 'package:skulhub/utils/services/storage_service.dart';

class ProctoringHelper {
  bool _isInitialized = false;
  bool isPaused = false;

  final String schoolId;
  final String examId;
  final String examResultId;

  // --- MESIN AI LITER (YOLO) ---
  Interpreter? _yoloInterpreter;

  // Ukuran input standar YOLO (Biasanya 640x640)
  final int _inputSize = 640;
  // Ganti sesuai daftar class YOLO hasil training Anda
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

  // --- TRACKER WAKTU UNTUK WAJAH (2 MENIT) ---
  DateTime? _noFaceSince;
  DateTime? _multipleFaceSince;

  // --- COUNTERS DOSA UNTUK BARANG ---
  int _deviceDetectedCounter = 0;
  final int _deviceTolerance = 2;

  final Function(String type, String title, String message, String? photoUrl) onViolationDetected;
  final Future<Uint8List?> Function() capturePhotoCallback;

  ProctoringHelper({
    required this.schoolId,
    required this.examId,
    required this.examResultId,
    required this.onViolationDetected,
    required this.capturePhotoCallback,
  });

  Future<void> initialize() async {
    if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) return;

    try {
      // 1. Muat Model YOLO ke dalam memori
      // Pastikan model Anda ada di folder assets dan terdaftar di pubspec.yaml
      _yoloInterpreter = await Interpreter.fromAsset('assets/models/yolo11n.tflite');

      _isInitialized = true;
      debugPrint("ProctoringHelper: YOLO LiteRT Initialized Successfully");
    } catch (e) {
      debugPrint("ProctoringHelper Error Initializing: $e");
    }
  }

  void resume() {
    isPaused = false;
    _resetCounters();
    debugPrint("ProctoringHelper: AI Resumed.");
  }

  // ===========================================================================
  // 🔹 FUNGSI UTAMA: MEMPROSES FRAME KAMERA LANGSUNG
  // ===========================================================================
  Future<void> processCameraFrame(CameraImage cameraImage) async {
    if (!_isInitialized || isPaused || _yoloInterpreter == null) return;

    try {
      // 1. Konversi CameraImage bawaan Flutter ke Float32List (Matriks Tensor YOLO)
      Float32List inputTensor = await _prepareImage(cameraImage);

      // 2. Siapkan Wadah Output (YOLOv8 default output shape: [1, 84, 8400])
      // 84 = 4 kotak (x,y,w,h) + 80 class probability
      var outputTensor = List.generate(1, (index) => List.generate(84, (index) => List.filled(8400, 0.0)));

      // 3. Jalankan Inferensi AI
      _yoloInterpreter!.run(inputTensor, outputTensor);

      // 4. Ekstrak Hasil Output menjadi objek yang dikenali
      _parseYoloOutput(outputTensor[0]);
    } catch (e) {
      debugPrint("ProctoringHelper: Gagal memproses frame YOLO - $e");
    }
  }

  // ===========================================================================
  // 🔹 FUNGSI BANTUAN: KONVERSI GAMBAR KAMERA KE TENSOR
  // ===========================================================================
  Future<Float32List> _prepareImage(CameraImage cameraImage) async {
    img.Image? image;

    // Konversi YUV420 (Android) atau BGRA8888 (iOS) ke format RGB standar
    if (cameraImage.format.group == ImageFormatGroup.yuv420) {
      image = _convertYUV420ToImage(cameraImage);
    } else if (cameraImage.format.group == ImageFormatGroup.bgra8888) {
      image = img.Image.fromBytes(
        width: cameraImage.width,
        height: cameraImage.height,
        bytes: cameraImage.planes[0].bytes.buffer,
        order: img.ChannelOrder.bgra,
      );
    }

    if (image == null) throw Exception("Format gambar tidak didukung");

    // Resize ke ukuran yang diminta YOLO (640x640)
    img.Image resizedImage = img.copyResize(image, width: _inputSize, height: _inputSize);

    // Normalisasi Piksel ke Float32 (0.0 s/d 1.0)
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

  // ===========================================================================
  // 🔹 FUNGSI BANTUAN: PARSING OUTPUT YOLO & EKSEKUSI PELANGGARAN
  // ===========================================================================
  void _parseYoloOutput(List<List<double>> output) {
    bool isDeviceDetected = false;
    int personCount = 0;
    List<String> visibleItems = [];

    // Looping 8400 kotak (bounding boxes) yang dihasilkan YOLOv8
    for (int col = 0; col < 8400; col++) {
      double maxClassScore = 0;
      int classIndex = -1;

      // Cari kelas benda dengan skor probabilitas tertinggi di kotak ini (Indeks 4 s/d 83)
      for (int row = 4; row < 84; row++) {
        if (output[row][col] > maxClassScore) {
          maxClassScore = output[row][col];
          classIndex = row - 4;
        }
      }

      // Ambang Batas Keyakinan AI (Confidence Threshold 55%)
      if (maxClassScore >= 0.55 && classIndex != -1) {
        String label = _yoloClasses[classIndex];

        // Hitung Area (Lebar x Tinggi). Output YOLOv8: [x, y, w, h] di index 0-3
        double width = output[2][col];
        double height = output[3][col];
        double boxArea = width * height;

        // --- FILTER BENDA & LUAS AREA ---
        if (['cell phone', 'remote', 'mouse'].contains(label)) {
          // Minimal area agar tidak mendeteksi debu/benda yang terlalu jauh
          if (boxArea >= 5000) {
            isDeviceDetected = true;
            visibleItems.add("$label (${(maxClassScore * 100).toStringAsFixed(0)}%)");
          }
        } else if (label == 'person') {
          if (boxArea >= 15000) {
            personCount++;
            visibleItems.add("person (${(maxClassScore * 100).toStringAsFixed(0)}%)");
          }
        }
      }
    }

    // --- EVALUASI PELANGGARAN ---
    // (Logika asli Anda dipertahankan sepenuhnya)

    // 1. HP / BARANG TERLARANG
    if (isDeviceDetected) {
      _deviceDetectedCounter++;
      if (_deviceDetectedCounter >= _deviceTolerance) {
        _deviceDetectedCounter = 0;
        _triggerViolation(
          "DEVICE_DETECTED",
          "Perangkat Terlarang",
          "Sistem mendeteksi keberadaan perangkat yang tidak diizinkan di sekitar area ujian Anda.",
        );
      }
    } else {
      _deviceDetectedCounter = 0;
    }

    final now = DateTime.now();

    // 2. TIDAK ADA WAJAH (Toleransi 120 Detik)
    if (personCount == 0) {
      if (_noFaceSince == null) {
        _noFaceSince = now;
      } else if (now.difference(_noFaceSince!).inSeconds >= 120) {
        _triggerViolation(
          "NO_FACE",
          "Wajah Tidak Terdeteksi",
          "Sistem kehilangan pelacakan wajah Anda. Harap selalu menatap ke arah layar selama ujian berlangsung.",
        );
        _noFaceSince = null;
      }
    } else {
      _noFaceSince = null;
    }

    // 3. JOKI (Toleransi 120 Detik)
    if (personCount > 1) {
      if (_multipleFaceSince == null) {
        _multipleFaceSince = now;
      } else if (now.difference(_multipleFaceSince!).inSeconds >= 120) {
        _triggerViolation(
          "MULTIPLE_FACES",
          "Aktivitas Mencurigakan",
          "Sistem mendeteksi kehadiran orang lain di dalam area pengawasan kamera.",
        );
        _multipleFaceSince = null;
      }
    } else {
      _multipleFaceSince = null;
    }
  }

  // --- Trigger & Screenshot Functions Tetap Sama ---

  Future<void> _triggerViolation(String type, String title, String message) async {
    isPaused = true;
    _resetCounters();
    String? photoUrl = await _captureEvidence(type);
    onViolationDetected(type, title, message, photoUrl);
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

      final TaskSnapshot? snapshot = await StorageService.uploadFileData(
        path: uploadPath,
        file: File(compressedImage.path),
      );

      if (snapshot != null) {
        final String downloadUrl = await snapshot.ref.getDownloadURL();
        if (rawFile.existsSync()) rawFile.deleteSync();
        if (File(compressedImage.path).existsSync()) File(compressedImage.path).deleteSync();
        return downloadUrl;
      }
      return null;
    } catch (e) {
      debugPrint('ProctoringHelper: Gagal mengambil/mengupload bukti foto - $e');
      return null;
    }
  }

  void _resetCounters() {
    _noFaceSince = null;
    _multipleFaceSince = null;
    _deviceDetectedCounter = 0;
  }

  void dispose() {
    _isInitialized = false;
    isPaused = true;
    _yoloInterpreter?.close();
  }

  // 🔹 CONVERTER YUV KE RGB UNTUK ANDROID
  img.Image _convertYUV420ToImage(CameraImage image) {
    final int width = image.width;
    final int height = image.height;
    final int uvRowStride = image.planes[1].bytesPerRow;
    final int uvPixelStride = image.planes[1].bytesPerPixel!;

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
}
