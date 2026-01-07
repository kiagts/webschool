import 'dart:convert';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_quill/quill_delta.dart';
import 'package:markdown_quill/markdown_quill.dart';
import 'package:vsc_quill_delta_to_html/vsc_quill_delta_to_html.dart';

import 'app_helper.dart';

class QuillHelper {
  static deltaStringToHTML(String text) {
    final isValid = isQuillDeltaValid(AppHelper.jsonDecodeHelper(text));
    if (!isValid) {
      RegExp exp = RegExp(r"<[^>]*>", multiLine: true, caseSensitive: true);
      return text.replaceAll(exp, '');
    }
    final deltaOps = List<Map<String, dynamic>>.from(AppHelper.jsonDecodeHelper(text));
    final converter = QuillDeltaToHtmlConverter(deltaOps);
    final html = converter.convert();
    return html;
  }

  static String deltaStringToMarkdown(String text) {
    if (text.trim().isEmpty) return "";

    // Validate using your existing logic
    final isValid = isQuillDeltaValid(AppHelper.jsonDecodeHelper(text));
    if (!isValid) return text;

    try {
      // 1. Parse string to JSON List
      final List<dynamic> jsonList = AppHelper.jsonDecodeHelper(text);

      // 2. Create Delta object (No 'quill.' prefix needed now)
      final delta = Delta.fromJson(jsonList);

      // 3. Convert to Markdown
      final converter = DeltaToMarkdown();
      return converter.convert(delta);
    } catch (e) {
      print("Error converting Delta to Markdown: $e");
      return text;
    }
  }

  static bool isQuillDeltaValid(dynamic delta) {
    if (delta is List) {
      for (var entry in delta) {
        if (entry is Map && entry.containsKey('insert')) {
          // You may want to add more specific validation based on your requirements
          // For example, check attributes or other properties
        } else {
          return false;
        }
      }
      return true;
    }
    return false;
  }
}
