import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' if (dart.library.html) 'dart:html' as _htmlBridge;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import 'epub_blob_url_stub.dart' if (dart.library.html) 'epub_blob_url_web.dart' as _blobHelper;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/models/marketplace/ebook/user_ebook_relation_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

enum ReaderThemeMode { light, sepia, dark }

enum EpubLayoutMode {
  /// Membuka kunci fixed-height & overflow sehingga EPUB panjang maupun interaktif
  /// dapat dibaca penuh dari atas ke bawah tanpa ada teks/kuis yang terpotong.
  reflowable,

  /// Mempertahankan proporsi kartu A5 (560px) terpusat seperti desain buku asli,
  /// namun tetap mengizinkan scroll vertikal jika isi halaman melebihi tinggi layar.
  fitCard,
}

enum EpubPageTransitionStyle {
  /// Animasi balik lembar buku 3D perspektif dengan bayangan lipatan (Default).
  bookCurl3D,

  /// Animasi geser parallax berlapis (mirip Apple Books / Kindle modern).
  smoothSlide,

  /// Animasi transisi fokus sinematik (cross-dissolve & micro-scale).
  gentleMorph,
}

class CustomEpubChapter {
  final String id;
  final String title;
  final String href;
  final String normalizedPath;
  final int spineIndex;

  const CustomEpubChapter({
    required this.id,
    required this.title,
    required this.href,
    required this.normalizedPath,
    required this.spineIndex,
  });
}

class CustomEpubBook {
  final String title;
  final bool isPrePaginated;
  final String opfDir;
  final List<CustomEpubChapter> chapters;
  final _LazyEpubArchive archive;
  final Map<String, String> mediaTypes;
  final List<String> manifestCssPaths;
  final List<String> manifestJsPaths;

  const CustomEpubBook({
    required this.title,
    required this.isPrePaginated,
    required this.opfDir,
    required this.chapters,
    required this.archive,
    required this.mediaTypes,
    required this.manifestCssPaths,
    required this.manifestJsPaths,
  });

  Uint8List? readFile(String normalizedPath) => archive.readFile(normalizedPath);
  bool hasFile(String normalizedPath) => archive.hasFile(normalizedPath);
}

class PublicEbookReaderController extends GetxController {
  static const double defaultFontScale = 0.95;
  static const String virtualBaseOrigin = 'https://epub-local.mediasekolah.id/';
  static const String virtualAssetPrefix = 'https://epub-local.mediasekolah.id/__epub_asset__/';

  final String ebookId;
  PublicEbookReaderController({required this.ebookId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  /// Android mendukung `shouldInterceptRequest` biner zero-copy secara langsung;
  /// iOS, Desktop, & Web menggunakan lazy Blob URL hydrator per halaman aktif.
  bool get _useDirectBinaryIntercept => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  // Data State
  final ebook = Rxn<PublicEbookModel>();
  final relation = Rxn<UserEbookRelationModel>();
  final isLoading = true.obs;
  final isDocumentReady = false.obs;
  final errorMessage = ''.obs;
  final downloadProgress = 0.0.obs;
  final loadingStatusText = ''.obs;

  // Settings & Tampilan (Default ukuran teks 95% agar pas & proporsional)
  final showControls = true.obs;
  final isFullScreen = false.obs;
  final selectedTheme = ReaderThemeMode.light.obs;
  final layoutMode = EpubLayoutMode.reflowable.obs;
  final transitionStyle = EpubPageTransitionStyle.bookCurl3D.obs;
  final fontScale = defaultFontScale.obs;
  final smartScrollNavigation = true.obs;

  // Format Berkas
  final isEpub = false.obs;

  // Tracking Dinamis
  final currentPage = 1.obs;
  final totalPages = 1.obs;
  final readingPercentage = 0.0.obs;
  final lastCfi = ''.obs;

  // Tracking Scroll di dalam Bab (untuk EPUB panjang)
  final chapterScrollProgress = 0.0.obs;
  final currentChapterSubPage = 1.obs;
  final totalChapterSubPages = 1.obs;

  int _savedInitialPage = 1;
  double _savedInitialProgress = 0.0;

  // Controllers
  late final PdfViewerController pdfViewerController;
  InAppWebViewController? epubWebViewController;

  // Custom EPUB Lazy-Streaming SPA Engine State
  CustomEpubBook? _parsedBook;
  final epubChapters = <CustomEpubChapter>[].obs;
  final spaBookHtml = ''.obs;
  final spaBookWebUrl = ''.obs;

  // LRU cache untuk HTML bab yang telah dikompilasi (maks 18 bab ringan tanpa Base64 media)
  final LinkedHashMap<int, Map<String, dynamic>> _compiledChapterCache = LinkedHashMap<int, Map<String, dynamic>>();
  static const int _maxCachedCompiledChapters = 18;

  Timer? _debounceTimer;
  Timer? _readingDurationTimer;
  StreamSubscription<dynamic>? _webPostMessageSub;
  FlutterTts? _flutterTts;
  DateTime _lastChapterSwitchTime = DateTime.fromMillisecondsSinceEpoch(0);
  int _sessionReadingSeconds = 0;

  @override
  void onInit() {
    super.onInit();
    pdfViewerController = PdfViewerController();
    _initWebPostMessageListener();
    _startSessionTimer();
    _loadEbookAndRelation();
  }

  @override
  void onClose() {
    _debounceTimer?.cancel();
    _readingDurationTimer?.cancel();
    _webPostMessageSub?.cancel();
    _flutterTts?.stop();
    _syncProgress(immediate: true);
    _compiledChapterCache.clear();
    _parsedBook?.archive.clearCache();
    if (!kIsWeb) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    pdfViewerController.dispose();
    if (kIsWeb && spaBookWebUrl.value.isNotEmpty) {
      _blobHelper.revokeHtmlBlobUrl(spaBookWebUrl.value);
      spaBookWebUrl.value = '';
    }
    super.onClose();
  }

  /// Mendengarkan pesan `window.parent.postMessage` dari dalam iframe EPUB pada Flutter Web
  void _initWebPostMessageListener() {
    if (!kIsWeb) return;
    try {
      final dynamic win = _htmlBridge.window;
      final Stream<dynamic> msgStream = win.onMessage as Stream<dynamic>;
      _webPostMessageSub = msgStream.listen((dynamic event) {
        try {
          final dynamic rawData = event.data;
          if (rawData == null) return;
          Map<String, dynamic>? map;
          if (rawData is String && rawData.contains('"__epubBridge":true')) {
            final decoded = jsonDecode(rawData);
            if (decoded is Map) {
              map = Map<String, dynamic>.from(decoded);
            }
          } else if (rawData is Map && rawData['__epubBridge'] == true) {
            map = Map<String, dynamic>.from(rawData);
          }
          if (map == null) return;
          final msgEbookId = map['ebookId']?.toString();
          if (msgEbookId != null && msgEbookId.isNotEmpty && msgEbookId != ebookId) {
            return;
          }
          final type = map['type']?.toString() ?? '';
          final payload = map['payload'];
          _dispatchBridgeEvent(type, payload);
        } catch (_) {}
      });
    } catch (e) {
      debugPrint('Web postMessage listener init error: $e');
    }
  }

  /// Mengirim perintah ke mesin SPA di dalam WebView tanpa pernah me-reload iframe/WebView
  Future<void> _sendSpaCommand(Map<String, dynamic> commandPayload) async {
    final fullPayload = <String, dynamic>{
      '__epubCmd': true,
      'ebookId': ebookId,
      ...commandPayload,
    };
    final jsonStr = jsonEncode(fullPayload);

    if (kIsWeb) {
      try {
        final dynamic win = _htmlBridge.window;
        final dynamic doc = win.document;
        final dynamic frames = doc.querySelectorAll('iframe');
        final int len = (frames.length as num?)?.toInt() ?? 0;
        for (int i = 0; i < len; i++) {
          final dynamic frame = frames[i];
          frame.contentWindow?.postMessage(jsonStr, '*');
        }
      } catch (e) {
        debugPrint('Error posting SPA command to web iframe: $e');
      }
    }

    final ctrl = epubWebViewController;
    if (ctrl != null && !kIsWeb) {
      try {
        await ctrl.evaluateJavascript(
          source:
              '''
            if (window.__customEpubEngine && typeof window.__customEpubEngine.handleCommand === 'function') {
              window.__customEpubEngine.handleCommand($jsonStr);
            }
          ''',
        );
      } catch (e) {
        debugPrint('Error evaluating SPA command on mobile WebView: $e');
      }
    }
  }

  void _startSessionTimer() {
    _readingDurationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _sessionReadingSeconds++;
    });
  }

  void toggleControls() {
    showControls.value = !showControls.value;
  }

  void toggleFullScreen() {
    isFullScreen.value = !isFullScreen.value;
    if (!kIsWeb) {
      if (isFullScreen.value) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
    }
  }

  void changeTheme(ReaderThemeMode mode) {
    if (selectedTheme.value == mode) return;
    selectedTheme.value = mode;
    if (isEpub.value) {
      _applyLivePreferencesToWebView();
    }
  }

  void changeLayoutMode(EpubLayoutMode mode) {
    if (layoutMode.value == mode) return;
    layoutMode.value = mode;
    if (isEpub.value) {
      _applyLivePreferencesToWebView();
    }
  }

  void changeTransitionStyle(EpubPageTransitionStyle style) {
    if (transitionStyle.value == style) return;
    transitionStyle.value = style;
    if (isEpub.value) {
      _applyLivePreferencesToWebView();
    }
  }

  void adjustFontScale(double delta) {
    final nextScale = (fontScale.value + delta).clamp(0.75, 1.45);
    if ((nextScale - fontScale.value).abs() < 0.001) return;
    fontScale.value = double.parse(nextScale.toStringAsFixed(2));
    if (isEpub.value) {
      _applyLivePreferencesToWebView();
    }
  }

  void resetFontScale() {
    fontScale.value = defaultFontScale;
    if (isEpub.value) {
      _applyLivePreferencesToWebView();
    }
  }

  void toggleSmartScrollNavigation(bool value) {
    smartScrollNavigation.value = value;
    if (isEpub.value) {
      _applyLivePreferencesToWebView();
    }
  }

  Future<void> _applyLivePreferencesToWebView() async {
    await _sendSpaCommand({
      'cmd': 'applyPreferences',
      'theme': selectedTheme.value.name,
      'layout': layoutMode.value.name,
      'anim': transitionStyle.value.name,
      'scale': fontScale.value,
      'smartScroll': smartScrollNavigation.value,
    });
  }

  Future<void> _loadEbookAndRelation() async {
    isLoading.value = true;
    errorMessage.value = '';
    downloadProgress.value = 0.0;
    loadingStatusText.value = 'Menyiapkan buku...';

    try {
      final ebookDoc = await dbRefs.publicEbookRef.doc(ebookId).get();
      if (!ebookDoc.exists) {
        errorMessage.value = 'E-Book tidak ditemukan.';
        isLoading.value = false;
        return;
      }
      final ebookData = PublicEbookModel.fromFirestore(ebookDoc);
      ebook.value = ebookData;

      final formatStr = ebookData.format?.toLowerCase() ?? '';
      final hasEpubUrl = ebookData.epubUrl != null && ebookData.epubUrl!.isNotEmpty;
      isEpub.value = formatStr == 'epub' || (formatStr != 'pdf' && hasEpubUrl);

      if (userId != null) {
        final relDoc = await dbRefs.publicEbookReaderRef.doc('${userId}_$ebookId').get();
        if (relDoc.exists) {
          relation.value = UserEbookRelationModel.fromFirestore(relDoc);
          _savedInitialPage = relation.value?.currentPage ?? 1;
          _savedInitialProgress = relation.value?.progressPercentage ?? 0.0;
          currentPage.value = _savedInitialPage;
          readingPercentage.value = _savedInitialProgress;
        }
      }

      totalPages.value = 1;

      if (isEpub.value) {
        final epubUrl = ebookData.epubUrl ?? '';
        if (epubUrl.isEmpty) {
          errorMessage.value = 'URL berkas EPUB tidak tersedia.';
          isLoading.value = false;
          return;
        }
        await _initializeCustomEpubEngine(epubUrl, ebookData.title ?? 'Buku Digital');
      }
    } catch (e) {
      errorMessage.value = 'Gagal memuat e-book: $e';
    } finally {
      isLoading.value = false;
      loadingStatusText.value = '';
    }
  }

  // ===========================================================================
  // LARGE-EPUB STREAMING ENGINE (LAZY ZIP INDEX • ZERO-BASE64 • ON-DEMAND)
  // ===========================================================================

  Future<Uint8List> _downloadEpubBytes(String epubUrl) async {
    // 1. Android & iOS: cek cache lokal terlebih dahulu (instan jika sudah pernah diunduh)
    if (!kIsWeb) {
      try {
        final cachedInfo = await DefaultCacheManager().getFileFromCache(epubUrl);
        if (cachedInfo != null && await cachedInfo.file.exists()) {
          loadingStatusText.value = 'Membuka buku dari penyimpanan...';
          return await cachedInfo.file.readAsBytes();
        }

        // Streaming unduhan dengan progres nyata untuk EPUB berukuran besar (20MB - 200MB+)
        await for (final resp in DefaultCacheManager().getFileStream(epubUrl, withProgress: true)) {
          if (resp is DownloadProgress) {
            final p = resp.progress ?? 0.0;
            downloadProgress.value = p.clamp(0.0, 1.0);
            final dlMb = (resp.downloaded / (1024 * 1024)).toStringAsFixed(1);
            if (resp.totalSize != null && resp.totalSize! > 0) {
              final totMb = (resp.totalSize! / (1024 * 1024)).toStringAsFixed(1);
              loadingStatusText.value = 'Mengunduh buku... ${(p * 100).round()}% ($dlMb / $totMb MB)';
            } else {
              loadingStatusText.value = 'Mengunduh buku... ($dlMb MB)';
            }
          } else if (resp is FileInfo) {
            downloadProgress.value = 1.0;
            loadingStatusText.value = 'Menyiapkan halaman...';
            return await resp.file.readAsBytes();
          }
        }
      } catch (e) {
        debugPrint('Cache EPUB stream fallback ke HTTP client: $e');
      }
    }

    // 2. Flutter Web / Fallback HTTP Streaming dengan pelaporan progres
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(epubUrl));
      final streamed = await client.send(req);
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        throw Exception('Gagal mengunduh berkas EPUB (HTTP ${streamed.statusCode}).');
      }
      final totalLen = streamed.contentLength ?? 0;
      final builder = BytesBuilder(copy: false);
      int received = 0;

      await for (final chunk in streamed.stream) {
        builder.add(chunk);
        received += chunk.length;
        if (totalLen > 0) {
          final p = (received / totalLen).clamp(0.0, 1.0);
          downloadProgress.value = p;
          final dlMb = (received / (1024 * 1024)).toStringAsFixed(1);
          final totMb = (totalLen / (1024 * 1024)).toStringAsFixed(1);
          loadingStatusText.value = 'Mengunduh buku... ${(p * 100).round()}% ($dlMb / $totMb MB)';
        } else {
          final dlMb = (received / (1024 * 1024)).toStringAsFixed(1);
          loadingStatusText.value = 'Mengunduh buku... ($dlMb MB)';
        }
      }
      loadingStatusText.value = 'Menyiapkan halaman...';
      return builder.takeBytes();
    } finally {
      client.close();
    }
  }

  Future<void> _initializeCustomEpubEngine(String epubUrl, String fallbackTitle) async {
    try {
      isDocumentReady.value = false;
      _compiledChapterCache.clear();

      // 1. Unduh berkas EPUB secara streaming
      final Uint8List rawBytes = await _downloadEpubBytes(epubUrl);

      // 2. Buat indeks ZIP malas (O(entries), < 3ms bahkan untuk EPUB 200MB!) & baca OPF/TOC saja
      loadingStatusText.value = 'Memuat daftar isi...';
      final book = _CustomEpubParser.parseLazyFromBytes(rawBytes, fallbackTitle: fallbackTitle);
      _parsedBook = book;
      epubChapters.assignAll(book.chapters);

      if (book.chapters.isEmpty) {
        errorMessage.value = 'Struktur bab EPUB kosong atau tidak dikenali.';
        return;
      }

      totalPages.value = book.chapters.length;

      // 3. Tentukan bab awal berdasarkan progres tersimpan
      int initialChapterIndex = 0;
      if (_savedInitialPage > 1 && _savedInitialPage <= book.chapters.length) {
        initialChapterIndex = _savedInitialPage - 1;
      } else if (_savedInitialProgress > 0.0) {
        initialChapterIndex = ((_savedInitialProgress / 100.0) * book.chapters.length).floor().clamp(0, book.chapters.length - 1);
      }

      currentPage.value = initialChapterIndex + 1;
      lastCfi.value = book.chapters[initialChapterIndex].href;
      chapterScrollProgress.value = 0.0;
      _recalculateOverallProgress();

      // 4. Bangun cangkang SPA ringan (~90 KB saja, bukan puluhan MB Base64!)
      final compiledSpaHtml = _buildUnifiedSpaBookHtml(
        book: book,
        initialChapterIndex: initialChapterIndex,
      );
      if (kIsWeb) {
        if (spaBookWebUrl.value.isNotEmpty) {
          _blobHelper.revokeHtmlBlobUrl(spaBookWebUrl.value);
        }
        spaBookWebUrl.value = _blobHelper.createHtmlBlobUrl(compiledSpaHtml);
      }
      spaBookHtml.value = compiledSpaHtml;
      isDocumentReady.value = true;
    } catch (e) {
      debugPrint('Error initializing custom EPUB engine: $e');
      errorMessage.value = 'Gagal mengurai berkas EPUB: $e';
    }
  }

  /// Interseptor aset biner langsung (Zero-Base64 & mendukung HTTP 206 Range pada Audio/Video Android)
  Future<WebResourceResponse?> onShouldInterceptRequest(
    InAppWebViewController controller,
    WebResourceRequest request,
  ) async {
    final urlStr = request.url.toString();
    if (!urlStr.startsWith(virtualAssetPrefix)) {
      return null;
    }

    final book = _parsedBook;
    if (book == null) return null;

    String relEncoded = urlStr.substring(virtualAssetPrefix.length);
    relEncoded = relEncoded.split('?').first.split('#').first;
    final normPath = _CustomEpubParser.normalizePath(Uri.decodeFull(relEncoded));

    final fullBytes = book.readFile(normPath);
    if (fullBytes == null) {
      return WebResourceResponse(
        contentType: 'text/plain',
        statusCode: 404,
        reasonPhrase: 'Not Found',
        data: Uint8List(0),
      );
    }

    final mime = book.mediaTypes[normPath] ?? _CustomEpubParser.guessMimeType(normPath);
    final totalLen = fullBytes.length;

    // Dukungan HTTP Range (penting untuk <audio> & <video> besar di Chromium Android WebView)
    final reqHeaders = request.headers ?? const <String, String>{};
    String? rangeHeader;
    for (final entry in reqHeaders.entries) {
      if (entry.key.toLowerCase() == 'range') {
        rangeHeader = entry.value;
        break;
      }
    }

    if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
      final spec = rangeHeader.substring(6).split(',').first.trim();
      final parts = spec.split('-');
      int start = parts[0].isNotEmpty ? (int.tryParse(parts[0]) ?? 0) : 0;
      int end = (parts.length > 1 && parts[1].isNotEmpty) ? (int.tryParse(parts[1]) ?? (totalLen - 1)) : (totalLen - 1);
      if (start < 0) start = 0;
      if (end >= totalLen) end = totalLen - 1;
      if (start <= end && start < totalLen) {
        final slice = Uint8List.sublistView(fullBytes, start, end + 1);
        return WebResourceResponse(
          contentType: mime,
          statusCode: 206,
          reasonPhrase: 'Partial Content',
          headers: {
            'Access-Control-Allow-Origin': '*',
            'Accept-Ranges': 'bytes',
            'Content-Range': 'bytes $start-$end/$totalLen',
            'Content-Length': '${slice.length}',
            'Cache-Control': 'public, max-age=3600',
          },
          data: slice,
        );
      }
    }

    return WebResourceResponse(
      contentType: mime,
      statusCode: 200,
      reasonPhrase: 'OK',
      headers: {
        'Access-Control-Allow-Origin': '*',
        'Accept-Ranges': 'bytes',
        'Content-Length': '$totalLen',
        'Cache-Control': 'public, max-age=3600',
      },
      data: fullBytes,
    );
  }

  String _toVirtualAssetUrl(String normalizedPath) {
    final encoded = normalizedPath.split('/').map(Uri.encodeComponent).join('/');
    return '$virtualAssetPrefix$encoded';
  }

  /// Mengompilasi SATU bab sesuai permintaan (On-Demand) tanpa mengubah seluruh media buku menjadi Base64
  Map<String, dynamic> _compileSingleChapterPayload(int index) {
    final cached = _compiledChapterCache.remove(index);
    if (cached != null) {
      _compiledChapterCache[index] = cached;
      return cached;
    }

    final book = _parsedBook;
    if (book == null || index < 0 || index >= book.chapters.length) {
      return {
        'index': index,
        'href': '',
        'normPath': '',
        'title': '',
        'bodyHtml': '<div class="page-container"><p>Halaman tidak tersedia.</p></div>',
      };
    }

    final chap = book.chapters[index];
    final rawBytes = book.readFile(chap.normalizedPath);
    if (rawBytes == null) {
      return {
        'index': index,
        'href': chap.href,
        'normPath': chap.normalizedPath,
        'title': chap.title,
        'bodyHtml': '<div class="page-container"><p>Bab tidak ditemukan: ${chap.href}</p></div>',
      };
    }

    String html = utf8.decode(rawBytes, allowMalformed: true);
    final chapterDir = _CustomEpubParser.parentDir(chap.normalizedPath);

    // 1. Bersihkan deklarasi XML & ubah tag non-void self-closing XHTML ke HTML5
    html = html.replaceFirst(RegExp(r'^\s*<\?xml[^>]*\?>\s*', caseSensitive: false), '');
    html = html.replaceAllMapped(
      RegExp(
        r'<(div|span|p|section|article|button|a|textarea|canvas|nav|header|footer|audio|video|h[1-6]|ul|ol|li|table|tbody|tr|td|th|strong|em|i|b)\b([^>]*?)\/>',
        caseSensitive: false,
      ),
      (m) => '<${m.group(1)}${m.group(2)}></${m.group(1)}>',
    );

    // 2. Ambil inline <style> dari dalam <head> bab jika ada
    final inlineStyles = StringBuffer();
    final headMatch = RegExp(r'<head\b[^>]*>(.*?)</head>', caseSensitive: false, dotAll: true).firstMatch(html);
    if (headMatch != null) {
      final headInner = headMatch.group(1)!;
      for (final sMatch in RegExp(r'<style\b[^>]*>(.*?)</style>', caseSensitive: false, dotAll: true).allMatches(headInner)) {
        final cssText = _rewriteCssUrls(sMatch.group(1)!, chapterDir, book);
        inlineStyles.writeln('<style>$cssText</style>');
      }
    }

    // 3. Ambil isi <body>...</body>
    final bodyMatch = RegExp(r'<body\b[^>]*>(.*?)</body>', caseSensitive: false, dotAll: true).firstMatch(html);
    String bodyInner = bodyMatch != null ? bodyMatch.group(1)!.trim() : html;

    // 4. Tulis ulang atribut media lokal:
    //    - Android: langsung ke URL biner virtual (shouldInterceptRequest, 0 Base64!)
    //    - iOS/Web/Desktop: ke atribut data-epub-asset ringan untuk dihidrasi menjadi Blob URL hanya saat halaman tampil
    final useDirect = _useDirectBinaryIntercept;
    bodyInner = bodyInner.replaceAllMapped(
      RegExp(r'\b(src|xlink:href|poster)=["\x27]([^"\x27]+)["\x27]', caseSensitive: false),
      (match) {
        final attrName = match.group(1)!;
        final rawUrl = match.group(2)!;
        if (rawUrl.startsWith('data:') || rawUrl.startsWith('blob:') || rawUrl.startsWith('http://') || rawUrl.startsWith('https://') || rawUrl.startsWith('#')) {
          return match.group(0)!;
        }
        final cleanRel = rawUrl.split('#').first.split('?').first;
        final mediaPath = _CustomEpubParser.resolvePath(chapterDir, cleanRel);
        if (!book.hasFile(mediaPath)) return match.group(0)!;

        if (useDirect) {
          return '$attrName="${_toVirtualAssetUrl(mediaPath)}"';
        } else {
          final escapedPath = mediaPath.replaceAll('"', '&quot;');
          if (attrName.toLowerCase() == 'src') {
            return 'data-epub-asset="$escapedPath" data-epub-attr="src"';
          }
          return 'data-epub-asset="$escapedPath" data-epub-attr="$attrName"';
        }
      },
    );

    final payload = <String, dynamic>{
      'index': index,
      'href': chap.href,
      'normPath': chap.normalizedPath,
      'title': chap.title,
      'bodyHtml': '${inlineStyles.toString()}$bodyInner',
    };

    _compiledChapterCache[index] = payload;
    while (_compiledChapterCache.length > _maxCachedCompiledChapters) {
      _compiledChapterCache.remove(_compiledChapterCache.keys.first);
    }
    return payload;
  }

  Map<String, dynamic>? _readAssetAsBase64Packet(String rawNormPath) {
    final book = _parsedBook;
    if (book == null) return null;
    final normPath = _CustomEpubParser.normalizePath(rawNormPath);
    final bytes = book.readFile(normPath);
    if (bytes == null) return null;
    final mime = book.mediaTypes[normPath] ?? _CustomEpubParser.guessMimeType(normPath);
    return {
      'path': normPath,
      'mime': mime,
      'b64': base64Encode(bytes),
    };
  }

  Future<void> loadChapterByIndex(
    int index, {
    bool syncToFirestore = true,
    String direction = 'auto',
  }) async {
    final book = _parsedBook;
    if (book == null || book.chapters.isEmpty) return;

    final safeIndex = index.clamp(0, book.chapters.length - 1);
    final oldIndex = currentPage.value - 1;
    final resolvedDir = direction == 'auto' ? (safeIndex >= oldIndex ? 'next' : 'prev') : direction;

    _lastChapterSwitchTime = DateTime.now();
    currentPage.value = safeIndex + 1;
    totalPages.value = book.chapters.length;
    lastCfi.value = book.chapters[safeIndex].href;
    chapterScrollProgress.value = 0.0;
    currentChapterSubPage.value = 1;
    totalChapterSubPages.value = 1;

    _recalculateOverallProgress();

    await _sendSpaCommand({
      'cmd': 'goToChapter',
      'index': safeIndex,
      'dir': resolvedDir,
      if (kIsWeb) 'chapterPayload': _compileSingleChapterPayload(safeIndex),
    });

    if (syncToFirestore) {
      _scheduleSync(
        page: currentPage.value,
        total: totalPages.value,
        pct: readingPercentage.value,
      );
    }
  }

  void _recalculateOverallProgress() {
    final total = totalPages.value > 0 ? totalPages.value : 1;
    final chapterBase = (currentPage.value - 1) / total;
    final chapterFraction = (chapterScrollProgress.value.clamp(0.0, 1.0)) / total;
    final pct = ((chapterBase + chapterFraction) * 100.0).clamp(0.0, 100.0);
    if (currentPage.value >= total && chapterScrollProgress.value >= 0.85) {
      readingPercentage.value = 100.0;
    } else {
      readingPercentage.value = pct > 0 ? pct : ((currentPage.value / total) * 100.0).clamp(0.0, 100.0);
    }
  }

  Future<FlutterTts> _ensureFlutterTts() async {
    if (_flutterTts != null) return _flutterTts!;
    final tts = FlutterTts();
    await tts.awaitSpeakCompletion(true);
    await tts.setSpeechRate(0.48);
    await tts.setPitch(1.0);
    await tts.setVolume(1.0);
    try {
      await tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        [IosTextToSpeechAudioCategoryOptions.defaultToSpeaker],
      );
    } catch (_) {}
    _flutterTts = tts;
    return tts;
  }

  void onWebViewCreated(InAppWebViewController webViewController) {
    epubWebViewController = webViewController;
    isDocumentReady.value = true;

    if (!kIsWeb) {
      try {
        webViewController.addJavaScriptHandler(
          handlerName: 'loadChapterPayload',
          callback: (args) async {
            if (args.isEmpty) return null;
            final idx = (args[0] is num) ? (args[0] as num).toInt() : int.tryParse(args[0].toString()) ?? 0;
            return _compileSingleChapterPayload(idx);
          },
        );

        webViewController.addJavaScriptHandler(
          handlerName: 'loadAssetBase64',
          callback: (args) async {
            if (args.isEmpty) return null;
            final rawPath = args[0]?.toString() ?? '';
            if (rawPath.isEmpty) return null;
            return _readAssetAsBase64Packet(rawPath);
          },
        );

        webViewController.addJavaScriptHandler(
          handlerName: 'nativeTtsSpeak',
          callback: (args) async {
            if (args.isEmpty) return false;
            final payload = args[0] is Map ? Map<String, dynamic>.from(args[0] as Map) : <String, dynamic>{'text': args[0].toString()};
            final text = (payload['text'] ?? '').toString().trim();
            if (text.isEmpty) return false;
            final lang = (payload['lang'] ?? 'en-US').toString();
            final webRate = (payload['rate'] is num) ? (payload['rate'] as num).toDouble() : 0.9;
            final tts = await _ensureFlutterTts();
            await tts.stop();
            await tts.setLanguage(lang);
            await tts.setSpeechRate((webRate * 0.52).clamp(0.25, 0.72));
            await tts.speak(text);
            return true;
          },
        );

        webViewController.addJavaScriptHandler(
          handlerName: 'nativeTtsStop',
          callback: (_) async {
            await _flutterTts?.stop();
            return true;
          },
        );

        webViewController.addJavaScriptHandler(
          handlerName: 'onChapterChanged',
          callback: (args) {
            if (args.isNotEmpty && args[0] is Map) {
              _handleChapterChangedFromSpa(Map<String, dynamic>.from(args[0] as Map));
            }
          },
        );

        webViewController.addJavaScriptHandler(
          handlerName: 'onScrollMetrics',
          callback: (args) {
            if (args.isNotEmpty && args[0] is Map) {
              _handleScrollMetricsMap(Map<String, dynamic>.from(args[0] as Map));
            }
          },
        );
      } catch (_) {}
    }
  }

  void onWebViewConsoleMessage(ConsoleMessage consoleMessage) {
    final msg = consoleMessage.message;
    if (!msg.startsWith('__EPUB_EVT__:')) return;
    try {
      final jsonStr = msg.substring('__EPUB_EVT__:'.length);
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map) {
        _dispatchBridgeEvent(
          decoded['type']?.toString() ?? '',
          decoded['payload'],
        );
      }
    } catch (_) {}
  }

  void _dispatchBridgeEvent(String type, dynamic payload) {
    if (type == 'onChapterChanged' && payload is Map) {
      _handleChapterChangedFromSpa(Map<String, dynamic>.from(payload));
    } else if (type == 'onScrollMetrics' && payload is Map) {
      _handleScrollMetricsMap(Map<String, dynamic>.from(payload));
    } else if (type == 'requestChapterPayload' && payload is Map) {
      final idx = (payload['index'] as num?)?.toInt() ?? 0;
      final reqId = payload['reqId']?.toString() ?? '';
      _sendSpaCommand({
        'cmd': 'provideChapterPayload',
        'reqId': reqId,
        'chapter': _compileSingleChapterPayload(idx),
      });
    } else if (type == 'requestAssetBase64' && payload is Map) {
      final rawPath = payload['path']?.toString() ?? '';
      final reqId = payload['reqId']?.toString() ?? '';
      final packet = _readAssetAsBase64Packet(rawPath);
      _sendSpaCommand({
        'cmd': 'provideAssetBase64',
        'reqId': reqId,
        'packet': packet,
      });
    }
  }

  void _handleChapterChangedFromSpa(Map<String, dynamic> map) {
    final book = _parsedBook;
    if (book == null || book.chapters.isEmpty) return;

    final int newIdx = ((map['index'] as num?)?.toInt() ?? 0).clamp(0, book.chapters.length - 1);
    final double progress = (map['progress'] as num?)?.toDouble() ?? 0.0;
    final int subPage = (map['subPage'] as num?)?.toInt() ?? 1;
    final int totalSub = (map['totalSubPages'] as num?)?.toInt() ?? 1;

    _lastChapterSwitchTime = DateTime.now();
    currentPage.value = newIdx + 1;
    totalPages.value = book.chapters.length;
    lastCfi.value = book.chapters[newIdx].href;
    chapterScrollProgress.value = progress.clamp(0.0, 1.0);
    currentChapterSubPage.value = subPage.clamp(1, totalSub);
    totalChapterSubPages.value = totalSub.clamp(1, 999);

    _recalculateOverallProgress();
    _scheduleSync(
      page: currentPage.value,
      total: totalPages.value,
      pct: readingPercentage.value,
    );
  }

  void _handleScrollMetricsMap(Map<String, dynamic> map) {
    final double progress = (map['progress'] as num?)?.toDouble() ?? 0.0;
    final int subPage = (map['subPage'] as num?)?.toInt() ?? 1;
    final int totalSub = (map['totalSubPages'] as num?)?.toInt() ?? 1;
    final int? chapIdx = (map['index'] as num?)?.toInt();

    if (chapIdx != null && _parsedBook != null && chapIdx >= 0 && chapIdx < _parsedBook!.chapters.length) {
      currentPage.value = chapIdx + 1;
    }

    chapterScrollProgress.value = progress.clamp(0.0, 1.0);
    currentChapterSubPage.value = subPage.clamp(1, totalSub);
    totalChapterSubPages.value = totalSub.clamp(1, 999);
    _recalculateOverallProgress();

    _scheduleSync(
      page: currentPage.value,
      total: totalPages.value,
      pct: readingPercentage.value,
    );
  }

  void onWebViewLoadStop(InAppWebViewController controller) {
    isDocumentReady.value = true;
    _applyLivePreferencesToWebView();
  }

  Future<void> nextPage() async {
    if (isEpub.value) {
      await _sendSpaCommand({'cmd': 'nextPage'});
    } else {
      if (currentPage.value < totalPages.value) {
        pdfViewerController.nextPage();
      }
    }
  }

  Future<void> prevPage() async {
    if (isEpub.value) {
      await _sendSpaCommand({'cmd': 'prevPage'});
    } else {
      if (currentPage.value > 1) {
        pdfViewerController.previousPage();
      }
    }
  }

  void jumpToChapter(String hrefOrCfi, int approxPage) {
    if (isEpub.value) {
      final targetIndex = (approxPage - 1).clamp(0, epubChapters.length - 1);
      loadChapterByIndex(targetIndex, direction: 'auto');
    } else {
      currentPage.value = approxPage;
      if (totalPages.value > 0) {
        readingPercentage.value = ((approxPage / totalPages.value) * 100).clamp(0.0, 100.0);
      }
      pdfViewerController.jumpToPage(approxPage);
    }
  }

  // ===========================================================================
  // PDF ENGINE HANDLERS
  // ===========================================================================

  void onPdfDocumentLoaded(PdfDocumentLoadedDetails details) {
    totalPages.value = details.document.pages.count;
    final savedPage = relation.value?.currentPage ?? 1;

    if (savedPage > 1 && savedPage <= totalPages.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        pdfViewerController.jumpToPage(savedPage);
        currentPage.value = savedPage;
        isDocumentReady.value = true;
      });
    } else {
      isDocumentReady.value = true;
    }
  }

  void onPdfPageChanged(PdfPageChangedDetails details) {
    currentPage.value = details.newPageNumber;
    totalPages.value = pdfViewerController.pageCount;

    final pct = (details.newPageNumber / totalPages.value) * 100;
    readingPercentage.value = pct;
    _scheduleSync(page: details.newPageNumber, total: totalPages.value, pct: pct);
  }

  // ===========================================================================
  // FIRESTORE PROGRESS SYNC
  // ===========================================================================

  void _scheduleSync({required int page, required int total, required double pct}) {
    if (relation.value == null) return;
    if (page <= 0) return;

    final isDone = pct >= 98.0;
    relation.value = relation.value!.copyWith(
      currentPage: page,
      totalPages: total,
      progressPercentage: pct.clamp(0.0, 100.0),
      readingStatus: isDone ? 'completed' : 'reading',
      lastOpenedAt: Timestamp.now(),
      totalReadingSeconds: relation.value!.totalReadingSeconds + _sessionReadingSeconds,
    );
    _sessionReadingSeconds = 0;

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 2), () {
      _syncProgress();
    });
  }

  Future<void> _syncProgress({bool immediate = false}) async {
    if (userId == null || relation.value == null) return;
    try {
      final ref = dbRefs.publicEbookReaderRef.doc('${userId}_$ebookId');
      await ref.set(relation.value!.toFirestore(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error syncing ebook progress: $e');
    }
  }

  // ===========================================================================
  // LIGHTWEIGHT SPA SHELL COMPILER (< 120 KB UNTUK EPUB 200 MB SEKALIPUN)
  // ===========================================================================

  String _buildUnifiedSpaBookHtml({
    required CustomEpubBook book,
    required int initialChapterIndex,
  }) {
    final sharedCssMap = <String, String>{};
    final sharedJsMap = <String, String>{};

    // 1. Muat CSS & JS global langsung dari manifest OPF (tanpa membuka seluruh 120+ file XHTML di awal!)
    for (final cssPath in book.manifestCssPaths) {
      final cssBytes = book.readFile(cssPath);
      if (cssBytes != null) {
        final cssDir = _CustomEpubParser.parentDir(cssPath);
        final rawCss = utf8.decode(cssBytes, allowMalformed: true);
        sharedCssMap[cssPath] = _rewriteCssUrls(rawCss, cssDir, book);
      }
    }
    for (final jsPath in book.manifestJsPaths) {
      final jsBytes = book.readFile(jsPath);
      if (jsBytes != null) {
        sharedJsMap[jsPath] = utf8.decode(jsBytes, allowMalformed: true);
      }
    }

    // 2. Bangun daftar metadata bab yang sangat ringan (tanpa bodyHtml)
    final chapterMetaList = <Map<String, dynamic>>[];
    for (int i = 0; i < book.chapters.length; i++) {
      final chap = book.chapters[i];
      chapterMetaList.add({
        'index': i,
        'href': chap.href,
        'normPath': chap.normalizedPath,
        'title': chap.title,
      });
    }

    // 3. Kompilasi HANYA bab pertama (dan tetangga terdekatnya agar swipe pertama 0ms)
    final initialPayloads = <String, Map<String, dynamic>>{};
    final preloadIndices = <int>{
      initialChapterIndex,
      if (initialChapterIndex + 1 < book.chapters.length) initialChapterIndex + 1,
      if (initialChapterIndex - 1 >= 0) initialChapterIndex - 1,
    };
    for (final idx in preloadIndices) {
      initialPayloads['$idx'] = _compileSingleChapterPayload(idx);
    }

    final allSharedCss = sharedCssMap.values.map((c) => '<style class="epub-shared-css">\n$c\n</style>').join('\n');
    final allSharedJs = sharedJsMap.values.map((j) => '<script class="epub-shared-js">\n${j.replaceAll('</script', '<\\/script')}\n</script>').join('\n');

    final safeMetaJson = jsonEncode(chapterMetaList).replaceAll('</', '<\\/');
    final safeSeedJson = jsonEncode(initialPayloads).replaceAll('</', '<\\/');
    final themeName = selectedTheme.value.name;
    final layoutName = layoutMode.value.name;
    final animName = transitionStyle.value.name;
    final scaleVal = fontScale.value;
    final smartScrollVal = smartScrollNavigation.value;

    return '''<!DOCTYPE html>
<html lang="id" data-epub-theme="$themeName" data-epub-layout="$layoutName" data-epub-anim="$animName">
<head>
  <meta charset="utf-8"/>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=3.0, user-scalable=yes"/>
  <title>${book.title.replaceAll('<', '&lt;')}</title>
  $allSharedCss
  ${_buildSpaHybridStylesAndBridge(
      initialTheme: themeName,
      initialLayout: layoutName,
      initialAnim: animName,
      initialScale: scaleVal,
      initialSmartScroll: smartScrollVal,
      initialChapterIndex: initialChapterIndex,
      chapterMetaJson: safeMetaJson,
      seedPayloadsJson: safeSeedJson,
    )}
  $allSharedJs
</head>
<body>
  <div id="epub-stage">
    <div id="epub-layer-outgoing" class="epub-page-layer" aria-hidden="true"></div>
    <div id="epub-layer-active" class="epub-page-layer"></div>
  </div>
</body>
</html>''';
  }

  String _rewriteCssUrls(String css, String cssDir, CustomEpubBook book) {
    final useDirect = _useDirectBinaryIntercept;
    return css.replaceAllMapped(
      RegExp(r'url\(\s*["\x27]?([^"\x27\)]+)["\x27]?\s*\)', caseSensitive: false),
      (match) {
        final rawUrl = match.group(1)!.trim();
        if (rawUrl.startsWith('data:') || rawUrl.startsWith('http:') || rawUrl.startsWith('https:') || rawUrl.startsWith('#')) {
          return match.group(0)!;
        }
        final cleanRel = rawUrl.split('#').first.split('?').first;
        final assetPath = _CustomEpubParser.resolvePath(cssDir, cleanRel);
        if (!book.hasFile(assetPath)) return match.group(0)!;

        if (useDirect) {
          return 'url("${_toVirtualAssetUrl(assetPath)}")';
        }
        // Untuk font/ikon CSS kecil di iOS & Web, hanya inline jika ukurannya wajar (< 512 KB)
        final assetBytes = book.readFile(assetPath);
        if (assetBytes == null || assetBytes.length > 524288) return match.group(0)!;
        final mime = book.mediaTypes[assetPath] ?? _CustomEpubParser.guessMimeType(assetPath);
        final b64 = base64Encode(assetBytes);
        return 'url("data:$mime;base64,$b64")';
      },
    );
  }

  String _buildSpaHybridStylesAndBridge({
    required String initialTheme,
    required String initialLayout,
    required String initialAnim,
    required double initialScale,
    required bool initialSmartScroll,
    required int initialChapterIndex,
    required String chapterMetaJson,
    required String seedPayloadsJson,
  }) {
    return '''
<style id="custom-epub-hybrid-style">
  :root {
    --epub-font-scale: $initialScale;
  }

  html, body {
    width: 100% !important;
    max-width: 100% !important;
    height: auto !important;
    min-height: 100vh !important;
    max-height: none !important;
    overflow-x: hidden !important;
    overflow-y: auto !important;
    margin: 0 !important;
    padding: 0 !important;
    -webkit-overflow-scrolling: touch !important;
  }

  #epub-stage {
    position: relative !important;
    width: 100% !important;
    min-height: 100vh !important;
    perspective: 1600px !important;
    overflow-x: hidden !important;
  }

  .epub-page-layer {
    width: 100% !important;
    min-height: 100vh !important;
    will-change: transform, opacity, filter;
    backface-visibility: hidden;
    -webkit-backface-visibility: hidden;
    transform-style: preserve-3d;
  }

  #epub-layer-outgoing {
    position: fixed !important;
    top: 0;
    left: 0;
    right: 0;
    z-index: 30 !important;
    pointer-events: none !important;
    display: none;
    overflow: hidden !important;
  }

  #epub-layer-outgoing.is-animating {
    display: block !important;
  }

  #epub-layer-active {
    position: relative !important;
    z-index: 10 !important;
  }

  .epub-page-layer .page-container {
    zoom: var(--epub-font-scale);
  }

  html[data-epub-layout="reflowable"] .epub-page-layer .page-container {
    width: 100% !important;
    max-width: 100% !important;
    height: auto !important;
    min-height: 100vh !important;
    max-height: none !important;
    overflow: visible !important;
    padding: 20px 24px 34px 24px !important;
    margin: 0 auto !important;
    box-sizing: border-box !important;
  }

  html[data-epub-layout="fitCard"] .epub-page-layer .page-container {
    width: 100% !important;
    max-width: 580px !important;
    height: auto !important;
    min-height: calc(100vh - 24px) !important;
    max-height: none !important;
    overflow: visible !important;
    padding: 22px 24px 30px 24px !important;
    margin: 12px auto !important;
    border-radius: 14px !important;
    box-shadow: 0 6px 24px rgba(15, 23, 42, 0.07) !important;
    box-sizing: border-box !important;
  }

  @keyframes bookCurlOutNext {
    0% { opacity: 1; transform: perspective(1600px) rotateY(0deg) translateX(0) scale(1); filter: brightness(1); }
    100% { opacity: 0; transform: perspective(1600px) rotateY(-16deg) translateX(-42px) scale(0.965); filter: brightness(0.92); }
  }
  @keyframes bookCurlInNext {
    0% { opacity: 0; transform: perspective(1600px) rotateY(12deg) translateX(48px) scale(0.975); }
    100% { opacity: 1; transform: perspective(1600px) rotateY(0deg) translateX(0) scale(1); }
  }
  @keyframes bookCurlOutPrev {
    0% { opacity: 1; transform: perspective(1600px) rotateY(0deg) translateX(0) scale(1); filter: brightness(1); }
    100% { opacity: 0; transform: perspective(1600px) rotateY(16deg) translateX(42px) scale(0.965); filter: brightness(0.92); }
  }
  @keyframes bookCurlInPrev {
    0% { opacity: 0; transform: perspective(1600px) rotateY(-12deg) translateX(-48px) scale(0.975); }
    100% { opacity: 1; transform: perspective(1600px) rotateY(0deg) translateX(0) scale(1); }
  }

  @keyframes slideOutNext {
    0% { opacity: 1; transform: translate3d(0, 0, 0) scale(1); }
    100% { opacity: 0; transform: translate3d(-28%, 0, 0) scale(0.96); }
  }
  @keyframes slideInNext {
    0% { opacity: 0; transform: translate3d(32%, 0, 0) scale(0.985); }
    100% { opacity: 1; transform: translate3d(0, 0, 0) scale(1); }
  }
  @keyframes slideOutPrev {
    0% { opacity: 1; transform: translate3d(0, 0, 0) scale(1); }
    100% { opacity: 0; transform: translate3d(28%, 0, 0) scale(0.96); }
  }
  @keyframes slideInPrev {
    0% { opacity: 0; transform: translate3d(-32%, 0, 0) scale(0.985); }
    100% { opacity: 1; transform: translate3d(0, 0, 0) scale(1); }
  }

  @keyframes morphOut {
    0% { opacity: 1; transform: scale(1) translateY(0); filter: blur(0px); }
    100% { opacity: 0; transform: scale(0.965) translateY(-10px); filter: blur(3px); }
  }
  @keyframes morphIn {
    0% { opacity: 0; transform: scale(0.975) translateY(14px); filter: blur(3px); }
    100% { opacity: 1; transform: scale(1) translateY(0); filter: blur(0px); }
  }

  @keyframes sheetOutUp {
    0% { opacity: 1; transform: perspective(1400px) translate3d(0, 0, 0) scale(1); }
    100% { opacity: 0; transform: perspective(1400px) translate3d(0, -54px, -30px) scale(0.965); }
  }
  @keyframes sheetInFromBottom {
    0% { opacity: 0; transform: perspective(1400px) rotateX(5deg) translate3d(0, 56px, 0) scale(0.98); }
    100% { opacity: 1; transform: perspective(1400px) rotateX(0deg) translate3d(0, 0, 0) scale(1); }
  }
  @keyframes sheetOutDown {
    0% { opacity: 1; transform: perspective(1400px) translate3d(0, 0, 0) scale(1); }
    100% { opacity: 0; transform: perspective(1400px) translate3d(0, 54px, -30px) scale(0.965); }
  }
  @keyframes sheetInFromTop {
    0% { opacity: 0; transform: perspective(1400px) rotateX(-5deg) translate3d(0, -56px, 0) scale(0.98); }
    100% { opacity: 1; transform: perspective(1400px) rotateX(0deg) translate3d(0, 0, 0) scale(1); }
  }

  html[data-epub-anim="bookCurl3D"] .anim-out-next { transform-origin: left center; animation: bookCurlOutNext 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards; }
  html[data-epub-anim="bookCurl3D"] .anim-in-next { transform-origin: left center; animation: bookCurlInNext 380ms cubic-bezier(0.22, 1, 0.36, 1) forwards; }
  html[data-epub-anim="bookCurl3D"] .anim-out-prev { transform-origin: right center; animation: bookCurlOutPrev 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards; }
  html[data-epub-anim="bookCurl3D"] .anim-in-prev { transform-origin: right center; animation: bookCurlInPrev 380ms cubic-bezier(0.22, 1, 0.36, 1) forwards; }

  html[data-epub-anim="smoothSlide"] .anim-out-next { animation: slideOutNext 340ms cubic-bezier(0.22, 1, 0.36, 1) forwards; }
  html[data-epub-anim="smoothSlide"] .anim-in-next { animation: slideInNext 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards; }
  html[data-epub-anim="smoothSlide"] .anim-out-prev { animation: slideOutPrev 340ms cubic-bezier(0.22, 1, 0.36, 1) forwards; }
  html[data-epub-anim="smoothSlide"] .anim-in-prev { animation: slideInPrev 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards; }

  html[data-epub-anim="gentleMorph"] .anim-out-next,
  html[data-epub-anim="gentleMorph"] .anim-out-prev { animation: morphOut 310ms cubic-bezier(0.22, 1, 0.36, 1) forwards; }
  html[data-epub-anim="gentleMorph"] .anim-in-next,
  html[data-epub-anim="gentleMorph"] .anim-in-prev { animation: morphIn 340ms cubic-bezier(0.22, 1, 0.36, 1) forwards; }

  .anim-out-overscroll-next { transform-origin: center top; animation: sheetOutUp 340ms cubic-bezier(0.22, 1, 0.36, 1) forwards !important; }
  .anim-in-overscroll-next { transform-origin: center bottom; animation: sheetInFromBottom 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards !important; }
  .anim-out-overscroll-prev { transform-origin: center bottom; animation: sheetOutDown 340ms cubic-bezier(0.22, 1, 0.36, 1) forwards !important; }
  .anim-in-overscroll-prev { transform-origin: center top; animation: sheetInFromTop 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards !important; }

  nav#toc { max-height: none !important; overflow-y: visible !important; }
  .quiz-option, .match-item, .vocab-sample {
    white-space: normal !important;
    overflow: visible !important;
    text-overflow: clip !important;
    height: auto !important;
  }
  .quiz-feedback {
    height: auto !important;
    max-height: none !important;
    overflow: visible !important;
    white-space: normal !important;
  }
  img, svg, video, canvas { max-width: 100% !important; height: auto !important; }

  #epub-overscroll-pill {
    position: fixed !important;
    left: 50% !important;
    transform: translateX(-50%) translateY(8px) !important;
    z-index: 99999 !important;
    background: rgba(15, 23, 42, 0.90) !important;
    color: #FFFFFF !important;
    padding: 8px 18px !important;
    border-radius: 999px !important;
    font-size: 11.5px !important;
    font-weight: 600 !important;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif !important;
    box-shadow: 0 8px 24px rgba(0, 0, 0, 0.22) !important;
    pointer-events: none !important;
    opacity: 0 !important;
    transition: opacity 0.14s ease, transform 0.14s ease !important;
    display: flex !important;
    flex-direction: column !important;
    align-items: center !important;
    gap: 5px !important;
    min-width: 245px !important;
    backdrop-filter: blur(6px) !important;
  }
  #epub-overscroll-pill.visible { opacity: 1 !important; transform: translateX(-50%) translateY(0) !important; }
  #epub-overscroll-pill.pos-bottom { bottom: 14px !important; top: auto !important; }
  #epub-overscroll-pill.pos-top { top: 14px !important; bottom: auto !important; }
  #epub-overscroll-bar-bg { width: 100% !important; height: 4px !important; background: rgba(255, 255, 255, 0.22) !important; border-radius: 4px !important; overflow: hidden !important; }
  #epub-overscroll-bar-fill { height: 100% !important; width: 0%; background: #10B981 !important; border-radius: 4px !important; transition: width 0.06s linear !important; }

  /* Tema permukaan kertas yang bersih & menghormati variabel desain buku */
  html[data-epub-theme="light"],
  html[data-epub-theme="light"] body {
    background-color: var(--bg-page, #FAF9F6) !important;
    color: var(--text-main, #1E293B) !important;
  }
  html[data-epub-theme="sepia"],
  html[data-epub-theme="sepia"] body {
    background-color: var(--bg-page, #F4ECD8) !important;
    color: var(--text-main, #382E25) !important;
  }
  html[data-epub-theme="dark"],
  html[data-epub-theme="dark"] body {
    background-color: var(--bg-page, #16181D) !important;
    color: var(--text-main, #E2E8F0) !important;
  }
</style>

<script id="custom-epub-hybrid-bridge">
(function() {
  var CHAPTER_META = $chapterMetaJson;
  var chapterCache = $seedPayloadsJson || {};
  var chapterLruOrder = Object.keys(chapterCache);
  var MAX_CACHED_CHAPTERS = 12;

  var assetBlobCache = {};
  var assetLruOrder = [];
  var totalBlobBytes = 0;
  var MAX_BLOB_BYTES = 30 * 1024 * 1024; /* 30 MB bounded Blob LRU */

  var pendingRpc = {};
  var rpcSeq = 1;

  var curIdx = $initialChapterIndex;
  var navRequestToken = 0;
  var smartScrollEnabled = ${initialSmartScroll ? 'true' : 'false'};
  var isTransitioning = false;
  var transitionTimer = null;
  var PAGE_LOADED_AT = Date.now();

  var htmlEl = document.documentElement;
  htmlEl.setAttribute('data-epub-theme', '$initialTheme');
  htmlEl.setAttribute('data-epub-layout', '$initialLayout');
  htmlEl.setAttribute('data-epub-anim', '$initialAnim');
  htmlEl.style.setProperty('--epub-font-scale', '$initialScale');

  function emitToFlutter(type, payload) {
    var msgObj = {
      __epubBridge: true,
      ebookId: '${ebookId.replaceAll("'", "\\'")}',
      type: type,
      payload: payload
    };
    try {
      if (window.parent && window.parent !== window) {
        window.parent.postMessage(JSON.stringify(msgObj), '*');
      }
    } catch (e) {}
    try {
      if (window.flutter_inappwebview && typeof window.flutter_inappwebview.callHandler === 'function') {
        window.flutter_inappwebview.callHandler(type, payload);
        return;
      }
    } catch (e) {}
    try {
      console.log('__EPUB_EVT__:' + JSON.stringify({ type: type, payload: payload }));
    } catch (e) {}
  }

  function rememberChapterPayload(idx, payload) {
    if (!payload) return;
    var key = String(idx);
    chapterCache[key] = payload;
    var existingPos = chapterLruOrder.indexOf(key);
    if (existingPos !== -1) chapterLruOrder.splice(existingPos, 1);
    chapterLruOrder.push(key);
    while (chapterLruOrder.length > MAX_CACHED_CHAPTERS) {
      var oldest = chapterLruOrder.shift();
      if (oldest !== String(curIdx)) {
        delete chapterCache[oldest];
      }
    }
  }

  function fetchChapterPayload(idx) {
    var key = String(idx);
    if (chapterCache[key]) {
      rememberChapterPayload(idx, chapterCache[key]);
      return Promise.resolve(chapterCache[key]);
    }
    if (window.flutter_inappwebview && typeof window.flutter_inappwebview.callHandler === 'function') {
      return window.flutter_inappwebview.callHandler('loadChapterPayload', idx).then(function(res) {
        if (res) rememberChapterPayload(idx, res);
        return res;
      });
    }
    return new Promise(function(resolve) {
      var reqId = 'chap_' + (rpcSeq++);
      pendingRpc[reqId] = function(chap) {
        if (chap) rememberChapterPayload(idx, chap);
        resolve(chap);
      };
      emitToFlutter('requestChapterPayload', { index: idx, reqId: reqId });
      setTimeout(function() {
        if (pendingRpc[reqId]) {
          delete pendingRpc[reqId];
          resolve(null);
        }
      }, 8000);
    });
  }

  function base64ToBlobUrl(b64, mime) {
    var binStr = atob(b64);
    var len = binStr.length;
    var bytes = new Uint8Array(len);
    for (var i = 0; i < len; i++) {
      bytes[i] = binStr.charCodeAt(i);
    }
    var blob = new Blob([bytes], { type: mime || 'application/octet-stream' });
    return { url: URL.createObjectURL(blob), size: len };
  }

  function evictOldBlobsIfNeeded(protectedPaths) {
    var guard = protectedPaths || {};
    var safety = 0;
    while (totalBlobBytes > MAX_BLOB_BYTES && assetLruOrder.length > 0 && safety < 64) {
      safety++;
      var candidate = assetLruOrder[0];
      if (guard[candidate]) {
        assetLruOrder.push(assetLruOrder.shift());
        continue;
      }
      assetLruOrder.shift();
      var entry = assetBlobCache[candidate];
      if (entry) {
        try { URL.revokeObjectURL(entry.url); } catch (e) {}
        totalBlobBytes = Math.max(0, totalBlobBytes - entry.size);
        delete assetBlobCache[candidate];
      }
    }
  }

  function resolveAssetBlobUrl(normPath, activePathsMap) {
    if (assetBlobCache[normPath]) {
      var pos = assetLruOrder.indexOf(normPath);
      if (pos !== -1) assetLruOrder.splice(pos, 1);
      assetLruOrder.push(normPath);
      return Promise.resolve(assetBlobCache[normPath].url);
    }

    var packetPromise;
    if (window.flutter_inappwebview && typeof window.flutter_inappwebview.callHandler === 'function') {
      packetPromise = window.flutter_inappwebview.callHandler('loadAssetBase64', normPath);
    } else {
      packetPromise = new Promise(function(resolve) {
        var reqId = 'asset_' + (rpcSeq++);
        pendingRpc[reqId] = resolve;
        emitToFlutter('requestAssetBase64', { path: normPath, reqId: reqId });
        setTimeout(function() {
          if (pendingRpc[reqId]) {
            delete pendingRpc[reqId];
            resolve(null);
          }
        }, 12000);
      });
    }

    return packetPromise.then(function(pkt) {
      if (!pkt || !pkt.b64) return null;
      var created = base64ToBlobUrl(pkt.b64, pkt.mime);
      assetBlobCache[normPath] = created;
      assetLruOrder.push(normPath);
      totalBlobBytes += created.size;
      evictOldBlobsIfNeeded(activePathsMap);
      return created.url;
    });
  }

  function hydrateActiveChapterAssets(containerEl) {
    var nodes = containerEl.querySelectorAll('[data-epub-asset]');
    if (!nodes || nodes.length === 0) return;

    var activePaths = {};
    for (var i = 0; i < nodes.length; i++) {
      var p = nodes[i].getAttribute('data-epub-asset');
      if (p) activePaths[p] = true;
    }

    nodes.forEach(function(el) {
      var assetPath = el.getAttribute('data-epub-asset');
      var attrName = el.getAttribute('data-epub-attr') || 'src';
      if (!assetPath) return;
      resolveAssetBlobUrl(assetPath, activePaths).then(function(blobUrl) {
        if (!blobUrl) return;
        el.setAttribute(attrName, blobUrl);
      });
    });
  }

  function prefetchNeighbors(centerIdx) {
    var nextI = centerIdx + 1;
    var prevI = centerIdx - 1;
    setTimeout(function() {
      if (nextI < CHAPTER_META.length && !chapterCache[String(nextI)]) {
        fetchChapterPayload(nextI);
      }
      if (prevI >= 0 && !chapterCache[String(prevI)]) {
        fetchChapterPayload(prevI);
      }
    }, 180);
  }

  // ---------------------------------------------------------------------------
  // 1. MESIN PERGANTIAN BAB DUAL-LAYER GPU DENGAN PEMUATAN ON-DEMAND
  // ---------------------------------------------------------------------------
  function goToChapter(targetIdx, dir, inlinePayload) {
    if (!CHAPTER_META || CHAPTER_META.length === 0) return;
    var safeIdx = Math.max(0, Math.min(CHAPTER_META.length - 1, targetIdx));
    if (safeIdx === curIdx && dir !== 'initial') return;

    if (inlinePayload) {
      rememberChapterPayload(safeIdx, inlinePayload);
    }

    var token = ++navRequestToken;
    var cached = chapterCache[String(safeIdx)];
    if (cached) {
      commitChapterTransition(safeIdx, dir, cached);
    } else {
      fetchChapterPayload(safeIdx).then(function(loaded) {
        if (token !== navRequestToken || !loaded) return;
        commitChapterTransition(safeIdx, dir, loaded);
      });
    }
  }

  function commitChapterTransition(safeIdx, dir, chapterObj) {
    var activeLayer = document.getElementById('epub-layer-active');
    var outgoingLayer = document.getElementById('epub-layer-outgoing');
    if (!activeLayer || !outgoingLayer) return;

    if (transitionTimer) {
      clearTimeout(transitionTimer);
      transitionTimer = null;
    }

    var oldScrollTop = window.scrollY || htmlEl.scrollTop || document.body.scrollTop || 0;
    var shouldAnimate = (dir !== 'initial' && activeLayer.innerHTML.trim().length > 0);

    if (shouldAnimate) {
      isTransitioning = true;
      outgoingLayer.innerHTML = activeLayer.innerHTML;
      outgoingLayer.querySelectorAll('[id]').forEach(function(el) {
        el.removeAttribute('id');
      });
      outgoingLayer.style.top = (-oldScrollTop) + 'px';

      var outAnimClass = 'anim-out-next';
      if (dir === 'prev') outAnimClass = 'anim-out-prev';
      else if (dir === 'overscroll-next') outAnimClass = 'anim-out-overscroll-next';
      else if (dir === 'overscroll-prev') outAnimClass = 'anim-out-overscroll-prev';

      outgoingLayer.className = 'epub-page-layer is-animating ' + outAnimClass;
    }

    curIdx = safeIdx;
    PAGE_LOADED_AT = Date.now();
    resetOverscrollState();

    activeLayer.className = 'epub-page-layer';
    activeLayer.innerHTML = chapterObj.bodyHtml || '';

    window.scrollTo(0, 0);
    htmlEl.scrollTop = 0;
    if (document.body) document.body.scrollTop = 0;

    hydrateActiveChapterAssets(activeLayer);
    bindActiveChapterInteractivity(activeLayer);

    void activeLayer.offsetWidth;

    if (shouldAnimate) {
      var inAnimClass = 'anim-in-next';
      if (dir === 'prev') inAnimClass = 'anim-in-prev';
      else if (dir === 'overscroll-next') inAnimClass = 'anim-in-overscroll-next';
      else if (dir === 'overscroll-prev') inAnimClass = 'anim-in-overscroll-prev';

      activeLayer.className = 'epub-page-layer ' + inAnimClass;

      transitionTimer = setTimeout(function() {
        outgoingLayer.className = 'epub-page-layer';
        outgoingLayer.innerHTML = '';
        outgoingLayer.style.top = '0px';
        activeLayer.className = 'epub-page-layer';
        isTransitioning = false;
      }, 390);
    }

    var initBounds = getScrollBounds();
    wasAtTop = initBounds.atTop;
    wasAtBottom = initBounds.atBottom;
    topEdgeTouchedAt = Date.now();
    bottomEdgeTouchedAt = Date.now();

    var metrics = computeMetricsObject();
    emitToFlutter('onChapterChanged', {
      index: curIdx,
      progress: metrics.progress,
      subPage: metrics.subPage,
      totalSubPages: metrics.totalSubPages
    });

    prefetchNeighbors(curIdx);
  }

  function bindActiveChapterInteractivity(containerEl) {
    try {
      document.dispatchEvent(new Event('DOMContentLoaded'));
    } catch (e) {}

    containerEl.querySelectorAll('a[href]').forEach(function(anchor) {
      anchor.addEventListener('click', function(e) {
        var href = anchor.getAttribute('href') || '';
        if (!href || href.startsWith('http://') || href.startsWith('https://') || href.startsWith('mailto:')) {
          return;
        }
        if (href.startsWith('#')) return;
        e.preventDefault();
        e.stopPropagation();
        var cleanTarget = href.split('#')[0].trim();
        for (var i = 0; i < CHAPTER_META.length; i++) {
          if (CHAPTER_META[i].href === cleanTarget ||
              (CHAPTER_META[i].normPath && CHAPTER_META[i].normPath.endsWith(cleanTarget)) ||
              cleanTarget.endsWith(CHAPTER_META[i].href)) {
            goToChapter(i, i >= curIdx ? 'next' : 'prev');
            return;
          }
        }
      });
    });

    containerEl.querySelectorAll('canvas, .writing-canvas, .drawing-board').forEach(function(c) {
      c.style.touchAction = 'none';
      c.style.display = 'block';
      c.style.marginLeft = 'auto';
      c.style.marginRight = 'auto';
      var r = c.getBoundingClientRect();
      if (c.width <= 10 || c.height <= 10) {
        c.width = r.width > 50 ? r.width : (parseInt(c.getAttribute('width')) || 490);
        c.height = r.height > 50 ? r.height : (parseInt(c.getAttribute('height')) || 175);
        if (typeof window.drawRuling === 'function') {
          window.drawRuling(c.width, c.height);
        }
      }
    });
  }

  function handleFlutterCommand(cmdObj) {
    if (!cmdObj || typeof cmdObj !== 'object') return;
    var cmd = cmdObj.cmd;

    if (cmd === 'applyPreferences') {
      if (cmdObj.theme) htmlEl.setAttribute('data-epub-theme', cmdObj.theme);
      if (cmdObj.layout) htmlEl.setAttribute('data-epub-layout', cmdObj.layout);
      if (cmdObj.anim) htmlEl.setAttribute('data-epub-anim', cmdObj.anim);
      if (cmdObj.scale) htmlEl.style.setProperty('--epub-font-scale', cmdObj.scale);
      if (typeof cmdObj.smartScroll === 'boolean') smartScrollEnabled = cmdObj.smartScroll;
      setTimeout(reportScrollMetrics, 100);
    } else if (cmd === 'provideChapterPayload') {
      var reqId = cmdObj.reqId;
      if (reqId && pendingRpc[reqId]) {
        var cb = pendingRpc[reqId];
        delete pendingRpc[reqId];
        cb(cmdObj.chapter);
      }
    } else if (cmd === 'provideAssetBase64') {
      var aReq = cmdObj.reqId;
      if (aReq && pendingRpc[aReq]) {
        var acb = pendingRpc[aReq];
        delete pendingRpc[aReq];
        acb(cmdObj.packet);
      }
    } else if (cmd === 'goToChapter') {
      var target = typeof cmdObj.index === 'number' ? cmdObj.index : curIdx;
      var dir = cmdObj.dir || (target >= curIdx ? 'next' : 'prev');
      goToChapter(target, dir, cmdObj.chapterPayload || null);
    } else if (cmd === 'nextPage') {
      if (smartScrollEnabled) {
        var b = getScrollBounds();
        if (b.maxScroll > 28 && b.top < b.maxScroll - 28) {
          var step = Math.max(200, Math.floor(b.viewH * 0.82));
          window.scrollBy({ top: step, behavior: 'smooth' });
          setTimeout(reportScrollMetrics, 260);
          return;
        }
      }
      if (curIdx < CHAPTER_META.length - 1) {
        goToChapter(curIdx + 1, 'next');
      }
    } else if (cmd === 'prevPage') {
      if (smartScrollEnabled) {
        var bPrev = getScrollBounds();
        if (bPrev.top > 28) {
          var stepPrev = Math.max(200, Math.floor(bPrev.viewH * 0.82));
          window.scrollBy({ top: -stepPrev, behavior: 'smooth' });
          setTimeout(reportScrollMetrics, 260);
          return;
        }
      }
      if (curIdx > 0) {
        goToChapter(curIdx - 1, 'prev');
      }
    }
  }

  window.__customEpubEngine = {
    handleCommand: handleFlutterCommand,
    goToChapter: goToChapter
  };

  window.addEventListener('message', function(e) {
    try {
      var raw = e.data;
      if (!raw) return;
      var parsed = typeof raw === 'string' ? JSON.parse(raw) : raw;
      if (parsed && parsed.__epubCmd) {
        handleFlutterCommand(parsed);
      }
    } catch (err) {}
  });

  function getScrollBounds() {
    var scrollEl = document.scrollingElement || document.documentElement || document.body;
    var viewH = window.innerHeight || htmlEl.clientHeight || 1;
    var totalH = Math.max(scrollEl.scrollHeight, viewH);
    var currentTop = Math.max(0, scrollEl.scrollTop);
    var maxScroll = Math.max(0, totalH - viewH);
    return {
      top: currentTop,
      maxScroll: maxScroll,
      viewH: viewH,
      totalH: totalH,
      atTop: currentTop <= 5,
      atBottom: currentTop >= maxScroll - 5
    };
  }

  function computeMetricsObject() {
    var b = getScrollBounds();
    var progress = b.maxScroll <= 12 ? 1.0 : Math.min(1.0, Math.max(0.0, b.top / b.maxScroll));
    var totalSubPages = Math.max(1, Math.ceil(b.totalH / (b.viewH * 0.88)));
    var subPage = Math.min(totalSubPages, Math.floor((b.top + (b.viewH * 0.35)) / (b.viewH * 0.88)) + 1);
    return {
      index: curIdx,
      progress: progress,
      subPage: subPage,
      totalSubPages: totalSubPages
    };
  }

  function reportScrollMetrics() {
    try {
      emitToFlutter('onScrollMetrics', computeMetricsObject());
    } catch (e) {}
  }

  var pillEl = null;
  var pillTextEl = null;
  var pillFillEl = null;
  var overscrollDown = 0;
  var overscrollUp = 0;
  var decayTimer = null;

  var wasAtBottom = false;
  var wasAtTop = true;
  var bottomEdgeTouchedAt = Date.now();
  var topEdgeTouchedAt = Date.now();

  var WHEEL_THRESHOLD = 320;
  var TOUCH_THRESHOLD = 92;
  var EDGE_SETTLE_MS = 320;
  var LOAD_COOLDOWN_MS = 520;

  function ensureOverscrollPill() {
    if (pillEl || !document.body) return;
    pillEl = document.createElement('div');
    pillEl.id = 'epub-overscroll-pill';
    pillTextEl = document.createElement('span');
    var barBg = document.createElement('div');
    barBg.id = 'epub-overscroll-bar-bg';
    pillFillEl = document.createElement('div');
    pillFillEl.id = 'epub-overscroll-bar-fill';
    barBg.appendChild(pillFillEl);
    pillEl.appendChild(pillTextEl);
    pillEl.appendChild(barBg);
    document.body.appendChild(pillEl);
  }

  function updateOverscrollPill(direction, ratio) {
    ensureOverscrollPill();
    if (!pillEl) return;
    var pct = Math.min(100, Math.round(ratio * 100));
    if (pct < 16) {
      pillEl.className = '';
      pillFillEl.style.width = '0%';
      return;
    }
    var posClass = direction === 'next' ? 'pos-bottom' : 'pos-top';
    pillEl.className = posClass + ' visible';
    pillFillEl.style.width = pct + '%';

    if (direction === 'next') {
      pillTextEl.textContent = pct >= 100
        ? 'Membuka Halaman Berikutnya...'
        : '↓ Gulir lagi untuk Halaman Berikutnya (' + pct + '%)';
    } else {
      pillTextEl.textContent = pct >= 100
        ? 'Membuka Halaman Sebelumnya...'
        : '↑ Gulir lagi untuk Halaman Sebelumnya (' + pct + '%)';
    }
  }

  function resetOverscrollState() {
    overscrollDown = 0;
    overscrollUp = 0;
    if (pillEl) {
      pillEl.className = '';
      if (pillFillEl) pillFillEl.style.width = '0%';
    }
  }

  function scheduleOverscrollDecay() {
    if (decayTimer) clearTimeout(decayTimer);
    decayTimer = setTimeout(resetOverscrollState, 520);
  }

  var scrollTimer = null;
  window.addEventListener('scroll', function() {
    var b = getScrollBounds();
    var now = Date.now();
    if (b.atBottom && !wasAtBottom) { bottomEdgeTouchedAt = now; overscrollDown = 0; }
    if (b.atTop && !wasAtTop) { topEdgeTouchedAt = now; overscrollUp = 0; }
    wasAtBottom = b.atBottom;
    wasAtTop = b.atTop;
    if (!b.atBottom && overscrollDown > 0) resetOverscrollState();
    if (!b.atTop && overscrollUp > 0) resetOverscrollState();
    if (scrollTimer) clearTimeout(scrollTimer);
    scrollTimer = setTimeout(reportScrollMetrics, 120);
  }, { passive: true });

  window.addEventListener('wheel', function(e) {
    if (isTransitioning) return;
    var now = Date.now();
    if (now - PAGE_LOADED_AT < LOAD_COOLDOWN_MS) return;

    var b = getScrollBounds();
    var dy = e.deltaY || 0;
    if (Math.abs(dy) < 2) return;

    var hasNext = curIdx < CHAPTER_META.length - 1;
    var hasPrev = curIdx > 0;

    if (dy > 0 && b.atBottom && hasNext) {
      if (!wasAtBottom) { wasAtBottom = true; bottomEdgeTouchedAt = now; overscrollDown = 0; return; }
      if (b.maxScroll > 8 && (now - bottomEdgeTouchedAt < EDGE_SETTLE_MS)) { overscrollDown = 0; return; }
      overscrollUp = 0;
      overscrollDown += Math.min(Math.abs(dy), 85);
      updateOverscrollPill('next', Math.min(1.0, overscrollDown / WHEEL_THRESHOLD));
      scheduleOverscrollDecay();
      if (overscrollDown >= WHEEL_THRESHOLD) {
        updateOverscrollPill('next', 1.0);
        goToChapter(curIdx + 1, 'overscroll-next');
      }
    } else if (dy < 0 && b.atTop && hasPrev) {
      if (!wasAtTop) { wasAtTop = true; topEdgeTouchedAt = now; overscrollUp = 0; return; }
      if (b.maxScroll > 8 && (now - topEdgeTouchedAt < EDGE_SETTLE_MS)) { overscrollUp = 0; return; }
      overscrollDown = 0;
      overscrollUp += Math.min(Math.abs(dy), 85);
      updateOverscrollPill('prev', Math.min(1.0, overscrollUp / WHEEL_THRESHOLD));
      scheduleOverscrollDecay();
      if (overscrollUp >= WHEEL_THRESHOLD) {
        updateOverscrollPill('prev', 1.0);
        goToChapter(curIdx - 1, 'overscroll-prev');
      }
    } else if ((dy < 0 && overscrollDown > 0) || (dy > 0 && overscrollUp > 0)) {
      resetOverscrollState();
    }
  }, { passive: true });

  var touchStartX = 0;
  var touchStartY = 0;
  var touchStartedAtTop = false;
  var touchStartedAtBottom = false;
  var ignoreTouchGesture = false;

  document.addEventListener('touchstart', function(e) {
    if (!e.touches || e.touches.length !== 1) return;
    var target = e.target;
    if (target && target.closest && target.closest('canvas, input, textarea, select, button, .btn-sound, .btn-toggle, .flashcard, .match-item, .fib-chip, .quiz-option')) {
      ignoreTouchGesture = true;
      return;
    }
    ignoreTouchGesture = false;
    touchStartX = e.touches[0].clientX;
    touchStartY = e.touches[0].clientY;
    var b = getScrollBounds();
    touchStartedAtTop = b.atTop;
    touchStartedAtBottom = b.atBottom;
  }, { passive: true });

  document.addEventListener('touchmove', function(e) {
    if (ignoreTouchGesture || isTransitioning || !e.touches || e.touches.length !== 1) return;
    var now = Date.now();
    if (now - PAGE_LOADED_AT < LOAD_COOLDOWN_MS) return;

    var dy = e.touches[0].clientY - touchStartY;
    var dx = e.touches[0].clientX - touchStartX;
    if (Math.abs(dx) > Math.abs(dy)) return;

    var b = getScrollBounds();
    var hasNext = curIdx < CHAPTER_META.length - 1;
    var hasPrev = curIdx > 0;

    if (dy < -18 && touchStartedAtBottom && b.atBottom && hasNext) {
      var pullDown = Math.abs(dy) - 18;
      overscrollDown = pullDown;
      updateOverscrollPill('next', Math.min(1.0, pullDown / TOUCH_THRESHOLD));
    } else if (dy > 18 && touchStartedAtTop && b.atTop && hasPrev) {
      var pullUp = dy - 18;
      overscrollUp = pullUp;
      updateOverscrollPill('prev', Math.min(1.0, pullUp / TOUCH_THRESHOLD));
    } else {
      resetOverscrollState();
    }
  }, { passive: true });

  document.addEventListener('touchend', function(e) {
    if (ignoreTouchGesture || !e.changedTouches || e.changedTouches.length !== 1) return;
    var hasNext = curIdx < CHAPTER_META.length - 1;
    var hasPrev = curIdx > 0;

    if (!isTransitioning) {
      if (overscrollDown >= TOUCH_THRESHOLD && hasNext) {
        goToChapter(curIdx + 1, 'overscroll-next');
        return;
      }
      if (overscrollUp >= TOUCH_THRESHOLD && hasPrev) {
        goToChapter(curIdx - 1, 'overscroll-prev');
        return;
      }
    }

    resetOverscrollState();

    var dx = e.changedTouches[0].clientX - touchStartX;
    var dy = e.changedTouches[0].clientY - touchStartY;
    if (Math.abs(dx) > 72 && Math.abs(dx) > Math.abs(dy) * 2.2) {
      if (dx < 0 && hasNext) goToChapter(curIdx + 1, 'next');
      else if (dx > 0 && hasPrev) goToChapter(curIdx - 1, 'prev');
    }
  }, { passive: true });

  window.addEventListener('keydown', function(e) {
    if (isTransitioning) return;
    var activeTag = document.activeElement ? document.activeElement.tagName : '';
    if (activeTag === 'INPUT' || activeTag === 'TEXTAREA' || activeTag === 'SELECT') return;
    if (e.key === 'ArrowRight' && curIdx < CHAPTER_META.length - 1) {
      goToChapter(curIdx + 1, 'next');
    } else if (e.key === 'ArrowLeft' && curIdx > 0) {
      goToChapter(curIdx - 1, 'prev');
    }
  });

  window.addEventListener('resize', function() {
    setTimeout(reportScrollMetrics, 150);
  });

  // Polyfill TTS lintas platform (Android/iOS FlutterTts -> Browser SpeechSynthesis -> Fallback)
  var activeTtsAudio = null;
  function playFallbackGoogleTts(text, activeBtn, utterance) {
    try {
      if (activeTtsAudio) {
        activeTtsAudio.pause();
        activeTtsAudio.currentTime = 0;
      }
      var cleanText = (text || '').replace(/\\[.*?\\]/g, '').trim();
      var query = cleanText.length > 0 ? cleanText : text;
      if (!query) {
        if (utterance && typeof utterance.onend === 'function') utterance.onend();
        return;
      }
      var ttsUrl = 'https://translate.google.com/translate_tts?ie=UTF-8&tl=en&client=tw-ob&q=' + encodeURIComponent(query);
      activeTtsAudio = new Audio(ttsUrl);
      activeTtsAudio.onended = function() {
        if (utterance && typeof utterance.onend === 'function') utterance.onend();
      };
      activeTtsAudio.onerror = function() {
        if (utterance && typeof utterance.onerror === 'function') utterance.onerror();
      };
      activeTtsAudio.play().catch(function() {
        if (utterance && typeof utterance.onerror === 'function') utterance.onerror();
      });
    } catch (e) {
      if (utterance && typeof utterance.onerror === 'function') utterance.onerror();
    }
  }

  (function setupSmartSpeechSynthesis() {
    var nativeSynth = window.speechSynthesis;
    var hasNativeApi = !!(nativeSynth && typeof nativeSynth.speak === 'function' && typeof window.SpeechSynthesisUtterance === 'function');
    if (typeof window.SpeechSynthesisUtterance === 'undefined') {
      window.SpeechSynthesisUtterance = function(text) {
        this.text = text || '';
        this.lang = 'en-US';
        this.rate = 0.88;
        this.pitch = 1.0;
      };
    }
    var originalSpeak = (nativeSynth && typeof nativeSynth.speak === 'function') ? nativeSynth.speak.bind(nativeSynth) : null;

    var customSynth = {
      speaking: false,
      paused: false,
      pending: false,
      speak: function(utterance) {
        var text = typeof utterance === 'string' ? utterance : (utterance ? utterance.text : '');
        if (!text) return;
        var lang = (utterance && utterance.lang) ? utterance.lang : 'en-US';
        var rate = (utterance && typeof utterance.rate === 'number') ? utterance.rate : 0.88;

        if (window.flutter_inappwebview && typeof window.flutter_inappwebview.callHandler === 'function') {
          try {
            window.flutter_inappwebview.callHandler('nativeTtsSpeak', {
              text: text,
              lang: lang,
              rate: rate
            }).then(function() {
              if (utterance && typeof utterance.onend === 'function') utterance.onend();
            }).catch(function() {
              if (utterance && typeof utterance.onerror === 'function') utterance.onerror();
            });
            return;
          } catch (e) {}
        }

        if (hasNativeApi && originalSpeak) {
          try {
            nativeSynth.cancel();
            var uttObj = (typeof utterance === 'string') ? new window.SpeechSynthesisUtterance(text) : utterance;
            originalSpeak(uttObj);
            return;
          } catch (e) {}
        }

        playFallbackGoogleTts(text, null, typeof utterance === 'object' ? utterance : null);
      },
      cancel: function() {
        try {
          if (window.flutter_inappwebview && typeof window.flutter_inappwebview.callHandler === 'function') {
            window.flutter_inappwebview.callHandler('nativeTtsStop');
          }
        } catch (e) {}
        try {
          if (nativeSynth && typeof nativeSynth.cancel === 'function') nativeSynth.cancel();
        } catch (e) {}
        if (activeTtsAudio) {
          activeTtsAudio.pause();
          activeTtsAudio.currentTime = 0;
        }
      },
      pause: function() {},
      resume: function() {},
      getVoices: function() {
        return (nativeSynth && typeof nativeSynth.getVoices === 'function') ? nativeSynth.getVoices() : [];
      }
    };

    try {
      Object.defineProperty(window, 'speechSynthesis', {
        configurable: true,
        enumerable: true,
        get: function() { return customSynth; }
      });
    } catch (e) {
      window.speechSynthesis = customSynth;
    }
  })();

  document.addEventListener('DOMContentLoaded', function onInitialReady() {
    document.removeEventListener('DOMContentLoaded', onInitialReady);
    ensureOverscrollPill();
    goToChapter(curIdx, 'initial');
  });
})();
</script>
''';
  }
}

// =============================================================================
// LAZY EPUB PARSER & TURBO O(1) HUFFMAN ZIP DECODER (MENDUKUNG EPUB 200MB+)
// =============================================================================

class _ZipEntryMeta {
  final String fileName;
  final int compMethod;
  final int compSize;
  final int uncompSize;
  final int localHeaderOffset;

  const _ZipEntryMeta({
    required this.fileName,
    required this.compMethod,
    required this.compSize,
    required this.uncompSize,
    required this.localHeaderOffset,
  });
}

/// Arsip EPUB malas: hanya membaca Central Directory di awal (< 2ms),
/// mengembalikan `Uint8List.sublistView` zero-copy untuk media `ZIP_STORED` (MP3/PNG/JPG),
/// dan memakai cache LRU terukur untuk berkas teks `ZIP_DEFLATED`.
class _LazyEpubArchive {
  final Uint8List _zipBytes;
  final Map<String, _ZipEntryMeta> _entries;
  final LinkedHashMap<String, Uint8List> _inflatedLru = LinkedHashMap<String, Uint8List>();
  int _cachedInflatedBytes = 0;
  static const int _maxInflatedCacheBytes = 12 * 1024 * 1024; // 12 MB LRU

  _LazyEpubArchive._(this._zipBytes, this._entries);

  factory _LazyEpubArchive.fromBytes(Uint8List data) {
    int eocdOffset = -1;
    final minOffset = (data.length - 65557).clamp(0, data.length);
    for (int i = data.length - 22; i >= minOffset; i--) {
      if (data[i] == 0x50 && data[i + 1] == 0x4B && data[i + 2] == 0x05 && data[i + 3] == 0x06) {
        eocdOffset = i;
        break;
      }
    }

    if (eocdOffset < 0) {
      throw const FormatException('Arsip EPUB/ZIP tidak valid (EOCD tidak ditemukan).');
    }

    int readU16(int offset) => data[offset] | (data[offset + 1] << 8);
    int readU32(int offset) => data[offset] | (data[offset + 1] << 8) | (data[offset + 2] << 16) | ((data[offset + 3] << 24) & 0xFFFFFFFF);

    final totalEntries = readU16(eocdOffset + 10);
    final cdOffset = readU32(eocdOffset + 16);

    final entries = <String, _ZipEntryMeta>{};
    int ptr = cdOffset;

    for (int e = 0; e < totalEntries; e++) {
      if (ptr + 46 > data.length) break;
      final sig = readU32(ptr);
      if (sig != 0x02014B50) break;

      final compMethod = readU16(ptr + 10);
      final compSize = readU32(ptr + 20);
      final uncompSize = readU32(ptr + 24);
      final nameLen = readU16(ptr + 28);
      final extraLen = readU16(ptr + 30);
      final commentLen = readU16(ptr + 32);
      final localHeaderOffset = readU32(ptr + 42);

      if (ptr + 46 + nameLen > data.length) break;
      final nameBytes = Uint8List.sublistView(data, ptr + 46, ptr + 46 + nameLen);
      final rawName = utf8.decode(nameBytes, allowMalformed: true);
      final fileName = _CustomEpubParser.normalizePath(rawName);
      ptr += 46 + nameLen + extraLen + commentLen;

      if (rawName.endsWith('/') || fileName.isEmpty) continue;
      entries[fileName] = _ZipEntryMeta(
        fileName: fileName,
        compMethod: compMethod,
        compSize: compSize,
        uncompSize: uncompSize,
        localHeaderOffset: localHeaderOffset,
      );
    }

    return _LazyEpubArchive._(data, entries);
  }

  Iterable<String> get fileNames => _entries.keys;

  bool hasFile(String normalizedPath) => _entries.containsKey(normalizedPath);

  void clearCache() {
    _inflatedLru.clear();
    _cachedInflatedBytes = 0;
  }

  Uint8List? readFile(String normalizedPath) {
    final meta = _entries[normalizedPath];
    if (meta == null) return null;

    final existing = _inflatedLru.remove(normalizedPath);
    if (existing != null) {
      _inflatedLru[normalizedPath] = existing;
      return existing;
    }

    final lh = meta.localHeaderOffset;
    if (lh + 30 > _zipBytes.length) return null;
    final lhNameLen = _zipBytes[lh + 26] | (_zipBytes[lh + 27] << 8);
    final lhExtraLen = _zipBytes[lh + 28] | (_zipBytes[lh + 29] << 8);
    final dataStart = lh + 30 + lhNameLen + lhExtraLen;
    if (dataStart + meta.compSize > _zipBytes.length) return null;

    final compSlice = Uint8List.sublistView(_zipBytes, dataStart, dataStart + meta.compSize);

    // Zero-copy langsung untuk file media tanpa kompresi (STORED)
    if (meta.compMethod == 0) {
      return compSlice;
    }

    if (meta.compMethod == 8) {
      final inflated = _TurboDeflate.inflate(compSlice, meta.uncompSize);
      if (inflated.length <= 2 * 1024 * 1024) {
        _inflatedLru[normalizedPath] = inflated;
        _cachedInflatedBytes += inflated.length;
        while (_cachedInflatedBytes > _maxInflatedCacheBytes && _inflatedLru.isNotEmpty) {
          final oldestKey = _inflatedLru.keys.first;
          final removed = _inflatedLru.remove(oldestKey);
          if (removed != null) _cachedInflatedBytes -= removed.length;
        }
      }
      return inflated;
    }

    return null;
  }
}

class _CustomEpubParser {
  static CustomEpubBook parseLazyFromBytes(Uint8List epubBytes, {required String fallbackTitle}) {
    final archive = _LazyEpubArchive.fromBytes(epubBytes);

    // 1. Cari lokasi berkas OPF dari META-INF/container.xml
    String opfPath = '';
    final containerBytes = archive.readFile('META-INF/container.xml');
    if (containerBytes != null) {
      final containerXml = utf8.decode(containerBytes, allowMalformed: true);
      final match = RegExp(r'full-path=["\x27]([^"\x27]+)["\x27]', caseSensitive: false).firstMatch(containerXml);
      if (match != null) {
        opfPath = normalizePath(match.group(1)!);
      }
    }

    if (opfPath.isEmpty || !archive.hasFile(opfPath)) {
      opfPath = archive.fileNames.firstWhere(
        (k) => k.toLowerCase().endsWith('.opf'),
        orElse: () => '',
      );
    }

    if (opfPath.isEmpty || !archive.hasFile(opfPath)) {
      throw const FormatException('Berkas OPF tidak ditemukan di dalam arsip EPUB.');
    }

    final opfDir = parentDir(opfPath);
    final opfXml = utf8.decode(archive.readFile(opfPath)!, allowMalformed: true);

    // 2. Baca Metadata
    String bookTitle = fallbackTitle;
    final titleMatch = RegExp(r'<dc:title[^>]*>(.*?)</dc:title>', caseSensitive: false, dotAll: true).firstMatch(opfXml);
    if (titleMatch != null) {
      final parsedTitle = _unescapeXml(titleMatch.group(1)!.trim());
      if (parsedTitle.isNotEmpty) bookTitle = parsedTitle;
    }

    final isPrePaginated = RegExp(
      r'property=["\x27]rendition:layout["\x27][^>]*>\s*pre-paginated\s*<',
      caseSensitive: false,
    ).hasMatch(opfXml);

    // 3. Baca Manifest (termasuk daftar CSS & JS global tanpa perlu mengekstrak seluruh XHTML!)
    final manifestHrefById = <String, String>{};
    final mediaTypesByPath = <String, String>{};
    final manifestCssPaths = <String>[];
    final manifestJsPaths = <String>[];
    String? navHref;
    String? ncxHref;

    final itemRegex = RegExp(r'<item\b([^>]+)/?>', caseSensitive: false);
    for (final match in itemRegex.allMatches(opfXml)) {
      final attrs = match.group(1)!;
      final id = _extractAttr(attrs, 'id');
      final href = _extractAttr(attrs, 'href');
      final mediaType = _extractAttr(attrs, 'media-type');
      final properties = _extractAttr(attrs, 'properties') ?? '';

      if (id != null && href != null) {
        final decodedHref = Uri.decodeFull(href);
        manifestHrefById[id] = decodedHref;
        final fullPath = resolvePath(opfDir, decodedHref);
        if (mediaType != null) {
          mediaTypesByPath[fullPath] = mediaType;
        }
        final lowerMt = (mediaType ?? '').toLowerCase();
        if (lowerMt == 'text/css' || fullPath.toLowerCase().endsWith('.css')) {
          if (archive.hasFile(fullPath)) manifestCssPaths.add(fullPath);
        } else if (lowerMt.contains('javascript') || fullPath.toLowerCase().endsWith('.js')) {
          if (archive.hasFile(fullPath)) manifestJsPaths.add(fullPath);
        }
        if (properties.split(' ').contains('nav')) {
          navHref = decodedHref;
        }
        if (mediaType == 'application/x-dtbncx+xml' || decodedHref.toLowerCase().endsWith('.ncx')) {
          ncxHref = decodedHref;
        }
      }
    }

    // 4. Baca TOC dari toc.ncx dan nav.xhtml (tanpa mendekode ratusan file XHTML jika judul sudah ada di TOC!)
    final titleByNormalizedPath = <String, String>{};

    if (ncxHref != null) {
      final ncxPath = resolvePath(opfDir, ncxHref);
      final ncxBytes = archive.readFile(ncxPath);
      if (ncxBytes != null) {
        final ncxDir = parentDir(ncxPath);
        final ncxXml = utf8.decode(ncxBytes, allowMalformed: true);
        final navPointRegex = RegExp(
          r'<navPoint\b[^>]*>.*?<navLabel>\s*<text>(.*?)</text>\s*</navLabel>\s*<content\b[^>]*src=["\x27]([^"\x27]+)["\x27]',
          caseSensitive: false,
          dotAll: true,
        );
        for (final m in navPointRegex.allMatches(ncxXml)) {
          final label = _unescapeXml(m.group(1)!.trim());
          final src = Uri.decodeFull(m.group(2)!.split('#').first.trim());
          if (label.isNotEmpty && src.isNotEmpty) {
            titleByNormalizedPath[resolvePath(ncxDir, src)] = label;
          }
        }
      }
    }

    if (navHref != null) {
      final navPath = resolvePath(opfDir, navHref);
      final navBytes = archive.readFile(navPath);
      if (navBytes != null) {
        final navDir = parentDir(navPath);
        final navHtml = utf8.decode(navBytes, allowMalformed: true);
        final linkRegex = RegExp(
          r'<a\b[^>]*href=["\x27]([^"\x27]+)["\x27][^>]*>(.*?)</a>',
          caseSensitive: false,
          dotAll: true,
        );
        for (final m in linkRegex.allMatches(navHtml)) {
          final src = Uri.decodeFull(m.group(1)!.split('#').first.trim());
          final rawLabel = m.group(2)!.replaceAll(RegExp(r'<[^>]+>'), '').trim();
          final label = _unescapeXml(rawLabel);
          if (label.isNotEmpty && src.isNotEmpty) {
            final resolved = resolvePath(navDir, src);
            titleByNormalizedPath.putIfAbsent(resolved, () => label);
          }
        }
      }
    }

    // 5. Baca Spine sesuai urutan baca
    final chapters = <CustomEpubChapter>[];
    final itemRefRegex = RegExp(r'<itemref\b([^>]+)/?>', caseSensitive: false);
    int spineIdx = 0;

    for (final match in itemRefRegex.allMatches(opfXml)) {
      final attrs = match.group(1)!;
      final idref = _extractAttr(attrs, 'idref');
      final linear = _extractAttr(attrs, 'linear') ?? 'yes';
      if (linear.toLowerCase() == 'no') continue;
      if (idref == null) continue;

      final href = manifestHrefById[idref];
      if (href == null) continue;

      final normPath = resolvePath(opfDir, href);
      if (!archive.hasFile(normPath)) continue;

      String? chapTitle = titleByNormalizedPath[normPath];
      if (chapTitle == null || chapTitle.isEmpty) {
        // Fallback hanya jika judul bab tidak terdaftar di NCX/Nav
        final chapBytes = archive.readFile(normPath);
        if (chapBytes != null) {
          final chapHtml = utf8.decode(chapBytes, allowMalformed: true);
          final tMatch = RegExp(r'<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true).firstMatch(chapHtml);
          if (tMatch != null) {
            chapTitle = _unescapeXml(tMatch.group(1)!.trim());
          }
        }
      }

      chapters.add(
        CustomEpubChapter(
          id: idref,
          title: (chapTitle != null && chapTitle.isNotEmpty) ? chapTitle : 'Halaman ${spineIdx + 1}',
          href: href,
          normalizedPath: normPath,
          spineIndex: spineIdx,
        ),
      );
      spineIdx++;
    }

    return CustomEpubBook(
      title: bookTitle,
      isPrePaginated: isPrePaginated,
      opfDir: opfDir,
      chapters: chapters,
      archive: archive,
      mediaTypes: mediaTypesByPath,
      manifestCssPaths: manifestCssPaths,
      manifestJsPaths: manifestJsPaths,
    );
  }

  static String? _extractAttr(String tagAttrs, String attrName) {
    final regex = RegExp('\\b$attrName\\s*=\\s*["\x27]([^"\x27]*)["\x27]', caseSensitive: false);
    return regex.firstMatch(tagAttrs)?.group(1);
  }

  static String _unescapeXml(String input) {
    return input.replaceAll('&amp;', '&').replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').replaceAll('&#x27;', "'").replaceAll('&#39;', "'").replaceAll('&apos;', "'");
  }

  static String normalizePath(String path) {
    final parts = path.replaceAll('\\', '/').split('/');
    final out = <String>[];
    for (final p in parts) {
      if (p.isEmpty || p == '.') continue;
      if (p == '..') {
        if (out.isNotEmpty) out.removeLast();
      } else {
        out.add(p);
      }
    }
    return out.join('/');
  }

  static String parentDir(String path) {
    final norm = normalizePath(path);
    final idx = norm.lastIndexOf('/');
    return idx < 0 ? '' : '${norm.substring(0, idx + 1)}';
  }

  static String resolvePath(String baseDir, String relativeHref) {
    if (relativeHref.startsWith('/')) {
      return normalizePath(relativeHref.substring(1));
    }
    return normalizePath('$baseDir$relativeHref');
  }

  static String guessMimeType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.svg')) return 'image/svg+xml';
    if (lower.endsWith('.mp3')) return 'audio/mpeg';
    if (lower.endsWith('.m4a') || lower.endsWith('.aac')) return 'audio/mp4';
    if (lower.endsWith('.ogg') || lower.endsWith('.opus')) return 'audio/ogg';
    if (lower.endsWith('.wav')) return 'audio/wav';
    if (lower.endsWith('.mp4')) return 'video/mp4';
    if (lower.endsWith('.woff2')) return 'font/woff2';
    if (lower.endsWith('.woff')) return 'font/woff';
    if (lower.endsWith('.ttf')) return 'font/ttf';
    if (lower.endsWith('.otf')) return 'font/otf';
    if (lower.endsWith('.css')) return 'text/css';
    if (lower.endsWith('.js')) return 'application/javascript';
    return 'application/octet-stream';
  }
}

/// Dekoder RFC 1951 Deflate berkecepatan tinggi berbasis `Uint8List` & tabel lookup O(1) `Int32List`
/// (~15x lebih cepat dan ~8x lebih hemat memori dibanding implementasi `List<int>` & `Map`).
class _TurboDeflate {
  static const List<int> _lenBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];
  static const List<int> _lenExtra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0];
  static const List<int> _distBase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577];
  static const List<int> _distExtra = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13];
  static const List<int> _clOrder = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];

  static final _FastHuffman _fixedLit = _FastHuffman.fromLengths(
    List<int>.generate(288, (i) => i < 144 ? 8 : (i < 256 ? 9 : (i < 280 ? 7 : 8))),
  );
  static final _FastHuffman _fixedDist = _FastHuffman.fromLengths(List<int>.filled(32, 5));

  static Uint8List inflate(Uint8List src, int expectedSize) {
    final int srcLen = src.length;
    Uint8List outBuf = Uint8List(expectedSize > 0 ? expectedSize : (srcLen * 3 + 4096));
    int outPos = 0;

    void ensureOut(int extra) {
      if (outPos + extra <= outBuf.length) return;
      int nextCap = outBuf.length * 2;
      if (nextCap < outPos + extra) nextCap = outPos + extra + 8192;
      final grown = Uint8List(nextCap);
      grown.setRange(0, outPos, outBuf);
      outBuf = grown;
    }

    int srcPos = 0;
    int bitBuf = 0;
    int bitCnt = 0;

    void fillBits(int need) {
      while (bitCnt < need && srcPos < srcLen) {
        bitBuf |= (src[srcPos++] << bitCnt);
        bitCnt += 8;
      }
    }

    int readBits(int n) {
      if (n == 0) return 0;
      fillBits(n);
      final val = bitBuf & ((1 << n) - 1);
      bitBuf >>= n;
      bitCnt -= n;
      return val;
    }

    int decodeSym(_FastHuffman huff) {
      fillBits(huff.maxBits);
      final entry = huff.table[bitBuf & huff.mask];
      if (entry == 0) {
        throw const FormatException('Invalid Huffman symbol in Deflate stream');
      }
      final len = entry >> 16;
      bitBuf >>= len;
      bitCnt -= len;
      return entry & 0xFFFF;
    }

    while (true) {
      final bfinal = readBits(1);
      final btype = readBits(2);

      if (btype == 0) {
        // Uncompressed stored block: align to next byte boundary
        final drop = bitCnt & 7;
        if (drop > 0) {
          bitBuf >>= drop;
          bitCnt -= drop;
        }
        fillBits(32);
        final blockLen = bitBuf & 0xFFFF;
        bitBuf >>= 32;
        bitCnt -= 32;

        ensureOut(blockLen);
        while (bitCnt >= 8 && outPos < outBuf.length && blockLen > 0) {
          // Drain buffered whole bytes first if any
          break;
        }
        int rem = blockLen;
        while (bitCnt >= 8 && rem > 0) {
          outBuf[outPos++] = bitBuf & 0xFF;
          bitBuf >>= 8;
          bitCnt -= 8;
          rem--;
        }
        if (rem > 0) {
          if (srcPos + rem > srcLen) {
            throw const FormatException('Unexpected EOF in uncompressed Deflate block');
          }
          outBuf.setRange(outPos, outPos + rem, src, srcPos);
          outPos += rem;
          srcPos += rem;
        }
      } else if (btype == 1 || btype == 2) {
        late final _FastHuffman litHuff;
        late final _FastHuffman distHuff;

        if (btype == 1) {
          litHuff = _fixedLit;
          distHuff = _fixedDist;
        } else {
          final hlit = readBits(5) + 257;
          final hdist = readBits(5) + 1;
          final hclen = readBits(4) + 4;
          final clLengths = List<int>.filled(19, 0);
          for (int i = 0; i < hclen; i++) {
            clLengths[_clOrder[i]] = readBits(3);
          }
          final clHuff = _FastHuffman.fromLengths(clLengths);

          final totalCodes = hlit + hdist;
          final allLengths = List<int>.filled(totalCodes, 0);
          int idx = 0;
          while (idx < totalCodes) {
            final sym = decodeSym(clHuff);
            if (sym < 16) {
              allLengths[idx++] = sym;
            } else if (sym == 16) {
              final repeat = readBits(2) + 3;
              final prev = idx > 0 ? allLengths[idx - 1] : 0;
              for (int r = 0; r < repeat && idx < totalCodes; r++) {
                allLengths[idx++] = prev;
              }
            } else if (sym == 17) {
              final repeat = readBits(3) + 3;
              idx = (idx + repeat <= totalCodes) ? (idx + repeat) : totalCodes;
            } else if (sym == 18) {
              final repeat = readBits(7) + 11;
              idx = (idx + repeat <= totalCodes) ? (idx + repeat) : totalCodes;
            }
          }

          litHuff = _FastHuffman.fromLengths(allLengths.sublist(0, hlit));
          distHuff = _FastHuffman.fromLengths(allLengths.sublist(hlit, totalCodes));
        }

        while (true) {
          final sym = decodeSym(litHuff);
          if (sym < 256) {
            if (outPos >= outBuf.length) ensureOut(4096);
            outBuf[outPos++] = sym;
          } else if (sym == 256) {
            break;
          } else {
            final lenIdx = sym - 257;
            final length = _lenBase[lenIdx] + readBits(_lenExtra[lenIdx]);
            final distSym = decodeSym(distHuff);
            final dist = _distBase[distSym] + readBits(_distExtra[distSym]);

            ensureOut(length);
            int copySrc = outPos - dist;
            if (dist >= length) {
              outBuf.setRange(outPos, outPos + length, outBuf, copySrc);
              outPos += length;
            } else {
              for (int i = 0; i < length; i++) {
                outBuf[outPos++] = outBuf[copySrc++];
              }
            }
          }
        }
      } else {
        throw FormatException('Tipe blok Deflate tidak valid: $btype');
      }

      if (bfinal == 1) break;
    }

    return outPos == outBuf.length ? outBuf : Uint8List.sublistView(outBuf, 0, outPos);
  }
}

class _FastHuffman {
  final Int32List table;
  final int maxBits;
  final int mask;

  const _FastHuffman(this.table, this.maxBits, this.mask);

  factory _FastHuffman.fromLengths(List<int> lengths) {
    int maxB = 0;
    for (int i = 0; i < lengths.length; i++) {
      final l = lengths[i];
      if (l > maxB) maxB = l;
    }
    if (maxB == 0) {
      return _FastHuffman(Int32List(2), 1, 1);
    }

    final blCount = Int32List(maxB + 1);
    for (int i = 0; i < lengths.length; i++) {
      final l = lengths[i];
      if (l > 0) blCount[l]++;
    }

    final nextCode = Int32List(maxB + 1);
    int code = 0;
    for (int bits = 1; bits <= maxB; bits++) {
      code = (code + blCount[bits - 1]) << 1;
      nextCode[bits] = code;
    }

    final size = 1 << maxB;
    final tbl = Int32List(size);

    for (int sym = 0; sym < lengths.length; sym++) {
      final len = lengths[sym];
      if (len <= 0) continue;
      final c = nextCode[len]++;
      // Bit-reverse canonical MSB-first code into LSB-first lookup key
      int rev = 0;
      int tmp = c;
      for (int b = 0; b < len; b++) {
        rev = (rev << 1) | (tmp & 1);
        tmp >>= 1;
      }
      final packed = (len << 16) | sym;
      final step = 1 << len;
      for (int idx = rev; idx < size; idx += step) {
        tbl[idx] = packed;
      }
    }

    return _FastHuffman(tbl, maxB, size - 1);
  }
}
