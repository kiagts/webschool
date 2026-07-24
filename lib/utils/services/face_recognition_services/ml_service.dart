import 'dart:developer' as dev;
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
      final ByteData modelData = await rootBundle.load(modelPath);
      final Uint8List modelBytes = modelData.buffer.asUint8List();

      _compiledModel = CompiledModel.fromBuffer(
        modelBytes,
        accelerators: {
          Accelerator.npu,
          Accelerator.gpu,
          Accelerator.cpu,
        },
      );
      dev.log('✅ MLService: Model dimuat');
    } catch (e) {
      dev.log('❌ MLService Error: $e');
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

  imglib.Image _cropFace(
    CameraImage image,
    Face faceDetected, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) {
    // 🔹 Dapatkan gambar tegak (upright) secara dinamis
    imglib.Image rotatedImage = _convertAndRotateImage(
      image,
      sensorOrientation: sensorOrientation,
      lensDirection: lensDirection,
    );

    // Clamp bounding box agar tidak melebihi batas area gambar
    double left = (faceDetected.boundingBox.left - 10.0).clamp(0, rotatedImage.width - 1.0);
    double top = (faceDetected.boundingBox.top - 10.0).clamp(0, rotatedImage.height - 1.0);
    double right = (faceDetected.boundingBox.right + 10.0).clamp(1.0, rotatedImage.width.toDouble());
    double bottom = (faceDetected.boundingBox.bottom + 10.0).clamp(1.0, rotatedImage.height.toDouble());

    int w = (right - left).round().clamp(1, rotatedImage.width - left.round());
    int h = (bottom - top).round().clamp(1, rotatedImage.height - top.round());

    return imglib.copyCrop(
      rotatedImage,
      x: left.round(),
      y: top.round(),
      width: w,
      height: h,
    );
  }

  /// 🔹 ROTASI DINAMIS: Menggunakan sensorOrientation & lensDirection
  imglib.Image _convertAndRotateImage(
    CameraImage image, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) {
    imglib.Image convertedImage = convertToImage(image);

    // Rotasi sesuai orientasi sensor perangkat (biasanya 90 atau 270)
    imglib.Image rotatedImage = imglib.copyRotate(convertedImage, angle: sensorOrientation);

    // Mirroring horizontal khusus untuk kamera depan
    if (lensDirection == CameraLensDirection.front) {
      rotatedImage = imglib.flipHorizontal(rotatedImage);
    }

    return rotatedImage;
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
      _compiledModel = CompiledModel.fromBuffer(
        modelBytes,
        accelerators: {
          Accelerator.npu,
          Accelerator.gpu,
          Accelerator.cpu,
        },
      );
    } catch (e) {
      dev.log('❌ MLService Isolate Error: $e');
    }
  }

  void dispose() {
    _compiledModel?.close();
  }
}
