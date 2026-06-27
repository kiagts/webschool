import 'dart:developer' as dev;
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:camera/camera.dart';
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
  Interpreter? _interpreter;

  // Cosine similarity threshold (Semakin tinggi semakin ketat).
  // Rentang wajar untuk MobileFaceNet adalah 0.65 - 0.75
  double threshold = 0.70;

  /// Memuat model TFLite ke dalam memori aplikasi
  Future<void> initialize() async {
    // Pastikan path model ini sesuai dengan lokasi mobilefacenet.tflite di pubspec.yaml Anda
    final String modelPath = 'assets/models/mobilefacenet.tflite';

    try {
      // Force CPU on Android (Adreno GPU crash), allow GPU on iOS only
      if (Platform.isAndroid) {
        final cpuOptions = InterpreterOptions()..threads = 2;
        //..useNnApiForAndroid = false;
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
      final cpuOptions = InterpreterOptions()..threads = 1;
      //..useNnApiForAndroid = false;

      _interpreter = await Interpreter.fromAsset(
        modelPath,
        options: cpuOptions,
      );
      dev.log('TFLite loaded with CPU (fallback)');
    } catch (e) {
      dev.log('Failed to load model. $e');
    }
  }

  /// FUNGSI BARU (Untuk Registrasi): Mengekstrak vektor AI DAN Gambar JPG
  FaceData extractFaceData(CameraImage cameraImage, Face face) {
    if (_interpreter == null) throw Exception('Interpreter is null');

    // 1. Potong gambar sesuai area wajah
    imglib.Image croppedImage = _cropFace(cameraImage, face);

    // 2. Konversi hasil potongan ke format JPG bytes agar siap di-upload ke Firebase Storage
    Uint8List imageBytes = Uint8List.fromList(imglib.encodeJpg(croppedImage, quality: 85));

    // 3. Lanjutkan proses komputasi TFLite
    imglib.Image img = imglib.copyResizeCropSquare(croppedImage, size: 112);
    Float32List input = imageToByteListFloat32(img);

    var inputTensor = input.reshape([1, 112, 112, 3]);

    // PERBAIKAN 1: Gunakan 0.0 (desimal) agar Dart membacanya sebagai List<List<double>>
    var outputTensor = List.generate(1, (index) => List.filled(192, 0.0));

    _interpreter?.run(inputTensor, outputTensor);

    // PERBAIKAN 2: Baris .reshape() dihapus seluruhnya.
    // Kita langsung mengambil index [0] dari hasil outputTensor.

    return FaceData(
      embedding: List<double>.from(outputTensor[0]),
      imageBytes: imageBytes,
    );
  }

  /// Fungsi Lama (Untuk Absensi Isolate): Hanya mengekstrak vektor tanpa merender gambar
  List<double> extractEmbedding(CameraImage cameraImage, Face face) {
    if (_interpreter == null) throw Exception('Interpreter is null');

    List input = _preProcess(cameraImage, face);
    input = input.reshape([1, 112, 112, 3]);
    List output = List.generate(1, (index) => List.filled(192, 0));

    _interpreter?.run(input, output);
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

  Future<void> initializeFromBytes(Uint8List modelBytes) async {
    try {
      if (Platform.isAndroid) {
        final cpuOptions = InterpreterOptions()..threads = 2;
        //..useNnApiForAndroid = false;

        _interpreter = Interpreter.fromBuffer(
          modelBytes,
          options: cpuOptions,
        );
        dev.log('TFLite loaded with CPU (XNNPACK) on Android Isolate');
        return;
      }

      if (Platform.isIOS) {
        try {
          final gpu = GpuDelegate();
          final options = InterpreterOptions()..addDelegate(gpu);

          _interpreter = Interpreter.fromBuffer(
            modelBytes,
            options: options,
          );
          dev.log('TFLite loaded with Metal GPU delegate on iOS Isolate');
          return;
        } catch (e) {
          dev.log('iOS GPU delegate failed, falling back to CPU. $e');
        }
      }

      final cpuOptions = InterpreterOptions()..threads = 1;
      //..useNnApiForAndroid = false;

      _interpreter = Interpreter.fromBuffer(
        modelBytes,
        options: cpuOptions,
      );
      dev.log('TFLite loaded with CPU (fallback) in Isolate');
    } catch (e) {
      dev.log('Failed to load model from bytes. $e');
    }
  }

  void dispose() {
    _interpreter?.close();
  }
}
