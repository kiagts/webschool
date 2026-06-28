import 'dart:developer' as dev;
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/services.dart'; // 🔹 Tambahan untuk membaca model dengan rootBundle
import 'package:flutter_litert/flutter_litert.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as imglib;

import 'image_converter.dart';

/// Wadah baru untuk menyimpan hasil ekstraksi ganda (Angka Vektor & File Gambar JPG)
class FaceData {
  final List<double> embedding;
  final Uint8List imageBytes;

  FaceData({required this.embedding, required this.imageBytes});
}

class MLService {
  // 🚀 MENGGUNAKAN COMPILED MODEL (PENGGANTI INTERPRETER LAMA)
  CompiledModel? _compiledModel;

  // Cosine similarity threshold (Semakin tinggi semakin ketat).
  // Rentang wajar untuk MobileFaceNet adalah 0.65 - 0.75
  double threshold = 0.70;

  /// Memuat model TFLite ke dalam memori aplikasi (MAIN THREAD)
  Future<void> initialize() async {
    final String modelPath = 'assets/models/mobilefacenet.tflite';

    try {
      // 1. Baca model dari asset menjadi bytes
      final ByteData modelData = await rootBundle.load(modelPath);
      final Uint8List modelBytes = modelData.buffer.asUint8List();

      // 2. 🚀 HARDWARE ACCELERATION: Aktifkan NPU/GPU/CPU Otomatis!
      _compiledModel = CompiledModel.fromBuffer(
        modelBytes,
        accelerators: {
          Accelerator.npu,
          Accelerator.gpu,
          Accelerator.cpu,
        },
      );
      dev.log('✅ MLService: Model dimuat dengan Hardware Acceleration (NPU/GPU)');
    } catch (e) {
      dev.log('❌ MLService: Gagal memuat model. $e');
    }
  }

  /// FUNGSI BARU (Untuk Registrasi): Mengekstrak vektor AI DAN Gambar JPG
  FaceData extractFaceData(CameraImage cameraImage, Face face) {
    if (_compiledModel == null) throw Exception('CompiledModel is null');

    // 1. Potong gambar sesuai area wajah
    imglib.Image croppedImage = _cropFace(cameraImage, face);

    // 2. Konversi hasil potongan ke format JPG bytes agar siap di-upload ke Firebase Storage
    Uint8List imageBytes = Uint8List.fromList(imglib.encodeJpg(croppedImage, quality: 85));

    // 3. Lanjutkan proses komputasi
    imglib.Image img = imglib.copyResizeCropSquare(croppedImage, size: 112);

    // 💡 Lebih Bersih: Tidak perlu di-.reshape() lagi!
    Float32List inputTensor = imageToByteListFloat32(img);

    // 4. ⚡ EKSEKUSI DI NPU/GPU: (Mengembalikan array flat, tanpa perlu deklarasi output array manual)
    final outputs = _compiledModel!.run([inputTensor]);
    final Float32List flatOutput = outputs[0];

    return FaceData(
      embedding: List<double>.from(flatOutput),
      imageBytes: imageBytes,
    );
  }

  /// Fungsi Lama (Untuk Absensi Isolate): Hanya mengekstrak vektor tanpa merender gambar
  List<double> extractEmbedding(CameraImage cameraImage, Face face) {
    if (_compiledModel == null) throw Exception('CompiledModel is null');

    // Pre-proses gambar (Mengembalikan Float32List langsung)
    Float32List inputTensor = _preProcess(cameraImage, face);

    // ⚡ EKSEKUSI DI NPU/GPU
    final outputs = _compiledModel!.run([inputTensor]);
    final Float32List flatOutput = outputs[0];

    return List<double>.from(flatOutput);
  }

  Float32List _preProcess(CameraImage image, Face faceDetected) {
    imglib.Image croppedImage = _cropFace(image, faceDetected);
    imglib.Image img = imglib.copyResizeCropSquare(croppedImage, size: 112);

    return imageToByteListFloat32(img);
  }

  imglib.Image _cropFace(CameraImage image, Face faceDetected) {
    imglib.Image convertedImage = _convertCameraImage(image);
    double x = faceDetected.boundingBox.left - 10.0;
    double y = faceDetected.boundingBox.top - 10.0;
    double w = faceDetected.boundingBox.width + 10.0;
    double h = faceDetected.boundingBox.height + 10.0;

    return imglib.copyCrop(
      convertedImage,
      x: x.round(),
      y: y.round(),
      width: w.round(),
      height: h.round(),
    );
  }

  imglib.Image _convertCameraImage(CameraImage image) {
    var img = convertToImage(image);
    var img1 = imglib.copyRotate(img, angle: -90);
    return img1;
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

  /// Memuat model TFLite dari Bytes (DI DALAM ISOLATE WORKER)
  Future<void> initializeFromBytes(Uint8List modelBytes) async {
    try {
      // 🚀 HARDWARE ACCELERATION DI DALAM ISOLATE
      _compiledModel = CompiledModel.fromBuffer(
        modelBytes,
        accelerators: {
          Accelerator.npu,
          Accelerator.gpu,
          Accelerator.cpu,
        },
      );
      dev.log('✅ MLService Isolate: Model dimuat dengan Hardware Acceleration (NPU/GPU)');
    } catch (e) {
      dev.log('❌ MLService Isolate: Gagal memuat model dari bytes. $e');
    }
  }

  void dispose() {
    _compiledModel?.close();
  }
}
