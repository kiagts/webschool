import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_litert/flutter_litert.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/isolate/frame_request.dart';
import 'package:skulhub/utils/isolate/isolate_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:universal_platform/universal_platform.dart';

// =======================================================================
// 🔧 KONFIGURASI MODEL, KEYAKINAN (50%), JARAK HP, & SUDUT FOKUS WAJAH
// =======================================================================
const String kYoloModelAssetPath = 'assets/models/yolo26n_int8.tflite';

const List<String> kForbiddenDeviceLabels = [
  'cell phone',
  'remote',
];

const double kMinDeviceConfidence = 0.50;
const double kMinPersonConfidence = 0.40;

const double kMinDeviceBoxArea = 0.14;
const double kMinDeviceDimension = 0.38;
const double kMinPersonBoxArea = 0.20;

const double kMaxHeadYawAngle = 22.0;
const double kMaxHeadPitchAngle = 20.0;
const double kMaxHeadRollAngle = 28.0;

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
// ⚡ 1. FUNGSI PEKERJA LATAR BELAKANG YOLO (SINGLE-PASS TENSOR + FAST NMS)
// =======================================================================
void yoloProctoringWorkerEntry(SendPort mainSendPort) {
  final port = ReceivePort();
  mainSendPort.send(port.sendPort);

  CompiledModel? yoloModel;

  const int inputSize = 640;
  final Float32List reusableInputBuffer = Float32List(1 * inputSize * inputSize * 3);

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

  // Hanya indeks kelas yang relevan: 0 ('person'), 65 ('remote'), 67 ('cell phone')
  const List<int> targetClassIndices = [0, 65, 67];

  double calculateIoU(Rect a, Rect b) {
    final Rect intersection = a.intersect(b);
    if (intersection.width <= 0 || intersection.height <= 0) return 0.0;
    final double areaIntersection = intersection.width * intersection.height;
    return areaIntersection / ((a.width * a.height) + (b.width * b.height) - areaIntersection);
  }

  bool isCloseEnoughToScreen(String label, double width, double height) {
    final double boxArea = width * height;
    final double maxSide = math.max(width, height);

    if (kForbiddenDeviceLabels.contains(label)) {
      return boxArea >= kMinDeviceBoxArea || maxSide >= kMinDeviceDimension;
    } else if (label == 'person') {
      return boxArea >= kMinPersonBoxArea;
    }
    return false;
  }

  port.listen((message) async {
    if (message is List && message.length == 2 && message[0] is RootIsolateToken) {
      BackgroundIsolateBinaryMessenger.ensureInitialized(message[0] as RootIsolateToken);
      final Uint8List modelBytes = message[1] as Uint8List;

      try {
        yoloModel = CompiledModel.fromBuffer(
          modelBytes,
          accelerators: {
            Accelerator.npu,
            if (!Platform.isIOS && !Platform.isMacOS) Accelerator.gpu,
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
          debugPrint("❌ Gagal memuat model YOLO di Isolate: $err");
          mainSendPort.send(false);
        }
      }
      return;
    }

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

        // ⚡ SINGLE-PASS RESIZE + ROTATE + NORMALIZE KE FLOAT32 TENSOR (TANPA ALLOCATE IMG.IMAGE)
        int outIdx = 0;
        const double inv255 = 1.0 / 255.0;

        if (format == 'yuv420') {
          final Uint8List yPlane = planes[0];
          final Uint8List uPlane = planes[1];
          final Uint8List vPlane = planes[2];

          for (int ty = 0; ty < inputSize; ty++) {
            for (int tx = 0; tx < inputSize; tx++) {
              final int srcX;
              final int srcY;
              if (isAndroid) {
                // Rotate 270 deg clockwise: (tx, ty) in 640x640 -> (srcX, srcY) in width x height
                srcX = ((inputSize - 1 - ty) * width) ~/ inputSize;
                srcY = (tx * height) ~/ inputSize;
              } else {
                srcX = (tx * width) ~/ inputSize;
                srcY = (ty * height) ~/ inputSize;
              }

              final int yVal = yPlane[srcY * yRowStride + srcX];
              final int uvIndex = (srcY >> 1) * uvRowStride + (srcX >> 1) * uvPixelStride;
              final int uVal = uPlane[uvIndex] - 128;
              final int vVal = vPlane[uvIndex] - 128;

              int r = (yVal + ((359 * vVal) >> 8)).clamp(0, 255);
              int g = (yVal - ((88 * uVal + 183 * vVal) >> 8)).clamp(0, 255);
              int b = (yVal + ((454 * uVal) >> 8)).clamp(0, 255);

              reusableInputBuffer[outIdx++] = r * inv255;
              reusableInputBuffer[outIdx++] = g * inv255;
              reusableInputBuffer[outIdx++] = b * inv255;
            }
          }
        } else if (format == 'bgra8888') {
          final Uint8List bgra = planes[0];
          final int rowStride = yRowStride;

          for (int ty = 0; ty < inputSize; ty++) {
            for (int tx = 0; tx < inputSize; tx++) {
              final int srcX;
              final int srcY;
              if (!isAndroid) {
                // Rotate 90 deg clockwise
                srcX = (ty * width) ~/ inputSize;
                srcY = ((inputSize - 1 - tx) * height) ~/ inputSize;
              } else {
                srcX = (tx * width) ~/ inputSize;
                srcY = (ty * height) ~/ inputSize;
              }

              final int pOffset = srcY * rowStride + (srcX << 2);
              final int b = bgra[pOffset];
              final int g = bgra[pOffset + 1];
              final int r = bgra[pOffset + 2];

              reusableInputBuffer[outIdx++] = r * inv255;
              reusableInputBuffer[outIdx++] = g * inv255;
              reusableInputBuffer[outIdx++] = b * inv255;
            }
          }
        } else {
          replyPort.send(<Map<String, dynamic>>[]);
          return;
        }

        final outputs = yoloModel!.run([reusableInputBuffer]);
        final Float32List flatOutput = outputs[0];

        final List<CompetitionDetectionResult> rawDetections = [];
        final bool isEndToEndFormat = (flatOutput.length == 300 * 6);

        if (isEndToEndFormat) {
          for (int i = 0; i < 300; i++) {
            final int baseIdx = i * 6;
            final double score = flatOutput[baseIdx + 4];
            if (score < kMinPersonConfidence) continue;

            final int classIdx = flatOutput[baseIdx + 5].round();
            if (classIdx >= 0 && classIdx < yoloClasses.length) {
              final String label = yoloClasses[classIdx];
              final bool isDevice = kForbiddenDeviceLabels.contains(label);
              if (!isDevice && label != 'person') continue;

              final double minConfidence = isDevice ? kMinDeviceConfidence : kMinPersonConfidence;
              if (score >= minConfidence) {
                double x1 = flatOutput[baseIdx + 0];
                double y1 = flatOutput[baseIdx + 1];
                double x2 = flatOutput[baseIdx + 2];
                double y2 = flatOutput[baseIdx + 3];

                if (x2 > 2.0 || y2 > 2.0) {
                  x1 /= inputSize;
                  y1 /= inputSize;
                  x2 /= inputSize;
                  y2 /= inputSize;
                }

                final double nWidth = (x2 - x1).abs();
                final double nHeight = (y2 - y1).abs();

                if (!isCloseEnoughToScreen(label, nWidth, nHeight)) continue;

                final double nXCenter = x1 + (nWidth / 2);
                final double mirroredXCenter = 1.0 - nXCenter;
                final double left = mirroredXCenter - (nWidth / 2);

                rawDetections.add(
                  CompetitionDetectionResult(
                    rect: Rect.fromLTWH(left, y1, nWidth, nHeight),
                    label: label,
                    confidence: score,
                  ),
                );
              }
            }
          }
        } else {
          // ⚡ HANYA PERIKSA BARIS KELAS TARGET (26x LEBIH CEPAT DARI LOOP 80 KELAS)
          for (int col = 0; col < 8400; col++) {
            double maxScore = 0;
            int bestClassIdx = -1;

            for (int k = 0; k < targetClassIndices.length; k++) {
              final int cIdx = targetClassIndices[k];
              final double score = flatOutput[((cIdx + 4) * 8400) + col];
              if (score > maxScore) {
                maxScore = score;
                bestClassIdx = cIdx;
              }
            }

            if (bestClassIdx != -1) {
              final String label = yoloClasses[bestClassIdx];
              final bool isDevice = bestClassIdx != 0;
              final double minConfidence = isDevice ? kMinDeviceConfidence : kMinPersonConfidence;

              if (maxScore >= minConfidence) {
                final double rawX = flatOutput[(0 * 8400) + col];
                final double rawY = flatOutput[(1 * 8400) + col];
                final double rawW = flatOutput[(2 * 8400) + col];
                final double rawH = flatOutput[(3 * 8400) + col];

                final double nXCenter = rawX > 2.0 ? rawX / inputSize : rawX;
                final double nYCenter = rawY > 2.0 ? rawY / inputSize : rawY;
                final double nWidth = rawW > 2.0 ? rawW / inputSize : rawW;
                final double nHeight = rawH > 2.0 ? rawH / inputSize : rawH;

                if (!isCloseEnoughToScreen(label, nWidth, nHeight)) continue;

                final double mirroredXCenter = 1.0 - nXCenter;
                final double left = mirroredXCenter - (nWidth / 2);
                final double top = nYCenter - (nHeight / 2);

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
        }

        final Map<String, List<CompetitionDetectionResult>> grouped = {};
        for (var d in rawDetections) {
          grouped.putIfAbsent(d.label, () => []).add(d);
        }

        final List<Map<String, dynamic>> finalResults = [];
        grouped.forEach((label, boxes) {
          boxes.sort((a, b) => b.confidence.compareTo(a.confidence));
          final List<CompetitionDetectionResult> selectedBoxes = [];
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
// ⚡ 2. KELAS UTAMA PROCTORING (YOLO + ML KIT FACE DETECTION + VERIFICATION)
// =======================================================================
class CompetitionProctoringHelper {
  bool _isInitialized = false;
  bool isPaused = false;

  final String schoolId;
  final String examId;
  final String examResultId;
  final int sensorOrientation;
  final CameraLensDirection lensDirection;

  // 🔹 EMBEDDING REFERENSI UNTUK VERIFIKASI IDENTITAS BACKGROUND
  final List<double> referenceEmbedding;

  // 🔹 TRACKER IDENTITAS (OPTIMASI PERSISTENT ISOLATE & COOLDOWN)
  int _failedMatchCount = 0;
  bool _isVerifyingIdentity = false;
  int? _verifiedTrackingId;
  DateTime? _lastIdentityCheckAt;
  IsolateHelper? _faceIsolateHelper;
  bool _faceIsolateReady = false;
  Uint8List? _cachedNv21Buffer;

  DateTime? _noFaceSince;
  DateTime? _multipleFaceSince;

  int _unfocusedFrameCount = 0;
  bool _currentlyFocused = true;

  final Function(String type, String title, String message, String? photoUrl) onViolationDetected;
  final Future<Uint8List?> Function() capturePhotoCallback;
  final Function(List<CompetitionDetectionResult> detections)? onDetectionsUpdated;
  final Function(bool isFocused, String reason)? onFocusStateChanged;
  final Function(Uint8List imageBytes)? onBackgroundFaceVerified;

  Isolate? _isolate;
  SendPort? _isolateSendPort;
  ReceivePort? _receivePort;
  Completer<List<dynamic>>? _frameCompleter;

  FaceDetector? _faceDetector;

  CompetitionProctoringHelper({
    required this.schoolId,
    required this.examId,
    required this.examResultId,
    required this.onViolationDetected,
    required this.capturePhotoCallback,
    this.sensorOrientation = 270,
    this.lensDirection = CameraLensDirection.front,
    this.referenceEmbedding = const [],
    this.onDetectionsUpdated,
    this.onFocusStateChanged,
    this.onBackgroundFaceVerified,
  });

  Future<void> initialize() async {
    if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) return;

    try {
      _faceDetector = FaceDetector(
        options: FaceDetectorOptions(
          performanceMode: FaceDetectorMode.fast,
          enableTracking: true,
          enableContours: false,
          enableLandmarks: false,
          enableClassification: false,
          minFaceSize: 0.15,
        ),
      );

      final ByteData modelData = await rootBundle.load(kYoloModelAssetPath);
      final Uint8List modelBytes = modelData.buffer.asUint8List();

      _receivePort = ReceivePort();
      _isolate = await Isolate.spawn(yoloProctoringWorkerEntry, _receivePort!.sendPort);

      final Completer<bool> initCompleter = Completer<bool>();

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

      if (referenceEmbedding.isNotEmpty) {
        _initFaceVerificationIsolate();
      }

      debugPrint("✅ CompetitionProctoringHelper: YOLO + ML Kit Face Detector Initialized ($_isInitialized)");
    } catch (e) {
      debugPrint("❌ CompetitionProctoringHelper Error Initializing: $e");
    }
  }

  Future<void> _initFaceVerificationIsolate() async {
    if (_faceIsolateReady || _faceIsolateHelper != null) return;
    try {
      final helper = IsolateHelper();
      final modelData = await rootBundle.load('assets/models/mobilefacenet.tflite');
      await helper.init(
        interpreterBytes: modelData.buffer.asUint8List(),
        rootIsolateToken: RootIsolateToken.instance!,
      );
      _faceIsolateHelper = helper;
      _faceIsolateReady = true;
    } catch (e) {
      debugPrint("⚠️ Gagal menyiapkan persistent Face Isolate: $e");
    }
  }

  void resume() {
    isPaused = false;
    _resetCounters();
    _updateFocusState(true, '');
    debugPrint("▶️ CompetitionProctoringHelper: AI Resumed.");
  }

  // =======================================================================
  // --- INFERENSI FRAME KAMERA (PARALEL YOLO + ML KIT) ---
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

      final results = await Future.wait([
        _frameCompleter!.future,
        _detectFacesWithMlKit(cameraImage),
      ]);

      final List<dynamic> rawResults = results[0] as List<dynamic>;
      final List<Face> faces = results[1] as List<Face>;

      final List<CompetitionDetectionResult> finalDetections = rawResults.map((e) {
        final Map<String, dynamic> data = e as Map<String, dynamic>;
        return CompetitionDetectionResult(
          label: data['label'],
          confidence: data['confidence'],
          rect: Rect.fromLTWH(data['left'], data['top'], data['width'], data['height']),
        );
      }).toList();

      _evaluateFaceFocus(faces);
      onDetectionsUpdated?.call(finalDetections);
      await _evaluateViolations(finalDetections, faces);

      // 🔹 VERIFIKASI WAJAH BACKGROUND (DENGAN PERSISTENT ISOLATE & COOLDOWN)
      if (referenceEmbedding.isNotEmpty && _currentlyFocused && faces.isNotEmpty && !_isVerifyingIdentity) {
        Face primaryFace = faces.first;
        if (faces.length > 1) {
          primaryFace = faces.reduce((a, b) => (a.boundingBox.width * a.boundingBox.height) >= (b.boundingBox.width * b.boundingBox.height) ? a : b);
        }

        final currentTrackingId = primaryFace.trackingId;
        if (currentTrackingId == null || currentTrackingId != _verifiedTrackingId) {
          final now = DateTime.now();
          if (_lastIdentityCheckAt == null || now.difference(_lastIdentityCheckAt!).inMilliseconds >= 2500) {
            _lastIdentityCheckAt = now;
            _verifyIdentityInBackground(cameraImage, primaryFace, currentTrackingId);
          }
        }
      }
    } catch (e) {
      debugPrint("❌ Error Proses Kamera: $e");
    }
  }

  Future<void> _verifyIdentityInBackground(CameraImage image, Face face, int? trackingId) async {
    _isVerifyingIdentity = true;
    try {
      if (!_faceIsolateReady || _faceIsolateHelper == null) {
        await _initFaceVerificationIsolate();
      }
      if (_faceIsolateHelper == null) return;

      final response = await _faceIsolateHelper!.sendAndWait(
        FrameRequest(
          image: image,
          face: face,
          referenceEmbedding: referenceEmbedding,
          sensorOrientation: sensorOrientation,
          lensDirection: lensDirection,
        ),
      );

      if (response.success && response.similarityScore >= 0.50) {
        if (trackingId != null) {
          _verifiedTrackingId = trackingId;
        }
        _failedMatchCount = 0;

        if (response.imageBytes != null) {
          onBackgroundFaceVerified?.call(response.imageBytes!);
        }
      } else {
        _failedMatchCount++;
        debugPrint("⚠️ Wajah tidak cocok! (Percobaan $_failedMatchCount/10)");

        if (_failedMatchCount >= 10) {
          _failedMatchCount = 0;
          await _triggerViolation(
            "UNAUTHORIZED_PERSON",
            "Identitas Tidak Cocok",
            "Sistem mendeteksi bahwa orang yang mengerjakan misi bukanlah pemilik akun yang sah.",
          );
        }
      }
    } catch (e) {
      debugPrint("Error Identity Verification Background: $e");
    } finally {
      _isVerifyingIdentity = false;
    }
  }

  // =======================================================================
  // --- ML KIT FACE DETECTION & KONVERSI INPUT IMAGE ---
  // =======================================================================
  Future<List<Face>> _detectFacesWithMlKit(CameraImage image) async {
    if (_faceDetector == null) return const [];
    try {
      final InputImage? inputImage = _buildInputImage(image);
      if (inputImage == null) return const [];
      return await _faceDetector!.processImage(inputImage);
    } catch (e) {
      return const [];
    }
  }

  InputImage? _buildInputImage(CameraImage image) {
    final rotation = InputImageRotationValue.fromRawValue(sensorOrientation) ?? InputImageRotation.rotation270deg;

    if (UniversalPlatform.isIOS) {
      return InputImage.fromBytes(
        bytes: image.planes[0].bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.bgra8888,
          bytesPerRow: image.planes[0].bytesPerRow,
        ),
      );
    }

    if (UniversalPlatform.isAndroid) {
      final Uint8List nv21Bytes = _yuv420ToNv21(image);
      return InputImage.fromBytes(
        bytes: nv21Bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.nv21,
          bytesPerRow: image.width,
        ),
      );
    }
    return null;
  }

  Uint8List _yuv420ToNv21(CameraImage image) {
    final int width = image.width;
    final int height = image.height;
    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final Uint8List yBuffer = yPlane.bytes;
    final Uint8List uBuffer = uPlane.bytes;
    final Uint8List vBuffer = vPlane.bytes;

    final int numPixels = width * height + (width * height ~/ 2);
    if (_cachedNv21Buffer == null || _cachedNv21Buffer!.length != numPixels) {
      _cachedNv21Buffer = Uint8List(numPixels);
    }
    final Uint8List nv21 = _cachedNv21Buffer!;

    int idY = 0;
    final int yRowStride = yPlane.bytesPerRow;
    final int yPixelStride = yPlane.bytesPerPixel ?? 1;

    if (yRowStride == width && yPixelStride == 1) {
      nv21.setRange(0, width * height, yBuffer);
    } else {
      for (int y = 0; y < height; y++) {
        final int yOffset = y * yRowStride;
        for (int x = 0; x < width; x++) {
          nv21[idY++] = yBuffer[yOffset + x * yPixelStride];
        }
      }
    }

    int idUV = width * height;
    final int uvRowStride = uPlane.bytesPerRow;
    final int uvPixelStride = uPlane.bytesPerPixel ?? 2;
    final int uvWidth = width ~/ 2;
    final int uvHeight = height ~/ 2;

    for (int y = 0; y < uvHeight; y++) {
      final int uvOffset = y * uvRowStride;
      for (int x = 0; x < uvWidth; x++) {
        final int bufferIndex = uvOffset + (x * uvPixelStride);
        nv21[idUV++] = vBuffer[bufferIndex];
        nv21[idUV++] = uBuffer[bufferIndex];
      }
    }
    return nv21;
  }

  void _evaluateFaceFocus(List<Face> faces) {
    if (isPaused) return;

    if (faces.isEmpty) {
      _unfocusedFrameCount++;
      if (_unfocusedFrameCount >= 2) {
        _updateFocusState(
          false,
          "Wajah tidak terdeteksi di kamera. Harap posisikan wajah Anda di depan layar.",
        );
      }
      return;
    }

    Face primaryFace = faces.first;
    if (faces.length > 1) {
      primaryFace = faces.reduce(
        (a, b) => (a.boundingBox.width * a.boundingBox.height) >= (b.boundingBox.width * b.boundingBox.height) ? a : b,
      );
    }

    final double yaw = (primaryFace.headEulerAngleY ?? 0.0).abs();
    final double pitch = (primaryFace.headEulerAngleX ?? 0.0).abs();
    final double roll = (primaryFace.headEulerAngleZ ?? 0.0).abs();

    if (yaw > kMaxHeadYawAngle || pitch > kMaxHeadPitchAngle || roll > kMaxHeadRollAngle) {
      _unfocusedFrameCount++;
      if (_unfocusedFrameCount >= 2) {
        _updateFocusState(
          false,
          "Anda terdeteksi tidak fokus / menoleh dari layar. Harap menghadap lurus ke layar untuk membuka soal.",
        );
      }
    } else {
      _unfocusedFrameCount = 0;
      _updateFocusState(true, '');
    }
  }

  void _updateFocusState(bool isFocused, String reason) {
    if (_currentlyFocused != isFocused) {
      _currentlyFocused = isFocused;
      onFocusStateChanged?.call(isFocused, reason);
    } else if (!isFocused) {
      onFocusStateChanged?.call(false, reason);
    }
  }

  Future<void> _evaluateViolations(List<CompetitionDetectionResult> finalDetections, List<Face> faces) async {
    bool isDeviceDetectedInThisFrame = false;
    int yoloPersonCount = 0;

    for (var detection in finalDetections) {
      if (kForbiddenDeviceLabels.contains(detection.label) && detection.confidence >= kMinDeviceConfidence) {
        isDeviceDetectedInThisFrame = true;
      } else if (detection.label == 'person') {
        yoloPersonCount++;
      }
    }

    if (isDeviceDetectedInThisFrame) {
      await _triggerViolation(
        "DEVICE_DETECTED",
        "Perangkat Terlarang",
        "Sistem mendeteksi keberadaan perangkat yang tidak diizinkan di dekat layar.",
      );
      return;
    }

    final now = DateTime.now();

    final bool noPersonPresent = faces.isEmpty && yoloPersonCount == 0;
    final bool multiplePeoplePresent = faces.length > 1 || yoloPersonCount > 1;

    if (noPersonPresent) {
      if (_noFaceSince == null) {
        _noFaceSince = now;
      } else if (now.difference(_noFaceSince!).inSeconds >= 60) {
        _noFaceSince = null;
        await _triggerViolation(
          "NO_FACE",
          "Wajah Tidak Terdeteksi",
          "Sistem kehilangan pelacakan wajah Anda lebih dari 60 detik.",
        );
        return;
      }
    } else {
      _noFaceSince = null;
    }

    if (multiplePeoplePresent) {
      if (_multipleFaceSince == null) {
        _multipleFaceSince = now;
      } else if (now.difference(_multipleFaceSince!).inSeconds >= 30) {
        _multipleFaceSince = null;
        await _triggerViolation(
          "MULTIPLE_FACES",
          AppHelper.translate("suspicious_activity"),
          "Sistem mendeteksi kehadiran orang lain. Harap kerjakan ujian Anda sendiri.",
        );
        return;
      }
    } else {
      _multipleFaceSince = null;
    }
  }

  Future<void> _triggerViolation(String type, String title, String message) async {
    isPaused = true;
    _resetCounters();
    _updateFocusState(true, '');

    final Uint8List? rawScreenshotBytes = await capturePhotoCallback();
    final String? photoUrl = await _uploadEvidenceBytes(rawScreenshotBytes);

    onViolationDetected(type, title, message, photoUrl);
  }

  Future<String?> _uploadEvidenceBytes(Uint8List? imageBytes) async {
    if (imageBytes == null) return null;
    try {
      final Directory tempDir = await getTemporaryDirectory();
      final int nowMs = DateTime.now().millisecondsSinceEpoch;
      final String rawPath = '${tempDir.path}/raw_violation_$nowMs.jpg';
      final File rawFile = File(rawPath);
      await rawFile.writeAsBytes(imageBytes, flush: true);

      final String targetPath = '${tempDir.path}/violation_$nowMs.jpg';
      final XFile? compressedImage = await FlutterImageCompress.compressAndGetFile(
        rawFile.path,
        targetPath,
        quality: 35,
        minWidth: 480,
        minHeight: 640,
      );

      if (compressedImage == null) {
        if (rawFile.existsSync()) rawFile.deleteSync();
        return null;
      }

      final String uploadPath = 'exam_violations/$schoolId/$examId/${examResultId}_$nowMs.jpg';
      final TaskSnapshot? snapshot = await StorageService.uploadFileData(
        path: uploadPath,
        file: File(compressedImage.path),
      );

      if (rawFile.existsSync()) rawFile.deleteSync();
      final File compFile = File(compressedImage.path);
      if (compFile.existsSync()) compFile.deleteSync();

      if (snapshot != null) {
        return await snapshot.ref.getDownloadURL();
      }
      return null;
    } catch (e) {
      debugPrint('❌ CompetitionProctoringHelper: Gagal mengupload bukti foto - $e');
      return null;
    }
  }

  void _resetCounters() {
    _noFaceSince = null;
    _multipleFaceSince = null;
    _unfocusedFrameCount = 0;
    _failedMatchCount = 0;
    _verifiedTrackingId = null;
  }

  void dispose() {
    _isInitialized = false;
    isPaused = true;
    if (_frameCompleter != null && !_frameCompleter!.isCompleted) {
      _frameCompleter!.complete(<dynamic>[]);
    }
    _cachedNv21Buffer = null;
    _faceIsolateHelper?.dispose();
    _faceIsolateHelper = null;
    _faceIsolateReady = false;
    _faceDetector?.close();
    _faceDetector = null;
    _receivePort?.close();
    _isolate?.kill(priority: Isolate.immediate);
    _isolateSendPort = null;
    _isolate = null;
  }
}
