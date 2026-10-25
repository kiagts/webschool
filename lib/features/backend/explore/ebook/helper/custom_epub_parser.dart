import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

class CustomEpubChapter {
  final String id;
  final String title;
  final String href;
  final String htmlContent;

  CustomEpubChapter({
    required this.id,
    required this.title,
    required this.href,
    required this.htmlContent,
  });
}

class CustomEpubBook {
  final String title;
  final List<CustomEpubChapter> chapters;
  final Map<String, Uint8List> resources; // Menyimpan CSS, JS, Gambar, Font

  CustomEpubBook({
    required this.title,
    required this.chapters,
    required this.resources,
  });
}

class CustomEpubParser {
  static Future<CustomEpubBook> fromUrl(String url) async {
    final response = await http.get(Uri.parse(url));
    if (response.statusCode != 200) {
      throw Exception('Gagal mengunduh EPUB (Status: ${response.statusCode})');
    }
    return fromBytes(response.bodyBytes);
  }

  static Future<CustomEpubBook> fromBytes(Uint8List bytes) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    final Map<String, Uint8List> files = {};

    for (final file in archive) {
      if (file.isFile) {
        final content = file.content as List<int>;
        files[file.name] = Uint8List.fromList(content);
      }
    }

    // 1. Cari lokasi file OPF dari META-INF/container.xml
    String opfPath = 'OEBPS/content.opf';
    if (files.containsKey('META-INF/container.xml')) {
      final containerXml = utf8.decode(files['META-INF/container.xml']!);
      final doc = XmlDocument.parse(containerXml);
      final rootfile = doc.findAllElements('rootfile').firstOrNull;
      final fullPath = rootfile?.getAttribute('full-path');
      if (fullPath != null && fullPath.isNotEmpty) {
        opfPath = fullPath;
      }
    }

    if (!files.containsKey(opfPath)) {
      // Fallback: cari file berakhiran .opf
      opfPath = files.keys.firstWhere(
        (k) => k.endsWith('.opf'),
        orElse: () => throw Exception('File .opf tidak ditemukan di dalam EPUB'),
      );
    }

    final String baseDir = opfPath.contains('/') ? opfPath.substring(0, opfPath.lastIndexOf('/') + 1) : '';

    // 2. Parse content.opf
    final opfXml = utf8.decode(files[opfPath]!);
    final opfDoc = XmlDocument.parse(opfXml);

    final bookTitle = opfDoc.findAllElements('dc:title').firstOrNull?.innerText ?? opfDoc.findAllElements('title').firstOrNull?.innerText ?? 'Buku Digital';

    // Mapping Manifest: id -> href
    final Map<String, String> manifestHref = {};
    for (final item in opfDoc.findAllElements('item')) {
      final id = item.getAttribute('id');
      final href = item.getAttribute('href');
      if (id != null && href != null) {
        manifestHref[id] = href;
      }
    }

    // Mapping Judul Bab dari toc.ncx atau nav.xhtml
    final Map<String, String> hrefToTitle = _extractTocTitles(files, baseDir);

    // 3. Baca Spine (Urutan halaman sebenarnya)
    final List<CustomEpubChapter> chapters = [];
    final spineItems = opfDoc.findAllElements('itemref');

    int index = 1;
    for (final itemref in spineItems) {
      final idref = itemref.getAttribute('idref');
      if (idref == null || !manifestHref.containsKey(idref)) continue;

      final relHref = manifestHref[idref]!;
      final fullHref = '$baseDir$relHref';

      if (files.containsKey(fullHref)) {
        String rawHtml = utf8.decode(files[fullHref]!, allowMalformed: true);

        // Injeksi inline CSS, JS, dan Gambar (Base64 / Blob) agar mandiri & super cepat
        rawHtml = _inlineChapterResources(rawHtml, fullHref, files);

        final cleanHref = relHref.split('#').first;
        final chapterTitle = hrefToTitle[cleanHref] ?? _extractTitleFromHtml(rawHtml) ?? 'Halaman $index';

        chapters.add(
          CustomEpubChapter(
            id: idref,
            title: chapterTitle,
            href: cleanHref,
            htmlContent: rawHtml,
          ),
        );
        index++;
      }
    }

    return CustomEpubBook(
      title: bookTitle,
      chapters: chapters,
      resources: files,
    );
  }

  /// Mengambil daftar judul bab dari toc.ncx atau nav.xhtml
  static Map<String, String> _extractTocTitles(
    Map<String, Uint8List> files,
    String baseDir,
  ) {
    final Map<String, String> map = {};

    // Cek toc.ncx
    final ncxKey = files.keys.firstWhere((k) => k.endsWith('.ncx'), orElse: () => '');
    if (ncxKey.isNotEmpty) {
      try {
        final doc = XmlDocument.parse(utf8.decode(files[ncxKey]!));
        for (final navPoint in doc.findAllElements('navPoint')) {
          final text = navPoint.findAllElements('text').firstOrNull?.innerText.trim();
          final src = navPoint.findAllElements('content').firstOrNull?.getAttribute('src');
          if (text != null && src != null) {
            map[src.split('#').first] = text;
          }
        }
      } catch (_) {}
    }

    // Cek nav.xhtml jika ada
    final navKey = files.keys.firstWhere((k) => k.endsWith('nav.xhtml'), orElse: () => '');
    if (navKey.isNotEmpty) {
      try {
        final doc = XmlDocument.parse(utf8.decode(files[navKey]!));
        for (final a in doc.findAllElements('a')) {
          final href = a.getAttribute('href');
          final text = a.innerText.trim();
          if (href != null && text.isNotEmpty) {
            map[href.split('#').first] = text;
          }
        }
      } catch (_) {}
    }

    return map;
  }

  static String? _extractTitleFromHtml(String html) {
    final match = RegExp(r'<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true).firstMatch(html);
    final title = match?.group(1)?.trim();
    if (title != null && title.isNotEmpty) return title;
    return null;
  }

  /// Mengganti path relatif (<link href="css/style.css">, <script src="js/interactive.js">, <img src="...">)
  /// langsung dengan isi filenya agar WebView tidak pernah gagal memuat aset lokal.
  static String _inlineChapterResources(
    String html,
    String chapterFullPath,
    Map<String, Uint8List> files,
  ) {
    final chapterDir = chapterFullPath.contains('/') ? chapterFullPath.substring(0, chapterFullPath.lastIndexOf('/') + 1) : '';

    String resolvePath(String relativePath) {
      final parts = (chapterDir + relativePath).split('/');
      final resolved = <String>[];
      for (final part in parts) {
        if (part == '.' || part.isEmpty) continue;
        if (part == '..') {
          if (resolved.isNotEmpty) resolved.removeLast();
        } else {
          resolved.add(part);
        }
      }
      return resolved.join('/');
    }

    // 1. Inline <link rel="stylesheet" href="...">
    html = html.replaceAllMapped(
      RegExp(r'<link[^>]+href=["\x27]([^"\x27]+\.css)["\x27][^>]*/?>', caseSensitive: false),
      (match) {
        final cssHref = match.group(1)!;
        final fullCssPath = resolvePath(cssHref);
        if (files.containsKey(fullCssPath)) {
          final cssContent = utf8.decode(files[fullCssPath]!, allowMalformed: true);
          return '<style>\n$cssContent\n</style>';
        }
        return match.group(0)!;
      },
    );

    // 2. Inline <script src="..."></script>
    html = html.replaceAllMapped(
      RegExp(r'<script[^>]+src=["\x27]([^"\x27]+\.js)["\x27][^>]*>\s*</script>', caseSensitive: false),
      (match) {
        final jsSrc = match.group(1)!;
        final fullJsPath = resolvePath(jsSrc);
        if (files.containsKey(fullJsPath)) {
          final jsContent = utf8.decode(files[fullJsPath]!, allowMalformed: true);
          return '<script>\n$jsContent\n</script>';
        }
        return match.group(0)!;
      },
    );

    // 3. Inline Gambar (<img src="...">) menjadi Data URI Base64
    html = html.replaceAllMapped(
      RegExp(r'(<img[^>]+src=["\x27])([^"\x27]+)(["\x27])', caseSensitive: false),
      (match) {
        final prefix = match.group(1)!;
        final imgSrc = match.group(2)!;
        final suffix = match.group(3)!;

        if (imgSrc.startsWith('data:') || imgSrc.startsWith('http')) {
          return match.group(0)!;
        }

        final fullImgPath = resolvePath(imgSrc);
        if (files.containsKey(fullImgPath)) {
          final b64 = base64Encode(files[fullImgPath]!);
          final ext = fullImgPath.split('.').last.toLowerCase();
          String mime = 'image/png';
          if (ext == 'jpg' || ext == 'jpeg') mime = 'image/jpeg';
          if (ext == 'svg') mime = 'image/svg+xml';
          if (ext == 'gif') mime = 'image/gif';
          if (ext == 'webp') mime = 'image/webp';
          return '$prefix'
              'data:$mime;base64,$b64'
              '$suffix';
        }
        return match.group(0)!;
      },
    );

    return html;
  }
}
