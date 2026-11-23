// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

/// Membuat Blob URL (same-origin, tanpa batas 2 MB & tanpa overhead Base64) untuk Flutter Web
String createHtmlBlobUrl(String htmlContent) {
  final blob = html.Blob(<dynamic>[htmlContent], 'text/html;charset=utf-8');
  return html.Url.createObjectUrlFromBlob(blob);
}

void revokeHtmlBlobUrl(String url) {
  if (url.startsWith('blob:')) {
    html.Url.revokeObjectUrl(url);
  }
}
