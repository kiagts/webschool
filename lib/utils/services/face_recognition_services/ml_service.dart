import 'dart:developer' as dev;
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as imglib;
import 'package:tflite_flutter/tflite_flutter.dart';

import 'image_converter.dart';

class MLService {
  Interpreter? _interpreter;

  // Cosine similarity threshold (Semakin tinggi semakin ketat).
  // Rentang wajar untuk MobileFaceNet adalah 0.65 - 0.75
  double threshold = 0.70;

  /// Memuat model TFLite ke dalam memori aplikasi
  Future<void> initialize() async {
    // Pastikan path model ini sesuai dengan lokasi mobile_face_net.tflite di pubspec.yaml Anda
    final String modelPath = 'assets/models/mobile_face_net.tflite';

    try {
      // Force CPU on Android (Adreno GPU crash), allow GPU on iOS only
      if (Platform.isAndroid) {
        final cpuOptions = InterpreterOptions()
          ..threads = 2
          ..useNnApiForAndroid = false;
        _interpreter = await Interpreter.fromAsset(
          modelPath,
          options: cpuOptions,
        );
        dev.log('TFLite loaded with CPU (XNNPACK) on Android');
        return;
      }

      if (Platform.isIOS) {
        try {
          final gpu = GpuDelegate();
          final options = InterpreterOptions()..addDelegate(gpu);
          _interpreter = await Interpreter.fromAsset(
            modelPath,
            options: options,
          );
          dev.log('TFLite loaded with Metal GPU delegate');
          return;
        } catch (e) {
          dev.log('iOS GPU delegate failed, falling back to CPU. $e');
        }
      }

      // fallback CPU
      final cpuOptions = InterpreterOptions()
        ..threads = 1
        ..useNnApiForAndroid = false;

      _interpreter = await Interpreter.fromAsset(
        modelPath,
        options: cpuOptions,
      );
      dev.log('TFLite loaded with CPU (fallback)');
    } catch (e) {
      dev.log('Failed to load model. $e');
    }
  }

  /// Fungsi Utama: Mengekstrak fitur wajah dari frame kamera menjadi array angka (List<double>)
  List<double> extractEmbedding(CameraImage cameraImage, Face face) {
    if (_interpreter == null) throw Exception('Interpreter is null');

    // 1. Preprocess: Memotong dan menyesuaikan ukuran wajah menjadi 112x112
    List input = _preProcess(cameraImage, face);

    // 2. Reshape input agar sesuai dengan format Tensor TFLite: [1, 112, 112, 3]
    input = input.reshape([1, 112, 112, 3]);

    // 3. Siapkan wadah output (192 dimensi)
    List output = List.generate(1, (index) => List.filled(192, 0));

    // 4. Eksekusi model AI (Inferensi)
    _interpreter?.run(input, output);

    // 5. Ubah format kembali menjadi array 1D
    output = output.reshape([192]);

    return List<double>.from(output);
  }

  List _preProcess(CameraImage image, Face faceDetected) {
    imglib.Image croppedImage = _cropFace(image, faceDetected);
    imglib.Image img = imglib.copyResizeCropSquare(croppedImage, size: 112);

    Float32List imageAsList = imageToByteListFloat32(img);
    return imageAsList;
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
    // Menggunakan package image_converter.dart untuk konversi YUV420/BGRA8888 ke Image
    var img = convertToImage(image);
    var img1 = imglib.copyRotate(img, angle: -90);
    return img1;
  }

  // Melakukan normalisasi warna piksel (r, g, b - 128) / 128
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

  /// Menghitung kemiripan (Cosine Similarity) antara dua wajah
  /// e1 = Wajah dari Firebase, e2 = Wajah Live dari Kamera
  double calculateCosineSimilarity(List<double>? e1, List<double>? e2) {
    if (e1 == null || e2 == null) throw Exception('Null argument');

    double dot = 0.0;
    double normA = 0.0;
    double normB = 0.0;

    // Perulangan untuk menghitung perkalian titik dan magnitudo (panjang vektor)
    for (int i = 0; i < e1.length; i++) {
      final double a = e1[i];
      final double b = e2[i];
      dot += a * b;
      normA += a * a;
      normB += b * b;
    }

    final double denom = sqrt(normA) * sqrt(normB);

    // Pencegahan error jika panjang vektor bernilai 0
    if (denom == 0.0) return -1.0;

    return dot / denom; // Akan menghasilkan nilai antara -1.0 (Berlawanan) hingga 1.0 (Identik)
  }

  /// Membersihkan interpreter dari memori saat Kiosk ditutup
  void dispose() {
    _interpreter?.close();
  }
}
