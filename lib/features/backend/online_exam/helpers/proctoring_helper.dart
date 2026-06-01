// import 'dart:io';
// import 'dart:ui';
// import 'package:camera/camera.dart';
// import 'package:firebase_storage/firebase_storage.dart';
// import 'package:flutter/foundation.dart';
// import 'package:flutter_image_compress/flutter_image_compress.dart';
// import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
// import 'package:path_provider/path_provider.dart';
// import 'package:universal_platform/universal_platform.dart';
// import 'package:object_detection/object_detection.dart'; // [UPDATE] Import package baru
//
// // Sesuaikan import ini dengan struktur folder Anda
// import 'package:skulhub/utils/services/storage_service.dart';
// import 'detector_service.dart';
//
// class ProctoringHelper {
//   FaceDetector? _faceDetector;
//   Detector? _objectDetector;
//   CameraController? _cameraController;
//
//   bool _isProcessingImage = false;
//   bool _isInitialized = false;
//   bool isPaused = false;
//   DateTime? _lastProcessTime;
//
//   final String schoolId;
//   final String examId;
//   final String examResultId;
//
//   // --- COUNTERS DOSA ---
//   int _deviceDetectedCounter = 0;
//   int _bookDetectedCounter = 0;
//   int _noFaceCounter = 0;
//   int _multipleFaceCounter = 0;
//   int _lookLeftCounter = 0;
//   int _lookRightCounter = 0;
//   int _lookDownCounter = 0;
//   int _lookUpCounter = 0;
//
//   // --- TOLERANSI FRAME (AI memroses setiap ~500ms) ---
//   final int _deviceTolerance = 2; // ~1.0 Detik
//   final int _bookTolerance = 10; // ~5.0 Detik
//   final int _multipleFaceTolerance = 20; // ~10.0 Detik
//   final int _noFaceTolerance = 240; // Toleransi wajah hilang/nunduk
//   final int _lookLeftRightTolerance = 120;
//   final int _lookUpTolerance = 240;
//   final int _lookDownTolerance = 240;
//
//   final Function(String type, String title, String message, String? photoUrl) onViolationDetected;
//
//   ProctoringHelper({
//     required this.schoolId,
//     required this.examId,
//     required this.examResultId,
//     required this.onViolationDetected,
//   });
//
//   Future<void> initialize() async {
//     if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) return;
//
//     try {
//       // 1. Inisialisasi Google ML Kit Face Detector (Berjalan di Main Thread)
//       _faceDetector = FaceDetector(
//         options: FaceDetectorOptions(
//           enableClassification: false,
//           enableTracking: false,
//           performanceMode: FaceDetectorMode.fast,
//         ),
//       );
//
//       // 2. Inisialisasi Object Detector (Berjalan otomatis di Background Isolate)
//       _objectDetector = await Detector.start();
//
//       // Dengarkan hasil stream
//       _objectDetector?.resultsStream.stream.listen((result) {
//         if (!isPaused) {
//           // [UPDATE] Cast stream result menjadi List<DetectedObject>
//           final recognitions = result['recognitions'] as List<DetectedObject>?;
//           if (recognitions != null) {
//             _analyzeCheatingObjects(recognitions);
//           }
//         }
//       });
//
//       _isInitialized = true;
//       debugPrint("ProctoringHelper: ML Kit & Object Detection Initialized Successfully");
//     } catch (e) {
//       debugPrint("ProctoringHelper Error Initializing: $e");
//     }
//   }
//
//   void resume() {
//     isPaused = false;
//     _resetCounters();
//     debugPrint("ProctoringHelper: AI Resumed.");
//   }
//
//   void processCameraImage(CameraImage image, CameraDescription cameraDescription, CameraController controller) async {
//     if (!_isInitialized || _isProcessingImage || _faceDetector == null || isPaused) return;
//
//     _cameraController = controller;
//
//     // Throttling: AI bekerja 1x per 500 milidetik agar HP tidak panas namun tetap gesit
//     final now = DateTime.now();
//     if (_lastProcessTime != null && now.difference(_lastProcessTime!).inMilliseconds < 500) return;
//
//     _isProcessingImage = true;
//     _lastProcessTime = now;
//
//     try {
//       // 1. Kirim frame utuh ke Background Isolate untuk dideteksi (Benda)
//       // [UPDATE] Pass sensor orientation untuk kalibrasi kemiringan kamera Android
//       _objectDetector?.processFrame(image, sensorOrientation: cameraDescription.sensorOrientation);
//
//       // 2. Persiapan data untuk ML Kit (Wajah)
//       final WriteBuffer allBytes = WriteBuffer();
//       for (final Plane plane in image.planes) {
//         allBytes.putUint8List(plane.bytes);
//       }
//       final bytes = allBytes.done().buffer.asUint8List();
//
//       final Size imageSize = Size(image.width.toDouble(), image.height.toDouble());
//       final InputImageRotation rotation = InputImageRotationValue.fromRawValue(cameraDescription.sensorOrientation) ?? InputImageRotation.rotation0deg;
//
//       // HACK LABEL: nv21 di Android, bgra8888 di iOS.
//       final InputImageFormat format = Platform.isAndroid ? InputImageFormat.nv21 : InputImageFormat.bgra8888;
//
//       final inputImage = InputImage.fromBytes(
//         bytes: bytes,
//         metadata: InputImageMetadata(
//           size: imageSize,
//           rotation: rotation,
//           format: format,
//           bytesPerRow: image.planes.first.bytesPerRow,
//         ),
//       );
//
//       // Eksekusi ML Kit di Native Thread
//       final faces = await _faceDetector!.processImage(inputImage);
//
//       if (!isPaused) {
//         _analyzeCheatingFaces(faces);
//       }
//     } catch (e) {
//       debugPrint('ProctoringHelper Error Processing Image: $e');
//     } finally {
//       _isProcessingImage = false;
//     }
//   }
//
//   // --- LOGIKA DETEKSI OBJEK ---
//   // [UPDATE] Menerima List<DetectedObject> dari package baru
//   void _analyzeCheatingObjects(List<DetectedObject> recognitions) {
//     bool isDeviceDetected = false;
//     bool isBookDetected = false;
//     List<String> visibleItems = [];
//
//     for (final object in recognitions) {
//       // [UPDATE] Menggunakan categoryName dan score dari DetectedObject
//       final String label = object.categoryName.toLowerCase();
//       visibleItems.add("$label (${(object.score * 100).toStringAsFixed(0)}%)");
//
//       // --- DAFTAR HITAM PERANGKAT ELEKTRONIK ---
//       if (['cell phone', 'laptop', 'tv', 'keyboard', 'mouse', 'remote'].contains(label)) {
//         isDeviceDetected = true;
//       }
//
//       // --- DAFTAR HITAM BUKU/CATATAN ---
//       if (['book'].contains(label)) {
//         isBookDetected = true;
//       }
//     }
//
//     if (visibleItems.isNotEmpty) {
//       debugPrint("AI Melihat: ${visibleItems.join(', ')}");
//     }
//
//     // Akumulasi Benda - Ingatan Abadi
//     if (isDeviceDetected) _incrementCounter(type: "DEVICE_DETECTED");
//     if (isBookDetected) _incrementCounter(type: "BOOK_DETECTED");
//   }
//
//   // --- LOGIKA WAJAH (Dari ML Kit) ---
//   void _analyzeCheatingFaces(List<Face> faces) {
//     if (faces.isEmpty) {
//       _incrementCounter(type: "NO_FACE");
//       return;
//     }
//
//     // Urutkan wajah dari yang PALING BESAR ke PALING KECIL
//     faces.sort((a, b) {
//       final areaA = a.boundingBox.width * a.boundingBox.height;
//       final areaB = b.boundingBox.width * b.boundingBox.height;
//       return areaB.compareTo(areaA);
//     });
//
//     final Face mainFace = faces.first;
//     final double mainFaceArea = mainFace.boundingBox.width * mainFace.boundingBox.height;
//
//     // Cek Jika Ada Lebih dari 1 Orang (Potensi Joki)
//     if (faces.length > 1) {
//       final Face secondFace = faces[1];
//       final double secondFaceArea = secondFace.boundingBox.width * secondFace.boundingBox.height;
//
//       // Joki valid jika ukuran wajahnya > 15% wajah utama
//       if (secondFaceArea > (mainFaceArea * 0.15)) {
//         _incrementCounter(type: "MULTIPLE_FACES");
//         return;
//       }
//     }
//
//     // Lacak Arah Kepala (HANYA WAJAH TERDEKAT)
//     final double yaw = mainFace.headEulerAngleY ?? 0.0;
//     final double pitch = mainFace.headEulerAngleX ?? 0.0;
//
//     if (pitch < -28) {
//       _incrementCounter(type: "LOOK_DOWN");
//     } else if (pitch > 28) {
//       _incrementCounter(type: "LOOK_UP");
//     } else if (yaw < -28) {
//       _incrementCounter(type: "LOOK_RIGHT");
//     } else if (yaw > 28) {
//       _incrementCounter(type: "LOOK_LEFT");
//     } else {
//       // HANYA reset dosa arah kepala saat menatap lurus.
//       _lookDownCounter = 0;
//       _lookUpCounter = 0;
//       _lookLeftCounter = 0;
//       _lookRightCounter = 0;
//       _noFaceCounter = 0;
//     }
//   }
//
//   void _incrementCounter({required String type}) {
//     // 1. RESET SILANG KHUSUS WAJAH
//     bool isFaceViolation = ["NO_FACE", "MULTIPLE_FACES", "LOOK_DOWN", "LOOK_UP", "LOOK_LEFT", "LOOK_RIGHT"].contains(type);
//
//     if (isFaceViolation) {
//       if (type != "NO_FACE") _noFaceCounter = 0;
//       if (type != "MULTIPLE_FACES") _multipleFaceCounter = 0;
//       if (type != "LOOK_DOWN") _lookDownCounter = 0;
//       if (type != "LOOK_UP") _lookUpCounter = 0;
//       if (type != "LOOK_LEFT") _lookLeftCounter = 0;
//       if (type != "LOOK_RIGHT") _lookRightCounter = 0;
//     }
//
//     // 2. EKSEKUSI PENAMBAHAN DOSA
//     switch (type) {
//       case "DEVICE_DETECTED":
//         _deviceDetectedCounter++;
//         if (_deviceDetectedCounter >= _deviceTolerance) {
//           _deviceDetectedCounter = 0;
//           _triggerViolation("DEVICE_DETECTED", "Perangkat Terlarang", "Sistem melihat HP atau Laptop tambahan.");
//         }
//         break;
//       case "BOOK_DETECTED":
//         _bookDetectedCounter++;
//         if (_bookDetectedCounter >= _bookTolerance) {
//           _bookDetectedCounter = 0;
//           _triggerViolation("BOOK_DETECTED", "Buku Terdeteksi", "Harap jauhkan buku dari pandangan kamera.");
//         }
//         break;
//       case "NO_FACE":
//         _noFaceCounter++;
//         if (_noFaceCounter >= _noFaceTolerance) _triggerViolation("NO_FACE", "Wajah Tidak Terdeteksi", "Wajah Anda keluar dari area kamera.");
//         break;
//       case "MULTIPLE_FACES":
//         _multipleFaceCounter++;
//         if (_multipleFaceCounter >= _multipleFaceTolerance) _triggerViolation("MULTIPLE_FACES", "Peringatan Joki", "Terdeteksi lebih dari satu orang di layar.");
//         break;
//       case "LOOK_DOWN":
//         _lookDownCounter++;
//         if (_lookDownCounter >= _lookDownTolerance) _triggerViolation("LOOK_DOWN", "Aktivitas Mencurigakan", "Anda menunduk sangat lama.");
//         break;
//       case "LOOK_UP":
//         _lookUpCounter++;
//         if (_lookUpCounter >= _lookUpTolerance) _triggerViolation("LOOK_UP", "Aktivitas Mencurigakan", "Anda menengadah terlalu lama.");
//         break;
//       case "LOOK_LEFT":
//         _lookLeftCounter++;
//         if (_lookLeftCounter >= _lookLeftRightTolerance) _triggerViolation("LOOK_LEFT", "Toleh Kiri Terdeteksi", "Anda menoleh ke kiri terlalu lama.");
//         break;
//       case "LOOK_RIGHT":
//         _lookRightCounter++;
//         if (_lookRightCounter >= _lookLeftRightTolerance) _triggerViolation("LOOK_RIGHT", "Toleh Kanan Terdeteksi", "Anda menoleh ke kanan terlalu lama.");
//         break;
//     }
//   }
//
//   Future<void> _triggerViolation(String type, String title, String message) async {
//     isPaused = true;
//     _resetCounters();
//
//     String? photoUrl = await _captureEvidence(type);
//     onViolationDetected(type, title, message, photoUrl);
//   }
//
//   Future<String?> _captureEvidence(String violationType) async {
//     if (_cameraController == null || !_cameraController!.value.isInitialized) return null;
//
//     try {
//       await _cameraController!.stopImageStream();
//       final XFile photo = await _cameraController!.takePicture();
//
//       _cameraController!.startImageStream((CameraImage image) {
//         if (!isPaused) processCameraImage(image, _cameraController!.description, _cameraController!);
//       });
//
//       final Directory tempDir = await getTemporaryDirectory();
//       final String targetPath = '${tempDir.path}/violation_${DateTime.now().millisecondsSinceEpoch}.jpg';
//
//       final XFile? compressedImage = await FlutterImageCompress.compressAndGetFile(
//         photo.path,
//         targetPath,
//         quality: 40,
//         minWidth: 480,
//         minHeight: 640,
//       );
//
//       if (compressedImage == null) return null;
//
//       final String timestamp = DateTime.now().millisecondsSinceEpoch.toString();
//       final String uploadPath = 'exam_violations/$schoolId/$examId/${examResultId}_$timestamp.jpg';
//
//       final TaskSnapshot? snapshot = await StorageService.uploadFileData(path: uploadPath, file: File(compressedImage.path));
//
//       if (snapshot != null) {
//         final String downloadUrl = await snapshot.ref.getDownloadURL();
//         if (File(photo.path).existsSync()) File(photo.path).deleteSync();
//         if (File(compressedImage.path).existsSync()) File(compressedImage.path).deleteSync();
//         return downloadUrl;
//       }
//       return null;
//     } catch (e) {
//       debugPrint("Gagal mengambil bukti foto: $e");
//       try {
//         if (!_cameraController!.value.isStreamingImages) {
//           _cameraController!.startImageStream((CameraImage image) {
//             if (!isPaused) processCameraImage(image, _cameraController!.description, _cameraController!);
//           });
//         }
//       } catch (_) {}
//       return null;
//     }
//   }
//
//   void _resetCounters() {
//     _noFaceCounter = 0;
//     _multipleFaceCounter = 0;
//     _lookDownCounter = 0;
//     _lookUpCounter = 0;
//     _lookLeftCounter = 0;
//     _lookRightCounter = 0;
//   }
//
//   void dispose() async {
//     _faceDetector?.close();
//     _objectDetector?.stop(); // Safely calls the package's internal dispose()
//     _isInitialized = false;
//   }
// }
