import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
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
// 🔧 PILIHAN MODEL EFFICIENTDET-LITE (TANPA YOLO)
// =======================================================================
enum CompetitionEfficientDetVariant {
  /// EfficientDet-Lite0 (Input 320x320 - Sangat Cepat ~30-37ms di CPU)
  lite0(
    assetPath: 'assets/models/efficientdet_lite0.tflite',
    inputSize: 320,
    displayName: 'EfficientDet-Lite0 (320x320)',
  ),

  /// EfficientDet-Lite2 (Input 448x448 - Akurasi Lebih Tinggi ~60-69ms di CPU)
  lite2(
    assetPath: 'assets/models/efficientdet_lite2.tflite',
    inputSize: 448,
    displayName: 'EfficientDet-Lite2 (448x448)',
  );

  final String assetPath;
  final int inputSize;
  final String displayName;

  const CompetitionEfficientDetVariant({
    required this.assetPath,
    required this.inputSize,
    required this.displayName,
  });
}

// 👉 UBAH KONSTANTA INI UNTUK MENGGANTI DEFAULT MODEL DENGAN MUDAH:
// Pilihan: CompetitionEfficientDetVariant.lite0 (Default) atau CompetitionEfficientDetVariant.lite2
const CompetitionEfficientDetVariant kDefaultCompetitionDetectorModel = CompetitionEfficientDetVariant.lite0;

const List<String> kForbiddenDeviceLabels = [
  'cell phone',
];

// Kalibrasi lapangan anti false-positive:
// - Confidence diperketat agar benda jauh/persegi tidak dikira HP
// - Ukuran kotak diperbesar agar HP & teman di bangku belakang diabaikan
const double kMinDeviceConfidence = 0.55;
const double kHighDeviceConfidence = 0.72;
const int kDeviceConsecutiveFramesRequired = 3;
const double kMinPersonConfidence = 0.55;

const double kMinDeviceBoxArea = 0.045; // Min ~4.5% luas layar (HP dekat kamera/meja kompetisi)
const double kMinDeviceDimension = 0.18; // Min 18% sisi terpanjang frame
const double kMinPersonBoxArea = 0.22; // Min 22% luas layar (abaikan teman di belakang)

// Filter jarak wajah ML Kit agar wajah teman yang jauh di belakang tidak dianggap joki
const double kMinFaceWidthRatio = 0.16; // Min 16% dari sisi pendek frame
const double kSecondaryFaceMinRelativeAreaRatio = 0.50; // Wajah ke-2 harus >= 50% ukuran wajah utama

const double kMaxHeadYawAngle = 24.0;
const double kMaxHeadPitchAngle = 22.0;
const double kMaxHeadRollAngle = 32.0;

// =======================================================================
// 🔹 KONFIGURASI HYBRID VERIFIKASI WAJAH (SILENT BACKGROUND -> GUIDED SHIELD)
// =======================================================================
// Jika kEnableGuidedFaceReverification = true:
// 1. Saat peserta kembali ke layar, sistem mencoba verifikasi diam-diam sebanyak 3 kali (~1.3 detik).
// 2. Jika masih belum cocok (misal karena peserta duduk miring/tertutup tangan), layar misi akan
//    otomatis menampilkan Blur Shield (tanpa pelanggaran) agar peserta tahu sedang diverifikasi
//    dan menegakkan wajah ke kamera sebentar.
// 3. Begitu wajah cocok, Blur Shield langsung hilang otomatis. Pelanggaran UNAUTHORIZED_PERSON
//    hanya dicatat jika wajah tetap tidak cocok hingga kBgFaceMaxFailedAttempts (15 kali).
const bool kEnableGuidedFaceReverification = true;
const int kSilentAttemptsBeforeGuidedPrompt = 3;

const double kBgFaceVerifyMaxAngle = 32.0;
const double kBgFaceSimilarityThreshold = 0.42;
const int kBgFaceVerifyIntervalMs = 450;
const int kBgFaceMaxFailedAttempts = 15;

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
// ⚡ 1. FUNGSI PEKERJA LATAR BELAKANG (KHUSUS EFFICIENTDET-LITE0 & LITE2)
// =======================================================================
void efficientDetCompetitionWorkerEntry(SendPort mainSendPort) {
  final port = ReceivePort();
  mainSendPort.send(port.sendPort);

  Interpreter? interpreter;

  int inputSize = kDefaultCompetitionDetectorModel.inputSize;
  bool useUint8Input = true;
  bool isSignedInt8Input = false;

  // Pre-computed FPN anchors untuk EfficientDet 2-output-tensor ([1, 19206, 4] untuk 320x320 atau [1, 37638, 4] untuk 448x448)
  List<List<double>>? efficientDetAnchors;

  Float32List reusableFloatInputBuffer = Float32List(1 * inputSize * inputSize * 3);
  Uint8List reusableUint8InputBuffer = Uint8List(1 * inputSize * inputSize * 3);

  // Generator FPN Anchors (Level P3-P7, 9 anchor per sel)
  List<List<double>> generateEfficientDetAnchors(int imageSize) {
    const int minLevel = 3, maxLevel = 7, numScales = 3;
    const List<double> aspectRatios = [1.0, 2.0, 0.5];
    const double anchorScale = 4.0;
    final List<List<double>> anchors = <List<double>>[];

    for (int level = minLevel; level <= maxLevel; level++) {
      final int stride = 1 << level;
      final int featureSize = (imageSize / stride).ceil();
      final double baseSize = anchorScale * stride.toDouble();
      for (int y = 0; y < featureSize; y++) {
        for (int x = 0; x < featureSize; x++) {
          final double cy = (y + 0.5) * stride / imageSize;
          final double cx = (x + 0.5) * stride / imageSize;
          for (int s = 0; s < numScales; s++) {
            final double scale = math.pow(2, s / numScales).toDouble();
            for (final double aspect in aspectRatios) {
              final double sqA = math.sqrt(aspect);
              final double w = baseSize * scale * sqA / imageSize;
              final double h = baseSize * scale / sqA / imageSize;
              anchors.add([cx, cy, w, h]);
            }
          }
        }
      }
    }
    return anchors;
  }

  // Pemetaan indeks kelas COCO untuk post-processed 4-tensor EfficientDet
  String? mapEfficientDetClassToLabel(int classIdx) {
    if (classIdx == 0 || classIdx == 1) return 'person';
    if (classIdx == 76 || classIdx == 77 || classIdx == 67) return 'cell phone';
    return null;
  }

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
      return boxArea >= kMinDeviceBoxArea && maxSide >= kMinDeviceDimension;
    } else if (label == 'person') {
      return boxArea >= kMinPersonBoxArea;
    }
    return false;
  }

  /// Membaca Tensor output Interpreter menjadi Float32List secara otomatis,
  /// baik untuk tensor Float32 (4 byte/elemen) maupun Quantized Uint8 / Int8 (1 byte/elemen).
  Float32List readTensorAsFloat32(Tensor tensor) {
    final Uint8List raw = tensor.data;
    final List<int> shape = tensor.shape;
    int numElements = 1;
    for (final int dim in shape) {
      if (dim > 0) numElements *= dim;
    }

    if (raw.lengthInBytes == numElements * 4) {
      final Uint8List alignedCopy = Uint8List.fromList(raw);
      return alignedCopy.buffer.asFloat32List();
    }

    if (raw.lengthInBytes == numElements) {
      final Float32List out = Float32List(numElements);
      double scale = 1.0;
      int zeroPoint = 0;
      try {
        if (tensor.params.scale != 0.0) {
          scale = tensor.params.scale;
        }
        zeroPoint = tensor.params.zeroPoint;
      } catch (_) {}

      final String typeStr = tensor.type.toString().toLowerCase();
      final bool isSigned = typeStr.contains('int8') && !typeStr.contains('uint8');

      if (isSigned) {
        final Int8List signedView = Int8List.view(raw.buffer, raw.offsetInBytes, numElements);
        for (int i = 0; i < numElements; i++) {
          out[i] = (signedView[i] - zeroPoint) * scale;
        }
      } else {
        for (int i = 0; i < numElements; i++) {
          out[i] = (raw[i] - zeroPoint) * scale;
        }
      }
      return out;
    }

    final int floatCount = raw.lengthInBytes ~/ 4;
    final Uint8List alignedCopy = Uint8List.fromList(raw.sublist(0, floatCount * 4));
    return alignedCopy.buffer.asFloat32List();
  }

  void configureEfficientDetInputAndAnchors(Interpreter interp) {
    final Tensor inTensor = interp.getInputTensor(0);
    final List<int> inShape = inTensor.shape;
    if (inShape.length >= 3 && inShape[1] > 0) {
      inputSize = inShape[1];
    }
    reusableFloatInputBuffer = Float32List(1 * inputSize * inputSize * 3);
    reusableUint8InputBuffer = Uint8List(1 * inputSize * inputSize * 3);

    final int inputBytesLen = inTensor.data.lengthInBytes;
    useUint8Input = (inputBytesLen == inputSize * inputSize * 3);
    final String inTypeStr = inTensor.type.toString().toLowerCase();
    isSignedInt8Input = useUint8Input && inTypeStr.contains('int8') && !inTypeStr.contains('uint8');

    final List<Tensor> outTensors = interp.getOutputTensors();
    if (outTensors.length == 2) {
      efficientDetAnchors = generateEfficientDetAnchors(inputSize);
    }
  }

  port.listen((message) async {
    if (message is List && message.length >= 2 && message[0] is RootIsolateToken) {
      BackgroundIsolateBinaryMessenger.ensureInitialized(message[0] as RootIsolateToken);
      final Uint8List modelBytes = message[1] as Uint8List;
      if (message.length >= 3 && message[2] is int) {
        inputSize = message[2] as int;
      }

      try {
        final options = InterpreterOptions()..threads = 4;
        interpreter = Interpreter.fromBuffer(modelBytes, options: options);
        interpreter!.allocateTensors();
        configureEfficientDetInputAndAnchors(interpreter!);
        mainSendPort.send(true);
      } catch (e) {
        try {
          interpreter = Interpreter.fromBuffer(modelBytes);
          interpreter!.allocateTensors();
          configureEfficientDetInputAndAnchors(interpreter!);
          mainSendPort.send(true);
        } catch (err) {
          debugPrint("❌ Gagal memuat model EfficientDet di Isolate: $err");
          mainSendPort.send(false);
        }
      }
      return;
    }

    if (message is List && message.length == 2 && message[0] is SendPort) {
      final SendPort replyPort = message[0] as SendPort;
      final Map<String, dynamic> params = message[1] as Map<String, dynamic>;

      if (interpreter == null) {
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
        final int sensorOrientation = params['sensorOrientation'] ?? 270;

        int outIdx = 0;
        const double inv127_5 = 1.0 / 127.5;

        if (format == 'yuv420') {
          final Uint8List yPlane = planes[0];
          final Uint8List uPlane = planes[1];
          final Uint8List vPlane = planes[2];
          final int yLen = yPlane.length;
          final int uLen = uPlane.length;
          final int vLen = vPlane.length;

          for (int ty = 0; ty < inputSize; ty++) {
            for (int tx = 0; tx < inputSize; tx++) {
              final int srcX;
              final int srcY;
              if (isAndroid) {
                if (sensorOrientation == 90) {
                  srcX = (ty * width) ~/ inputSize;
                  srcY = ((inputSize - 1 - tx) * height) ~/ inputSize;
                } else if (sensorOrientation == 180) {
                  srcX = ((inputSize - 1 - tx) * width) ~/ inputSize;
                  srcY = ((inputSize - 1 - ty) * height) ~/ inputSize;
                } else if (sensorOrientation == 0) {
                  srcX = (tx * width) ~/ inputSize;
                  srcY = (ty * height) ~/ inputSize;
                } else {
                  srcX = ((inputSize - 1 - ty) * width) ~/ inputSize;
                  srcY = (tx * height) ~/ inputSize;
                }
              } else {
                srcX = (tx * width) ~/ inputSize;
                srcY = (ty * height) ~/ inputSize;
              }

              final int yIdx = (srcY * yRowStride + srcX).clamp(0, yLen - 1);
              final int uvIndex = ((srcY >> 1) * uvRowStride + (srcX >> 1) * uvPixelStride).clamp(0, math.min(uLen, vLen) - 1);

              final int yVal = yPlane[yIdx];
              final int uVal = uPlane[uvIndex] - 128;
              final int vVal = vPlane[uvIndex] - 128;

              final int r = (yVal + ((359 * vVal) >> 8)).clamp(0, 255);
              final int g = (yVal - ((88 * uVal + 183 * vVal) >> 8)).clamp(0, 255);
              final int b = (yVal + ((454 * uVal) >> 8)).clamp(0, 255);

              if (useUint8Input) {
                if (isSignedInt8Input) {
                  reusableUint8InputBuffer[outIdx] = (r - 128) & 0xFF;
                  reusableUint8InputBuffer[outIdx + 1] = (g - 128) & 0xFF;
                  reusableUint8InputBuffer[outIdx + 2] = (b - 128) & 0xFF;
                } else {
                  reusableUint8InputBuffer[outIdx] = r;
                  reusableUint8InputBuffer[outIdx + 1] = g;
                  reusableUint8InputBuffer[outIdx + 2] = b;
                }
              } else {
                reusableFloatInputBuffer[outIdx] = (r - 127.5) * inv127_5;
                reusableFloatInputBuffer[outIdx + 1] = (g - 127.5) * inv127_5;
                reusableFloatInputBuffer[outIdx + 2] = (b - 127.5) * inv127_5;
              }
              outIdx += 3;
            }
          }
        } else if (format == 'bgra8888') {
          final Uint8List bgra = planes[0];
          final int rowStride = yRowStride;
          final int bgraLen = bgra.length;
          final bool isAlreadyPortrait = width < height;

          for (int ty = 0; ty < inputSize; ty++) {
            for (int tx = 0; tx < inputSize; tx++) {
              final int srcX;
              final int srcY;
              if (!isAndroid && !isAlreadyPortrait) {
                srcX = (ty * width) ~/ inputSize;
                srcY = ((inputSize - 1 - tx) * height) ~/ inputSize;
              } else {
                srcX = (tx * width) ~/ inputSize;
                srcY = (ty * height) ~/ inputSize;
              }

              final int pOffset = (srcY * rowStride + (srcX << 2)).clamp(0, bgraLen - 4);
              final int b = bgra[pOffset];
              final int g = bgra[pOffset + 1];
              final int r = bgra[pOffset + 2];

              if (useUint8Input) {
                if (isSignedInt8Input) {
                  reusableUint8InputBuffer[outIdx] = (r - 128) & 0xFF;
                  reusableUint8InputBuffer[outIdx + 1] = (g - 128) & 0xFF;
                  reusableUint8InputBuffer[outIdx + 2] = (b - 128) & 0xFF;
                } else {
                  reusableUint8InputBuffer[outIdx] = r;
                  reusableUint8InputBuffer[outIdx + 1] = g;
                  reusableUint8InputBuffer[outIdx + 2] = b;
                }
              } else {
                reusableFloatInputBuffer[outIdx] = (r - 127.5) * inv127_5;
                reusableFloatInputBuffer[outIdx + 1] = (g - 127.5) * inv127_5;
                reusableFloatInputBuffer[outIdx + 2] = (b - 127.5) * inv127_5;
              }
              outIdx += 3;
            }
          }
        } else {
          replyPort.send(<Map<String, dynamic>>[]);
          return;
        }

        if (useUint8Input) {
          interpreter!.getInputTensor(0).data = reusableUint8InputBuffer;
        } else {
          interpreter!.getInputTensor(0).data = reusableFloatInputBuffer.buffer.asUint8List();
        }
        interpreter!.invoke();

        final List<Tensor> outTensors = interpreter!.getOutputTensors();
        final List<CompetitionDetectionResult> rawDetections = [];
        final double lowestThreshold = math.min(kMinDeviceConfidence, kMinPersonConfidence);

        // ===================================================================
        // CABANG A: EfficientDet 2-Output-Tensor ([1, N, 4] & [1, N, 90])
        // ===================================================================
        if (outTensors.length == 2) {
          int boxesIdx = 0;
          int classesIdx = 1;
          int numClasses = 90;

          for (int i = 0; i < 2; i++) {
            final List<int> s = outTensors[i].shape;
            if (s.isNotEmpty) {
              final int lastDim = s.last;
              if (lastDim == 4) {
                boxesIdx = i;
              } else if (lastDim > 4) {
                classesIdx = i;
                numClasses = lastDim;
              }
            }
          }

          final Float32List boxBuf = readTensorAsFloat32(outTensors[boxesIdx]);
          final Float32List clsBuf = readTensorAsFloat32(outTensors[classesIdx]);

          efficientDetAnchors ??= generateEfficientDetAnchors(inputSize);
          final List<List<double>> anchors = efficientDetAnchors!;
          final int numAnchors = math.min(anchors.length, boxBuf.length ~/ 4);

          bool scoresAreLogits = false;
          final int sampleCheckCount = math.min(clsBuf.length, 180);
          for (int i = 0; i < sampleCheckCount; i++) {
            final double v = clsBuf[i];
            if (v < -0.001 || v > 1.001) {
              scoresAreLogits = true;
              break;
            }
          }

          final double minRawScore = scoresAreLogits ? math.log(lowestThreshold / (1.0 - lowestThreshold)) : lowestThreshold;

          final List<(int classIdx, String label, bool isDevice)> targetClasses = numClasses >= 90
              ? const <(int, String, bool)>[
                  (0, 'person', false),
                  (76, 'cell phone', true),
                ]
              : const <(int, String, bool)>[
                  (0, 'person', false),
                  (67, 'cell phone', true),
                ];

          for (int i = 0; i < numAnchors; i++) {
            final int clsBase = i * numClasses;
            if (clsBase + numClasses > clsBuf.length) break;

            double bestRaw = -double.infinity;
            String? bestLabel;
            bool bestIsDevice = false;

            for (int k = 0; k < targetClasses.length; k++) {
              final (int cIdx, String lbl, bool isDev) = targetClasses[k];
              if (cIdx < numClasses) {
                final double val = clsBuf[clsBase + cIdx];
                if (!val.isNaN && val > bestRaw) {
                  bestRaw = val;
                  bestLabel = lbl;
                  bestIsDevice = isDev;
                }
              }
            }

            if (bestLabel == null || bestRaw < minRawScore) continue;

            final double score = scoresAreLogits ? (1.0 / (1.0 + math.exp(-bestRaw))) : bestRaw;
            final double minConfidence = bestIsDevice ? kMinDeviceConfidence : kMinPersonConfidence;
            if (score < minConfidence) continue;

            final List<double> a = anchors[i];
            final double cxA = a[0], cyA = a[1], wA = a[2], hA = a[3];
            final int boxBase = i * 4;

            final double ty = boxBuf[boxBase + 0];
            final double tx = boxBuf[boxBase + 1];
            final double th = boxBuf[boxBase + 2].clamp(-10.0, 10.0);
            final double tw = boxBuf[boxBase + 3].clamp(-10.0, 10.0);

            final double cy = ty * hA + cyA;
            final double cx = tx * wA + cxA;
            final double h = math.exp(th) * hA;
            final double w = math.exp(tw) * wA;

            final double rawLeft = (cx - w * 0.5).clamp(0.0, 1.0);
            final double top = (cy - h * 0.5).clamp(0.0, 1.0);
            final double rawRight = (cx + w * 0.5).clamp(0.0, 1.0);
            final double bottom = (cy + h * 0.5).clamp(0.0, 1.0);

            final double nWidth = (rawRight - rawLeft).abs();
            final double nHeight = (bottom - top).abs();
            if (nWidth < 1e-3 || nHeight < 1e-3) continue;

            if (!isCloseEnoughToScreen(bestLabel, nWidth, nHeight)) continue;

            final double nXCenter = rawLeft + (nWidth / 2);
            final double mirroredXCenter = 1.0 - nXCenter;
            final double left = (mirroredXCenter - (nWidth / 2)).clamp(0.0, 1.0);

            rawDetections.add(
              CompetitionDetectionResult(
                rect: Rect.fromLTWH(left, top, nWidth, nHeight),
                label: bestLabel,
                confidence: score,
              ),
            );
          }
        }
        // ===================================================================
        // CABANG B: EfficientDet 4-Output-Tensor (Post-Processed)
        // ===================================================================
        else if (outTensors.length >= 4) {
          final Float32List boxes = readTensorAsFloat32(outTensors[0]);
          final Float32List classes = readTensorAsFloat32(outTensors[1]);
          final Float32List scores = readTensorAsFloat32(outTensors[2]);
          final Float32List countTensor = readTensorAsFloat32(outTensors[3]);
          final int numDetections = countTensor.isNotEmpty ? countTensor[0].round().clamp(0, scores.length) : scores.length;

          for (int i = 0; i < numDetections; i++) {
            final double score = scores[i];
            if (score.isNaN || score < lowestThreshold) continue;

            final int classIdx = classes[i].round();
            final String? label = mapEfficientDetClassToLabel(classIdx);
            if (label == null) continue;

            final bool isDevice = kForbiddenDeviceLabels.contains(label);
            final double minConfidence = isDevice ? kMinDeviceConfidence : kMinPersonConfidence;
            if (score < minConfidence) continue;

            final int bIdx = i * 4;
            if (bIdx + 3 >= boxes.length) continue;

            final double top = boxes[bIdx + 0].clamp(0.0, 1.0);
            final double rawLeft = boxes[bIdx + 1].clamp(0.0, 1.0);
            final double bottom = boxes[bIdx + 2].clamp(0.0, 1.0);
            final double rawRight = boxes[bIdx + 3].clamp(0.0, 1.0);

            final double nWidth = (rawRight - rawLeft).abs();
            final double nHeight = (bottom - top).abs();

            if (!isCloseEnoughToScreen(label, nWidth, nHeight)) continue;

            final double nXCenter = rawLeft + (nWidth / 2);
            final double mirroredXCenter = 1.0 - nXCenter;
            final double left = (mirroredXCenter - (nWidth / 2)).clamp(0.0, 1.0);

            rawDetections.add(
              CompetitionDetectionResult(
                rect: Rect.fromLTWH(left, top, nWidth, nHeight),
                label: label,
                confidence: score,
              ),
            );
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
        debugPrint("❌ Competition EfficientDet worker error: $e");
        replyPort.send(<Map<String, dynamic>>[]);
      }
    }
  });
}

// =======================================================================
// ⚡ 2. KELAS UTAMA PROCTORING (EFFICIENTDET-LITE + ML KIT FACE + HYBRID VERIF)
// =======================================================================
class CompetitionProctoringHelper {
  bool _isInitialized = false;
  bool isPaused = false;

  final String schoolId;
  final String examId;
  final String examResultId;
  final int sensorOrientation;
  final CameraLensDirection lensDirection;
  final CompetitionEfficientDetVariant modelVariant;

  // 🔹 EMBEDDING REFERENSI UNTUK VERIFIKASI IDENTITAS BACKGROUND
  final List<double> referenceEmbedding;

  // 🔹 TRACKER IDENTITAS (OPTIMASI PERSISTENT ISOLATE & HYBRID GUIDED VERIFICATION)
  int _failedMatchCount = 0;
  bool _isVerifyingIdentity = false;
  bool _isGuidedVerificationActive = false;
  int? _verifiedTrackingId;
  bool _hasUploadedSessionFaceProof;
  DateTime? _lastIdentityCheckAt;
  IsolateHelper? _faceIsolateHelper;
  bool _faceIsolateReady = false;
  Future<void>? _faceIsolateInitFuture;

  DateTime? _noFaceSince;
  DateTime? _multipleFaceSince;
  int _deviceDetectedConsecutiveFrames = 0;

  int _unfocusedFrameCount = 0;
  bool _currentlyFocused = true;

  final Function(String type, String title, String message, String? photoUrl) onViolationDetected;
  final Future<Uint8List?> Function() capturePhotoCallback;
  final Function(List<CompetitionDetectionResult> detections)? onDetectionsUpdated;
  final Function(bool isFocused, String reason)? onFocusStateChanged;
  final Function(Uint8List imageBytes)? onBackgroundFaceVerified;
  final bool hasInitialSessionProof;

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
    this.modelVariant = kDefaultCompetitionDetectorModel,
    this.onDetectionsUpdated,
    this.onFocusStateChanged,
    this.onBackgroundFaceVerified,
    this.hasInitialSessionProof = false,
  }) : _hasUploadedSessionFaceProof = hasInitialSessionProof;

  /// Memuat model EfficientDet sesuai pilihan `modelVariant` (default: `kDefaultCompetitionDetectorModel` = Lite2).
  /// Jika file model pilihan utama belum ada di folder assets/models/, otomatis fallback ke varian EfficientDet lainnya.
  Future<(Uint8List bytes, int inputSize)> _loadEfficientDetModel() async {
    try {
      final ByteData data = await rootBundle.load(modelVariant.assetPath);
      debugPrint("✅ CompetitionProctoringHelper: Menggunakan ${modelVariant.displayName}");
      return (data.buffer.asUint8List(), modelVariant.inputSize);
    } catch (_) {
      final CompetitionEfficientDetVariant fallback = modelVariant == CompetitionEfficientDetVariant.lite2 ? CompetitionEfficientDetVariant.lite0 : CompetitionEfficientDetVariant.lite2;
      final ByteData data = await rootBundle.load(fallback.assetPath);
      debugPrint("ℹ️ CompetitionProctoringHelper: File ${modelVariant.assetPath} tidak ditemukan, beralih ke ${fallback.displayName}");
      return (data.buffer.asUint8List(), fallback.inputSize);
    }
  }

  Future<void> initialize() async {
    if (!UniversalPlatform.isAndroid && !UniversalPlatform.isIOS) return;

    try {
      _faceDetector = FaceDetector(
        options: FaceDetectorOptions(
          performanceMode: FaceDetectorMode.fast,
          minFaceSize: kMinFaceWidthRatio,
          enableTracking: true,
          enableContours: false,
          enableLandmarks: true,
          enableClassification: true,
        ),
      );

      // Inisialisasi Face Verification Isolate terlebih dahulu agar mendapat prioritas akselerator
      if (referenceEmbedding.isNotEmpty) {
        await _initFaceVerificationIsolate();
      }

      final (Uint8List modelBytes, int modelInputSize) = await _loadEfficientDetModel();

      _receivePort = ReceivePort();
      _isolate = await Isolate.spawn(efficientDetCompetitionWorkerEntry, _receivePort!.sendPort);

      final Completer<bool> initCompleter = Completer<bool>();

      _receivePort!.listen((message) {
        if (message is SendPort) {
          _isolateSendPort = message;
          _isolateSendPort!.send([
            RootIsolateToken.instance!,
            modelBytes,
            modelInputSize,
          ]);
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

      _isInitialized = await initCompleter.future.timeout(
        const Duration(seconds: 6),
        onTimeout: () => false,
      );

      debugPrint("✅ CompetitionProctoringHelper: EfficientDet + ML Kit Face Detector Initialized ($_isInitialized)");
    } catch (e) {
      debugPrint("❌ CompetitionProctoringHelper Error Initializing: $e");
    }
  }

  Future<void> _initFaceVerificationIsolate() {
    if (_faceIsolateReady && _faceIsolateHelper != null) {
      return Future.value();
    }
    if (_faceIsolateInitFuture != null) {
      return _faceIsolateInitFuture!;
    }
    _faceIsolateInitFuture = _doInitFaceIsolate();
    return _faceIsolateInitFuture!;
  }

  Future<void> _doInitFaceIsolate() async {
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
      _faceIsolateInitFuture = null;
    }
  }

  void resume() {
    isPaused = false;
    _resetCounters();
    _updateFocusState(true, '');
    debugPrint("▶️ CompetitionProctoringHelper: AI Resumed.");
  }

  // =======================================================================
  // --- INFERENSI FRAME KAMERA ---
  // =======================================================================
  Future<void> processCameraFrame(CameraImage cameraImage) async {
    if (!_isInitialized || isPaused || _isolateSendPort == null || _receivePort == null) return;
    if (_frameCompleter != null && !_frameCompleter!.isCompleted) return;

    try {
      // 1. Deteksi Wajah ML Kit terlebih dahulu (~15ms), lalu saring wajah yang terlalu jauh
      final List<Face> rawFaces = await _detectFacesWithMlKit(cameraImage);
      final List<Face> faces = _filterCloseFaces(rawFaces, cameraImage);

      // 2. Jika wajah belum terverifikasi (misal baru masuk atau kembali ke kamera),
      // jalankan verifikasi identitas SEGERA pada buffer CameraImage yang masih segar.
      if (referenceEmbedding.isNotEmpty && !isPaused && faces.isNotEmpty && !_isVerifyingIdentity) {
        Face primaryFace = faces.first;
        if (faces.length > 1) {
          primaryFace = faces.reduce(
            (a, b) => (a.boundingBox.width * a.boundingBox.height) >= (b.boundingBox.width * b.boundingBox.height) ? a : b,
          );
        }

        final currentTrackingId = primaryFace.trackingId;
        if (currentTrackingId == null || currentTrackingId != _verifiedTrackingId) {
          final double yaw = primaryFace.headEulerAngleY ?? 0.0;
          final double pitch = primaryFace.headEulerAngleX ?? 0.0;

          if (yaw > -kBgFaceVerifyMaxAngle && yaw < kBgFaceVerifyMaxAngle && pitch > -kBgFaceVerifyMaxAngle && pitch < kBgFaceVerifyMaxAngle) {
            final now = DateTime.now();
            if (_lastIdentityCheckAt == null || now.difference(_lastIdentityCheckAt!).inMilliseconds >= kBgFaceVerifyIntervalMs) {
              _lastIdentityCheckAt = now;
              await _verifyIdentityInBackground(cameraImage, primaryFace, currentTrackingId);
            }
          }
        }
      }

      if (isPaused) return;

      // 3. Jalankan Object Detector (EfficientDet-Lite2 / Lite0) di Background Isolate
      final params = {
        'width': cameraImage.width,
        'height': cameraImage.height,
        'planes': cameraImage.planes.map((p) => p.bytes).toList(),
        'yRowStride': cameraImage.planes[0].bytesPerRow,
        'uvRowStride': cameraImage.planes.length > 1 ? cameraImage.planes[1].bytesPerRow : 0,
        'uvPixelStride': cameraImage.planes.length > 1 ? (cameraImage.planes[1].bytesPerPixel ?? 2) : 0,
        'format': cameraImage.format.group == ImageFormatGroup.yuv420 ? 'yuv420' : 'bgra8888',
        'isAndroid': UniversalPlatform.isAndroid,
        'sensorOrientation': sensorOrientation,
      };

      _frameCompleter = Completer<List<dynamic>>();
      _isolateSendPort!.send([_receivePort!.sendPort, params]);

      final List<dynamic> rawResults = await _frameCompleter!.future.timeout(
        const Duration(milliseconds: 1800),
        onTimeout: () {
          if (_frameCompleter != null && !_frameCompleter!.isCompleted) {
            _frameCompleter!.complete(<dynamic>[]);
          }
          return <dynamic>[];
        },
      );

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

      if (!response.success || response.similarityScore.isNaN || response.similarityScore <= 0.0) {
        return;
      }

      debugPrint("🔍 [Competition BG Face] score: ${(response.similarityScore * 100).toStringAsFixed(1)}% (threshold: ${(kBgFaceSimilarityThreshold * 100).toStringAsFixed(0)}%)");

      if (response.similarityScore >= kBgFaceSimilarityThreshold) {
        if (trackingId != null) {
          _verifiedTrackingId = trackingId;
        }
        _failedMatchCount = 0;

        // Jika sebelumnya menampilkan Guided Blur Shield untuk verifikasi wajah, langsung buka kunci layar!
        if (_isGuidedVerificationActive) {
          _isGuidedVerificationActive = false;
          _updateFocusState(true, '');
        }

        // Hanya unggah bukti wajah saat masuk/resume sesi kompetisi (maksimal 1x per sesi),
        // tidak diunggah berulang kali setiap verifikasi background agar tidak membebani server.
        if (!_hasUploadedSessionFaceProof && response.imageBytes != null) {
          _hasUploadedSessionFaceProof = true;
          onBackgroundFaceVerified?.call(response.imageBytes!);
        }
      } else {
        _failedMatchCount++;
        debugPrint("⚠️ Wajah belum cocok (Percobaan $_failedMatchCount/$kBgFaceMaxFailedAttempts)");

        // Mode Hybrid: Setelah 3x gagal diam-diam di background (misal karena peserta duduk miring/tertutup tangan),
        // tampilkan Focus Blur Shield non-pelanggaran agar peserta sadar & menegakkan wajah ke kamera sebentar.
        if (kEnableGuidedFaceReverification && _failedMatchCount >= kSilentAttemptsBeforeGuidedPrompt && _failedMatchCount < kBgFaceMaxFailedAttempts) {
          _isGuidedVerificationActive = true;
          _updateFocusState(
            false,
            AppHelper.translate("guided_face_reverification_desc"),
          );
        }

        if (_failedMatchCount >= kBgFaceMaxFailedAttempts) {
          _failedMatchCount = 0;
          _isGuidedVerificationActive = false;
          await _triggerViolation(
            "UNAUTHORIZED_PERSON",
            AppHelper.translate("identity_mismatch"),
            AppHelper.translate("identity_mismatch_desc"),
            fallbackEvidenceBytes: response.imageBytes,
          );
        }
      }
    } catch (e) {
      debugPrint("Error Identity Verification Background: $e");
    } finally {
      _isVerifyingIdentity = false;
    }
  }

  /// Menyaring wajah yang terlalu kecil/jauh di latar belakang (teman di bangku belakang/sebelah)
  /// agar hanya wajah yang benar-benar dekat dengan layar peserta yang dihitung.
  List<Face> _filterCloseFaces(List<Face> rawFaces, CameraImage image) {
    if (rawFaces.isEmpty) return const [];

    final double frameShortSide = math.min(image.width, image.height).toDouble();
    if (frameShortSide <= 0) return rawFaces;

    // 1. Buang semua wajah yang lebarnya di bawah ambang jarak minimal (kMinFaceWidthRatio)
    final List<Face> closeCandidates = rawFaces.where((face) {
      final double widthRatio = face.boundingBox.width / frameShortSide;
      return widthRatio >= kMinFaceWidthRatio;
    }).toList();

    if (closeCandidates.length <= 1) return closeCandidates;

    // 2. Bandingkan wajah tambahan terhadap wajah terbesar (peserta utama):
    // wajah teman di belakang yang jauh lebih kecil (< 50% luas wajah utama) diabaikan.
    double largestArea = 0.0;
    for (final f in closeCandidates) {
      final double area = f.boundingBox.width * f.boundingBox.height;
      if (area > largestArea) largestArea = area;
    }

    return closeCandidates.where((f) {
      final double area = f.boundingBox.width * f.boundingBox.height;
      return area >= (largestArea * kSecondaryFaceMinRelativeAreaRatio);
    }).toList();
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
    InputImageRotation rotation = InputImageRotationValue.fromRawValue(sensorOrientation) ?? InputImageRotation.rotation270deg;

    if (UniversalPlatform.isIOS) {
      if (image.width < image.height) {
        rotation = InputImageRotation.rotation0deg;
      }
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
    final int ySize = width * height;
    final int uvSize = ySize ~/ 2;

    final Plane yPlane = image.planes[0];
    final Plane uPlane = image.planes[1];
    final Plane vPlane = image.planes[2];

    final Uint8List yBuffer = yPlane.bytes;
    final Uint8List uBuffer = uPlane.bytes;
    final Uint8List vBuffer = vPlane.bytes;

    final Uint8List nv21 = Uint8List(ySize + uvSize);

    int idY = 0;
    final int yRowStride = yPlane.bytesPerRow;
    final int yPixelStride = yPlane.bytesPerPixel ?? 1;

    for (int y = 0; y < height; y++) {
      final int yOffset = y * yRowStride;
      if (yPixelStride == 1) {
        nv21.setRange(idY, idY + width, yBuffer.sublist(yOffset, yOffset + width));
        idY += width;
      } else {
        for (int x = 0; x < width; x++) {
          nv21[idY++] = yBuffer[yOffset + x * yPixelStride];
        }
      }
    }

    int idUV = ySize;
    final int uvRowStrideU = uPlane.bytesPerRow;
    final int uvRowStrideV = vPlane.bytesPerRow;
    final int uvPixelStrideU = uPlane.bytesPerPixel ?? 1;
    final int uvPixelStrideV = vPlane.bytesPerPixel ?? 1;
    final int uvWidth = width ~/ 2;
    final int uvHeight = height ~/ 2;

    for (int y = 0; y < uvHeight; y++) {
      for (int x = 0; x < uvWidth; x++) {
        final int uIndex = y * uvRowStrideU + (x * uvPixelStrideU);
        final int vIndex = y * uvRowStrideV + (x * uvPixelStrideV);
        nv21[idUV++] = vBuffer[vIndex];
        nv21[idUV++] = uBuffer[uIndex];
      }
    }
    return nv21;
  }

  void _evaluateFaceFocus(List<Face> faces) {
    if (isPaused) return;

    if (faces.isEmpty) {
      _unfocusedFrameCount++;
      if (_unfocusedFrameCount >= 2) {
        _failedMatchCount = 0;
        _verifiedTrackingId = null;
        _isGuidedVerificationActive = false;
        _updateFocusState(
          false,
          AppHelper.translate("face_not_detected_in_camera_desc"),
        );
      }
      return;
    }

    // Jika sedang dalam mode Guided Re-Verification (menunggu wajah terverifikasi),
    // pertahankan petunjuk di layar sampai verifikasi wajah berhasil.
    if (_isGuidedVerificationActive) {
      _updateFocusState(
        false,
        AppHelper.translate("guided_face_reverification_desc"),
      );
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
      if (_unfocusedFrameCount >= 3) {
        _updateFocusState(
          false,
          AppHelper.translate("unfocused_head_turn_desc"),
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
    double maxDeviceConfidence = 0.0;
    int personCount = 0;

    for (var detection in finalDetections) {
      if (kForbiddenDeviceLabels.contains(detection.label) && detection.confidence >= kMinDeviceConfidence) {
        isDeviceDetectedInThisFrame = true;
        if (detection.confidence > maxDeviceConfidence) {
          maxDeviceConfidence = detection.confidence;
        }
      } else if (detection.label == 'person') {
        personCount++;
      }
    }

    if (isDeviceDetectedInThisFrame) {
      _deviceDetectedConsecutiveFrames++;
      if ((maxDeviceConfidence >= kHighDeviceConfidence && _deviceDetectedConsecutiveFrames >= 2) || _deviceDetectedConsecutiveFrames >= kDeviceConsecutiveFramesRequired) {
        _deviceDetectedConsecutiveFrames = 0;
        await _triggerViolation(
          "DEVICE_DETECTED",
          "Perangkat Terlarang",
          "Sistem mendeteksi keberadaan perangkat yang tidak diizinkan di dekat layar.",
        );
        return;
      }
    } else {
      _deviceDetectedConsecutiveFrames = 0;
    }

    final now = DateTime.now();

    final bool noPersonPresent = faces.isEmpty && personCount == 0;
    final bool multiplePeoplePresent = faces.length > 1 || personCount > 1;

    if (noPersonPresent) {
      if (_noFaceSince == null) {
        _noFaceSince = now;
      } else if (now.difference(_noFaceSince!).inSeconds >= 60) {
        _noFaceSince = null;
        await _triggerViolation(
          "NO_FACE",
          AppHelper.translate("face_not_detected"),
          AppHelper.translate("face_lost_over_60_seconds_desc"),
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
          AppHelper.translate("multiple_people_detected_desc"),
        );
        return;
      }
    } else {
      _multipleFaceSince = null;
    }
  }

  Future<void> _triggerViolation(
    String type,
    String title,
    String message, {
    Uint8List? fallbackEvidenceBytes,
  }) async {
    isPaused = true;
    _resetCounters();
    _updateFocusState(true, '');

    final Uint8List? rawScreenshotBytes = await capturePhotoCallback() ?? fallbackEvidenceBytes;
    final String? photoUrl = await _uploadEvidenceBytes(rawScreenshotBytes).timeout(
      const Duration(seconds: 6),
      onTimeout: () => null,
    );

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
    _deviceDetectedConsecutiveFrames = 0;
    _unfocusedFrameCount = 0;
    _failedMatchCount = 0;
    _verifiedTrackingId = null;
    _isGuidedVerificationActive = false;
  }

  void dispose() {
    _isInitialized = false;
    isPaused = true;
    if (_frameCompleter != null && !_frameCompleter!.isCompleted) {
      _frameCompleter!.complete(<dynamic>[]);
    }
    _faceIsolateHelper?.dispose();
    _faceIsolateHelper = null;
    _faceIsolateReady = false;
    _faceIsolateInitFuture = null;
    _faceDetector?.close();
    _faceDetector = null;
    _receivePort?.close();
    _isolate?.kill(priority: Isolate.immediate);
    _isolateSendPort = null;
    _isolate = null;
  }
}
