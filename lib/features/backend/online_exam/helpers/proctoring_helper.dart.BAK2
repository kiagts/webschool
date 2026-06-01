import 'dart:io';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_vision/flutter_vision.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:universal_platform/universal_platform.dart';

class ProctoringHelper {
  FaceDetector? _faceDetector;
  late FlutterVision _vision;
  CameraController? _cameraController;

  bool _isProcessingImage = false;
  bool _isInitialized = false;
  bool isPaused = false;
  DateTime? _lastProcessTime;

  final String schoolId;
  final String examId;
  final String examResultId;

  // --- COUNTERS DOSA ---
  int _deviceDetectedCounter = 0;
  int _bookDetectedCounter = 0;
  int _noFaceCounter = 0;
  int _multipleFaceCounter = 0;
  int _lookLeftCounter = 0;
  int _lookRightCounter = 0;
  int _lookDownCounter = 0;
  int _lookUpCounter = 0;

  // --- TOLERANSI FRAME (AI memroses setiap ~400ms) ---
  final int _deviceTolerance = 2; // ~1.0 Detik
  final int _bookTolerance = 2; // ~1.0 Detik
  final int _multipleFaceTolerance = 4; // ~3.2 Detik (Joki)
  final int _noFaceTolerance = 70; // ~20-40 Detik (Toleransi wajah hilang/nunduk)
  final int _lookLeftRightTolerance = 50;
  final int _lookUpTolerance = 80;
  final int _lookDownTolerance = 80;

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
      // 1. Inisialisasi Google ML Kit Face Detector
      _faceDetector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: false,
          enableTracking: false,
          performanceMode: FaceDetectorMode.fast,
        ),
      );

      // 2. Inisialisasi flutter_vision (YOLOv11)
      _vision = FlutterVision();
      await _vision.loadYoloModel(
        labels: 'assets/models/labels.txt',
        modelPath: 'assets/models/yolov11n.tflite',
        modelVersion: "yolov11",
        quantization: false,
        numThreads: 2,
        useGpu: false,
      );

      _isInitialized = true;
      debugPrint("ProctoringHelper: ML Kit & YOLOv11 Initialized Successfully");
    } catch (e) {
      debugPrint("ProctoringHelper Error Initializing: $e");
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

    // Throttling: AI hanya bekerja 1x per 500 milidetik agar HP tidak panas namun tetap gesit
    final now = DateTime.now();
    if (_lastProcessTime != null && now.difference(_lastProcessTime!).inMilliseconds < 500) return;

    _isProcessingImage = true;
    _lastProcessTime = now;

    try {
      // --- PERSIAPAN DATA UNTUK ML KIT ---
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final Size imageSize = Size(image.width.toDouble(), image.height.toDouble());
      final InputImageRotation rotation = InputImageRotationValue.fromRawValue(cameraDescription.sensorOrientation) ?? InputImageRotation.rotation0deg;

      // =====================================================================
      // HACK LABEL: Paksa beri label nv21 di Android agar ML Kit tidak menolak YUV420.
      // =====================================================================
      final InputImageFormat format = Platform.isAndroid ? InputImageFormat.nv21 : InputImageFormat.bgra8888;

      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: imageSize,
          rotation: rotation,
          format: format,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );

      // --- EKSEKUSI PARALEL (YOLO & ML KIT) ---
      final faceFuture = _faceDetector!.processImage(inputImage);

      // flutter_vision memakan raw bytes langsung dari CameraImage (YUV420)
      final yoloFuture = _vision.yoloOnFrame(
        bytesList: image.planes.map((plane) => plane.bytes).toList(),
        imageHeight: image.height,
        imageWidth: image.width,
        iouThreshold: 0.4,
        confThreshold: 0.5, // Akurasi 50% agar tahan silau
      );

      final results = await Future.wait([faceFuture, yoloFuture]);

      if (!isPaused) {
        final faces = results[0] as List<Face>;
        final yoloData = results[1] as List<Map<String, dynamic>>;
        _analyzeCheating(faces, yoloData);
      }
    } catch (e) {
      debugPrint('ProctoringHelper Error Processing Image: $e');
    } finally {
      _isProcessingImage = false;
    }
  }

  void _analyzeCheating(List<Face> faces, List<Map<String, dynamic>> yoloResults) {
    bool isDeviceDetected = false;
    bool isBookDetected = false;
    List<String> visibleItems = [];

    // 1. Cek Benda Terlarang dengan YOLO
    for (final object in yoloResults) {
      final String label = object['tag'].toString().toLowerCase();
      final double confidence = object['box'][4] ?? 0.0;

      // Akurasi minimal 50%
      if (confidence > 0.50) {
        visibleItems.add("$label (${(confidence * 100).toStringAsFixed(0)}%)");

        // --- DAFTAR HITAM PERANGKAT ELEKTRONIK ---
        if (label == 'cell phone' || label == 'laptop' || label == 'tv' || label == 'keyboard' || label == 'mouse' || label == 'remote' || label == 'traffic light') {
          isDeviceDetected = true;
        }

        // --- DAFTAR HITAM BUKU/CATATAN ---
        if (label == 'book' || label == 'notebook') {
          isBookDetected = true;
        }
      }
    }

    if (visibleItems.isNotEmpty) {
      debugPrint("YOLO Melihat: ${visibleItems.join(', ')}");
    }

    // 2. Eksekusi Akumulasi Benda (YOLO)
    // Ingatan bersifat ABADI. Tidak ada return atau reset di sini.
    if (isDeviceDetected) {
      _incrementCounter(type: "DEVICE_DETECTED");
    }

    if (isBookDetected) {
      _incrementCounter(type: "BOOK_DETECTED");
    }

    // 3. Eksekusi Logika Wajah (ML Kit)
    if (faces.isEmpty) {
      _incrementCounter(type: "NO_FACE");
    } else {
      // Urutkan wajah dari yang PALING BESAR ke PALING KECIL
      faces.sort((a, b) {
        final areaA = a.boundingBox.width * a.boundingBox.height;
        final areaB = b.boundingBox.width * b.boundingBox.height;
        return areaB.compareTo(areaA); // Descending (Besar ke Kecil)
      });

      final Face mainFace = faces.first;
      final double mainFaceArea = mainFace.boundingBox.width * mainFace.boundingBox.height;

      // Cek Jika Ada Lebih dari 1 Orang (Potensi Joki)
      if (faces.length > 1) {
        final Face secondFace = faces[1];
        final double secondFaceArea = secondFace.boundingBox.width * secondFace.boundingBox.height;

        // FILTER ANTI SALAH TUDUH: Joki hanya valid jika ukuran wajahnya > 15% wajah utama
        if (secondFaceArea > (mainFaceArea * 0.15)) {
          _incrementCounter(type: "MULTIPLE_FACES");
          return;
        }
      }

      // 4. Lacak Arah Kepala (HANYA UNTUK WAJAH TERDEKAT / SISWA UTAMA)
      final double yaw = mainFace.headEulerAngleY ?? 0.0;
      final double pitch = mainFace.headEulerAngleX ?? 0.0;

      if (pitch < -28) {
        _incrementCounter(type: "LOOK_DOWN");
      } else if (pitch > 28) {
        _incrementCounter(type: "LOOK_UP");
      } else if (yaw < -28) {
        _incrementCounter(type: "LOOK_RIGHT");
      } else if (yaw > 28) {
        _incrementCounter(type: "LOOK_LEFT");
      } else {
        // HANYA reset dosa arah kepala saat menatap lurus. (JANGAN reset YOLO)
        _lookDownCounter = 0;
        _lookUpCounter = 0;
        _lookLeftCounter = 0;
        _lookRightCounter = 0;
        _noFaceCounter = 0;
      }
    }
  }

  void _incrementCounter({required String type}) {
    // =================================================================
    // 1. RESET SILANG KHUSUS WAJAH (ML KIT)
    // =================================================================
    bool isFaceViolation = ["NO_FACE", "MULTIPLE_FACES", "LOOK_DOWN", "LOOK_UP", "LOOK_LEFT", "LOOK_RIGHT"].contains(type);

    if (isFaceViolation) {
      if (type != "NO_FACE") _noFaceCounter = 0;
      if (type != "MULTIPLE_FACES") _multipleFaceCounter = 0;
      if (type != "LOOK_DOWN") _lookDownCounter = 0;
      if (type != "LOOK_UP") _lookUpCounter = 0;
      if (type != "LOOK_LEFT") _lookLeftCounter = 0;
      if (type != "LOOK_RIGHT") _lookRightCounter = 0;
    }

    // =================================================================
    // 2. EKSEKUSI PENAMBAHAN DOSA
    // =================================================================
    switch (type) {
      case "DEVICE_DETECTED":
        _deviceDetectedCounter++;
        if (_deviceDetectedCounter >= _deviceTolerance) {
          _deviceDetectedCounter = 0; // Reset hanya ketika peringatan meledak
          _triggerViolation("DEVICE_DETECTED", "Perangkat Terlarang", "Sistem melihat HP atau Laptop tambahan.");
        }
        break;
      case "BOOK_DETECTED":
        _bookDetectedCounter++;
        if (_bookDetectedCounter >= _bookTolerance) {
          _bookDetectedCounter = 0; // Reset hanya ketika peringatan meledak
          _triggerViolation("BOOK_DETECTED", "Buku Terdeteksi", "Harap jauhkan buku dari pandangan kamera.");
        }
        break;
      case "NO_FACE":
        _noFaceCounter++;
        if (_noFaceCounter >= _noFaceTolerance) _triggerViolation("NO_FACE", "Wajah Tidak Terdeteksi", "Wajah Anda keluar dari area kamera.");
        break;
      case "MULTIPLE_FACES":
        _multipleFaceCounter++;
        if (_multipleFaceCounter >= _multipleFaceTolerance) _triggerViolation("MULTIPLE_FACES", "Peringatan Joki", "Terdeteksi lebih dari satu orang di layar.");
        break;
      case "LOOK_DOWN":
        _lookDownCounter++;
        if (_lookDownCounter >= _lookDownTolerance) _triggerViolation("LOOK_DOWN", "Aktivitas Mencurigakan", "Anda menunduk sangat lama.");
        break;
      case "LOOK_UP":
        _lookUpCounter++;
        if (_lookUpCounter >= _lookUpTolerance) _triggerViolation("LOOK_UP", "Aktivitas Mencurigakan", "Anda menengadah terlalu lama.");
        break;
      case "LOOK_LEFT":
        _lookLeftCounter++;
        if (_lookLeftCounter >= _lookLeftRightTolerance) _triggerViolation("LOOK_LEFT", "Toleh Kiri Terdeteksi", "Anda menoleh ke kiri terlalu lama.");
        break;
      case "LOOK_RIGHT":
        _lookRightCounter++;
        if (_lookRightCounter >= _lookLeftRightTolerance) _triggerViolation("LOOK_RIGHT", "Toleh Kanan Terdeteksi", "Anda menoleh ke kanan terlalu lama.");
        break;
    }
  }

  Future<void> _triggerViolation(String type, String title, String message) async {
    isPaused = true;
    _resetCounters(); // Reset arah wajah saat dialog muncul

    String? photoUrl = await _captureEvidence(type);
    onViolationDetected(type, title, message, photoUrl);
  }

  Future<String?> _captureEvidence(String violationType) async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return null;

    try {
      // Pause image stream sementara untuk mengambil foto resolusi tinggi
      await _cameraController!.stopImageStream();
      final XFile photo = await _cameraController!.takePicture();

      // Lanjutkan stream setelah foto berhasil diambil
      _cameraController!.startImageStream((CameraImage image) {
        if (!isPaused) processCameraImage(image, _cameraController!.description, _cameraController!);
      });

      final Directory tempDir = await getTemporaryDirectory();
      final String targetPath = '${tempDir.path}/violation_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final XFile? compressedImage = await FlutterImageCompress.compressAndGetFile(
        photo.path,
        targetPath,
        quality: 40,
        minWidth: 480,
        minHeight: 640,
      );

      if (compressedImage == null) return null;

      final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      final String uploadPath = 'exam_violations/$schoolId/$examId/${examResultId}_$timestamp.jpg';

      final TaskSnapshot? snapshot = await StorageService.uploadFileData(path: uploadPath, file: File(compressedImage.path));

      if (snapshot != null) {
        final String downloadUrl = await snapshot.ref.getDownloadURL();

        // Bersihkan cache file dengan Sinkronisasi agar tidak memory leak
        if (File(photo.path).existsSync()) File(photo.path).deleteSync();
        if (File(compressedImage.path).existsSync()) File(compressedImage.path).deleteSync();

        return downloadUrl;
      }
      return null;
    } catch (e) {
      debugPrint("Gagal mengambil bukti foto: $e");
      // Fallback: Pastikan stream kembali menyala jika terjadi error saat jepret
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
    // INGATAN YOLO (HP & BUKU) KINI ABADI. TIDAK DI-RESET DI SINI.

    _noFaceCounter = 0;
    _multipleFaceCounter = 0;
    _lookDownCounter = 0;
    _lookUpCounter = 0;
    _lookLeftCounter = 0;
    _lookRightCounter = 0;
  }

  void dispose() async {
    _faceDetector?.close();
    await _vision.closeYoloModel();
    _isInitialized = false;
  }
}
