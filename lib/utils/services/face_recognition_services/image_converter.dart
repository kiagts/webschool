import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as imglib;

imglib.Image convertToImage(CameraImage image) {
  try {
    if (image.format.group == ImageFormatGroup.yuv420) {
      return _convertYUV420(image);
    } else if (image.format.group == ImageFormatGroup.bgra8888) {
      return _convertBGRA8888(image);
    }
    throw Exception('Image format not supported');
  } catch (e) {
    print('ERROR: $e');
  }
  throw Exception('Image format not supported');
}

/// 🔹 FIX iOS: Membaca pixel row-by-row berdasarkan bytesPerRow (mengatasi warna pink & gambar miring)
imglib.Image _convertBGRA8888(CameraImage image) {
  final plane = image.planes[0];
  final int width = image.width;
  final int height = image.height;
  final int bytesPerRow = plane.bytesPerRow;

  final img = imglib.Image(width: width, height: height);
  final Uint8List bytes = plane.bytes;

  for (int y = 0; y < height; y++) {
    final int rowOffset = y * bytesPerRow;
    for (int x = 0; x < width; x++) {
      final int pixelOffset = rowOffset + (x * 4);
      final int b = bytes[pixelOffset];
      final int g = bytes[pixelOffset + 1];
      final int r = bytes[pixelOffset + 2];
      final int a = bytes[pixelOffset + 3];

      img.setPixelRgba(x, y, r, g, b, a);
    }
  }

  return img;
}

imglib.Image _convertYUV420(CameraImage image) {
  int width = image.width;
  int height = image.height;
  var img = imglib.Image(width: width, height: height);
  final int uvyButtonStride = image.planes[1].bytesPerRow;
  final int? uvPixelStride = image.planes[1].bytesPerPixel;

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final int uvIndex = uvPixelStride! * (x / 2).floor() + uvyButtonStride * (y / 2).floor();
      final int index = y * width + x;
      final int yp = image.planes[0].bytes[index];
      final up = image.planes[1].bytes[uvIndex];
      final vp = image.planes[2].bytes[uvIndex];

      int r = (yp + vp * 1436 / 1024 - 179).round().clamp(0, 255);
      int g = (yp - up * 46549 / 131072 + 44 - vp * 93604 / 131072 + 91).round().clamp(0, 255);
      int b = (yp + up * 1814 / 1024 - 227).round().clamp(0, 255);

      img.setPixelRgba(x, y, r, g, b, 255);
    }
  }

  return img;
}
