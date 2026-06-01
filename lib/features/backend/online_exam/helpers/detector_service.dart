// import 'dart:async';
// import 'package:camera/camera.dart';
// import 'package:flutter/foundation.dart';
// import 'package:object_detection/object_detection.dart';
//
// class Detector {
//   late final ObjectDetector _detector;
//   bool _isReady = false;
//   bool _isProcessing = false;
//
//   final StreamController<Map<String, dynamic>> resultsStream = StreamController<Map<String, dynamic>>();
//
//   Detector._();
//
//   static Future<Detector> start() async {
//     final instance = Detector._();
//
//     try {
//       // Mencoba mode auto (GPU untuk iOS, XNNPACK/Auto untuk Android)
//       instance._detector = await ObjectDetector.create(
//         performanceConfig: PerformanceConfig.auto(),
//         model: ObjectDetectionModel.efficientDetLite2,
//       );
//     } catch (e) {
//       debugPrint("Gagal menggunakan mode Auto, beralih ke CPU murni: $e");
//
//       // Fallback: Mode CPU dasar jika hardware pengguna bermasalah
//       instance._detector = await ObjectDetector.create(
//         performanceConfig: PerformanceConfig.disabled,
//         model: ObjectDetectionModel.efficientDetLite2,
//       );
//     }
//
//     instance._isReady = true;
//     return instance;
//   }
//
//   void processFrame(CameraImage cameraImage, {int sensorOrientation = 0}) async {
//     // Drop frames if the detector is busy to prevent memory bottlenecks
//     if (!_isReady || _isProcessing) return;
//     _isProcessing = true;
//
//     final preProcessStart = DateTime.now().millisecondsSinceEpoch;
//
//     try {
//       // detectFromCameraImage automatically runs in a background isolate
//       final detections = await _detector.detectFromCameraImage(
//         cameraImage,
//         options: const ObjectDetectorOptions(
//           scoreThreshold: 0.6, // Batas akurasi 60%
//         ),
//         maxDim: 640, // Downscale to save memory and CPU
//       );
//
//       final totalElapsedTime = DateTime.now().millisecondsSinceEpoch - preProcessStart;
//
//       resultsStream.add({
//         "recognitions": detections,
//         "stats": <String, String>{
//           'Total prediction time:': totalElapsedTime.toString(),
//           'Frame': '${cameraImage.width} X ${cameraImage.height}',
//         },
//       });
//     } catch (e) {
//       debugPrint("Detector processing error: $e");
//     } finally {
//       _isProcessing = false; // Release lock for the next frame
//     }
//   }
//
//   Future<void> stop() async {
//     _isReady = false;
//     await _detector.dispose();
//     await resultsStream.close();
//   }
// }
