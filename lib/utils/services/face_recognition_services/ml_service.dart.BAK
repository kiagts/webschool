import 'dart:developer' as dev;
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as imglib;

import 'image_converter.dart';

class FaceData {
  final List<double> embedding;
  final Uint8List imageBytes;

  FaceData({required this.embedding, required this.imageBytes});
}

class MLService {
  CompiledModel? _compiledModel;
  double threshold = 0.70;

  Future<void> initialize() async {
    final String modelPath = 'assets/models/mobilefacenet.tflite';

    try {
      // 1. Muat file bytes ke memori (jika gagal, akan langsung lari ke catch paling luar)
      final ByteData modelData = await rootBundle.load(modelPath);
      final Uint8List modelBytes = modelData.buffer.asUint8List();

      try {
        // 2. Percobaan Pertama: Gunakan NPU (dan GPU jika bukan Apple)
        _compiledModel = CompiledModel.fromBuffer(
          modelBytes,
          accelerators: {
            Accelerator.npu,
            // 🚨 Hindari mendaftarkan GPU di Apple agar tidak bentrok dengan NPU
            if (!Platform.isIOS && !Platform.isMacOS) Accelerator.gpu,
            Accelerator.cpu,
          },
        );
        dev.log('✅ MLService: Model berhasil dimuat dengan Hardware Acceleration');
      } catch (e) {
        dev.log('⚠️ Gagal dengan NPU/GPU: $e. Mencoba fallback ke CPU...');

        // 3. Percobaan Kedua (Fallback): HANYA gunakan CPU
        _compiledModel = CompiledModel.fromBuffer(
          modelBytes,
          accelerators: {
            Accelerator.cpu, // 🚨 Hanya daftarkan CPU
          },
        );
        dev.log('✅ MLService: Model berhasil dimuat dengan CPU Fallback');
      }
    } catch (e) {
      // Catch ini akan menangani error jika file model tidak ditemukan (salah path)
      // atau jika fallback CPU ternyata juga gagal dimuat.
      dev.log('❌ MLService Fatal Error: $e');
    }
  }

  /// 🔹 Didefinisikan ulang: Menerima sensorOrientation & lensDirection secara dinamis
  FaceData extractFaceData(
    CameraImage cameraImage,
    Face face, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) {
    if (_compiledModel == null) throw Exception('CompiledModel is null');

    // 1. Crop wajah berdasarkan rotasi dinamis
    imglib.Image croppedImage = _cropFace(
      cameraImage,
      face,
      sensorOrientation: sensorOrientation,
      lensDirection: lensDirection,
    );

    // 2. Encode JPG
    Uint8List imageBytes = Uint8List.fromList(imglib.encodeJpg(croppedImage, quality: 85));

    // 3. Preproses Tensor
    imglib.Image img = imglib.copyResizeCropSquare(croppedImage, size: 112);
    Float32List inputTensor = imageToByteListFloat32(img);

    // 4. Run Model
    final outputs = _compiledModel!.run([inputTensor]);
    final Float32List flatOutput = outputs[0];

    return FaceData(
      embedding: List<double>.from(flatOutput),
      imageBytes: imageBytes,
    );
  }

  List<double> extractEmbedding(
    CameraImage cameraImage,
    Face face, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) {
    if (_compiledModel == null) throw Exception('CompiledModel is null');

    Float32List inputTensor = _preProcess(
      cameraImage,
      face,
      sensorOrientation: sensorOrientation,
      lensDirection: lensDirection,
    );

    final outputs = _compiledModel!.run([inputTensor]);
    final Float32List flatOutput = outputs[0];

    return List<double>.from(flatOutput);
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

  // imglib.Image _cropFace(
  //   CameraImage image,
  //   Face faceDetected, {
  //   required int sensorOrientation,
  //   required CameraLensDirection lensDirection,
  // }) {
  //   // 🔹 Dapatkan gambar tegak (upright) secara dinamis
  //   imglib.Image rotatedImage = _convertAndRotateImage(
  //     image,
  //     sensorOrientation: sensorOrientation,
  //     lensDirection: lensDirection,
  //   );
  //
  //   // Clamp bounding box agar tidak melebihi batas area gambar
  //   double left = (faceDetected.boundingBox.left - 10.0).clamp(0, rotatedImage.width - 1.0);
  //   double top = (faceDetected.boundingBox.top - 10.0).clamp(0, rotatedImage.height - 1.0);
  //   double right = (faceDetected.boundingBox.right + 10.0).clamp(1.0, rotatedImage.width.toDouble());
  //   double bottom = (faceDetected.boundingBox.bottom + 10.0).clamp(1.0, rotatedImage.height.toDouble());
  //
  //   int w = (right - left).round().clamp(1, rotatedImage.width - left.round());
  //   int h = (bottom - top).round().clamp(1, rotatedImage.height - top.round());
  //
  //   return imglib.copyCrop(
  //     rotatedImage,
  //     x: left.round(),
  //     y: top.round(),
  //     width: w,
  //     height: h,
  //   );
  // }

  imglib.Image _cropFace(
    CameraImage image,
    Face faceDetected, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) {
    // 1. Konversi CameraImage ke format imglib.Image
    imglib.Image convertedImage = convertToImage(image);
    int rotationAngle = sensorOrientation;

    // 🔹 GUARD CLAMP iOS: Cegah rotasi berlebih jika buffer sudah portrait
    if (Platform.isIOS && convertedImage.width < convertedImage.height) {
      rotationAngle = 0;
    }

    imglib.Image rotatedImage = convertedImage;
    if (rotationAngle != 0) {
      rotatedImage = imglib.copyRotate(convertedImage, angle: rotationAngle);
    }

    // 2. 🚨 FIX CROSS-PLATFORM MIRRORING 🚨
    // Kamera depan iOS menghasilkan frame 'Mirrored' (seperti cermin).
    // Kamera depan Android menghasilkan frame 'Unmirrored' (asli sensor).
    // Kita wajib men-standardisasi keduanya menjadi UNMIRRORED agar AI
    // memproses orientasi dan sisi wajah yang konsisten di kedua OS.
    bool isIOSMirrored = Platform.isIOS && lensDirection == CameraLensDirection.front;

    if (isIOSMirrored) {
      rotatedImage = imglib.flipHorizontal(rotatedImage);
    }

    // 3. Ambil koordinat awal wajah dari ML Kit
    double left = faceDetected.boundingBox.left;
    double top = faceDetected.boundingBox.top;
    double right = faceDetected.boundingBox.right;
    double bottom = faceDetected.boundingBox.bottom;

    // 4. 🚨 FIX KOORDINAT BOUNDING BOX 🚨
    // Jika kita melakukan flip pada gambar iOS di atas, kita WAJIB membalik
    // titik koordinat X (kiri/kanan) pada Bounding Box. Jika tidak,
    // cropper akan memotong gambar background kosong (sisi yang salah).
    if (isIOSMirrored) {
      double originalLeft = left;
      left = rotatedImage.width.toDouble() - right;
      right = rotatedImage.width.toDouble() - originalLeft;
    }

    // 5. Beri padding margin & pastikan tidak melewati batas gambar (Clamp)
    left = (left - 10.0).clamp(0, rotatedImage.width - 1.0);
    top = (top - 10.0).clamp(0, rotatedImage.height - 1.0);
    right = (right + 10.0).clamp(1.0, rotatedImage.width.toDouble());
    bottom = (bottom + 10.0).clamp(1.0, rotatedImage.height.toDouble());

    int w = (right - left).round().clamp(1, rotatedImage.width - left.round());
    int h = (bottom - top).round().clamp(1, rotatedImage.height - top.round());

    // 6. Potong wajah akhir
    return imglib.copyCrop(
      rotatedImage,
      x: left.round(),
      y: top.round(),
      width: w,
      height: h,
    );
  }

  /// 🔹 ROTASI DINAMIS: Menggunakan sensorOrientation & lensDirection
  // imglib.Image _convertAndRotateImage(
  //   CameraImage image, {
  //   required int sensorOrientation,
  //   required CameraLensDirection lensDirection,
  // }) {
  //   imglib.Image convertedImage = convertToImage(image);
  //   int rotationAngle = sensorOrientation;
  //
  //   // 🔹 FIX KHUSUS iOS: Raw buffer iOS sering berlawanan arah dengan Android
  //   if (Platform.isIOS) {
  //     if (lensDirection == CameraLensDirection.front) {
  //       // Kamera depan iOS seringkali butuh diputar 270 derajat agar tegak, bukan 90
  //       rotationAngle = 270;
  //     } else {
  //       rotationAngle = 90;
  //     }
  //   }
  //
  //   // 🔹 GUARD CLAMP: Cek jika buffer gambar ternyata sudah tegak (portrait)
  //   // Di beberapa versi iOS, buffer terkadang sudah otomatis pre-rotated oleh sistem.
  //   // Jika lebarnya lebih kecil dari tinggi, berarti gambar sudah portrait.
  //   if (convertedImage.width < convertedImage.height) {
  //     rotationAngle = 0; // Jangan diputar lagi, nanti malah miring 90 derajat
  //   }
  //
  //   imglib.Image rotatedImage = convertedImage;
  //
  //   // Terapkan rotasi jika sudut tidak 0
  //   if (rotationAngle != 0) {
  //     rotatedImage = imglib.copyRotate(convertedImage, angle: rotationAngle);
  //   }
  //
  //   // Mirroring horizontal khusus untuk kamera depan agar hasil tidak terbalik
  //   if (lensDirection == CameraLensDirection.front) {
  //     rotatedImage = imglib.flipHorizontal(rotatedImage);
  //   }
  //
  //   return rotatedImage;
  // }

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
    if (e1 == null || e2 == null) throw Exception('Null argument');

    double dot = 0.0;
    double normA = 0.0;
    double normB = 0.0;

    for (int i = 0; i < e1.length; i++) {
      final double a = e1[i];
      final double b = e2[i];
      dot += a * b;
      normA += a * a;
      normB += b * b;
    }

    final double denom = sqrt(normA) * sqrt(normB);
    if (denom == 0.0) return -1.0;

    return dot / denom;
  }

  Future<void> initializeFromBytes(Uint8List modelBytes) async {
    try {
      try {
        _compiledModel = CompiledModel.fromBuffer(
          modelBytes,
          accelerators: {
            Accelerator.npu,
            if (!Platform.isIOS && !Platform.isMacOS) Accelerator.gpu,
            Accelerator.cpu,
          },
        );
      } catch (e) {
        dev.log('⚠️ Isolate gagal dengan NPU/GPU: $e. Fallback ke CPU...');
        _compiledModel = CompiledModel.fromBuffer(
          modelBytes,
          accelerators: {
            Accelerator.cpu, // 🚨 Hanya CPU
          },
        );
      }
    } catch (e) {
      dev.log('❌ MLService Isolate Fatal Error: $e');
    }
  }

  void dispose() {
    _compiledModel?.close();
  }
}
