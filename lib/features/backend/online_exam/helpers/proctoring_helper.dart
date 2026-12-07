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
// PILIHAN MODEL AI PROCTORING (YOLO26n INT8 & EFFICIENTDET-LITE FALLBACK)
// =======================================================================
enum EfficientDetModelVariant {
  /// Custom YOLO26n Phone INT8 (w8a32, Input [1,3,320,320] NCHW, Output [1,300,6] NMS-free, ~2.6MB)
  /// Model bersih 1 kelas hasil training COCO Subset (Positives + Hard Negatives) + Roboflow: {0: 'phone'}.
  yolo26nPhone(
    assetPath: 'assets/models/yolo26n_phone_int8.tflite',
    inputSize: 320,
    displayName: 'YOLO26n Custom Phone INT8 (320x320)',
    isYolo: true,
    customPhoneClassId: 0,
  ),

  /// YOLO26n COCO INT8 (Input 320x320, 80 kelas COCO: 0=person, 67=cell phone)
  yolo26nCoco(
    assetPath: 'assets/models/yolo26n_int8.tflite',
    inputSize: 320,
    displayName: 'YOLO26n COCO INT8 (320x320)',
    isYolo: true,
    customPhoneClassId: null,
  ),

  /// EfficientDet-Lite0 (Input 320x320 - Fallback)
  lite0(
    assetPath: 'assets/models/efficientdet_lite0.tflite',
    inputSize: 320,
    displayName: 'EfficientDet-Lite0 (320x320)',
    isYolo: false,
    customPhoneClassId: null,
  ),

  /// EfficientDet-Lite2 (Input 448x448 - Fallback)
  lite2(
    assetPath: 'assets/models/efficientdet_lite2.tflite',
    inputSize: 448,
    displayName: 'EfficientDet-Lite2 (448x448)',
    isYolo: false,
    customPhoneClassId: null,
  );

  final String assetPath;
  final int inputSize;
  final String displayName;
  final bool isYolo;
  final int? customPhoneClassId;

  const EfficientDetModelVariant({
    required this.assetPath,
    required this.inputSize,
    required this.displayName,
    required this.isYolo,
    required this.customPhoneClassId,
  });
}

// UBAH KONSTANTA INI UNTUK MENGGANTI DEFAULT MODEL DENGAN MUDAH:
// Jika file assets/models/yolo26n_phone_int8.tflite belum ada, otomatis fallback ke yolo26nCoco / lite0.
const EfficientDetModelVariant kDefaultEfficientDetModel = EfficientDetModelVariant.yolo26nPhone;

const List<String> kForbiddenDeviceLabels = [
  'cell phone',
];

// Kalibrasi lapangan anti false-positive (Two-Tier, 320x320 INT8 agar HP tetap dingin):
// - Tier 1 (Soft Blur Instan): confidence >= 0.45 cukup 1 frame -> langsung buramkan layar (anti-jepret), TANPA catat pelanggaran.
// - Tier 2 (Pelanggaran Resmi): confidence >= 0.78 langsung picu di frame ke-1 (HP jelas!), atau >= 0.60 konsisten 2 dari 4 frame.
const double kSoftDeviceBlurConfidence = 0.45;
const double kSoftDeviceMinBoxArea = 0.015; // Min ~1.5% luas layar untuk pemicu blur instan (lebih peka HP pinggir/samping)
const double kSoftDeviceMinDimension = 0.09; // Min 9% sisi terpanjang frame untuk pemicu blur instan

const double kMinDeviceConfidence = 0.60;
const double kHighDeviceConfidence = 0.78; // HP terlihat jelas -> langsung jepret & penalti tanpa tunggu frame ke-2
const int kDeviceSlidingWindowSize = 4; // Jendela 4 frame terakhir
const int kDeviceHitsRequiredInWindow = 2; // Skor sedang (0.60-0.77) tetap wajib 2 dari 4 frame agar anti false-positive
const double kMinPersonConfidence = 0.55;

const double kMinDeviceBoxArea = 0.025; // Min ~2.5% luas layar (HP dekat/samping kamera)
const double kMinDeviceDimension = 0.12; // Min 12% sisi terpanjang frame
const double kMinPersonBoxArea = 0.22; // Min 22% luas layar (abaikan teman di belakang)

// Edge-Aware Detection: khusus objek HP yang terpotong di tepi kiri/kanan/bawah kamera
// (saat seseorang memotret layar dari samping/bawah sehingga hanya ujung HP yang masuk frame).
// Area tengah layar tetap memakai batas ketat di atas agar anti false-positive.
const double kEdgeBorderMargin = 0.045; // Menyentuh <= 4.5% dari tepi kiri/kanan/bawah frame
const double kEdgeSoftDeviceBlurConfidence = 0.32; // Blur instan (110ms) begitu ujung HP nongol di pinggir
const double kEdgeDeviceMinBoxArea = 0.005; // Min 0.5% luas layar (ujung HP terpotong lensa)
const double kEdgeDeviceMinDimension = 0.04; // Min 4% sisi frame

const double kEdgeMinDeviceConfidence = 0.48; // Pelanggaran tepi (wajib konsisten 2 dari 4 frame)
const double kEdgeHighDeviceConfidence = 0.70; // Pemicu instan 1-frame di tepi jika ujung HP sangat jelas
const double kEdgeStrictDeviceMinBoxArea = 0.006; // Min 0.6% luas layar untuk pelanggaran tepi
const double kEdgeStrictDeviceMinDimension = 0.05; // Min 5% sisi frame untuk pelanggaran tepi

/// True jika bounding box menyentuh tepi kiri, kanan, atau bawah frame kamera
/// (mengabaikan area plafon atas < 18% agar lampu/AC/proyektor di langit-langit tidak ikut sensitif).
bool isTouchingCameraEdge(double left, double top, double width, double height) {
  final double right = left + width;
  final double bottom = top + height;
  if (bottom < 0.18) return false;
  return left <= kEdgeBorderMargin || right >= (1.0 - kEdgeBorderMargin) || bottom >= (1.0 - kEdgeBorderMargin);
}

// Filter jarak wajah ML Kit agar orang kedua di samping/agak belakang tetap terdeteksi,
// sementara teman yang jauh di baris belakang kelas tetap diabaikan.
const double kMinFaceWidthRatio = 0.12; // Min 12% dari sisi pendek frame
const double kSecondaryFaceMinRelativeAreaRatio = 0.28; // Wajah ke-2 harus >= 28% ukuran wajah utama
const int kMultipleFaceViolationSeconds = 6; // Catat MULTIPLE_FACES setelah 6 detik terus-menerus (layar langsung blur)

const double kMaxHeadYawAngle = 24.0;
const double kMaxHeadPitchAngle = 22.0;
const double kMaxHeadRollAngle = 32.0;

// =======================================================================
// KONFIGURASI HYBRID VERIFIKASI WAJAH (SILENT BACKGROUND -> GUIDED SHIELD)
// =======================================================================
// Jika kEnableGuidedFaceReverification = true:
// 1. Saat siswa kembali ke layar, sistem mencoba verifikasi diam-diam sebanyak 3 kali (~1.3 detik).
// 2. Jika masih belum cocok (misal karena siswa duduk miring/tertutup tangan), layar ujian akan
//    otomatis menampilkan Blur Shield (tanpa pelanggaran) agar siswa tahu sedang diverifikasi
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

// =======================================================================
// 1. FUNGSI PEKERJA LATAR BELAKANG (KHUSUS EFFICIENTDET-LITE0 & LITE2)
// =======================================================================
void efficientDetProctoringWorkerEntry(SendPort mainSendPort) {
  final port = ReceivePort();
  mainSendPort.send(port.sendPort);

  Interpreter? interpreter;

  int inputSize = kDefaultEfficientDetModel.inputSize;
  bool useUint8Input = true;
  bool isSignedInt8Input = false;
  bool isNchwInput = false;
  bool isYoloModel = kDefaultEfficientDetModel.isYolo;
  int? customPhoneClassId = kDefaultEfficientDetModel.customPhoneClassId;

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

  // Pemetaan indeks kelas COCO untuk post-processed 4-tensor EfficientDet (tanpa remote)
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

  bool passesWorkerDetectionFilter(
    String label,
    double score,
    double left,
    double top,
    double width,
    double height,
  ) {
    final double boxArea = width * height;
    final double maxSide = math.max(width, height);

    if (kForbiddenDeviceLabels.contains(label)) {
      final bool isEdge = isTouchingCameraEdge(left, top, width, height);
      final double minConf = isEdge ? kEdgeSoftDeviceBlurConfidence : kSoftDeviceBlurConfidence;
      final double minArea = isEdge ? kEdgeDeviceMinBoxArea : kSoftDeviceMinBoxArea;
      final double minDim = isEdge ? kEdgeDeviceMinDimension : kSoftDeviceMinDimension;
      return score >= minConf && boxArea >= minArea && maxSide >= minDim;
    } else if (label == 'person') {
      return score >= kMinPersonConfidence && boxArea >= kMinPersonBoxArea;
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
    // Deteksi otomatis NCHW [1, 3, H, W] (LiteRT YOLO26) vs NHWC [1, H, W, 3]
    if (inShape.length == 4 && inShape[1] == 3 && inShape[2] > 3) {
      isNchwInput = true;
      inputSize = inShape[2];
    } else if (inShape.length >= 3 && inShape[1] > 0) {
      isNchwInput = false;
      inputSize = inShape[1];
    }
    reusableFloatInputBuffer = Float32List(1 * inputSize * inputSize * 3);
    reusableUint8InputBuffer = Uint8List(1 * inputSize * inputSize * 3);

    final int inputBytesLen = inTensor.data.lengthInBytes;
    useUint8Input = (inputBytesLen == inputSize * inputSize * 3);
    final String inTypeStr = inTensor.type.toString().toLowerCase();
    isSignedInt8Input = useUint8Input && inTypeStr.contains('int8') && !inTypeStr.contains('uint8');

    final List<Tensor> outTensors = interp.getOutputTensors();
    if (!isYoloModel && outTensors.length == 2) {
      efficientDetAnchors = generateEfficientDetAnchors(inputSize);
    }
  }

  port.listen((message) async {
    // Inisialisasi Model: [RootIsolateToken, modelBytes, modelInputSize, isYolo, customPhoneClassId]
    if (message is List && message.length >= 2 && message[0] is RootIsolateToken) {
      BackgroundIsolateBinaryMessenger.ensureInitialized(message[0] as RootIsolateToken);
      final Uint8List modelBytes = message[1] as Uint8List;
      if (message.length >= 3 && message[2] is int) {
        inputSize = message[2] as int;
      }
      if (message.length >= 4 && message[3] is bool) {
        isYoloModel = message[3] as bool;
      }
      if (message.length >= 5) {
        customPhoneClassId = message[4] is int ? message[4] as int : null;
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
          debugPrint("Failed to load Proctoring model in Isolate: $err");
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

        // Hitung dimensi frame tegak (setelah rotasi sensor) untuk letterbox YOLO agar rasio HP tidak gepeng
        final bool swapsAxes = (format == 'yuv420' && isAndroid && (sensorOrientation == 90 || sensorOrientation == 270)) || (format == 'bgra8888' && !isAndroid && width >= height);
        final int rotW = swapsAxes ? height : width;
        final int rotH = swapsAxes ? width : height;

        // Parameter Letterbox (hanya aktif untuk YOLO; EfficientDet tetap stretch seperti bawaannya)
        final double lbScale = isYoloModel ? math.min(inputSize / rotW, inputSize / rotH) : 1.0;
        final int lbNewW = isYoloModel ? (rotW * lbScale).round().clamp(1, inputSize) : inputSize;
        final int lbNewH = isYoloModel ? (rotH * lbScale).round().clamp(1, inputSize) : inputSize;
        final int lbPadX = isYoloModel ? ((inputSize - lbNewW) >> 1) : 0;
        final int lbPadY = isYoloModel ? ((inputSize - lbNewH) >> 1) : 0;

        final int planeSize = inputSize * inputSize;
        int outIdx = 0;
        const double inv127_5 = 1.0 / 127.5;
        const double inv255 = 1.0 / 255.0;
        const int padGray = 114;

        void writePixel(int ty, int tx, int r, int g, int b) {
          if (useUint8Input) {
            if (isNchwInput) {
              final int pIdx = ty * inputSize + tx;
              if (isSignedInt8Input) {
                reusableUint8InputBuffer[pIdx] = (r - 128) & 0xFF;
                reusableUint8InputBuffer[planeSize + pIdx] = (g - 128) & 0xFF;
                reusableUint8InputBuffer[(planeSize << 1) + pIdx] = (b - 128) & 0xFF;
              } else {
                reusableUint8InputBuffer[pIdx] = r;
                reusableUint8InputBuffer[planeSize + pIdx] = g;
                reusableUint8InputBuffer[(planeSize << 1) + pIdx] = b;
              }
            } else {
              if (isSignedInt8Input) {
                reusableUint8InputBuffer[outIdx] = (r - 128) & 0xFF;
                reusableUint8InputBuffer[outIdx + 1] = (g - 128) & 0xFF;
                reusableUint8InputBuffer[outIdx + 2] = (b - 128) & 0xFF;
              } else {
                reusableUint8InputBuffer[outIdx] = r;
                reusableUint8InputBuffer[outIdx + 1] = g;
                reusableUint8InputBuffer[outIdx + 2] = b;
              }
            }
          } else {
            final double rf = isYoloModel ? (r * inv255) : ((r - 127.5) * inv127_5);
            final double gf = isYoloModel ? (g * inv255) : ((g - 127.5) * inv127_5);
            final double bf = isYoloModel ? (b * inv255) : ((b - 127.5) * inv127_5);
            if (isNchwInput) {
              final int pIdx = ty * inputSize + tx;
              reusableFloatInputBuffer[pIdx] = rf;
              reusableFloatInputBuffer[planeSize + pIdx] = gf;
              reusableFloatInputBuffer[(planeSize << 1) + pIdx] = bf;
            } else {
              reusableFloatInputBuffer[outIdx] = rf;
              reusableFloatInputBuffer[outIdx + 1] = gf;
              reusableFloatInputBuffer[outIdx + 2] = bf;
            }
          }
          outIdx += 3;
        }

        if (format == 'yuv420') {
          final Uint8List yPlane = planes[0];
          final Uint8List uPlane = planes[1];
          final Uint8List vPlane = planes[2];
          final int yLen = yPlane.length;
          final int uLen = uPlane.length;
          final int vLen = vPlane.length;

          for (int ty = 0; ty < inputSize; ty++) {
            final int ry = ty - lbPadY;
            final bool yInBox = ry >= 0 && ry < lbNewH;
            for (int tx = 0; tx < inputSize; tx++) {
              final int rx = tx - lbPadX;
              if (!yInBox || rx < 0 || rx >= lbNewW) {
                writePixel(ty, tx, padGray, padGray, padGray);
                continue;
              }

              final int srcX;
              final int srcY;
              if (isAndroid) {
                if (sensorOrientation == 90) {
                  srcX = (ry * width) ~/ lbNewH;
                  srcY = ((lbNewW - 1 - rx) * height) ~/ lbNewW;
                } else if (sensorOrientation == 180) {
                  srcX = ((lbNewW - 1 - rx) * width) ~/ lbNewW;
                  srcY = ((lbNewH - 1 - ry) * height) ~/ lbNewH;
                } else if (sensorOrientation == 0) {
                  srcX = (rx * width) ~/ lbNewW;
                  srcY = (ry * height) ~/ lbNewH;
                } else {
                  srcX = ((lbNewH - 1 - ry) * width) ~/ lbNewH;
                  srcY = (rx * height) ~/ lbNewW;
                }
              } else {
                srcX = (rx * width) ~/ lbNewW;
                srcY = (ry * height) ~/ lbNewH;
              }

              final int yIdx = (srcY * yRowStride + srcX).clamp(0, yLen - 1);
              final int uvIndex = ((srcY >> 1) * uvRowStride + (srcX >> 1) * uvPixelStride).clamp(0, math.min(uLen, vLen) - 1);

              final int yVal = yPlane[yIdx];
              final int uVal = uPlane[uvIndex] - 128;
              final int vVal = vPlane[uvIndex] - 128;

              final int r = (yVal + ((359 * vVal) >> 8)).clamp(0, 255);
              final int g = (yVal - ((88 * uVal + 183 * vVal) >> 8)).clamp(0, 255);
              final int b = (yVal + ((454 * uVal) >> 8)).clamp(0, 255);

              writePixel(ty, tx, r, g, b);
            }
          }
        } else if (format == 'bgra8888') {
          final Uint8List bgra = planes[0];
          final int rowStride = yRowStride;
          final int bgraLen = bgra.length;
          final bool isAlreadyPortrait = width < height;

          for (int ty = 0; ty < inputSize; ty++) {
            final int ry = ty - lbPadY;
            final bool yInBox = ry >= 0 && ry < lbNewH;
            for (int tx = 0; tx < inputSize; tx++) {
              final int rx = tx - lbPadX;
              if (!yInBox || rx < 0 || rx >= lbNewW) {
                writePixel(ty, tx, padGray, padGray, padGray);
                continue;
              }

              final int srcX;
              final int srcY;
              if (!isAndroid && !isAlreadyPortrait) {
                srcX = (ry * width) ~/ lbNewH;
                srcY = ((lbNewW - 1 - rx) * height) ~/ lbNewW;
              } else {
                srcX = (rx * width) ~/ lbNewW;
                srcY = (ry * height) ~/ lbNewH;
              }

              final int pOffset = (srcY * rowStride + (srcX << 2)).clamp(0, bgraLen - 4);
              final int b = bgra[pOffset];
              final int g = bgra[pOffset + 1];
              final int r = bgra[pOffset + 2];

              writePixel(ty, tx, r, g, b);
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
        final List<DetectionResult> rawDetections = [];
        final double lowestThreshold = math.min(kEdgeSoftDeviceBlurConfidence, kMinPersonConfidence);

        // ===================================================================
        // CABANG 0: YOLO26 NMS-Free End-to-End ([1, 300, 6]: x1, y1, x2, y2, score, class_id)
        // ===================================================================
        if (outTensors.length == 1 && outTensors[0].shape.length == 3 && outTensors[0].shape[2] == 6) {
          final Float32List outBuf = readTensorAsFloat32(outTensors[0]);
          final int numRows = math.min(outTensors[0].shape[1], outBuf.length ~/ 6);

          for (int i = 0; i < numRows; i++) {
            final int base = i * 6;
            final double score = outBuf[base + 4];
            if (score.isNaN || score < lowestThreshold) continue;

            final int classIdx = outBuf[base + 5].round();
            String? label;
            if (customPhoneClassId != null) {
              if (classIdx == customPhoneClassId) label = 'cell phone';
            } else {
              // Model COCO 80-kelas: 0 = person, 67 = cell phone
              if (classIdx == 0) {
                label = 'person';
              } else if (classIdx == 67) {
                label = 'cell phone';
              }
            }
            if (label == null) continue;

            final bool isDevice = kForbiddenDeviceLabels.contains(label);
            final double preMinConfidence = isDevice ? kEdgeSoftDeviceBlurConfidence : kMinPersonConfidence;
            if (score < preMinConfidence) continue;

            double x1 = outBuf[base + 0];
            double y1 = outBuf[base + 1];
            double x2 = outBuf[base + 2];
            double y2 = outBuf[base + 3];

            // Auto-handle koordinat ternormalisasi [0..1] vs pixel [0..inputSize]
            if (x2 <= 1.5 && y2 <= 1.5 && x1 >= -0.5 && y1 >= -0.5) {
              x1 *= inputSize;
              y1 *= inputSize;
              x2 *= inputSize;
              y2 *= inputSize;
            }

            // Kembalikan dari koordinat letterbox ke koordinat frame kamera [0..1]
            final double rawLeft = ((x1 - lbPadX) / lbNewW).clamp(0.0, 1.0);
            final double top = ((y1 - lbPadY) / lbNewH).clamp(0.0, 1.0);
            final double rawRight = ((x2 - lbPadX) / lbNewW).clamp(0.0, 1.0);
            final double bottom = ((y2 - lbPadY) / lbNewH).clamp(0.0, 1.0);

            final double nWidth = (rawRight - rawLeft).abs();
            final double nHeight = (bottom - top).abs();
            if (nWidth < 1e-3 || nHeight < 1e-3) continue;

            final double nXCenter = rawLeft + (nWidth / 2);
            final double mirroredXCenter = 1.0 - nXCenter;
            final double left = (mirroredXCenter - (nWidth / 2)).clamp(0.0, 1.0);

            if (!passesWorkerDetectionFilter(label, score, left, top, nWidth, nHeight)) continue;

            rawDetections.add(
              DetectionResult(
                rect: Rect.fromLTWH(left, top, nWidth, nHeight),
                label: label,
                confidence: score,
              ),
            );
          }
        }
        // ===================================================================
        // CABANG A: EfficientDet 2-Output-Tensor ([1, N, 4] & [1, N, 90])
        // ===================================================================
        else if (outTensors.length == 2) {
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

          // Hanya periksa 2 kelas relevan (COCO 90-label: 0=person, 76=cell phone; remote dihapus)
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
            final double preMinConfidence = bestIsDevice ? kEdgeSoftDeviceBlurConfidence : kMinPersonConfidence;
            if (score < preMinConfidence) continue;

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

            final double nXCenter = rawLeft + (nWidth / 2);
            final double mirroredXCenter = 1.0 - nXCenter;
            final double left = (mirroredXCenter - (nWidth / 2)).clamp(0.0, 1.0);

            if (!passesWorkerDetectionFilter(bestLabel, score, left, top, nWidth, nHeight)) continue;

            rawDetections.add(
              DetectionResult(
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
            final double preMinConfidence = isDevice ? kEdgeSoftDeviceBlurConfidence : kMinPersonConfidence;
            if (score < preMinConfidence) continue;

            final int bIdx = i * 4;
            if (bIdx + 3 >= boxes.length) continue;

            final double top = boxes[bIdx + 0].clamp(0.0, 1.0);
            final double rawLeft = boxes[bIdx + 1].clamp(0.0, 1.0);
            final double bottom = boxes[bIdx + 2].clamp(0.0, 1.0);
            final double rawRight = boxes[bIdx + 3].clamp(0.0, 1.0);

            final double nWidth = (rawRight - rawLeft).abs();
            final double nHeight = (bottom - top).abs();

            final double nXCenter = rawLeft + (nWidth / 2);
            final double mirroredXCenter = 1.0 - nXCenter;
            final double left = (mirroredXCenter - (nWidth / 2)).clamp(0.0, 1.0);

            if (!passesWorkerDetectionFilter(label, score, left, top, nWidth, nHeight)) continue;

            rawDetections.add(
              DetectionResult(
                rect: Rect.fromLTWH(left, top, nWidth, nHeight),
                label: label,
                confidence: score,
              ),
            );
          }
        }

        final Map<String, List<DetectionResult>> grouped = {};
        for (var d in rawDetections) {
          grouped.putIfAbsent(d.label, () => []).add(d);
        }

        final List<Map<String, dynamic>> finalResults = [];
        grouped.forEach((label, boxes) {
          boxes.sort((a, b) => b.confidence.compareTo(a.confidence));
          final List<DetectionResult> selectedBoxes = [];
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
        debugPrint("EfficientDet worker frame error: $e");
        replyPort.send(<Map<String, dynamic>>[]);
      }
    }
  });
}

class _StaticBgRegion {
  Rect rect;
  final DateTime firstSeen;
  DateTime lastSeen;
  int stationaryHits;
  bool isSuppressed;

  _StaticBgRegion({
    required this.rect,
    required this.firstSeen,
    required this.lastSeen,
    this.stationaryHits = 1,
    this.isSuppressed = false,
  });
}

// =======================================================================
// 2. KELAS UTAMA PROCTORING (YOLO26n / EFFICIENTDET + ML KIT FACE + HYBRID VERIF)
// =======================================================================
class ProctoringHelper {
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;
  bool isPaused = false;

  final String schoolId;
  final String examId;
  final String examResultId;
  final int sensorOrientation;
  final CameraLensDirection lensDirection;
  final EfficientDetModelVariant modelVariant;

  final List<double> referenceEmbedding;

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
  final List<bool> _recentStrictDeviceWindow = <bool>[];
  Uint8List? _pendingDeviceEvidenceBytes;
  bool _isDeviceBlurActive = false;
  int _cleanDeviceFrames = 0;

  // Filter objek latar statis (bingkai foto, papan, poster, saklar di dinding) agar tidak false-positive sebagai HP
  final List<_StaticBgRegion> _staticBgRegions = <_StaticBgRegion>[];
  DateTime? _proctoringStartedAt;

  int _unfocusedFrameCount = 0;
  bool _currentlyFocused = true;
  String _currentFocusReason = '';

  /// True saat kandidat HP / 2 orang / tidak fokus aktif -> ExamPlayerController mempercepat interval frame (300ms -> 150ms).
  bool get isElevatedWatchActive => _isDeviceBlurActive || _multipleFaceSince != null || _unfocusedFrameCount > 0 || _recentStrictDeviceWindow.contains(true);

  final Function(String type, String title, String message, String? photoUrl) onViolationDetected;
  final Future<Uint8List?> Function() capturePhotoCallback;
  final Function(List<DetectionResult> detections)? onDetectionsUpdated;
  final Function(bool isFocused, String reason)? onFocusStateChanged;
  final Function(Uint8List imageBytes)? onBackgroundFaceVerified;
  final bool hasInitialSessionProof;

  Isolate? _isolate;
  SendPort? _isolateSendPort;
  ReceivePort? _receivePort;
  Completer<List<dynamic>>? _frameCompleter;

  FaceDetector? _faceDetector;

  ProctoringHelper({
    required this.schoolId,
    required this.examId,
    required this.examResultId,
    required this.onViolationDetected,
    required this.capturePhotoCallback,
    this.sensorOrientation = 270,
    this.lensDirection = CameraLensDirection.front,
    this.referenceEmbedding = const [],
    this.modelVariant = kDefaultEfficientDetModel,
    this.onDetectionsUpdated,
    this.onFocusStateChanged,
    this.onBackgroundFaceVerified,
    this.hasInitialSessionProof = false,
  }) : _hasUploadedSessionFaceProof = hasInitialSessionProof;

  /// Memuat model AI sesuai pilihan `modelVariant` (default: `yolo26nPhone`).
  /// Jika file model pilihan utama belum ada di folder assets/models/, otomatis fallback berurutan ke varian yang tersedia.
  Future<(Uint8List bytes, int inputSize, bool isYolo, int? customPhoneClassId)> _loadEfficientDetModel() async {
    final List<EfficientDetModelVariant> candidates = <EfficientDetModelVariant>[
      modelVariant,
      ...EfficientDetModelVariant.values.where((v) => v != modelVariant),
    ];

    Object? lastError;
    for (final variant in candidates) {
      try {
        final ByteData data = await rootBundle.load(variant.assetPath);
        if (variant == modelVariant) {
          debugPrint("✅ ProctoringHelper: Menggunakan ${variant.displayName}");
        } else {
          debugPrint("ℹ️ ProctoringHelper: File ${modelVariant.assetPath} tidak ditemukan, beralih ke ${variant.displayName}");
        }
        return (data.buffer.asUint8List(), variant.inputSize, variant.isYolo, variant.customPhoneClassId);
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('Tidak ada file model proctoring yang ditemukan di assets/models/ ($lastError)');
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

      final (Uint8List modelBytes, int modelInputSize, bool isYolo, int? customPhoneClassId) = await _loadEfficientDetModel();

      _receivePort = ReceivePort();
      _isolate = await Isolate.spawn(efficientDetProctoringWorkerEntry, _receivePort!.sendPort);

      final Completer<bool> initCompleter = Completer<bool>();

      _receivePort!.listen((message) {
        if (message is SendPort) {
          _isolateSendPort = message;
          _isolateSendPort!.send([
            RootIsolateToken.instance!,
            modelBytes,
            modelInputSize,
            isYolo,
            customPhoneClassId,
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
    } catch (e) {
      debugPrint("ProctoringHelper Error Initializing: $e");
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
      debugPrint("Failed to initialize persistent Face Isolate: $e");
      _faceIsolateInitFuture = null;
    }
  }

  void resume() {
    isPaused = false;
    _resetCounters();
    _updateFocusState(true, '');
  }

  // =======================================================================
  // --- INFERENSI FRAME KAMERA ---
  // =======================================================================
  Future<void> processCameraFrame(CameraImage cameraImage) async {
    if (!_isInitialized || isPaused || _isolateSendPort == null || _receivePort == null) return;
    if (_frameCompleter != null && !_frameCompleter!.isCompleted) return;

    try {
      // 1. Kirim frame ke YOLO Background Isolate LEBIH DULU agar jalan PARALEL dengan ML Kit Face Detection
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
      final Future<List<dynamic>> yoloFuture = _frameCompleter!.future.timeout(
        const Duration(milliseconds: 1800),
        onTimeout: () {
          if (_frameCompleter != null && !_frameCompleter!.isCompleted) {
            _frameCompleter!.complete(<dynamic>[]);
          }
          return <dynamic>[];
        },
      );

      // 2. Deteksi Wajah ML Kit paralel dengan YOLO, lalu saring wajah teman yang jauh di belakang
      final List<Face> rawFaces = await _detectFacesWithMlKit(cameraImage);
      final List<Face> faces = _filterCloseFaces(rawFaces, cameraImage);

      // 3. Jika wajah belum terverifikasi (misal baru masuk atau kembali ke kamera),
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

      if (isPaused) {
        await yoloFuture;
        return;
      }

      // 4. Ambil hasil YOLO (umumnya sudah selesai saat ML Kit rampung)
      final List<dynamic> rawResults = await yoloFuture;

      final List<DetectionResult> rawParsedDetections = rawResults.map((e) {
        final Map<String, dynamic> data = e as Map<String, dynamic>;
        return DetectionResult(
          label: data['label'],
          confidence: data['confidence'],
          rect: Rect.fromLTWH(data['left'], data['top'], data['width'], data['height']),
        );
      }).toList();

      final Rect? studentBodyZone = _computeStudentBodyZone(faces, cameraImage);
      final ({List<DetectionResult> activeDetections, bool inWarmupHold}) bgFilter = _filterStaticBackgroundDevices(rawParsedDetections, studentBodyZone);

      onDetectionsUpdated?.call(bgFilter.activeDetections);
      await _evaluateViolations(
        bgFilter.activeDetections,
        faces,
        suppressStrictDuringWarmup: bgFilter.inWarmupHold,
      );
      if (!isPaused) {
        _evaluateFaceFocus(faces);
      }
    } catch (e) {
      debugPrint("Camera processing error: $e");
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

      debugPrint("🔍 [Proctoring BG Face] score: ${(response.similarityScore * 100).toStringAsFixed(1)}% (threshold: ${(kBgFaceSimilarityThreshold * 100).toStringAsFixed(0)}%)");

      if (response.similarityScore >= kBgFaceSimilarityThreshold) {
        if (trackingId != null) {
          _verifiedTrackingId = trackingId;
        }
        _failedMatchCount = 0;

        // Jika sebelumnya menampilkan Guided Blur Shield untuk verifikasi wajah, langsung buka kunci layar!
        if (_isGuidedVerificationActive) {
          _isGuidedVerificationActive = false;
          if (!_isDeviceBlurActive && _multipleFaceSince == null) {
            _updateFocusState(true, '');
          }
        }

        // Hanya unggah bukti wajah saat masuk/resume ujian (maksimal 1x per sesi jika belum ada initialFaceProofUrl),
        // tidak diunggah berulang kali setiap verifikasi background agar tidak membebani server.
        if (!_hasUploadedSessionFaceProof && response.imageBytes != null) {
          _hasUploadedSessionFaceProof = true;
          onBackgroundFaceVerified?.call(response.imageBytes!);
        }
      } else {
        _failedMatchCount++;

        // Mode Hybrid: Setelah 3x gagal diam-diam di background (misal karena siswa miring/tertutup tangan),
        // tampilkan Focus Blur Shield non-pelanggaran agar siswa sadar & menegakkan wajah ke kamera sebentar.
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
  // --- ML KIT FACE DETECTION ---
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

    if (faces.isNotEmpty) {
      Face primaryFace = faces.first;
      if (faces.length > 1) {
        primaryFace = faces.reduce(
          (a, b) => (a.boundingBox.width * a.boundingBox.height) >= (b.boundingBox.width * b.boundingBox.height) ? a : b,
        );
      }

      final double yaw = (primaryFace.headEulerAngleY ?? 0.0).abs();
      final double pitch = (primaryFace.headEulerAngleX ?? 0.0).abs();
      final double roll = (primaryFace.headEulerAngleZ ?? 0.0).abs();
      final bool isHeadTurned = yaw > kMaxHeadYawAngle || pitch > kMaxHeadPitchAngle || roll > kMaxHeadRollAngle;

      if (_isDeviceBlurActive) {
        if (!isHeadTurned) _unfocusedFrameCount = 0;
        _updateFocusState(
          false,
          AppHelper.translate("forbidden_device_detected_desc"),
        );
        return;
      }

      if (_multipleFaceSince != null) {
        _updateFocusState(
          false,
          AppHelper.translate("multiple_people_detected_desc"),
        );
        return;
      }

      if (_isGuidedVerificationActive) {
        _updateFocusState(
          false,
          AppHelper.translate("guided_face_reverification_desc"),
        );
        return;
      }

      if (isHeadTurned) {
        _unfocusedFrameCount++;
        if (_unfocusedFrameCount >= 3) {
          _updateFocusState(
            false,
            AppHelper.translate("unfocused_head_turn_desc"),
          );
        }
        return;
      }

      _unfocusedFrameCount = 0;
      _updateFocusState(true, '');
      return;
    }

    if (_isDeviceBlurActive) {
      _updateFocusState(
        false,
        AppHelper.translate("forbidden_device_detected_desc"),
      );
      return;
    }

    if (_multipleFaceSince != null) {
      _updateFocusState(
        false,
        AppHelper.translate("multiple_people_detected_desc"),
      );
      return;
    }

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
  }

  void _updateFocusState(bool isFocused, String reason) {
    if (_currentlyFocused != isFocused || _currentFocusReason != reason) {
      _currentlyFocused = isFocused;
      _currentFocusReason = reason;
      onFocusStateChanged?.call(isFocused, reason);
    }
  }

  double _rectIoU(Rect a, Rect b) {
    final Rect inter = a.intersect(b);
    if (inter.width <= 0 || inter.height <= 0) return 0.0;
    final double interArea = inter.width * inter.height;
    final double unionArea = (a.width * a.height) + (b.width * b.height) - interArea;
    return unionArea > 0 ? interArea / unionArea : 0.0;
  }

  /// Menghitung zona wajah + dada/tangan siswa (ternormalisasi [0..1] dan ter-mirror untuk kamera depan).
  /// Deteksi HP yang menyentuh zona ini TIDAK PERNAH diabaikan sebagai benda latar statis.
  Rect? _computeStudentBodyZone(List<Face> faces, CameraImage image) {
    if (faces.isEmpty || image.width <= 0 || image.height <= 0) return null;
    Face primaryFace = faces.first;
    if (faces.length > 1) {
      primaryFace = faces.reduce(
        (a, b) => (a.boundingBox.width * a.boundingBox.height) >= (b.boundingBox.width * b.boundingBox.height) ? a : b,
      );
    }

    final bool swapsAxes = UniversalPlatform.isAndroid && (sensorOrientation == 90 || sensorOrientation == 270);
    final double rotW = (swapsAxes ? image.height : image.width).toDouble();
    final double rotH = (swapsAxes ? image.width : image.height).toDouble();
    if (rotW <= 0 || rotH <= 0) return null;

    final Rect box = primaryFace.boundingBox;
    final double rawLeft = (box.left / rotW).clamp(0.0, 1.0);
    final double rawRight = (box.right / rotW).clamp(0.0, 1.0);
    final double faceTop = (box.top / rotH).clamp(0.0, 1.0);
    final double faceWidth = (rawRight - rawLeft).abs();

    final double mirroredLeft = (1.0 - rawRight).clamp(0.0, 1.0);
    final double mirroredRight = (1.0 - rawLeft).clamp(0.0, 1.0);
    final double padX = faceWidth * 0.40;

    return Rect.fromLTRB(
      (mirroredLeft - padX).clamp(0.0, 1.0),
      (faceTop - 0.05).clamp(0.0, 1.0),
      (mirroredRight + padX).clamp(0.0, 1.0),
      1.0,
    );
  }

  /// Menyaring benda persegi statis di latar belakang (bingkai foto, papan, poster, saklar)
  /// yang posisinya diam di luar zona tubuh siswa, agar tidak memicu false-positive HP.
  ({List<DetectionResult> activeDetections, bool inWarmupHold}) _filterStaticBackgroundDevices(
    List<DetectionResult> detections,
    Rect? studentBodyZone,
  ) {
    final DateTime now = DateTime.now();
    _proctoringStartedAt ??= now;
    final bool inWarmup = now.difference(_proctoringStartedAt!).inMilliseconds < 3500;

    // Bersihkan region latar lama yang sudah tidak terlihat > 20 detik (misal siswa pindah posisi HP)
    _staticBgRegions.removeWhere((r) => now.difference(r.lastSeen).inSeconds > 20);

    final List<DetectionResult> active = <DetectionResult>[];
    bool hasWarmupBackgroundCandidate = false;

    for (final d in detections) {
      if (!kForbiddenDeviceLabels.contains(d.label)) {
        active.add(d);
        continue;
      }

      // Jika kotak HP tumpang tindih dengan area wajah/dada/tangan siswa, JANGAN pernah dianggap bingkai dinding!
      final bool overlapsStudent = studentBodyZone != null && d.rect.overlaps(studentBodyZone);
      if (overlapsStudent) {
        active.add(d);
        continue;
      }

      // Cari region latar statis yang cocok (IoU >= 0.68)
      _StaticBgRegion? matched;
      for (final region in _staticBgRegions) {
        if (_rectIoU(d.rect, region.rect) >= 0.68) {
          matched = region;
          break;
        }
      }

      if (matched == null) {
        _staticBgRegions.add(_StaticBgRegion(rect: d.rect, firstSeen: now, lastSeen: now));
        if (inWarmup) {
          hasWarmupBackgroundCandidate = true;
        } else {
          active.add(d);
        }
      } else {
        matched.lastSeen = now;
        matched.stationaryHits++;
        // Perbarui koordinat rata-rata ringan agar stabil terhadap getaran kecil tangan
        matched.rect = Rect.fromLTRB(
          (matched.rect.left * 0.8) + (d.rect.left * 0.2),
          (matched.rect.top * 0.8) + (d.rect.top * 0.2),
          (matched.rect.right * 0.8) + (d.rect.right * 0.2),
          (matched.rect.bottom * 0.8) + (d.rect.bottom * 0.2),
        );

        final int aliveMs = now.difference(matched.firstSeen).inMilliseconds;
        // Selama warmup: cukup 3 hit dalam >= 1.5s; setelah warmup: diam >= 4.5s (>= 8 hit)
        if (!matched.isSuppressed && ((inWarmup && matched.stationaryHits >= 3 && aliveMs >= 1500) || (matched.stationaryHits >= 8 && aliveMs >= 4500))) {
          matched.isSuppressed = true;
          debugPrint('ℹ️ ProctoringHelper: Mengabaikan benda latar statis (bingkai/dinding) di ${matched.rect}');
        }

        if (matched.isSuppressed) {
          continue; // Abaikan bingkai dinding!
        }

        if (inWarmup) {
          hasWarmupBackgroundCandidate = true;
        } else {
          active.add(d);
        }
      }
    }

    return (activeDetections: active, inWarmupHold: inWarmup && hasWarmupBackgroundCandidate);
  }

  Future<void> _evaluateViolations(
    List<DetectionResult> finalDetections,
    List<Face> faces, {
    bool suppressStrictDuringWarmup = false,
  }) async {
    bool isSoftDeviceInThisFrame = false;
    bool isStrictDeviceInThisFrame = false;
    bool instantHighConfidenceHit = false;
    int personCount = 0;

    for (var detection in finalDetections) {
      if (kForbiddenDeviceLabels.contains(detection.label)) {
        final double boxArea = detection.rect.width * detection.rect.height;
        final double maxSide = math.max(detection.rect.width, detection.rect.height);
        final bool isEdge = isTouchingCameraEdge(
          detection.rect.left,
          detection.rect.top,
          detection.rect.width,
          detection.rect.height,
        );

        final double softConfReq = isEdge ? kEdgeSoftDeviceBlurConfidence : kSoftDeviceBlurConfidence;
        final double softAreaReq = isEdge ? kEdgeDeviceMinBoxArea : kSoftDeviceMinBoxArea;
        final double softDimReq = isEdge ? kEdgeDeviceMinDimension : kSoftDeviceMinDimension;

        // Tier 1 (Soft Blur Instan): langsung buramkan layar dalam 1 frame (110ms) tanpa penalti
        if (detection.confidence >= softConfReq && boxArea >= softAreaReq && maxSide >= softDimReq) {
          isSoftDeviceInThisFrame = true;
        }

        final double strictConfReq = isEdge ? kEdgeMinDeviceConfidence : kMinDeviceConfidence;
        final double strictAreaReq = isEdge ? kEdgeStrictDeviceMinBoxArea : kMinDeviceBoxArea;
        final double strictDimReq = isEdge ? kEdgeStrictDeviceMinDimension : kMinDeviceDimension;
        final double highConfReq = isEdge ? kEdgeHighDeviceConfidence : kHighDeviceConfidence;

        // Tier 2 (Pelanggaran Resmi):
        // - Tengah layar: >= 0.78 langsung frame ke-1, atau >= 0.60 konsisten 2 dari 4 frame.
        // - Tepi layar (ujung HP dari samping/bawah): >= 0.70 langsung frame ke-1, atau >= 0.48 konsisten 2 dari 4 frame.
        if (!suppressStrictDuringWarmup && detection.confidence >= strictConfReq && boxArea >= strictAreaReq && maxSide >= strictDimReq) {
          isStrictDeviceInThisFrame = true;
          if (detection.confidence >= highConfReq) {
            instantHighConfidenceHit = true;
          }
        }
      } else if (detection.label == 'person') {
        personCount++;
      }
    }

    // Aktifkan / lepas Blur Instan Tier 1
    if (isSoftDeviceInThisFrame) {
      _cleanDeviceFrames = 0;
      _isDeviceBlurActive = true;
      _updateFocusState(
        false,
        AppHelper.translate("forbidden_device_detected_desc"),
      );
    } else if (_isDeviceBlurActive) {
      _cleanDeviceFrames++;
      if (_cleanDeviceFrames >= 4) {
        _isDeviceBlurActive = false;
        _cleanDeviceFrames = 0;
      }
    }

    // Tier 2: HP jelas langsung jepret & penalti pada frame ke-1;
    // skor sedang tetap butuh 2 dari 4 frame agar anti false-positive.
    _recentStrictDeviceWindow.add(isStrictDeviceInThisFrame);
    if (_recentStrictDeviceWindow.length > kDeviceSlidingWindowSize) {
      _recentStrictDeviceWindow.removeAt(0);
    }

    if (isStrictDeviceInThisFrame) {
      // Tangkap snapshot bukti segera saat HP terlihat di frame (selama belum ada)
      _pendingDeviceEvidenceBytes ??= await capturePhotoCallback();

      final int hitsInWindow = _recentStrictDeviceWindow.where((hit) => hit).length;
      if (hitsInWindow >= kDeviceHitsRequiredInWindow || instantHighConfidenceHit) {
        final Uint8List? capturedAtMoment = _pendingDeviceEvidenceBytes;
        _recentStrictDeviceWindow.clear();
        _pendingDeviceEvidenceBytes = null;
        await _triggerViolation(
          "DEVICE_DETECTED",
          AppHelper.translate("forbidden_device_detected"),
          AppHelper.translate("forbidden_device_detected_desc"),
          preferredEvidenceBytes: capturedAtMoment,
        );
        return;
      }
    } else if (!_recentStrictDeviceWindow.contains(true)) {
      _pendingDeviceEvidenceBytes = null;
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
      // Blur instan saat > 1 orang terdeteksi (meski belum mencapai batas 6 detik pelanggaran)
      if (!_isDeviceBlurActive) {
        _updateFocusState(
          false,
          AppHelper.translate("multiple_people_detected_desc"),
        );
      }
      if (_multipleFaceSince == null) {
        _multipleFaceSince = now;
      } else if (now.difference(_multipleFaceSince!).inSeconds >= kMultipleFaceViolationSeconds) {
        _multipleFaceSince = null;
        await _triggerViolation(
          "MULTIPLE_FACES",
          AppHelper.translate("suspicious_activity"),
          AppHelper.translate("multiple_people_detected_desc"),
        );
        return;
      }
    } else if (_multipleFaceSince != null) {
      _multipleFaceSince = null;
    }
  }

  Future<void> _triggerViolation(
    String type,
    String title,
    String message, {
    Uint8List? preferredEvidenceBytes,
    Uint8List? fallbackEvidenceBytes,
  }) async {
    isPaused = true;
    _resetCounters();
    // Pertahankan layar tetap buram selama proses jepret & upload WebP (~0.3s) agar tidak bocor soal.
    _updateFocusState(false, message);

    final Uint8List? rawScreenshotBytes = preferredEvidenceBytes ?? await capturePhotoCallback() ?? fallbackEvidenceBytes;
    final String? photoUrl = await _uploadEvidenceBytes(rawScreenshotBytes).timeout(
      const Duration(seconds: 3),
      onTimeout: () => null,
    );

    _updateFocusState(true, '');
    onViolationDetected(type, title, message, photoUrl);
  }

  Future<String?> _uploadEvidenceBytes(Uint8List? imageBytes) async {
    if (imageBytes == null) return null;
    File? rawFile;
    File? compFile;
    try {
      final Directory tempDir = await getTemporaryDirectory();
      final int nowMs = DateTime.now().millisecondsSinceEpoch;
      final String rawPath = '${tempDir.path}/raw_violation_$nowMs.jpg';
      rawFile = File(rawPath);
      await rawFile.writeAsBytes(imageBytes, flush: true);

      // Target ukuran ultra-hemat ~3-5 KB menggunakan WebP 240x320 (quality 24).
      String ext = 'webp';
      XFile? compressedImage;
      try {
        final String webpTargetPath = '${tempDir.path}/violation_$nowMs.webp';
        compressedImage = await FlutterImageCompress.compressAndGetFile(
          rawFile.path,
          webpTargetPath,
          format: CompressFormat.webp,
          quality: 24,
          minWidth: 240,
          minHeight: 320,
        );
      } catch (e) {
        debugPrint('ProctoringHelper: WebP compress unavailable, falling back to JPEG - $e');
        compressedImage = null;
      }

      // Fallback otomatis ke JPEG jika perangkat (mis. iOS lama) tidak mendukung encode WebP.
      if (compressedImage == null) {
        ext = 'jpg';
        final String jpgTargetPath = '${tempDir.path}/violation_$nowMs.jpg';
        compressedImage = await FlutterImageCompress.compressAndGetFile(
          rawFile.path,
          jpgTargetPath,
          format: CompressFormat.jpeg,
          quality: 22,
          minWidth: 240,
          minHeight: 320,
        );
      }

      if (compressedImage == null) {
        return null;
      }

      compFile = File(compressedImage.path);
      final String uploadPath = 'exam_violations/$schoolId/$examId/${examResultId}_$nowMs.$ext';
      final TaskSnapshot? snapshot = await StorageService.uploadFileData(
        path: uploadPath,
        file: compFile,
      );

      if (snapshot != null) {
        return await snapshot.ref.getDownloadURL();
      }
      return null;
    } catch (e) {
      debugPrint('ProctoringHelper: Failed to upload evidence photo - $e');
      return null;
    } finally {
      try {
        if (rawFile != null && rawFile.existsSync()) rawFile.deleteSync();
        if (compFile != null && compFile.existsSync()) compFile.deleteSync();
      } catch (_) {}
    }
  }

  void _resetCounters() {
    _noFaceSince = null;
    _multipleFaceSince = null;
    _recentStrictDeviceWindow.clear();
    _pendingDeviceEvidenceBytes = null;
    _isDeviceBlurActive = false;
    _cleanDeviceFrames = 0;
    _unfocusedFrameCount = 0;
    _failedMatchCount = 0;
    _verifiedTrackingId = null;
    _isGuidedVerificationActive = false;
  }

  void dispose() {
    _isInitialized = false;
    isPaused = true;
    _staticBgRegions.clear();
    _proctoringStartedAt = null;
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
