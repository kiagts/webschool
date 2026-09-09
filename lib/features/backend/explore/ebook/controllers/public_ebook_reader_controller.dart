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

  // Settings & Tampilan (Default Tema: Light)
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

  // Guard untuk memulihkan posisi terakhir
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

  // --- PEMETAAN TEMA EPUB ---
  EpubTheme get currentEpubTheme {
    switch (selectedTheme.value) {
      case ReaderThemeMode.sepia:
        return EpubTheme.custom(
          customCss: {
            'html, body': {
              'background-color': '#FBF0D9 !important',
              'color': '#382E25 !important',
            },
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
            },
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
            },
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
        final relDoc = await dbRefs.publicEbookRef.doc(ebookId).collection('readers').doc(userId).get();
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

  // --- HELPER: DETEKSI NOMOR BAB DARI STRING EPUB CFI ---
  int? _getChapterIndexFromCfi(String cfi) {
    if (cfi.isEmpty) return null;
    // Format standar EPUB CFI untuk spine: /6/N dimana N adalah angka genap (2=Bab 1, 4=Bab 2, 6=Bab 3, dst.)
    final match = RegExp(r'/6/(\d+)').firstMatch(cfi);
    if (match != null) {
      final int? step = int.tryParse(match.group(1)!);
      if (step != null && step > 0) {
        return (step ~/ 2);
      }
    }
    return null;
  }

  // --- CALLBACKS FLUTTER EPUB VIEWER ---
  void onEpubLoaded() {
    debugPrint('EPUB core loaded.');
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

    // EKSEKUSI LOMPATAN KE BAB TERAKHIR YANG TERSIMPAN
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
          });
          return;
        }
      } else if (_savedInitialProgress > 0.0) {
        final double targetProg = (_savedInitialProgress / 100.0).clamp(0.0, 1.0);
        epubController.toProgressPercentage(targetProg);
        _hasRestoredInitialPosition = true;
        Future.delayed(const Duration(milliseconds: 350), () {
          isDocumentReady.value = true;
        });
        return;
      }
    }

    _hasRestoredInitialPosition = true;
    isDocumentReady.value = true;
  }

  void onEpubRelocated(EpubLocation location) {
    if (location.startCfi.isNotEmpty) {
      lastCfi.value = location.startCfi;
    }

    // Jika proses restore awal belum selesai, abaikan event bab 1 bawaan
    if (!_hasRestoredInitialPosition && (_savedInitialPage > 1 || _savedInitialProgress > 0.0)) {
      return;
    }

    final total = totalPages.value > 0 ? totalPages.value : 1;
    int detectedChapter = currentPage.value;

    // 1. Ambil nomor bab dari CFI atau dari progress (jika > 0)
    final int? cfiChapter = _getChapterIndexFromCfi(location.startCfi);
    if (cfiChapter != null && cfiChapter > 0 && cfiChapter <= total) {
      detectedChapter = cfiChapter;
    } else if (location.progress > 0.0) {
      detectedChapter = (location.progress * total).ceil().clamp(1, total);
    }

    currentPage.value = detectedChapter;

    // 2. Hitung persentase secara akurat:
    // Gunakan location.progress HANYA JIKA > 0.0, jika 0.0 gunakan rasio bab agar tidak kembali ke 0%!
    if (location.progress > 0.0) {
      readingPercentage.value = (location.progress * 100).clamp(0.0, 100.0);
    } else {
      readingPercentage.value = ((detectedChapter / total) * 100).clamp(0.0, 100.0);
    }

    isDocumentReady.value = true;

    _scheduleSync(page: currentPage.value, total: total, pct: readingPercentage.value);
  }

  // --- CALLBACKS SYNCFUSION PDF VIEWER ---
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

  void changeTheme(ReaderThemeMode mode) {
    if (selectedTheme.value == mode) return;
    isDocumentReady.value = false;
    selectedTheme.value = mode;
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
      final ref = dbRefs.publicEbookRef.doc(ebookId).collection('readers').doc(userId);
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
