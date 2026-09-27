import 'dart:convert';
import 'dart:math';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:get/Get.dart';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:universal_web/web.dart' as web;

class AppHelper {
  static String translate(String text, {List<String> args = const []}) {
    return tr(text, args: args).replaceAll(
      '_',
      ' ',
    );
  }

  static String formatDate(DateTime date, {String format = 'dd MMM yyyy'}) {
    return DateFormat(format).format(date);
  }

  static String generateRandomString(int len) {
    var r = Random();
    const chars = 'AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQqRrSsTtUuVvWwXxYyZz1234567890';
    return List.generate(len, (index) => chars[r.nextInt(chars.length)]).join();
  }

  static String generateRandomNumber(int len) {
    var r = Random();
    const chars = '1234567890';
    return List.generate(len, (index) => chars[r.nextInt(chars.length)]).join();
  }

  static String generateRandomUppercaseString(int len) {
    var r = Random();
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890';
    return List.generate(len, (index) => chars[r.nextInt(chars.length)]).join();
  }

  static List<String> searchIndexGenerator(String text) {
    List<String> splitList = text.split(' ');
    List<String> indexList = [];

    for (int i = 0; i < splitList.length; i++) {
      for (int j = 1; j <= splitList[i].length; j++) {
        String value = splitList[i].substring(0, j).toLowerCase().trim();
        if (value.length >= 3) {
          indexList.add(splitList[i].substring(0, j).toLowerCase().trim());
        }
      }
    }
    return indexList.toSet().toList();
  }

  static List chunkList(List list, int chunkSize) {
    List chunks = [];
    int len = list.length;
    for (var i = 0; i < len; i += chunkSize) {
      int size = i + chunkSize;
      chunks.add(list.sublist(i, size > len ? len : size));
    }
    return chunks;
  }

  static String fancyNumber(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    } else if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}K';
    } else {
      return '$number';
    }
  }

  static double biteToKiloBite(int number) {
    double kb = number / 1024;
    return kb;
  }

  static String kbToString(int number) {
    final mb = number / 1024;

    if (mb >= 1) {
      return '${mb.toStringAsFixed(2)} MB';
    } else {
      return '${number.toStringAsFixed(0)} KB';
    }
  }

  static String bitesToString(int number) {
    final kb = number / 1024;
    final mb = kb / 1024;

    if (mb >= 1) {
      return '${mb.toStringAsFixed(2)} MB';
    } else {
      return '${kb.toStringAsFixed(2)} KB';
    }
  }

  static String dateFormat({required Timestamp? timestamp, required String format}) {
    if (timestamp == null) return '';
    return DateFormat(format, 'en_US').format(timestamp.toDate());
  }

  static Future<List> listTextToList(List<TextEditingController> listText) async {
    List data = [];

    for (TextEditingController textController in listText) {
      data.add(textController.text);
      await Future.delayed(const Duration(microseconds: 1));
    }
    return data;
  }

  static String formatCountDown(int seconds) {
    int days = seconds ~/ (24 * 60 * 60);
    seconds %= (24 * 60 * 60);
    int hours = seconds ~/ (60 * 60);
    seconds %= (60 * 60);
    int minutes = seconds ~/ 60;
    seconds %= 60;

    String timeFormat = '';
    if (days > 0) {
      timeFormat += "${days.toString().padLeft(2, '0')}:";
    }
    timeFormat += "${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";

    return timeFormat;
  }

  static bool isRunningYearFormat(String text) {
    RegExp yearRangeRegex = RegExp(r'^(\d{4})-(\d{4})$');
    Match? match = yearRangeRegex.firstMatch(text);
    return match != null && int.parse(match.group(2)!) == int.parse(match.group(1)!) + 1;
  }

  static jsonDecodeHelper(dynamic data) {
    dynamic output;
    try {
      output = jsonDecode(data);
    } catch (e) {
      output = null;
    }
    return output;
  }

  static jsonEncodeHelper(dynamic data) {
    dynamic output;
    try {
      output = jsonEncode(data);
    } catch (e) {
      output = null;
    }
    return output;
  }

  static String? extractFirstPathSegment(String? path) {
    if (path == null) return null;
    // Remove leading slash if present
    if (path.startsWith('/')) {
      path = path.substring(1);
    }
    // Split the path by '/' and take the first segment
    List<String> segments = path.split('/');
    return segments.isNotEmpty ? '/${segments.first}' : '/';
  }

  static String getFileExtensionFromContentType(String? contentType) {
    if (contentType == null) return '';

    // A simple map to get extensions from MIME types
    const mimeTypes = {
      // Office documents
      'application/msword': 'doc',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document': 'docx',
      'application/vnd.ms-excel': 'xls',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': 'xlsx',
      'application/vnd.ms-powerpoint': 'ppt',
      'application/vnd.openxmlformats-officedocument.presentationml.presentation': 'pptx',
      'application/vnd.oasis.opendocument.text': 'odt',
      'application/vnd.oasis.opendocument.spreadsheet': 'ods',
      'application/vnd.oasis.opendocument.presentation': 'odp',

      // PDF
      'application/pdf': 'pdf',

      // Videos
      'video/mp4': 'mp4',
      'video/x-msvideo': 'avi',
      'video/x-matroska': 'mkv',
      'video/webm': 'webm',
      'video/quicktime': 'mov',
      'video/mpeg': 'mpeg',
      'video/ogg': 'ogv',
      'video/x-ms-wmv': 'wmv',

      // Text files
      'text/plain': 'txt',
      'text/html': 'html',
      'text/css': 'css',
      'text/javascript': 'js',
      'text/markdown': 'md',
      'text/xml': 'xml',
      'text/csv': 'csv',
      'text/rtf': 'rtf',
      'text/calendar': 'ics',
      'text/vcard': 'vcf',
      'text/tab-separated-values': 'tsv',

      // Images
      'image/jpeg': 'jpg',
      'image/png': 'png',
      'image/gif': 'gif',
      'image/bmp': 'bmp',
      'image/webp': 'webp',
      'image/svg+xml': 'svg',
      'image/tiff': 'tiff',
      'image/x-icon': 'ico',

      // Audio
      'audio/mpeg': 'mp3',
      'audio/wav': 'wav',
      'audio/ogg': 'ogg',
      'audio/midi': 'midi',
      'audio/aac': 'aac',
      'audio/flac': 'flac',
      'audio/webm': 'weba',
      'audio/mp4': 'm4a', // Add m4a for MPEG-4 audio
    };

    return mimeTypes[contentType] ?? '';
  }

  static String getContentTypeFromExtension(String? fileExtension) {
    if (fileExtension == null || fileExtension.isEmpty) return '';

    // A simple map to get MIME types from extensions
    const extensionToMimeType = {
      // Office documents
      'doc': 'application/msword',
      'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls': 'application/vnd.ms-excel',
      'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt': 'application/vnd.ms-powerpoint',
      'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'odt': 'application/vnd.oasis.opendocument.text',
      'ods': 'application/vnd.oasis.opendocument.spreadsheet',
      'odp': 'application/vnd.oasis.opendocument.presentation',

      // PDF
      'pdf': 'application/pdf',

      // Videos
      'mp4': 'video/mp4',
      'avi': 'video/x-msvideo',
      'mkv': 'video/x-matroska',
      'webm': 'video/webm',
      'mov': 'video/quicktime',
      'mpeg': 'video/mpeg',
      'ogv': 'video/ogg',
      'wmv': 'video/x-ms-wmv',

      // Text files
      'txt': 'text/plain',
      'html': 'text/html',
      'css': 'text/css',
      'js': 'text/javascript',
      'md': 'text/markdown',
      'xml': 'text/xml',
      'csv': 'text/csv',
      'rtf': 'text/rtf',
      'ics': 'text/calendar',
      'vcf': 'text/vcard',
      'tsv': 'text/tab-separated-values',

      // Images
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'gif': 'image/gif',
      'bmp': 'image/bmp',
      'webp': 'image/webp',
      'svg': 'image/svg+xml',
      'tiff': 'image/tiff',
      'ico': 'image/x-icon',

      // Audio
      'mp3': 'audio/mpeg',
      'wav': 'audio/wav',
      'ogg': 'audio/ogg',
      'midi': 'audio/midi',
      'aac': 'audio/aac',
      'flac': 'audio/flac',
      'weba': 'audio/webm',
      'm4a': 'audio/mp4', // MPEG-4 audio
    };

    // Convert extension to lowercase to handle case insensitivity
    fileExtension = fileExtension.toLowerCase();

    // Return the corresponding MIME type or an empty string if not found
    return extensionToMimeType[fileExtension] ?? '';
  }

  static Future<void> downloadFileWeb({required String url, required String fileName}) async {
    final response = await http.get(Uri.parse(url));

    if (response.statusCode == 200) {
      await FileSaver.instance.saveFile(
        name: fileName,
        bytes: response.bodyBytes,
        // ext: 'pdf',
        // mimeType: MimeType.csv,
      );
    } else {
      debugPrint('Failed to download file: ${response.statusCode}');
    }
  }

  static String deltaStringToPlain(String deltaJson) {
    try {
      // Parse Quill Delta JSON and convert to plain text
      final delta = jsonDecode(deltaJson) as List<dynamic>;
      String plainText = '';
      for (var op in delta) {
        if (op['insert'] is String) {
          plainText += op['insert'] as String;
        }
      }
      return plainText.trim();
    } catch (e) {
      return '';
    }
  }

  static Future<void> launchUrls(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      throw 'Could not launch $url';
    }
  }

  static String getFullDomainSchema() {
    // if (kIsWeb) {
    //   String targetUrl = web.window.location.href;
    //   Uri uri = Uri.parse(targetUrl);
    //   return '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
    // } else {
    final settingController = Get.find<InstitutionSettingController>();
    return 'https://${settingController.schoolSetting.value?.domain}';
    //}
  }

  static double calculateFontSize({
    required String text,
    required BoxConstraints constraints,
    required double baseFontSize,
    required double minFontSize,
    required double maxFontSize,
    required double textScaleFactor,
    double multiplier = 100.0,
  }) {
    final textLength = text.isEmpty ? 1 : text.length; // Avoid division by zero
    final area = constraints.maxWidth * constraints.maxHeight;
    final scaleFactor = sqrt(area / (textLength * multiplier));
    final scaledFontSize = baseFontSize * scaleFactor * textScaleFactor;
    return scaledFontSize.clamp(minFontSize, maxFontSize);
  }

  static String getInitials(String? name) {
    if (name == null || name.isEmpty) return ' ';
    final parts = name.trim().split(' ');
    if (parts.isEmpty) return '??';
    return parts.take(2).map((part) => part.isNotEmpty ? part[0].toUpperCase() : '').join();
  }

  // Generate consistent background color based on user ID
  static Color getBgImageColor(String? id) {
    const List<Color> colors = [
      Color(0xFFEF5350), // Red
      Color(0xFFF06292), // Pink
      Color(0xFFAB47BC), // Purple
      Color(0xFF5C6BC0), // Indigo
      Color(0xFF4FC3F7), // Light Blue
      Color(0xFF26A69A), // Teal
      Color(0xFF66BB6A), // Green
      Color(0xFFFFB300), // Amber
      Color(0xFFFB8C00), // Orange
      Color(0xFF8D6E63), // Brown
    ];
    if (id == null || id.isEmpty) return Colors.transparent;
    // Use hash code of userId to select a color
    final hash = id.hashCode.abs();
    return colors[hash % colors.length];
  }

  static String formatCurrency(double amount, String currencyCode) {
    final format = NumberFormat.currency(
      locale: 'id_ID', // Indonesian locale for dot as thousand separator
      symbol: _getCurrencySymbol(currencyCode),
      decimalDigits: _getDecimalDigits(currencyCode),
    );

    return format.format(amount);
  }

  // Optional: Custom symbol per currency
  static String _getCurrencySymbol(String code) {
    switch (code.toUpperCase()) {
      case 'IDR':
        return 'Rp ';
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      case 'SGD':
        return 'S\$';
      default:
        return '$code ';
    }
  }

  // Some currencies don't use decimals (e.g., IDR in daily use)
  static int _getDecimalDigits(String code) {
    final noDecimal = ['IDR', 'JPY', 'KRW', 'VND'];
    return noDecimal.contains(code.toUpperCase()) ? 0 : 2;
  }

  // Bonus: Short format for small spaces (e.g., 2.5jt)
  static String formatCurrencyShort(double amount, String currencyCode) {
    if (amount.abs() < 1000) {
      return formatCurrency(amount, currencyCode);
    }

    final formatter = NumberFormat.compactCurrency(
      locale: 'id_ID',
      symbol: _getCurrencySymbol(currencyCode),
      decimalDigits: 1,
    );

    return formatter.format(amount);
  }
}
