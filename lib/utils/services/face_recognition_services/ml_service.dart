import 'dart:developer' as dev;
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as imglib;

class FaceData {
  final List<double> embedding;
  final Uint8List imageBytes;

  FaceData({required this.embedding, required this.imageBytes});
}

class MLService {
  CompiledModel? _compiledModel;
  Interpreter? _fallbackInterpreter;
  Uint8List? _modelBytesCache;
  double threshold = 0.50;

  Future<void> initialize() async {
    const String modelPath = 'assets/models/mobilefacenet.tflite';

    try {
      final ByteData modelData = await rootBundle.load(modelPath);
      final Uint8List modelBytes = modelData.buffer.asUint8List();
      await initializeFromBytes(modelBytes);
    } catch (e) {
      dev.log('❌ MLService Fatal Error: $e');
    }
  }

  /// Memuat MobileFaceNet menggunakan konfigurasi akselerator yang identik dengan
  /// saat registrasi & verifikasi awal (NPU/GPU/CPU), disertai fallback Interpreter FP32
  /// jika perangkat gagal menginisialisasi CompiledModel.
  Future<void> initializeFromBytes(Uint8List modelBytes) async {
    _modelBytesCache = modelBytes;
    try {
      _compiledModel = CompiledModel.fromBuffer(
        modelBytes,
        accelerators: {
          Accelerator.npu,
          if (!Platform.isIOS && !Platform.isMacOS) Accelerator.gpu,
          Accelerator.cpu,
        },
      );
      dev.log('✅ MLService: Model berhasil dimuat dengan Hardware Acceleration');
    } catch (e) {
      dev.log('⚠️ Gagal dengan NPU/GPU ($e), beralih ke Interpreter CPU FP32...');
      _initFallbackInterpreter(modelBytes);
    }
  }

  void _initFallbackInterpreter(Uint8List modelBytes) {
    try {
      final options = InterpreterOptions()..threads = 4;
      _fallbackInterpreter = Interpreter.fromBuffer(modelBytes, options: options);
      _fallbackInterpreter!.allocateTensors();
      dev.log('✅ MLService: Model berhasil dimuat dengan Interpreter CPU FP32');
    } catch (e) {
      try {
        _compiledModel = CompiledModel.fromBuffer(
          modelBytes,
          accelerators: {Accelerator.cpu},
        );
      } catch (err) {
        dev.log('❌ MLService Isolate Fatal Error: $err');
      }
    }
  }

  List<double> _runInferenceWithFallback(Float32List inputTensor) {
    if (_compiledModel != null) {
      try {
        final outputs = _compiledModel!.run([inputTensor]);
        if (outputs.isNotEmpty && outputs[0].isNotEmpty && !outputs[0][0].isNaN) {
          return List<double>.from(outputs[0]);
        }
      } catch (e) {
        dev.log('⚠️ CompiledModel run error ($e), switching to Interpreter FP32...');
      }
    }

    if (_fallbackInterpreter == null && _modelBytesCache != null) {
      _initFallbackInterpreter(_modelBytesCache!);
    }

    if (_fallbackInterpreter != null) {
      _fallbackInterpreter!.getInputTensor(0).data = inputTensor.buffer.asUint8List();
      _fallbackInterpreter!.invoke();
      final Uint8List rawOut = _fallbackInterpreter!.getOutputTensor(0).data;
      final Uint8List alignedCopy = Uint8List.fromList(rawOut);
      final Float32List floatOut = alignedCopy.buffer.asFloat32List();
      return List<double>.from(floatOut);
    }

    throw Exception('MLService: Tidak ada engine inferensi yang aktif');
  }

  /// Menerima sensorOrientation & lensDirection secara dinamis
  FaceData extractFaceData(
    CameraImage cameraImage,
    Face face, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) {
    // 1. Crop wajah (otomatis meluruskan wajah yang miring & mendukung rowStride)
    imglib.Image croppedImage = _cropFace(
      cameraImage,
      face,
      sensorOrientation: sensorOrientation,
      lensDirection: lensDirection,
    );

    // 2. Encode JPG untuk bukti foto
    Uint8List imageBytes = Uint8List.fromList(imglib.encodeJpg(croppedImage, quality: 85));

    // 3. Preproses Tensor 112x112
    imglib.Image img = imglib.copyResizeCropSquare(croppedImage, size: 112);
    Float32List inputTensor = imageToByteListFloat32(img);

    // 4. Run Model
    final List<double> embedding = _runInferenceWithFallback(inputTensor);

    return FaceData(
      embedding: embedding,
      imageBytes: imageBytes,
    );
  }

  List<double> extractEmbedding(
    CameraImage cameraImage,
    Face face, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) {
    Float32List inputTensor = _preProcess(
      cameraImage,
      face,
      sensorOrientation: sensorOrientation,
      lensDirection: lensDirection,
    );

    return _runInferenceWithFallback(inputTensor);
  }

  Float32List _preProcess(
    CameraImage image,
    Face faceDetected, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) {
    imglib.Image croppedImage = _cropFace(
      image,
      faceDetected,
      sensorOrientation: sensorOrientation,
      lensDirection: lensDirection,
    );
    imglib.Image img = imglib.copyResizeCropSquare(croppedImage, size: 112);

    return imageToByteListFloat32(img);
  }

  /// Konversi CameraImage ke imglib.Image yang 100% menghormati bytesPerRow (yRowStride).
  /// Mencegah gambar wajah rusak/miring (diagonal skew) saat CameraController menggunakan
  /// ResolutionPreset.medium (720x480 di mana bytesPerRow = 768 != width 720).
  imglib.Image _convertCameraImageSafe(CameraImage image) {
    final int width = image.width;
    final int height = image.height;
    final imglib.Image img = imglib.Image(width: width, height: height);

    if (image.format.group == ImageFormatGroup.bgra8888 || image.planes.length == 1) {
      final Plane plane = image.planes[0];
      final Uint8List bytes = plane.bytes;
      final int rowStride = plane.bytesPerRow;
      final int bytesLen = bytes.length;

      for (int y = 0; y < height; y++) {
        final int rowOffset = y * rowStride;
        for (int x = 0; x < width; x++) {
          final int idx = (rowOffset + (x << 2)).clamp(0, bytesLen - 4);
          final int b = bytes[idx];
          final int g = bytes[idx + 1];
          final int r = bytes[idx + 2];
          final int a = bytes[idx + 3];
          img.setPixelRgba(x, y, r, g, b, a);
        }
      }
      return img;
    }

    // Format YUV420 (Android) dengan dukungan penuh yRowStride & uvPixelStride
    final Plane yPlane = image.planes[0];
    final Plane uPlane = image.planes[1];
    final Plane vPlane = image.planes[2];

    final Uint8List yBytes = yPlane.bytes;
    final Uint8List uBytes = uPlane.bytes;
    final Uint8List vBytes = vPlane.bytes;

    final int yRowStride = yPlane.bytesPerRow;
    final int yPixelStride = yPlane.bytesPerPixel ?? 1;
    final int uvRowStride = uPlane.bytesPerRow;
    final int uvPixelStride = uPlane.bytesPerPixel ?? 1;

    final int yLen = yBytes.length;
    final int uvMaxLen = min(uBytes.length, vBytes.length);

    for (int y = 0; y < height; y++) {
      final int yRowOffset = y * yRowStride;
      final int uvRowOffset = (y >> 1) * uvRowStride;

      for (int x = 0; x < width; x++) {
        final int yIndex = (yRowOffset + x * yPixelStride).clamp(0, yLen - 1);
        final int uvIndex = (uvRowOffset + (x >> 1) * uvPixelStride).clamp(0, uvMaxLen - 1);

        final int yp = yBytes[yIndex];
        final int up = uBytes[uvIndex];
        final int vp = vBytes[uvIndex];

        // Rumus konversi warna identik dengan image_converter.dart agar embedding 100% konsisten
        final int r = (yp + vp * 1436 / 1024 - 179).round().clamp(0, 255);
        final int g = (yp - up * 46549 / 131072 + 44 - vp * 93604 / 131072 + 91).round().clamp(0, 255);
        final int b = (yp + up * 1814 / 1024 - 227).round().clamp(0, 255);

        img.setPixelRgb(x, y, r, g, b);
      }
    }

    return img;
  }

  imglib.Image _cropFace(
    CameraImage image,
    Face faceDetected, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) {
    // 1. Konversi CameraImage ke format imglib.Image dengan stride-safe converter
    imglib.Image convertedImage = _convertCameraImageSafe(image);
    int rotationAngle = sensorOrientation;

    // 🔹 GUARD CLAMP iOS: Cegah rotasi berlebih jika buffer sudah portrait
    if (Platform.isIOS && convertedImage.width < convertedImage.height) {
      rotationAngle = 0;
    }

    imglib.Image rotatedImage = convertedImage;
    if (rotationAngle != 0) {
      rotatedImage = imglib.copyRotate(convertedImage, angle: rotationAngle);
    }

    // 2. Standarisasi Mirroring Kamera Depan iOS
    bool isIOSMirrored = Platform.isIOS && lensDirection == CameraLensDirection.front;
    if (isIOSMirrored) {
      rotatedImage = imglib.flipHorizontal(rotatedImage);
    }

    // 3. Ambil koordinat awal wajah dari ML Kit
    double left = faceDetected.boundingBox.left;
    double top = faceDetected.boundingBox.top;
    double right = faceDetected.boundingBox.right;
    double bottom = faceDetected.boundingBox.bottom;

    // 4. Sesuaikan koordinat X jika di-flip pada iOS
    if (isIOSMirrored) {
      double originalLeft = left;
      left = rotatedImage.width.toDouble() - right;
      right = rotatedImage.width.toDouble() - originalLeft;
    }

    final double maxW = rotatedImage.width.toDouble();
    final double maxH = rotatedImage.height.toDouble();

    // 5. 🔹 AUTO-ALIGNMENT KEPALA MIRING (IN-PLANE ROLL ALIGNMENT):
    // Saat siswa mengerjakan soal sambil menopang dagu / miring, MobileFaceNet dapat
    // kehilangan akurasi jika garis mata miring. Kita hitung sudut kemiringan antar mata
    // dari landmark ML Kit lalu luruskan crop wajah sebelum masuk ke MobileFaceNet.
    double rollCorrectionDeg = 0.0;
    final leftEyeLm = faceDetected.landmarks[FaceLandmarkType.leftEye]?.position;
    final rightEyeLm = faceDetected.landmarks[FaceLandmarkType.rightEye]?.position;

    if (leftEyeLm != null && rightEyeLm != null) {
      double lx = leftEyeLm.x.toDouble();
      double ly = leftEyeLm.y.toDouble();
      double rx = rightEyeLm.x.toDouble();
      double ry = rightEyeLm.y.toDouble();

      if (isIOSMirrored) {
        lx = maxW - lx;
        rx = maxW - rx;
      }

      final double x1 = lx <= rx ? lx : rx;
      final double y1 = lx <= rx ? ly : ry;
      final double x2 = lx <= rx ? rx : lx;
      final double y2 = lx <= rx ? ry : ly;

      final double dx = x2 - x1;
      final double dy = y2 - y1;
      if (dx.abs() > 8.0) {
        final double eyeAngleDeg = atan2(dy, dx) * 180.0 / pi;
        if (eyeAngleDeg.abs() >= 6.0 && eyeAngleDeg.abs() <= 45.0) {
          rollCorrectionDeg = -eyeAngleDeg;
        }
      }
    }

    if (rollCorrectionDeg.abs() >= 6.0) {
      final double faceW = (right - left).abs();
      final double faceH = (bottom - top).abs();
      final double pad = max(faceW, faceH) * 0.35 + 12.0;

      final int px = (left - pad).round().clamp(0, max(0, rotatedImage.width - 2));
      final int py = (top - pad).round().clamp(0, max(0, rotatedImage.height - 2));
      final int pw = ((right + pad) - px).round().clamp(1, rotatedImage.width - px);
      final int ph = ((bottom + pad) - py).round().clamp(1, rotatedImage.height - py);

      final imglib.Image paddedCrop = imglib.copyCrop(
        rotatedImage,
        x: px,
        y: py,
        width: pw,
        height: ph,
      );

      final imglib.Image straightened = imglib.copyRotate(paddedCrop, angle: rollCorrectionDeg);
      final int targetW = (faceW + 20.0).round().clamp(1, straightened.width);
      final int targetH = (faceH + 20.0).round().clamp(1, straightened.height);
      final int cx = ((straightened.width - targetW) ~/ 2).clamp(0, max(0, straightened.width - targetW));
      final int cy = ((straightened.height - targetH) ~/ 2).clamp(0, max(0, straightened.height - targetH));

      return imglib.copyCrop(
        straightened,
        x: cx,
        y: cy,
        width: targetW,
        height: targetH,
      );
    }

    // 6. Beri padding margin standar jika wajah sudah tegak (< 6 derajat)
    left = (left - 10.0).clamp(0.0, max(0.0, maxW - 2.0));
    top = (top - 10.0).clamp(0.0, max(0.0, maxH - 2.0));
    right = (right + 10.0).clamp(left + 1.0, maxW);
    bottom = (bottom + 10.0).clamp(top + 1.0, maxH);

    int x = left.round().clamp(0, max(0, rotatedImage.width - 1));
    int y = top.round().clamp(0, max(0, rotatedImage.height - 1));
    int w = (right - left).round().clamp(1, rotatedImage.width - x);
    int h = (bottom - top).round().clamp(1, rotatedImage.height - y);

    return imglib.copyCrop(
      rotatedImage,
      x: x,
      y: y,
      width: w,
      height: h,
    );
  }

  Float32List imageToByteListFloat32(imglib.Image image) {
    var convertedBytes = Float32List(1 * 112 * 112 * 3);
    var buffer = Float32List.view(convertedBytes.buffer);
    int pixelIndex = 0;

    for (var i = 0; i < 112; i++) {
      for (var j = 0; j < 112; j++) {
        final imglib.Pixel pixel = image.getPixel(j, i);
        buffer[pixelIndex++] = (pixel.r - 128) / 128;
        buffer[pixelIndex++] = (pixel.g - 128) / 128;
        buffer[pixelIndex++] = (pixel.b - 128) / 128;
      }
    }
    return convertedBytes.buffer.asFloat32List();
  }

  double calculateCosineSimilarity(List<double>? e1, List<double>? e2) {
    if (e1 == null || e2 == null || e1.isEmpty || e2.isEmpty) return -1.0;
    final int len = min(e1.length, e2.length);

    double dot = 0.0;
    double normA = 0.0;
    double normB = 0.0;

    for (int i = 0; i < len; i++) {
      final double a = e1[i];
      final double b = e2[i];
      if (a.isNaN || a.isInfinite || b.isNaN || b.isInfinite) {
        return -1.0;
      }
      dot += a * b;
      normA += a * a;
      normB += b * b;
    }

    final double denom = sqrt(normA) * sqrt(normB);
    if (denom <= 1e-12 || denom.isNaN) return -1.0;

    final double score = dot / denom;
    return score.isNaN ? -1.0 : score;
  }

  void dispose() {
    _compiledModel?.close();
    _compiledModel = null;
    _fallbackInterpreter?.close();
    _fallbackInterpreter = null;
  }
}
