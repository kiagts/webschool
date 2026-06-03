import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:universal_platform/universal_platform.dart';
import 'package:ultralytics_yolo/ultralytics_yolo.dart';
import 'package:firebase_storage/firebase_storage.dart';

// Sesuaikan import ini dengan struktur folder Anda
import 'package:skulhub/utils/services/storage_service.dart';

class ProctoringHelper {
  bool _isInitialized = false;
  bool isPaused = false;

  final String schoolId;
  final String examId;
  final String examResultId;

  // --- TRACKER WAKTU UNTUK WAJAH (2 MENIT) ---
  DateTime? _noFaceSince;
  DateTime? _multipleFaceSince;

  // --- COUNTERS DOSA UNTUK BARANG (Tetap Menggunakan Frame) ---
  int _deviceDetectedCounter = 0;
  final int _deviceTolerance = 5;

  final Function(String type, String title, String message, String? photoUrl) onViolationDetected;
  final YOLOViewController yoloController;

  ProctoringHelper({
    required this.schoolId,
    required this.examId,
    required this.examResultId,
    required this.onViolationDetected,
    required this.yoloController,
  });

  Future<void> initialize() async {
    if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) return;

    try {
      _isInitialized = true;
      debugPrint("ProctoringHelper: YOLO Helper Initialized Successfully");
    } catch (e) {
      debugPrint("ProctoringHelper Error Initializing: $e");
    }
  }

  void resume() {
    isPaused = false;
    _resetCounters();
    debugPrint("ProctoringHelper: AI Resumed.");
  }

  // --- LOGIKA DETEKSI OBJEK & WAJAH ---
  void processYoloResults(List<dynamic> results) {
    if (!_isInitialized || isPaused) return;

    bool isDeviceDetected = false;
    int personCount = 0;
    List<String> visibleItems = [];

    for (final recognition in results) {
      final String label = recognition.className.toLowerCase();
      final double confidence = recognition.confidence;

      // 1. CONFIDENCE 60%
      if (confidence < 0.60) continue;

      // 2. HITUNG LUAS BOUNDING BOX (Sudah diperbaiki!)
      double boxArea = 0.0;
      try {
        boxArea = recognition.boundingBox.width * recognition.boundingBox.height;
      } catch (e) {
        debugPrint("Error menghitung area: $e");
      }
      // Nilai ini mungkin perlu dituning ulang sesuai ukuran FittedBox Anda
      // --- AMBANG BATAS UKURAN ---
      final double minPersonArea = 100000.0;
      final double minDeviceArea = 50000.0;

      // 3. FILTER & EKSEKUSI
      // --- DAFTAR HITAM (HP, Remote, Mouse) ---
      if (['cell phone', 'remote', 'mouse'].contains(label)) {
        if (boxArea >= minDeviceArea) {
          isDeviceDetected = true;
          visibleItems.add("$label (${(confidence * 100).toStringAsFixed(0)}% - Area: ${boxArea.toStringAsFixed(0)})");
        }
      }
      // --- DETEKSI MANUSIA ---
      else if (label == 'person') {
        if (boxArea >= minPersonArea) {
          personCount++;
          visibleItems.add("person (${(confidence * 100).toStringAsFixed(0)}% - Area: ${boxArea.toStringAsFixed(0)})");
        }
      }
    }

    if (visibleItems.isNotEmpty) {
      debugPrint("AI Melihat Objek Valid: ${visibleItems.join(', ')}");
    }

    // --- EVALUASI BARANG TERLARANG (HP, Remote, Mouse) ---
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

    // --- EVALUASI WAJAH (Toleransi Waktu 2 Menit / 120 Detik) ---
    final now = DateTime.now();

    // Skenario 1: Tidak Ada Wajah
    if (personCount == 0) {
      if (_noFaceSince == null) {
        _noFaceSince = now; // Mulai hitung mundur
      } else if (now.difference(_noFaceSince!).inSeconds >= 120) {
        _triggerViolation(
          "NO_FACE",
          "Wajah Tidak Terdeteksi",
          "Sistem kehilangan pelacakan wajah Anda. Harap selalu menatap ke arah layar selama ujian berlangsung.",
        );
        _noFaceSince = null; // Reset setelah trigger
      }
    } else {
      _noFaceSince = null; // Wajah kembali, reset timer
    }

    // Skenario 2: Joki (Lebih dari 1 Wajah)
    if (personCount > 1) {
      if (_multipleFaceSince == null) {
        _multipleFaceSince = now; // Mulai hitung mundur joki
      } else if (now.difference(_multipleFaceSince!).inSeconds >= 120) {
        _triggerViolation(
          "MULTIPLE_FACES",
          "Aktivitas Mencurigakan",
          "Sistem mendeteksi kehadiran orang lain di dalam area pengawasan kamera.",
        );
        _multipleFaceSince = null; // Reset setelah trigger
      }
    } else {
      _multipleFaceSince = null; // Jumlah wajah normal (1 orang), reset timer
    }
  }

  Future<void> _triggerViolation(String type, String title, String message) async {
    isPaused = true;
    _resetCounters();

    String? photoUrl = await _captureEvidence(type);
    onViolationDetected(type, title, message, photoUrl);
  }

  Future<String?> _captureEvidence(String violationType) async {
    try {
      // Menangkap foto lengkap dengan Bounding Box AI
      final Uint8List? imageBytes = await yoloController.capturePhoto(withOverlays: true);

      if (imageBytes == null) {
        debugPrint('ProctoringHelper: YOLO gagal mengembalikan byte gambar.');
        return null;
      }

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

        // Membersihkan file sementara agar tidak memenuhi penyimpanan HP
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
  }
}
