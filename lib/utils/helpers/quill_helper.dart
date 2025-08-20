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
