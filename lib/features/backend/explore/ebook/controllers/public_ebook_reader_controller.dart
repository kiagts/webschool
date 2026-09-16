import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/models/marketplace/ebook/user_ebook_relation_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

enum ReaderThemeMode { light, sepia, dark }

class PublicEbookReaderController extends GetxController {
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

  // Settings & Tampilan
  final showControls = true.obs;
  final isFullScreen = false.obs;
  final selectedTheme = ReaderThemeMode.light.obs;

  // Format Berkas
  final isEpub = false.obs;

  // Tracking Dinamis
  final currentPage = 1.obs;
  final totalPages = 1.obs;
  final readingPercentage = 0.0.obs;
  final lastCfi = ''.obs;

  bool _hasRestoredInitialPosition = false;
  int _savedInitialPage = 1;
  double _savedInitialProgress = 0.0;

  // Controllers
  late final PdfViewerController pdfViewerController;
  late final EpubController epubController;
  final epubChapters = <EpubChapter>[].obs;

  Timer? _debounceTimer;
  Timer? _readingDurationTimer;
  int _sessionReadingSeconds = 0;

  @override
  void onInit() {
    super.onInit();
    pdfViewerController = PdfViewerController();
    epubController = EpubController();
    _startSessionTimer();
    _loadEbookAndRelation();
  }

  @override
  void onClose() {
    _debounceTimer?.cancel();
    _readingDurationTimer?.cancel();
    _syncProgress(immediate: true);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    pdfViewerController.dispose();
    super.onClose();
  }

  // --- SUNTIKKAN: CENTERING CANVAS, HENTIKAN SWIPE GESTUR, AKTIFKAN TINTA KANVAS ---
  Future<void> _injectPolyfillsAndCanvasProtection() async {
    const injectedScript = """
      (function() {
        // 1. MATIKAN GESTUR SWIPE PADA KANVAS & FORM INPUT
        function disableSwipeGestures(doc) {
          if (!doc) return;
          try {
            var blockSwipe = function(e) {
              if (e.target && (
                e.target.tagName === 'CANVAS' ||
                e.target.tagName === 'TEXTAREA' ||
                e.target.tagName === 'INPUT' ||
                e.target.tagName === 'SELECT' ||
                e.target.closest('canvas, textarea, input, select, .code-input-textarea')
              )) {
                return;
              }
              e.stopImmediatePropagation();
            };

            doc.addEventListener('touchmove', blockSwipe, true);
            doc.addEventListener('touchend', blockSwipe, true);
          } catch(e) {}
        }

        // 2. AKTIFKAN TINTA KANVAS & PUSATKAN CANVAS SECARA HORIZONTAL (CENTERING)
        function fixCanvasAndEnableInk(doc) {
          if (!doc) return;
          try {
            var canvases = doc.querySelectorAll('canvas, .writing-canvas, .drawing-board');
            for (var i = 0; i < canvases.length; i++) {
              var c = canvases[i];
              c.style.touchAction = 'none';

              // 🔹 PUSATKAN CANVAS SECARA HORIZONTAL DI DESKTOP
              c.style.display = 'block';
              c.style.marginLeft = 'auto';
              c.style.marginRight = 'auto';

              if (c.parentElement) {
                c.parentElement.style.textAlign = 'center';
              }

              var r = c.getBoundingClientRect();
              if (c.width <= 10 || c.height <= 10) {
                var w = r.width > 50 ? r.width : (parseInt(c.getAttribute('width')) || 490);
                var h = r.height > 50 ? r.height : (parseInt(c.getAttribute('height')) || 175);
                c.width = w;
                c.height = h;

                var win = doc.defaultView || window;
                if (typeof win.drawRuling === 'function') {
                  win.drawRuling(w, h);
                }
              }

              if (!c.__hasInkProtection) {
                c.__hasInkProtection = true;
                var isolateCanvas = function(e) {
                  e.stopPropagation();
                };
                c.addEventListener('touchstart', isolateCanvas, false);
                c.addEventListener('touchmove', isolateCanvas, false);
                c.addEventListener('touchend', isolateCanvas, false);
              }
            }
          } catch(e) {}
        }

        // 3. POLYFILL SUARA TTS
        function polyfillSpeech(win) {
          if (!win) return;
          try {
            if (!win.speechSynthesis || typeof win.speechSynthesis.speak !== 'function') {
              win.SpeechSynthesisUtterance = function(text) {
                this.text = text || '';
                this.lang = 'en-US';
                this.rate = 0.88;
                this.pitch = 1;
              };

              var currentAudio = null;
              win.speechSynthesis = {
                speaking: false,
                paused: false,
                pending: false,
                speak: function(utterance) {
                  var text = (typeof utterance === 'string') ? utterance : (utterance ? utterance.text : '');
                  if (!text) return;
                  try {
                    if (currentAudio) {
                      currentAudio.pause();
                      currentAudio.currentTime = 0;
                    }
                    var cleanText = text.replace(/\\[.*?\\]/g, '').trim();
                    var query = cleanText.length > 0 ? cleanText : text;
                    var ttsUrl = 'https://translate.google.com/translate_tts?ie=UTF-8&tl=en&client=tw-ob&q=' + encodeURIComponent(query);
                    currentAudio = new Audio(ttsUrl);
                    currentAudio.play().catch(function(e) {});
                  } catch(e) {}
                },
                cancel: function() {
                  if (currentAudio) {
                    currentAudio.pause();
                    currentAudio.currentTime = 0;
                  }
                },
                pause: function() {},
                resume: function() {},
                getVoices: function() { return []; }
              };
            }
          } catch(e) {}
        }

        // Terapkan ke dokumen utama & semua iframe bab
        disableSwipeGestures(document);
        fixCanvasAndEnableInk(document);
        polyfillSpeech(window);

        function scanAllIframes() {
          var frames = document.querySelectorAll('iframe');
          for (var i = 0; i < frames.length; i++) {
            try {
              if (frames[i].contentDocument) {
                disableSwipeGestures(frames[i].contentDocument);
                fixCanvasAndEnableInk(frames[i].contentDocument);
              }
              if (frames[i].contentWindow) {
                polyfillSpeech(frames[i].contentWindow);
              }
            } catch(e) {}
          }
        }

        scanAllIframes();

        try {
          var observer = new MutationObserver(function() {
            scanAllIframes();
          });
          observer.observe(document.body || document.documentElement, { childList: true, subtree: true });
        } catch(e) {}
      })();
    """;

    try {
      await const MethodChannel('com.pichillilorenzo/flutter_inappwebview_0').invokeMethod(
        'evaluateJavascript',
        {'source': injectedScript},
      );
    } catch (_) {}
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
    if (isFullScreen.value) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  void changeTheme(ReaderThemeMode mode) {
    if (selectedTheme.value == mode) return;
    isDocumentReady.value = false;
    selectedTheme.value = mode;
  }

  // 🔹 CSS EPUB DENGAN PEMUSATAN CANVAS
  EpubTheme get currentEpubTheme {
    const canvasCss = {
      'touch-action': 'none !important',
      '-webkit-user-select': 'none !important',
      'user-select': 'none !important',
      // 🔹 CSS untuk memastikan canvas berada di tengah horizontal
      'display': 'block !important',
      'margin-left': 'auto !important',
      'margin-right': 'auto !important',
    };

    switch (selectedTheme.value) {
      case ReaderThemeMode.sepia:
        return EpubTheme.custom(
          customCss: {
            'html, body': {
              'background-color': '#FBF0D9 !important',
              'color': '#382E25 !important',
              'overscroll-behavior': 'none !important',
              '-webkit-overscroll-behavior': 'none !important',
              'margin': '0 auto !important',
            },
            'canvas, .writing-canvas, .drawing-board': canvasCss,
            'p, div, span, h1, h2, h3, h4, h5, h6, li, blockquote, article, section': {
              'color': '#382E25 !important',
              'background-color': 'transparent !important',
            },
            'a, a:link, a:visited': {
              'color': '#B45309 !important',
            },
          },
        );
      case ReaderThemeMode.dark:
        return EpubTheme.custom(
          customCss: {
            'html, body': {
              'background-color': '#141414 !important',
              'color': '#E5E7EB !important',
              'overscroll-behavior': 'none !important',
              '-webkit-overscroll-behavior': 'none !important',
              'margin': '0 auto !important',
            },
            'canvas, .writing-canvas, .drawing-board': canvasCss,
            'p, div, span, h1, h2, h3, h4, h5, h6, li, blockquote, article, section': {
              'color': '#E5E7EB !important',
              'background-color': 'transparent !important',
            },
            'a, a:link, a:visited': {
              'color': '#60A5FA !important',
            },
          },
        );
      case ReaderThemeMode.light:
      default:
        return EpubTheme.custom(
          customCss: {
            'html, body': {
              'background-color': '#FAFBFD !important',
              'color': '#1F2937 !important',
              'overscroll-behavior': 'none !important',
              '-webkit-overscroll-behavior': 'none !important',
              'margin': '0 auto !important',
            },
            'canvas, .writing-canvas, .drawing-board': canvasCss,
            'p, div, span, h1, h2, h3, h4, h5, h6, li, blockquote, article, section': {
              'color': '#1F2937 !important',
              'background-color': 'transparent !important',
            },
            'a, a:link, a:visited': {
              'color': '#2563EB !important',
            },
          },
        );
    }
  }

  void nextPage() {
    if (isEpub.value) {
      epubController.next();
    } else {
      if (currentPage.value < totalPages.value) {
        pdfViewerController.nextPage();
      }
    }
  }

  void prevPage() {
    if (isEpub.value) {
      epubController.prev();
    } else {
      if (currentPage.value > 1) {
        pdfViewerController.previousPage();
      }
    }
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
        // 🔹 Ambil dari koleksi top-level 'ebook_readers'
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
    } catch (e) {
      errorMessage.value = 'Gagal memuat e-book: $e';
    } finally {
      isLoading.value = false;
    }
  }

  int? _getChapterIndexFromCfi(String cfi) {
    if (cfi.isEmpty) return null;
    final match = RegExp(r'/6/(\d+)').firstMatch(cfi);
    if (match != null) {
      final int? step = int.tryParse(match.group(1)!);
      if (step != null && step > 0) {
        return (step ~/ 2);
      }
    }
    return null;
  }

  void onEpubLoaded() {
    debugPrint('📖 [EPUB Core] onEpubLoaded triggered');
    _injectPolyfillsAndCanvasProtection();

    if (_savedInitialPage <= 1 && _savedInitialProgress <= 0.0) {
      _hasRestoredInitialPosition = true;
      isDocumentReady.value = true;
    }
  }

  void onEpubChaptersLoaded(List<EpubChapter> chapters) {
    epubChapters.assignAll(chapters);
    if (chapters.isNotEmpty) {
      totalPages.value = chapters.length;
    }

    if (!_hasRestoredInitialPosition && chapters.isNotEmpty) {
      if (_savedInitialPage > 1 && _savedInitialPage <= chapters.length) {
        final targetChapter = chapters[_savedInitialPage - 1];
        currentPage.value = _savedInitialPage;
        readingPercentage.value = ((_savedInitialPage / totalPages.value) * 100).clamp(0.0, 100.0);

        if (targetChapter.href.isNotEmpty) {
          epubController.display(cfi: targetChapter.href);
          _hasRestoredInitialPosition = true;
          Future.delayed(const Duration(milliseconds: 350), () {
            isDocumentReady.value = true;
            _injectPolyfillsAndCanvasProtection();
          });
          return;
        }
      } else if (_savedInitialProgress > 0.0) {
        final double targetProg = (_savedInitialProgress / 100.0).clamp(0.0, 1.0);
        epubController.toProgressPercentage(targetProg);
        _hasRestoredInitialPosition = true;
        Future.delayed(const Duration(milliseconds: 350), () {
          isDocumentReady.value = true;
          _injectPolyfillsAndCanvasProtection();
        });
        return;
      }
    }

    _hasRestoredInitialPosition = true;
    isDocumentReady.value = true;
    _injectPolyfillsAndCanvasProtection();
  }

  void onEpubRelocated(EpubLocation location) {
    if (location.startCfi.isNotEmpty) {
      lastCfi.value = location.startCfi;
    }

    _injectPolyfillsAndCanvasProtection();
    Future.delayed(const Duration(milliseconds: 300), _injectPolyfillsAndCanvasProtection);

    if (!_hasRestoredInitialPosition && (_savedInitialPage > 1 || _savedInitialProgress > 0.0)) {
      return;
    }

    final total = totalPages.value > 0 ? totalPages.value : 1;
    int detectedChapter = currentPage.value;

    final int? cfiChapter = _getChapterIndexFromCfi(location.startCfi);
    if (cfiChapter != null && cfiChapter > 0 && cfiChapter <= total) {
      detectedChapter = cfiChapter;
    } else if (location.progress > 0.0) {
      detectedChapter = (location.progress * total).ceil().clamp(1, total);
    }

    currentPage.value = detectedChapter;

    if (location.progress > 0.0) {
      readingPercentage.value = (location.progress * 100).clamp(0.0, 100.0);
    } else {
      readingPercentage.value = ((detectedChapter / total) * 100).clamp(0.0, 100.0);
    }

    isDocumentReady.value = true;
    _scheduleSync(page: currentPage.value, total: total, pct: readingPercentage.value);
  }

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
      // 🔹 Simpan progres ke koleksi top-level 'ebook_readers'
      final ref = dbRefs.publicEbookReaderRef.doc('${userId}_$ebookId');
      await ref.set(relation.value!.toFirestore(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error syncing ebook progress: $e');
    }
  }

  void jumpToChapter(String cfi, int approxPage) {
    currentPage.value = approxPage;
    if (totalPages.value > 0) {
      readingPercentage.value = ((approxPage / totalPages.value) * 100).clamp(0.0, 100.0);
    }

    if (isEpub.value) {
      epubController.display(cfi: cfi);
    } else {
      pdfViewerController.jumpToPage(approxPage);
    }
  }
}
