import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
class CompetitionDetectionResult {
  final Rect rect;
  final String label;
  final double confidence;

  CompetitionDetectionResult({
    required this.rect,
    required this.label,
    required this.confidence,
  });
}

// =======================================================================
// ⚡ 1. FUNGSI PEKERJA LATAR BELAKANG (DENGAN NPU & GPU ACCELERATION)
// =======================================================================
void yoloProctoringWorkerEntry(SendPort mainSendPort) {
  final port = ReceivePort();
  mainSendPort.send(port.sendPort);

  CompiledModel? yoloModel;

  const int inputSize = 640;
  const List<String> yoloClasses = [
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

  double calculateIoU(Rect a, Rect b) {
    Rect intersection = a.intersect(b);
    if (intersection.width < 0 || intersection.height < 0) return 0.0;
    double areaIntersection = intersection.width * intersection.height;
    return areaIntersection / ((a.width * a.height) + (b.width * b.height) - areaIntersection);
  }

  port.listen((message) async {
    // A. INISIALISASI MODEL AI (HARDWARE ACCELERATION + FALLBACK CPU)
    if (message is List && message.length == 2 && message[0] is RootIsolateToken) {
      BackgroundIsolateBinaryMessenger.ensureInitialized(message[0] as RootIsolateToken);
      final Uint8List modelBytes = message[1] as Uint8List;

      try {
        yoloModel = CompiledModel.fromBuffer(
          modelBytes,
          accelerators: {
            Accelerator.npu,
            Accelerator.gpu,
            Accelerator.cpu,
          },
        );
        mainSendPort.send(true);
      } catch (e) {
        try {
          yoloModel = CompiledModel.fromBuffer(
            modelBytes,
            accelerators: {Accelerator.cpu},
          );
          mainSendPort.send(true);
        } catch (err) {
          debugPrint("❌ Gagal menginisialisasi model YOLO di Isolate: $err");
          mainSendPort.send(false);
        }
      }
      return;
    }

    // B. PROSES FRAME KAMERA
    if (message is List && message.length == 2 && message[0] is SendPort) {
      final SendPort replyPort = message[0] as SendPort;
      final Map<String, dynamic> params = message[1] as Map<String, dynamic>;

      if (yoloModel == null) {
        replyPort.send(<Map<String, dynamic>>[]);
        return;
      }

      try {
        final int width = params['width'];
        final int height = params['height'];
        final List<Uint8List> planes = params['planes'];
        final int yRowStride = params['yRowStride'];
        final int uvRowStride = params['uvRowStride'];
        final int uvPixelStride = params['uvPixelStride'];
        final String format = params['format'];
        final bool isAndroid = params['isAndroid'];

        img.Image? image;
        // 1. YUV to RGB Conversion
        if (format == 'yuv420') {
          image = img.Image(width: width, height: height);
          for (int y = 0; y < height; y++) {
            int pY = y * yRowStride;
            int pUV = (y >> 1) * uvRowStride;
            for (int x = 0; x < width; x++) {
              final int yValue = planes[0][pY];
              final int uValue = planes[1][pUV + (x >> 1) * uvPixelStride];
              final int vValue = planes[2][pUV + (x >> 1) * uvPixelStride];

              int r = (yValue + 1.402 * (vValue - 128)).toInt();
              int g = (yValue - 0.344136 * (uValue - 128) - 0.714136 * (vValue - 128)).toInt();
              int b = (yValue + 1.772 * (uValue - 128)).toInt();

              image.setPixelRgb(x, y, r.clamp(0, 255), g.clamp(0, 255), b.clamp(0, 255));
              pY++;
            }
          }
          if (isAndroid) image = img.copyRotate(image, angle: 270);
        } else if (format == 'bgra8888') {
          image = img.Image.fromBytes(
            width: width,
            height: height,
            bytes: planes[0].buffer,
            order: img.ChannelOrder.bgra,
          );
          if (!isAndroid) image = img.copyRotate(image, angle: 90);
        }

        if (image == null) {
          replyPort.send(<Map<String, dynamic>>[]);
          return;
        }

        // 2. Resize & Normalize
        img.Image resizedImage = img.copyResize(image, width: inputSize, height: inputSize);
        var convertedBytes = Float32List(1 * inputSize * inputSize * 3);
        var buffer = Float32List.view(convertedBytes.buffer);
        int pixelIndex = 0;
        for (var i = 0; i < inputSize; i++) {
          for (var j = 0; j < inputSize; j++) {
            var pixel = resizedImage.getPixel(j, i);
            buffer[pixelIndex++] = pixel.r / 255.0;
            buffer[pixelIndex++] = pixel.g / 255.0;
            buffer[pixelIndex++] = pixel.b / 255.0;
          }
        }

        // 3. ⚡ EKSEKUSI DI NPU/GPU
        final outputs = yoloModel!.run([convertedBytes]);
        final Float32List flatOutput = outputs[0];

        // 4. PARSER DENGAN FLAT ARRAY
        List<CompetitionDetectionResult> rawDetections = [];
        for (int col = 0; col < 8400; col++) {
          double maxScore = 0;
          int classIdx = -1;

          for (int row = 4; row < 84; row++) {
            int index = (row * 8400) + col;
            double score = flatOutput[index];

            if (score > maxScore) {
              maxScore = score;
              classIdx = row - 4;
            }
          }

          if (classIdx != -1 && classIdx < yoloClasses.length) {
            String label = yoloClasses[classIdx];
            bool isDevice = ['cell phone', 'remote'].contains(label);
            double minConfidence = isDevice ? 0.30 : 0.40;

            if (maxScore > minConfidence) {
              double rawX = flatOutput[(0 * 8400) + col];
              double rawY = flatOutput[(1 * 8400) + col];
              double rawW = flatOutput[(2 * 8400) + col];
              double rawH = flatOutput[(3 * 8400) + col];

              double nXCenter = rawX > 2.0 ? rawX / inputSize : rawX;
              double nYCenter = rawY > 2.0 ? rawY / inputSize : rawY;
              double nWidth = rawW > 2.0 ? rawW / inputSize : rawW;
              double nHeight = rawH > 2.0 ? rawH / inputSize : rawH;

              double mirroredXCenter = 1.0 - nXCenter;
              double left = mirroredXCenter - (nWidth / 2);
              double top = nYCenter - (nHeight / 2);

              rawDetections.add(
                CompetitionDetectionResult(
                  rect: Rect.fromLTWH(left, top, nWidth, nHeight),
                  label: label,
                  confidence: maxScore,
                ),
              );
            }
          }
        }

        // 5. NMS (Wasit Bounding Box)
        Map<String, List<CompetitionDetectionResult>> grouped = {};
        for (var d in rawDetections) {
          grouped.putIfAbsent(d.label, () => []).add(d);
        }

        List<Map<String, dynamic>> finalResults = [];
        grouped.forEach((label, boxes) {
          boxes.sort((a, b) => b.confidence.compareTo(a.confidence));
          List<CompetitionDetectionResult> selectedBoxes = [];
          for (var box in boxes) {
            bool shouldAdd = true;
            for (var selected in selectedBoxes) {
              if (calculateIoU(box.rect, selected.rect) > 0.45) {
                shouldAdd = false;
                break;
              }
            }
            if (shouldAdd) selectedBoxes.add(box);
          }

          for (var box in selectedBoxes) {
            finalResults.add({
              'label': box.label,
              'confidence': box.confidence,
              'left': box.rect.left,
              'top': box.rect.top,
              'width': box.rect.width,
              'height': box.rect.height,
            });
          }
        });

        replyPort.send(finalResults);
      } catch (e) {
        replyPort.send(<Map<String, dynamic>>[]);
      }
    }
  });
}

// =======================================================================
// ⚡ 2. KELAS UTAMA PROCTORING (MAIN THREAD - SINGLE RECEIVEPORT)
// =======================================================================
class CompetitionProctoringHelper {
  bool _isInitialized = false;
  bool isPaused = false;

  final String schoolId;
  final String examId;
  final String examResultId;

  DateTime? _noFaceSince;
  DateTime? _multipleFaceSince;
  DateTime? _lastDeviceSeen;

  int _deviceDetectedCounter = 0;
  final int _deviceTolerance = 2;

  final Function(String type, String title, String message, String? photoUrl) onViolationDetected;
  final Future<Uint8List?> Function() capturePhotoCallback;
  final Function(List<CompetitionDetectionResult> detections)? onDetectionsUpdated;

  Isolate? _isolate;
  SendPort? _isolateSendPort;
  ReceivePort? _receivePort;
  Completer<List<dynamic>>? _frameCompleter;

  CompetitionProctoringHelper({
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
      final ByteData modelData = await rootBundle.load('assets/models/yolo26n_int8.tflite');
      final Uint8List modelBytes = modelData.buffer.asUint8List();

      _receivePort = ReceivePort();
      _isolate = await Isolate.spawn(yoloProctoringWorkerEntry, _receivePort!.sendPort);

      final Completer<bool> initCompleter = Completer<bool>();

      // Satu listener permanen untuk inisialisasi sekaligus hasil deteksi per frame (tanpa buat ReceivePort baru)
      _receivePort!.listen((message) {
        if (message is SendPort) {
          _isolateSendPort = message;
          _isolateSendPort!.send([RootIsolateToken.instance!, modelBytes]);
        } else if (message is bool) {
          if (!initCompleter.isCompleted) {
            initCompleter.complete(message);
          }
        } else if (message is List) {
          if (_frameCompleter != null && !_frameCompleter!.isCompleted) {
            _frameCompleter!.complete(message);
          }
        }
      });

      _isInitialized = await initCompleter.future;
      debugPrint("✅ CompetitionProctoringHelper: YOLO (GPU/NPU Accelerated + Isolate) Initialized: $_isInitialized");
    } catch (e) {
      debugPrint("❌ CompetitionProctoringHelper Error Initializing: $e");
    }
  }

  void resume() {
    isPaused = false;
    _resetCounters();
    debugPrint("▶️ CompetitionProctoringHelper: AI Resumed.");
  }

  // =======================================================================
  // --- INFERENSI FRAME KAMERA ---
  // =======================================================================
  Future<void> processCameraFrame(CameraImage cameraImage) async {
    if (!_isInitialized || isPaused || _isolateSendPort == null || _receivePort == null) return;
    if (_frameCompleter != null && !_frameCompleter!.isCompleted) return;

    try {
      final params = {
        'width': cameraImage.width,
        'height': cameraImage.height,
        'planes': cameraImage.planes.map((p) => p.bytes).toList(),
        'yRowStride': cameraImage.planes[0].bytesPerRow,
        'uvRowStride': cameraImage.planes.length > 1 ? cameraImage.planes[1].bytesPerRow : 0,
        'uvPixelStride': cameraImage.planes.length > 1 ? (cameraImage.planes[1].bytesPerPixel ?? 2) : 0,
        'format': cameraImage.format.group == ImageFormatGroup.yuv420 ? 'yuv420' : 'bgra8888',
        'isAndroid': UniversalPlatform.isAndroid,
      };

      _frameCompleter = Completer<List<dynamic>>();
      _isolateSendPort!.send([_receivePort!.sendPort, params]);

      final List<dynamic> rawResults = await _frameCompleter!.future;

      final List<CompetitionDetectionResult> finalDetections = rawResults.map((e) {
        final Map<String, dynamic> data = e as Map<String, dynamic>;
        return CompetitionDetectionResult(
          label: data['label'],
          confidence: data['confidence'],
          rect: Rect.fromLTWH(data['left'], data['top'], data['width'], data['height']),
        );
      }).toList();

      onDetectionsUpdated?.call(finalDetections);
      _evaluateViolations(finalDetections);
    } catch (e) {
      debugPrint("❌ Error Proses Kamera Isolate: $e");
    }
  }

  // =======================================================================
  // --- EVALUASI PELANGGARAN ---
  // =======================================================================
  void _evaluateViolations(List<CompetitionDetectionResult> finalDetections) {
    bool isDeviceDetectedInThisFrame = false;
    int personCount = 0;

    for (var detection in finalDetections) {
      double boxArea = detection.rect.width * detection.rect.height;

      if (['cell phone', 'remote'].contains(detection.label)) {
        if (boxArea >= 0.15) {
          isDeviceDetectedInThisFrame = true;
        }
      } else if (detection.label == 'person') {
        if (boxArea >= 0.20) {
          personCount++;
        }
      }
    }

    final now = DateTime.now();

    if (isDeviceDetectedInThisFrame) {
      _deviceDetectedCounter++;
      _lastDeviceSeen = now;

      if (_deviceDetectedCounter >= _deviceTolerance) {
        _deviceDetectedCounter = 0;
        _lastDeviceSeen = null;
        _triggerViolation(
          "DEVICE_DETECTED",
          "Perangkat Terlarang",
          "Sistem mendeteksi keberadaan perangkat yang tidak diizinkan.",
        );
      }
    } else {
      if (_lastDeviceSeen != null && now.difference(_lastDeviceSeen!).inSeconds >= 5) {
        _deviceDetectedCounter = 0;
        _lastDeviceSeen = null;
      }
    }

    if (personCount == 0) {
      if (_noFaceSince == null) {
        _noFaceSince = now;
      } else if (now.difference(_noFaceSince!).inSeconds >= 60) {
        _triggerViolation(
          "NO_FACE",
          "Wajah Tidak Terdeteksi",
          "Sistem kehilangan pelacakan wajah Anda.",
        );
        _noFaceSince = null;
      }
    } else {
      _noFaceSince = null;
    }

    if (personCount > 1) {
      if (_multipleFaceSince == null) {
        _multipleFaceSince = now;
      } else if (now.difference(_multipleFaceSince!).inSeconds >= 30) {
        _triggerViolation(
          "MULTIPLE_FACES",
          "Aktivitas Mencurigakan",
          "Sistem mendeteksi kehadiran orang lain. Harap kerjakan ujian Anda sendiri.",
        );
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
      debugPrint('❌ CompetitionProctoringHelper: Gagal mengambil/mengupload bukti foto - $e');
      return null;
    }
  }

  void _resetCounters() {
    _noFaceSince = null;
    _multipleFaceSince = null;
    _deviceDetectedCounter = 0;
    _lastDeviceSeen = null;
  }

  void dispose() {
    _isInitialized = false;
    isPaused = true;
    if (_frameCompleter != null && !_frameCompleter!.isCompleted) {
      _frameCompleter!.complete(<dynamic>[]);
    }
    _receivePort?.close();
    _isolate?.kill(priority: Isolate.immediate);
    _isolateSendPort = null;
    _isolate = null;
  }
}
