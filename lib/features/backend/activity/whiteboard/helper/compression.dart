// utils/compression.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

class DrawingCompression {
  // Compress list of strokes → base64 string
  static String compress(List<Map<String, dynamic>> strokes) {
    final json = jsonEncode(strokes);
    final bytes = utf8.encode(json);
    final compressed = gzip.encode(bytes);
    return base64Encode(compressed);
  }

  // Decompress base64 → list of strokes
  static List<Map<String, dynamic>> decompress(String base64Str) {
    try {
      final bytes = base64Decode(base64Str);
      final decompressed = gzip.decode(bytes);
      final json = utf8.decode(decompressed);
      return List<Map<String, dynamic>>.from(jsonDecode(json));
    } catch (e) {
      debugPrint('Decompress error: $e');
      return [];
    }
  }
}
