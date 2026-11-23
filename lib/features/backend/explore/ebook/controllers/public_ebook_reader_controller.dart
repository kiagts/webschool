import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' if (dart.library.html) 'dart:html' as _htmlBridge;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import 'epub_blob_url_stub.dart' if (dart.library.html) 'epub_blob_url_web.dart' as _blobHelper;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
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
  final Map<String, Uint8List> files;
  final Map<String, String> mediaTypes;

  const CustomEpubBook({
    required this.title,
    required this.isPrePaginated,
    required this.opfDir,
    required this.chapters,
    required this.files,
    required this.mediaTypes,
  });
}

class PublicEbookReaderController extends GetxController {
  static const double defaultFontScale = 0.95;

  final String ebookId;
  PublicEbookReaderController({required this.ebookId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  // Data State
  final ebook = Rxn<PublicEbookModel>();
  final relation = Rxn<UserEbookRelationModel>();
  final isLoading = true.obs;
  final isDocumentReady = false.obs;
  final errorMessage = ''.obs;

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

  // Custom EPUB SPA Engine State
  CustomEpubBook? _parsedBook;
  final epubChapters = <CustomEpubChapter>[].obs;
  final spaBookHtml = ''.obs;
  final spaBookWebUrl = ''.obs;

  Timer? _debounceTimer;
  Timer? _readingDurationTimer;
  StreamSubscription<dynamic>? _webPostMessageSub;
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
    _syncProgress(immediate: true);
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
  /// agar transisi halaman SPA, overscroll, klik Daftar Isi, dan metrik scroll tersinkronisasi instan.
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
  /// (Bekerja di Flutter Web melalui `iframe.contentWindow.postMessage` & di Mobile melalui `evaluateJavascript`).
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

  /// Mengubah tema warna kertas (Terang, Sepia, Gelap) secara instan tanpa reload halaman.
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
    }
  }

  // ===========================================================================
  // CUSTOM DART EPUB SPA ENGINE (DUAL-LAYER GPU TRANSITION • ZERO RELOAD)
  // ===========================================================================

  Future<Uint8List> _downloadEpubBytes(String epubUrl) async {
    // Android & iOS: gunakan cache lokal agar siswa cukup mengunduh sekali per buku
    if (!kIsWeb) {
      try {
        final cachedFile = await DefaultCacheManager().getSingleFile(epubUrl);
        return await cachedFile.readAsBytes();
      } catch (e) {
        debugPrint('Cache EPUB lokal fallback ke HTTP: $e');
      }
    }

    final targetUri = Uri.parse(epubUrl);
    final response = await http.get(targetUri);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    }
    throw Exception('Gagal mengunduh berkas EPUB (HTTP ${response.statusCode}).');
  }

  Future<void> _initializeCustomEpubEngine(String epubUrl, String fallbackTitle) async {
    try {
      isDocumentReady.value = false;

      // 1. Unduh berkas EPUB sebagai bytes secara Web-safe
      final Uint8List rawBytes = await _downloadEpubBytes(epubUrl);

      // 2. Ekstrak arsip ZIP & parse struktur EPUB (OPF, Spine, TOC/Nav)
      final book = _CustomEpubParser.parseFromBytes(rawBytes, fallbackTitle: fallbackTitle);
      _parsedBook = book;
      epubChapters.assignAll(book.chapters);

      if (book.chapters.isEmpty) {
        errorMessage.value = 'Struktur bab EPUB kosong atau tidak dikenali.';
        return;
      }

      totalPages.value = book.chapters.length;

      // 3. Tentukan halaman/bab awal berdasarkan progres tersimpan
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

      // 4. Bangun dokumen SPA tunggal yang memuat seluruh bab & mesin transisi Dual-Layer GPU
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

  void onWebViewCreated(InAppWebViewController webViewController) {
    epubWebViewController = webViewController;
    isDocumentReady.value = true;

    if (!kIsWeb) {
      try {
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

  /// Navigasi Halaman Berikutnya (Mulus di dalam SPA tanpa reload WebView):
  Future<void> nextPage() async {
    if (isEpub.value) {
      await _sendSpaCommand({'cmd': 'nextPage'});
    } else {
      if (currentPage.value < totalPages.value) {
        pdfViewerController.nextPage();
      }
    }
  }

  /// Navigasi Halaman Sebelumnya (Mulus di dalam SPA tanpa reload WebView):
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
  // COMPILER SPA BUKU MANDIRI (DUAL-LAYER GPU STAGE • ZERO RELOAD • 60FPS)
  // ===========================================================================

  String _buildUnifiedSpaBookHtml({
    required CustomEpubBook book,
    required int initialChapterIndex,
  }) {
    final sharedCssMap = <String, String>{};
    final sharedJsMap = <String, String>{};
    final compiledChapters = <Map<String, dynamic>>[];

    for (int i = 0; i < book.chapters.length; i++) {
      final chap = book.chapters[i];
      final rawBytes = book.files[chap.normalizedPath];
      if (rawBytes == null) {
        compiledChapters.add({
          'index': i,
          'href': chap.href,
          'title': chap.title,
          'bodyHtml': '<div class="page-container"><p>Bab tidak ditemukan: ${chap.href}</p></div>',
        });
        continue;
      }

      String html = utf8.decode(rawBytes, allowMalformed: true);
      final chapterDir = _CustomEpubParser.parentDir(chap.normalizedPath);

      // 1. Bersihkan deklarasi XML & ubah tag self-closing XHTML ke HTML5
      html = html.replaceFirst(RegExp(r'^\s*<\?xml[^>]*\?>\s*', caseSensitive: false), '');
      html = html.replaceAllMapped(
        RegExp(
          r'<(div|span|p|section|article|button|a|textarea|canvas|nav|header|footer|h[1-6]|ul|ol|li|table|tbody|tr|td|th|strong|em|i|b)\b([^>]*?)\/>',
          caseSensitive: false,
        ),
        (m) => '<${m.group(1)}${m.group(2)}></${m.group(1)}>',
      );

      // 2. Kumpulkan semua <link rel="stylesheet"> ke daftar CSS global SPA
      for (final match in RegExp(r'<link\b[^>]*rel=["\x27]stylesheet["\x27][^>]*>', caseSensitive: false).allMatches(html)) {
        final tag = match.group(0)!;
        final hrefMatch = RegExp(r'href=["\x27]([^"\x27]+)["\x27]', caseSensitive: false).firstMatch(tag);
        if (hrefMatch != null) {
          final cssHref = hrefMatch.group(1)!;
          final cssPath = _CustomEpubParser.resolvePath(chapterDir, cssHref);
          if (!sharedCssMap.containsKey(cssPath)) {
            final cssBytes = book.files[cssPath];
            if (cssBytes != null) {
              String cssContent = utf8.decode(cssBytes, allowMalformed: true);
              final cssDir = _CustomEpubParser.parentDir(cssPath);
              cssContent = _inlineCssUrls(cssContent, cssDir, book);
              sharedCssMap[cssPath] = cssContent;
            }
          }
        }
      }

      // 3. Kumpulkan semua <script src="..."> ke daftar JS global SPA
      for (final match in RegExp(
        r'<script\b[^>]*src=["\x27]([^"\x27]+)["\x27][^>]*(?:/>|>\s*</script>)',
        caseSensitive: false,
      ).allMatches(html)) {
        final jsHref = match.group(1)!;
        final jsPath = _CustomEpubParser.resolvePath(chapterDir, jsHref);
        if (!sharedJsMap.containsKey(jsPath)) {
          final jsBytes = book.files[jsPath];
          if (jsBytes != null) {
            sharedJsMap[jsPath] = utf8.decode(jsBytes, allowMalformed: true);
          }
        }
      }

      // 4. Ambil inline <style> dari dalam <head> bab jika ada
      final inlineStyles = StringBuffer();
      final headMatch = RegExp(r'<head\b[^>]*>(.*?)</head>', caseSensitive: false, dotAll: true).firstMatch(html);
      if (headMatch != null) {
        final headInner = headMatch.group(1)!;
        for (final sMatch in RegExp(r'<style\b[^>]*>(.*?)</style>', caseSensitive: false, dotAll: true).allMatches(headInner)) {
          final cssText = _inlineCssUrls(sMatch.group(1)!, chapterDir, book);
          inlineStyles.writeln('<style>$cssText</style>');
        }
      }

      // 5. Ambil isi <body>...</body> dari bab
      final bodyMatch = RegExp(r'<body\b[^>]*>(.*?)</body>', caseSensitive: false, dotAll: true).firstMatch(html);
      String bodyInner = bodyMatch != null ? bodyMatch.group(1)!.trim() : html;

      // 6. Inline atribut gambar/media lokal di dalam body bab sebagai Base64
      bodyInner = bodyInner.replaceAllMapped(
        RegExp(r'\b(src|xlink:href|poster)=["\x27]([^"\x27]+)["\x27]', caseSensitive: false),
        (match) {
          final attrName = match.group(1)!;
          final rawUrl = match.group(2)!;
          if (rawUrl.startsWith('data:') || rawUrl.startsWith('http://') || rawUrl.startsWith('https://') || rawUrl.startsWith('#')) {
            return match.group(0)!;
          }
          final cleanRel = rawUrl.split('#').first.split('?').first;
          final mediaPath = _CustomEpubParser.resolvePath(chapterDir, cleanRel);
          final mediaBytes = book.files[mediaPath];
          if (mediaBytes == null) return match.group(0)!;
          final mime = book.mediaTypes[mediaPath] ?? _CustomEpubParser.guessMimeType(mediaPath);
          final b64 = base64Encode(mediaBytes);
          return '$attrName="data:$mime;base64,$b64"';
        },
      );

      compiledChapters.add({
        'index': i,
        'href': chap.href,
        'normPath': chap.normalizedPath,
        'title': chap.title,
        'bodyHtml': '${inlineStyles.toString()}$bodyInner',
      });
    }

    final allSharedCss = sharedCssMap.values.map((c) => '<style class="epub-shared-css">\n$c\n</style>').join('\n');
    final allSharedJs = sharedJsMap.values.map((j) => '<script class="epub-shared-js">\n$j\n</script>').join('\n');

    final safeChaptersJson = jsonEncode(compiledChapters).replaceAll('</', '<\\/');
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
      chaptersJson: safeChaptersJson,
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

  String _inlineCssUrls(String css, String cssDir, CustomEpubBook book) {
    return css.replaceAllMapped(
      RegExp(r'url\(\s*["\x27]?([^"\x27\)]+)["\x27]?\s*\)', caseSensitive: false),
      (match) {
        final rawUrl = match.group(1)!.trim();
        if (rawUrl.startsWith('data:') || rawUrl.startsWith('http:') || rawUrl.startsWith('https:')) {
          return match.group(0)!;
        }
        final cleanRel = rawUrl.split('#').first.split('?').first;
        final assetPath = _CustomEpubParser.resolvePath(cssDir, cleanRel);
        final assetBytes = book.files[assetPath];
        if (assetBytes == null) return match.group(0)!;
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
    required String chaptersJson,
  }) {
    return '''
<style id="custom-epub-hybrid-style">
  :root {
    --epub-font-scale: $initialScale;
  }

  /* =========================================================================
     1. PEMBUKA KUNCI FIXED-SIZE & DUAL-LAYER 60FPS STAGE
     ========================================================================= */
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

  /* Skala proporsional 95% diterapkan pada .page-container agar presisi */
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

  /* =========================================================================
     2. ANIMASI TRANSISI HALAMAN KELAS PREMIUM (ZERO FLICKER / ATOMIC SHEET)
     ========================================================================= */

  /* --- A. GAYA 1: 3D BOOK CURL (LIPATAN LEMBAR BUKU 3D) --- */
  @keyframes bookCurlOutNext {
    0% {
      opacity: 1;
      transform: perspective(1600px) rotateY(0deg) translateX(0) scale(1);
      filter: brightness(1);
    }
    100% {
      opacity: 0;
      transform: perspective(1600px) rotateY(-16deg) translateX(-42px) scale(0.965);
      filter: brightness(0.92);
    }
  }
  @keyframes bookCurlInNext {
    0% {
      opacity: 0;
      transform: perspective(1600px) rotateY(12deg) translateX(48px) scale(0.975);
    }
    100% {
      opacity: 1;
      transform: perspective(1600px) rotateY(0deg) translateX(0) scale(1);
    }
  }
  @keyframes bookCurlOutPrev {
    0% {
      opacity: 1;
      transform: perspective(1600px) rotateY(0deg) translateX(0) scale(1);
      filter: brightness(1);
    }
    100% {
      opacity: 0;
      transform: perspective(1600px) rotateY(16deg) translateX(42px) scale(0.965);
      filter: brightness(0.92);
    }
  }
  @keyframes bookCurlInPrev {
    0% {
      opacity: 0;
      transform: perspective(1600px) rotateY(-12deg) translateX(-48px) scale(0.975);
    }
    100% {
      opacity: 1;
      transform: perspective(1600px) rotateY(0deg) translateX(0) scale(1);
    }
  }

  /* --- B. GAYA 2: SMOOTH PARALLAX SLIDE (APPLE BOOKS / KINDLE MODERN) --- */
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

  /* --- C. GAYA 3: GENTLE MORPH & SCALE (FOKUS SINEMATIK) --- */
  @keyframes morphOut {
    0% { opacity: 1; transform: scale(1) translateY(0); filter: blur(0px); }
    100% { opacity: 0; transform: scale(0.965) translateY(-10px); filter: blur(3px); }
  }
  @keyframes morphIn {
    0% { opacity: 0; transform: scale(0.975) translateY(14px); filter: blur(3px); }
    100% { opacity: 1; transform: scale(1) translateY(0); filter: blur(0px); }
  }

  /* --- D. TRANSISI VERTIKAL KHUSUS SAAT OVERSCROLL ATAS / BAWAH --- */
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

  /* Binding Kelas Animasi berdasarkan data-epub-anim */
  html[data-epub-anim="bookCurl3D"] .anim-out-next {
    transform-origin: left center;
    animation: bookCurlOutNext 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
  }
  html[data-epub-anim="bookCurl3D"] .anim-in-next {
    transform-origin: left center;
    animation: bookCurlInNext 380ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
  }
  html[data-epub-anim="bookCurl3D"] .anim-out-prev {
    transform-origin: right center;
    animation: bookCurlOutPrev 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
  }
  html[data-epub-anim="bookCurl3D"] .anim-in-prev {
    transform-origin: right center;
    animation: bookCurlInPrev 380ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
  }

  html[data-epub-anim="smoothSlide"] .anim-out-next {
    animation: slideOutNext 340ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
  }
  html[data-epub-anim="smoothSlide"] .anim-in-next {
    animation: slideInNext 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
  }
  html[data-epub-anim="smoothSlide"] .anim-out-prev {
    animation: slideOutPrev 340ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
  }
  html[data-epub-anim="smoothSlide"] .anim-in-prev {
    animation: slideInPrev 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
  }

  html[data-epub-anim="gentleMorph"] .anim-out-next,
  html[data-epub-anim="gentleMorph"] .anim-out-prev {
    animation: morphOut 310ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
  }
  html[data-epub-anim="gentleMorph"] .anim-in-next,
  html[data-epub-anim="gentleMorph"] .anim-in-prev {
    animation: morphIn 340ms cubic-bezier(0.22, 1, 0.36, 1) forwards;
  }

  /* Transisi vertikal halus saat ganti halaman via overscroll atas/bawah */
  .anim-out-overscroll-next {
    transform-origin: center top;
    animation: sheetOutUp 340ms cubic-bezier(0.22, 1, 0.36, 1) forwards !important;
  }
  .anim-in-overscroll-next {
    transform-origin: center bottom;
    animation: sheetInFromBottom 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards !important;
  }
  .anim-out-overscroll-prev {
    transform-origin: center bottom;
    animation: sheetOutDown 340ms cubic-bezier(0.22, 1, 0.36, 1) forwards !important;
  }
  .anim-in-overscroll-prev {
    transform-origin: center top;
    animation: sheetInFromTop 360ms cubic-bezier(0.22, 1, 0.36, 1) forwards !important;
  }

  /* Pastikan nav TOC, kuis, opsi jawaban, dan feedback penjelasan tidak pernah terpotong */
  nav#toc {
    max-height: none !important;
    overflow-y: visible !important;
  }

  .quiz-option, .match-item, .vocab-sample {
    white-space: normal !important;
    overflow: visible !important;
    text-overflow: clip !important;
    height: auto !important;
    line-height: 1.35 !important;
  }

  .quiz-feedback {
    height: auto !important;
    min-height: 32px !important;
    max-height: none !important;
    overflow: visible !important;
    text-overflow: clip !important;
    white-space: normal !important;
  }

  .chat-bubble {
    min-height: 58px !important;
    overflow: hidden !important;
  }

  .chat-overlay {
    overflow-y: auto !important;
  }

  .flashcard {
    min-height: 108px !important;
    height: auto !important;
  }

  .flashcard-inner {
    min-height: 108px !important;
  }

  img, svg, video, canvas {
    max-width: 100% !important;
    height: auto !important;
  }

  /* =========================================================================
     3. INDIKATOR OVERSCROLL / PULL DI UJUNG ATAS & BAWAH (GANTI HALAMAN)
     ========================================================================= */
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
    letter-spacing: 0.2px !important;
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

  #epub-overscroll-pill.visible {
    opacity: 1 !important;
    transform: translateX(-50%) translateY(0) !important;
  }

  #epub-overscroll-pill.pos-bottom {
    bottom: 14px !important;
    top: auto !important;
  }

  #epub-overscroll-pill.pos-top {
    top: 14px !important;
    bottom: auto !important;
  }

  #epub-overscroll-bar-bg {
    width: 100% !important;
    height: 4px !important;
    background: rgba(255, 255, 255, 0.22) !important;
    border-radius: 4px !important;
    overflow: hidden !important;
  }

  #epub-overscroll-bar-fill {
    height: 100% !important;
    width: 0%;
    background: #10B981 !important;
    border-radius: 4px !important;
    transition: width 0.06s linear !important;
  }

  /* =========================================================================
     4. TEMA TERANG / SEPIA / GELAP YANG MENYELURUH KE SELURUH KOMPONEN
     ========================================================================= */
  html[data-epub-theme="light"],
  html[data-epub-theme="light"] body {
    background-color: #FAFBFD !important;
    color: #1E293B !important;
  }

  html[data-epub-theme="sepia"] {
    --bg-page: #F4E7C9 !important;
    --bg-card: #FAF1DC !important;
    --text-main: #382E25 !important;
    --text-muted: #6B5744 !important;
    --text-light: #8C755E !important;
    --border-subtle: #E2CFA9 !important;
    --primary-subtle: #F3E2C3 !important;
  }

  html[data-epub-theme="sepia"],
  html[data-epub-theme="sepia"] body {
    background-color: #F4E7C9 !important;
    color: #382E25 !important;
  }

  html[data-epub-theme="sepia"] .page-container {
    background-color: #FAF1DC !important;
    color: #382E25 !important;
  }

  html[data-epub-theme="sepia"] .expr-card,
  html[data-epub-theme="sepia"] .vocab-card,
  html[data-epub-theme="sepia"] .quiz-card,
  html[data-epub-theme="sepia"] .fib-box,
  html[data-epub-theme="sepia"] .match-item:not(.matched):not(.selected),
  html[data-epub-theme="sepia"] .flashcard-front,
  html[data-epub-theme="sepia"] .chat-left,
  html[data-epub-theme="sepia"] nav#toc {
    background-color: #FDF8EC !important;
    border-color: #E2CFA9 !important;
    color: #382E25 !important;
  }

  html[data-epub-theme="sepia"] .dialogue-box,
  html[data-epub-theme="sepia"] .matching-game,
  html[data-epub-theme="sepia"] .intro-pill,
  html[data-epub-theme="sepia"] .quiz-option:not(.correct):not(.incorrect) {
    background-color: #F4E7C9 !important;
    border-color: #DEC89E !important;
    color: #382E25 !important;
  }

  html[data-epub-theme="sepia"] .chat-overlay {
    background-color: #FDF8EC !important;
    color: #382E25 !important;
  }

  html[data-epub-theme="dark"] {
    --bg-page: #121418 !important;
    --bg-card: #1B1E24 !important;
    --text-main: #E2E8F0 !important;
    --text-muted: #94A3B8 !important;
    --text-light: #64748B !important;
    --border-subtle: #2D333F !important;
    --primary: #818CF8 !important;
    --primary-subtle: #1E243B !important;
    --primary-border: #3730A3 !important;
  }

  html[data-epub-theme="dark"],
  html[data-epub-theme="dark"] body {
    background-color: #121418 !important;
    color: #E2E8F0 !important;
  }

  html[data-epub-theme="dark"] .page-container {
    background-color: #1B1E24 !important;
    color: #E2E8F0 !important;
  }

  html[data-epub-theme="dark"] h1.page-title,
  html[data-epub-theme="dark"] h3.section-heading,
  html[data-epub-theme="dark"] .fc-q,
  html[data-epub-theme="dark"] .quiz-q-text,
  html[data-epub-theme="dark"] .vocab-word,
  html[data-epub-theme="dark"] .expr-id {
    color: #F1F5F9 !important;
  }

  html[data-epub-theme="dark"] .expr-en {
    color: #A5B4FC !important;
  }

  html[data-epub-theme="dark"] .expr-card,
  html[data-epub-theme="dark"] .vocab-card,
  html[data-epub-theme="dark"] .quiz-card,
  html[data-epub-theme="dark"] .fib-box,
  html[data-epub-theme="dark"] .match-item:not(.matched):not(.selected),
  html[data-epub-theme="dark"] .flashcard-front,
  html[data-epub-theme="dark"] .chat-left,
  html[data-epub-theme="dark"] nav#toc {
    background-color: #242933 !important;
    border-color: #333B4A !important;
    color: #E2E8F0 !important;
  }

  html[data-epub-theme="dark"] .flashcard-back {
    background-color: #2E1F47 !important;
    border-color: #6B21A8 !important;
    color: #F3E8FF !important;
  }

  html[data-epub-theme="dark"] .fc-ans {
    color: #D8B4FE !important;
  }

  html[data-epub-theme="dark"] .dialogue-box,
  html[data-epub-theme="dark"] .matching-game,
  html[data-epub-theme="dark"] .intro-pill,
  html[data-epub-theme="dark"] .expr-note,
  html[data-epub-theme="dark"] .fib-chip:not(.selected),
  html[data-epub-theme="dark"] .btn-toggle,
  html[data-epub-theme="dark"] .quiz-option:not(.correct):not(.incorrect) {
    background-color: #161920 !important;
    border-color: #2D333F !important;
    color: #CBD5E1 !important;
  }

  html[data-epub-theme="dark"] .chat-right {
    background-color: #1E243B !important;
    border-color: #3730A3 !important;
    color: #E2E8F0 !important;
  }

  html[data-epub-theme="dark"] .chat-overlay {
    background-color: #242933 !important;
    border-color: #818CF8 !important;
    color: #F8FAFC !important;
  }

  html[data-epub-theme="dark"] .chat-overlay-text {
    color: #F1F5F9 !important;
  }

  html[data-epub-theme="dark"] .cert-container {
    background: radial-gradient(circle, #292112 0%, #1F180D 100%) !important;
    color: #FDE68A !important;
  }

  html[data-epub-theme="dark"] #certStudentName {
    color: #FEF3C7 !important;
  }

  .btn-sound.playing-tts {
    transform: scale(1.18);
    background-color: rgba(79, 70, 229, 0.14) !important;
    border-radius: 6px;
    transition: all 0.2s ease;
  }
</style>

<script id="custom-epub-hybrid-bridge">
(function() {
  var CHAPTERS = $chaptersJson;
  var curIdx = $initialChapterIndex;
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

  // ---------------------------------------------------------------------------
  // 1. MESIN PERGANTIAN BAB DUAL-LAYER GPU (TANPA RELOAD & TANPA MUNCUL SATU-SATU)
  // ---------------------------------------------------------------------------
  function goToChapter(targetIdx, dir) {
    if (!CHAPTERS || CHAPTERS.length === 0) return;
    var safeIdx = Math.max(0, Math.min(CHAPTERS.length - 1, targetIdx));
    if (safeIdx === curIdx && dir !== 'initial') return;

    var activeLayer = document.getElementById('epub-layer-active');
    var outgoingLayer = document.getElementById('epub-layer-outgoing');
    if (!activeLayer || !outgoingLayer) return;

    if (transitionTimer) {
      clearTimeout(transitionTimer);
      transitionTimer = null;
    }

    var oldScrollTop = window.scrollY || htmlEl.scrollTop || document.body.scrollTop || 0;
    var shouldAnimate = (dir !== 'initial' && activeLayer.innerHTML.trim().length > 0);

    // 1. Bekukan visual halaman lama pada posisi scroll terakhirnya di layer outgoing
    if (shouldAnimate) {
      isTransitioning = true;
      outgoingLayer.innerHTML = activeLayer.innerHTML;
      // Hapus atribut id duplikat pada klon visual agar tidak bentrok dengan halaman baru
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

    // 2. Bangun halaman baru secara utuh & sinkron sebelum frame pertama digambar
    curIdx = safeIdx;
    PAGE_LOADED_AT = Date.now();
    resetOverscrollState();

    activeLayer.className = 'epub-page-layer';
    activeLayer.innerHTML = CHAPTERS[safeIdx].bodyHtml;

    // Reset scroll ke puncak halaman baru secara instan
    window.scrollTo(0, 0);
    htmlEl.scrollTop = 0;
    if (document.body) document.body.scrollTop = 0;

    // Aktifkan seluruh komponen interaktif (kuis, TTS, flashcard, link TOC, canvas) secara sinkron
    bindActiveChapterInteractivity(activeLayer);

    // Paksa browser menghitung layout penuh halaman baru di memori sebelum animasi dimulai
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
  }

  function bindActiveChapterInteractivity(containerEl) {
    try {
      // Picu event DOMContentLoaded agar interactive.js mengikat kuis, flashcard, TTS, dll.
      document.dispatchEvent(new Event('DOMContentLoaded'));
    } catch (e) {}

    // Intercept link internal <a href="unit1_part1.xhtml"> (misal di Daftar Isi nav.xhtml)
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
        for (var i = 0; i < CHAPTERS.length; i++) {
          if (CHAPTERS[i].href === cleanTarget ||
              (CHAPTERS[i].normPath && CHAPTERS[i].normPath.endsWith(cleanTarget)) ||
              cleanTarget.endsWith(CHAPTERS[i].href)) {
            goToChapter(i, i >= curIdx ? 'next' : 'prev');
            return;
          }
        }
      });
    });

    // Pusatkan & aktifkan kanvas gambar jika ada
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

  // ---------------------------------------------------------------------------
  // 2. HANDLER PERINTAH DARI FLUTTER UI (POSTMESSAGE & EVALUATEJAVASCRIPT)
  // ---------------------------------------------------------------------------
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
    } else if (cmd === 'goToChapter') {
      var target = typeof cmdObj.index === 'number' ? cmdObj.index : curIdx;
      var dir = cmdObj.dir || (target >= curIdx ? 'next' : 'prev');
      goToChapter(target, dir);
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
      if (curIdx < CHAPTERS.length - 1) {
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

  // ---------------------------------------------------------------------------
  // 3. PELAPORAN METRIK SCROLL & SUB-HALAMAN
  // ---------------------------------------------------------------------------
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

  // ---------------------------------------------------------------------------
  // 4. OVERSCROLL / PULL DI UJUNG UNTUK GANTI HALAMAN (DENGAN JEDA TAHAN UJUNG)
  // ---------------------------------------------------------------------------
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
    if (pillEl) return;
    if (!document.body) return;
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
        ? '✨ Membuka Halaman Berikutnya...'
        : '↓ Gulir lagi ke bawah untuk Halaman Berikutnya (' + pct + '%)';
    } else {
      pillTextEl.textContent = pct >= 100
        ? '✨ Membuka Halaman Sebelumnya...'
        : '↑ Gulir lagi ke atas untuk Halaman Sebelumnya (' + pct + '%)';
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
    decayTimer = setTimeout(function() {
      resetOverscrollState();
    }, 520);
  }

  var scrollTimer = null;
  window.addEventListener('scroll', function() {
    var b = getScrollBounds();
    var now = Date.now();

    if (b.atBottom && !wasAtBottom) {
      bottomEdgeTouchedAt = now;
      overscrollDown = 0;
    }
    if (b.atTop && !wasAtTop) {
      topEdgeTouchedAt = now;
      overscrollUp = 0;
    }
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

    var hasNext = curIdx < CHAPTERS.length - 1;
    var hasPrev = curIdx > 0;

    if (dy > 0 && b.atBottom && hasNext) {
      if (!wasAtBottom) {
        wasAtBottom = true;
        bottomEdgeTouchedAt = now;
        overscrollDown = 0;
        return;
      }
      if (b.maxScroll > 8 && (now - bottomEdgeTouchedAt < EDGE_SETTLE_MS)) {
        overscrollDown = 0;
        return;
      }

      overscrollUp = 0;
      overscrollDown += Math.min(Math.abs(dy), 85);
      var ratioDown = Math.min(1.0, overscrollDown / WHEEL_THRESHOLD);
      updateOverscrollPill('next', ratioDown);
      scheduleOverscrollDecay();

      if (overscrollDown >= WHEEL_THRESHOLD) {
        updateOverscrollPill('next', 1.0);
        goToChapter(curIdx + 1, 'overscroll-next');
      }
    } else if (dy < 0 && b.atTop && hasPrev) {
      if (!wasAtTop) {
        wasAtTop = true;
        topEdgeTouchedAt = now;
        overscrollUp = 0;
        return;
      }
      if (b.maxScroll > 8 && (now - topEdgeTouchedAt < EDGE_SETTLE_MS)) {
        overscrollUp = 0;
        return;
      }

      overscrollDown = 0;
      overscrollUp += Math.min(Math.abs(dy), 85);
      var ratioUp = Math.min(1.0, overscrollUp / WHEEL_THRESHOLD);
      updateOverscrollPill('prev', ratioUp);
      scheduleOverscrollDecay();

      if (overscrollUp >= WHEEL_THRESHOLD) {
        updateOverscrollPill('prev', 1.0);
        goToChapter(curIdx - 1, 'overscroll-prev');
      }
    } else {
      if ((dy < 0 && overscrollDown > 0) || (dy > 0 && overscrollUp > 0)) {
        resetOverscrollState();
      }
    }
  }, { passive: true });

  // Touch Pull di Ujung & Swipe Kiri/Kanan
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
    var hasNext = curIdx < CHAPTERS.length - 1;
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
    var hasNext = curIdx < CHAPTERS.length - 1;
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
      if (dx < 0 && hasNext) {
        goToChapter(curIdx + 1, 'next');
      } else if (dx > 0 && hasPrev) {
        goToChapter(curIdx - 1, 'prev');
      }
    }
  }, { passive: true });

  // Navigasi Keyboard Panah Kiri / Kanan di Desktop & Web
  window.addEventListener('keydown', function(e) {
    if (isTransitioning) return;
    var activeTag = document.activeElement ? document.activeElement.tagName : '';
    if (activeTag === 'INPUT' || activeTag === 'TEXTAREA' || activeTag === 'SELECT') return;
    if (e.key === 'ArrowRight' && curIdx < CHAPTERS.length - 1) {
      goToChapter(curIdx + 1, 'next');
    } else if (e.key === 'ArrowLeft' && curIdx > 0) {
      goToChapter(curIdx - 1, 'prev');
    }
  });

  window.addEventListener('resize', function() {
    setTimeout(reportScrollMetrics, 150);
  });

  // ---------------------------------------------------------------------------
  // 5. POLYFILL & PENINGKATAN AUDIO TTS (MENDUKUNG SEMUA ANDROID/IOS/WEB)
  // ---------------------------------------------------------------------------
  var activeTtsAudio = null;
  function playFallbackGoogleTts(text, activeBtn) {
    try {
      if (activeTtsAudio) {
        activeTtsAudio.pause();
        activeTtsAudio.currentTime = 0;
      }
      var cleanText = (text || '').replace(/\\[.*?\\]/g, '').trim();
      var query = cleanText.length > 0 ? cleanText : text;
      if (!query) return;

      var ttsUrl = 'https://translate.google.com/translate_tts?ie=UTF-8&tl=en&client=tw-ob&q=' + encodeURIComponent(query);
      activeTtsAudio = new Audio(ttsUrl);
      if (activeBtn) activeBtn.classList.add('playing-tts');
      activeTtsAudio.onended = function() {
        if (activeBtn) activeBtn.classList.remove('playing-tts');
      };
      activeTtsAudio.onerror = function() {
        if (activeBtn) activeBtn.classList.remove('playing-tts');
      };
      activeTtsAudio.play().catch(function() {
        if (activeBtn) activeBtn.classList.remove('playing-tts');
      });
    } catch (e) {}
  }

  (function setupSmartSpeechSynthesis() {
    var nativeSynth = window.speechSynthesis;
    var hasWorkingNativeVoices = false;
    try {
      if (nativeSynth && typeof nativeSynth.getVoices === 'function') {
        var voices = nativeSynth.getVoices();
        if (voices && voices.length > 0) {
          hasWorkingNativeVoices = true;
        }
        nativeSynth.onvoiceschanged = function() {
          var v = nativeSynth.getVoices();
          if (v && v.length > 0) hasWorkingNativeVoices = true;
        };
      }
    } catch (e) {}

    if (typeof window.SpeechSynthesisUtterance === 'undefined') {
      window.SpeechSynthesisUtterance = function(text) {
        this.text = text || '';
        this.lang = 'en-US';
        this.rate = 0.88;
        this.pitch = 1.0;
      };
    }

    var originalSpeak = (nativeSynth && typeof nativeSynth.speak === 'function')
      ? nativeSynth.speak.bind(nativeSynth)
      : null;

    var customSynth = {
      speaking: false,
      paused: false,
      pending: false,
      speak: function(utterance) {
        var text = typeof utterance === 'string' ? utterance : (utterance ? utterance.text : '');
        if (!text) return;
        if (hasWorkingNativeVoices && originalSpeak) {
          try {
            nativeSynth.cancel();
            originalSpeak(utterance);
            return;
          } catch (e) {}
        }
        playFallbackGoogleTts(text, null);
      },
      cancel: function() {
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

  // Inisialisasi bab pertama begitu dokumen SPA siap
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
// PARSER EPUB & DEKODER ZIP MURNI DART (ZERO EXTERNAL EPUB PACKAGE DEPENDENCY)
// =============================================================================

class _CustomEpubParser {
  static CustomEpubBook parseFromBytes(Uint8List epubBytes, {required String fallbackTitle}) {
    final files = _PureDartZipDecoder.extractZip(epubBytes);

    // 1. Cari lokasi berkas OPF dari META-INF/container.xml
    String opfPath = '';
    final containerBytes = files['META-INF/container.xml'];
    if (containerBytes != null) {
      final containerXml = utf8.decode(containerBytes, allowMalformed: true);
      final match = RegExp(r'full-path=["\x27]([^"\x27]+)["\x27]', caseSensitive: false).firstMatch(containerXml);
      if (match != null) {
        opfPath = normalizePath(match.group(1)!);
      }
    }

    if (opfPath.isEmpty || !files.containsKey(opfPath)) {
      opfPath = files.keys.firstWhere(
        (k) => k.toLowerCase().endsWith('.opf'),
        orElse: () => '',
      );
    }

    if (opfPath.isEmpty || !files.containsKey(opfPath)) {
      throw const FormatException('Berkas OPF tidak ditemukan di dalam arsip EPUB.');
    }

    final opfDir = parentDir(opfPath);
    final opfXml = utf8.decode(files[opfPath]!, allowMalformed: true);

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

    // 3. Baca Manifest
    final manifestHrefById = <String, String>{};
    final mediaTypesByPath = <String, String>{};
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
        if (properties.split(' ').contains('nav')) {
          navHref = decodedHref;
        }
        if (mediaType == 'application/x-dtbncx+xml' || decodedHref.toLowerCase().endsWith('.ncx')) {
          ncxHref = decodedHref;
        }
      }
    }

    // 4. Baca TOC (ncx dan/atau nav.xhtml)
    final titleByNormalizedPath = <String, String>{};

    if (ncxHref != null) {
      final ncxPath = resolvePath(opfDir, ncxHref);
      final ncxBytes = files[ncxPath];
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
      final navBytes = files[navPath];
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
      if (!files.containsKey(normPath)) continue;

      String? chapTitle = titleByNormalizedPath[normPath];
      if (chapTitle == null || chapTitle.isEmpty) {
        final chapHtml = utf8.decode(files[normPath]!, allowMalformed: true);
        final tMatch = RegExp(r'<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true).firstMatch(chapHtml);
        if (tMatch != null) {
          chapTitle = _unescapeXml(tMatch.group(1)!.trim());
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
      files: files,
      mediaTypes: mediaTypesByPath,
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
    if (lower.endsWith('.ogg')) return 'audio/ogg';
    if (lower.endsWith('.wav')) return 'audio/wav';
    if (lower.endsWith('.woff2')) return 'font/woff2';
    if (lower.endsWith('.woff')) return 'font/woff';
    if (lower.endsWith('.ttf')) return 'font/ttf';
    if (lower.endsWith('.otf')) return 'font/otf';
    if (lower.endsWith('.css')) return 'text/css';
    if (lower.endsWith('.js')) return 'application/javascript';
    return 'application/octet-stream';
  }
}

/// Dekoder ZIP & RFC 1951 Deflate murni berbasis `Uint8List` (kompatibel di Web, Android, iOS, Desktop).
class _PureDartZipDecoder {
  static Map<String, Uint8List> extractZip(Uint8List data) {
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
    int readU32(int offset) => data[offset] | (data[offset + 1] << 8) | (data[offset + 2] << 16) | (data[offset + 3] << 24);

    final totalEntries = readU16(eocdOffset + 10);
    final cdOffset = readU32(eocdOffset + 16);

    final files = <String, Uint8List>{};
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

      final nameBytes = Uint8List.sublistView(data, ptr + 46, ptr + 46 + nameLen);
      final rawName = utf8.decode(nameBytes, allowMalformed: true);
      final fileName = _CustomEpubParser.normalizePath(rawName);
      ptr += 46 + nameLen + extraLen + commentLen;

      if (rawName.endsWith('/') || fileName.isEmpty) continue;
      if (localHeaderOffset + 30 > data.length) continue;

      final lhNameLen = readU16(localHeaderOffset + 26);
      final lhExtraLen = readU16(localHeaderOffset + 28);
      final dataStart = localHeaderOffset + 30 + lhNameLen + lhExtraLen;
      if (dataStart + compSize > data.length) continue;

      final compData = Uint8List.sublistView(data, dataStart, dataStart + compSize);
      if (compMethod == 0) {
        files[fileName] = Uint8List.fromList(compData);
      } else if (compMethod == 8) {
        files[fileName] = _inflateRaw(compData, uncompSize);
      }
    }

    return files;
  }

  static final List<int> _fixedLitLengths = List<int>.generate(288, (i) {
    if (i < 144) return 8;
    if (i < 256) return 9;
    if (i < 280) return 7;
    return 8;
  });

  static final List<int> _fixedDistLengths = List<int>.filled(32, 5);

  static const List<int> _lenBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];

  static const List<int> _lenExtra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0];

  static const List<int> _distBase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577];

  static const List<int> _distExtra = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13];

  static const List<int> _clOrder = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];

  static Uint8List _inflateRaw(Uint8List src, int expectedSize) {
    final out = BytesBuilder(copy: false);
    final history = <int>[];
    int bitPos = 0;
    final srcLen = src.length;

    int readBits(int n) {
      int val = 0;
      for (int i = 0; i < n; i++) {
        final byteIdx = bitPos >> 3;
        if (byteIdx >= srcLen) {
          throw const FormatException('Unexpected EOF in Deflate stream');
        }
        final bit = (src[byteIdx] >> (bitPos & 7)) & 1;
        val |= (bit << i);
        bitPos++;
      }
      return val;
    }

    _HuffmanTable buildHuffman(List<int> lengths) {
      int maxBits = 0;
      for (final l in lengths) {
        if (l > maxBits) maxBits = l;
      }
      if (maxBits == 0) return const _HuffmanTable({}, 0);

      final blCount = List<int>.filled(maxBits + 1, 0);
      for (final l in lengths) {
        if (l > 0) blCount[l]++;
      }

      final nextCode = List<int>.filled(maxBits + 1, 0);
      int code = 0;
      for (int bits = 1; bits <= maxBits; bits++) {
        code = (code + blCount[bits - 1]) << 1;
        nextCode[bits] = code;
      }

      final map = <int, int>{};
      for (int sym = 0; sym < lengths.length; sym++) {
        final len = lengths[sym];
        if (len > 0) {
          final c = nextCode[len];
          nextCode[len] = c + 1;
          map[(len << 16) | c] = sym;
        }
      }
      return _HuffmanTable(map, maxBits);
    }

    int decodeSymbol(_HuffmanTable table) {
      int code = 0;
      for (int len = 1; len <= table.maxBits; len++) {
        final byteIdx = bitPos >> 3;
        if (byteIdx >= srcLen) {
          throw const FormatException('Unexpected EOF in Huffman decode');
        }
        final bit = (src[byteIdx] >> (bitPos & 7)) & 1;
        bitPos++;
        code = (code << 1) | bit;
        final sym = table.map[(len << 16) | code];
        if (sym != null) return sym;
      }
      throw const FormatException('Invalid Huffman code in Deflate stream');
    }

    final fixedLitTable = buildHuffman(_fixedLitLengths);
    final fixedDistTable = buildHuffman(_fixedDistLengths);

    while (true) {
      final bfinal = readBits(1);
      final btype = readBits(2);

      if (btype == 0) {
        if ((bitPos & 7) != 0) {
          bitPos = (bitPos + 7) & ~7;
        }
        final byteIdx = bitPos >> 3;
        final blockLen = src[byteIdx] | (src[byteIdx + 1] << 8);
        bitPos += 32;
        final startIdx = bitPos >> 3;
        for (int i = 0; i < blockLen; i++) {
          history.add(src[startIdx + i]);
        }
        bitPos += blockLen * 8;
      } else if (btype == 1 || btype == 2) {
        late final _HuffmanTable litTable;
        late final _HuffmanTable distTable;

        if (btype == 1) {
          litTable = fixedLitTable;
          distTable = fixedDistTable;
        } else {
          final hlit = readBits(5) + 257;
          final hdist = readBits(5) + 1;
          final hclen = readBits(4) + 4;
          final clLengths = List<int>.filled(19, 0);
          for (int i = 0; i < hclen; i++) {
            clLengths[_clOrder[i]] = readBits(3);
          }
          final clTable = buildHuffman(clLengths);

          final allLengths = <int>[];
          final totalCodes = hlit + hdist;
          while (allLengths.length < totalCodes) {
            final sym = decodeSymbol(clTable);
            if (sym < 16) {
              allLengths.add(sym);
            } else if (sym == 16) {
              final repeat = readBits(2) + 3;
              final prev = allLengths.isNotEmpty ? allLengths.last : 0;
              for (int r = 0; r < repeat; r++) {
                allLengths.add(prev);
              }
            } else if (sym == 17) {
              final repeat = readBits(3) + 3;
              for (int r = 0; r < repeat; r++) {
                allLengths.add(0);
              }
            } else if (sym == 18) {
              final repeat = readBits(7) + 11;
              for (int r = 0; r < repeat; r++) {
                allLengths.add(0);
              }
            }
          }

          litTable = buildHuffman(allLengths.sublist(0, hlit));
          distTable = buildHuffman(allLengths.sublist(hlit, totalCodes));
        }

        while (true) {
          final sym = decodeSymbol(litTable);
          if (sym < 256) {
            history.add(sym);
          } else if (sym == 256) {
            break;
          } else {
            final lenIdx = sym - 257;
            final length = _lenBase[lenIdx] + readBits(_lenExtra[lenIdx]);
            final distSym = decodeSymbol(distTable);
            final dist = _distBase[distSym] + readBits(_distExtra[distSym]);
            for (int i = 0; i < length; i++) {
              history.add(history[history.length - dist]);
            }
          }
        }
      } else {
        throw FormatException('Tipe blok Deflate tidak valid: $btype');
      }

      if (bfinal == 1) break;
    }

    out.add(history);
    return out.toBytes();
  }
}

class _HuffmanTable {
  final Map<int, int> map;
  final int maxBits;
  const _HuffmanTable(this.map, this.maxBits);
}
