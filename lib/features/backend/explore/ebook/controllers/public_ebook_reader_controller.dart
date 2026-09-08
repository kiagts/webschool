import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:epub_plus/epub_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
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
  final errorMessage = ''.obs;

  // Settings & Tampilan
  final showControls = true.obs;
  final isFullScreen = false.obs;
  final selectedTheme = ReaderThemeMode.sepia.obs;
  final fontSize = 16.0.obs;

  // Format Berkas
  final isEpub = false.obs;

  // Unified Page Tracking (Berlaku untuk PDF & EPUB)
  final currentPage = 1.obs;
  final totalPages = 1.obs;

  // PDF Controller (Syncfusion)
  late final PdfViewerController pdfViewerController;

  // EPUB Controller (epub_plus)
  final epubBook = Rxn<EpubBook>();
  final epubChapters = <EpubChapter>[].obs;
  late final PageController epubPageController;

  Timer? _debounceTimer;
  Timer? _readingDurationTimer;
  int _sessionReadingSeconds = 0;

  @override
  void onInit() {
    super.onInit();
    pdfViewerController = PdfViewerController();
    epubPageController = PageController();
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
    epubPageController.dispose();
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
      showControls.value = false;
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      showControls.value = true;
    }
  }

  Future<void> _loadEbookAndRelation() async {
    isLoading.value = true;
    errorMessage.value = '';

    try {
      // 1. Ambil data E-book
      final ebookDoc = await dbRefs.publicEbookRef.doc(ebookId).get();
      if (!ebookDoc.exists) {
        errorMessage.value = 'E-Book tidak ditemukan.';
        isLoading.value = false;
        return;
      }
      final ebookData = PublicEbookModel.fromFirestore(ebookDoc);
      ebook.value = ebookData;

      // Cek format berkas
      final formatStr = ebookData.format?.toLowerCase() ?? '';
      final hasEpubUrl = ebookData.epubUrl != null && ebookData.epubUrl!.isNotEmpty;
      isEpub.value = formatStr == 'epub' || (formatStr != 'pdf' && hasEpubUrl);

      // 2. Ambil progres terakhir user
      if (userId != null) {
        final relDoc = await dbRefs.publicEbookRef.doc(ebookId).collection('readers').doc(userId).get();
        if (relDoc.exists) {
          relation.value = UserEbookRelationModel.fromFirestore(relDoc);
        }
      }

      // 3. Load Engine Reader
      if (isEpub.value && ebookData.epubUrl != null) {
        await _initEpub(ebookData.epubUrl!);
      } else {
        totalPages.value = ebookData.totalPages ?? 1;
        currentPage.value = relation.value?.currentPage ?? 1;
      }
    } catch (e) {
      errorMessage.value = 'Gagal memuat e-book: $e';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _initEpub(String url) async {
    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      final book = await EpubReader.readBook(response.bodyBytes);
      epubBook.value = book;
      epubChapters.assignAll(book.chapters ?? []);

      totalPages.value = epubChapters.isEmpty ? 1 : epubChapters.length;
      final savedPage = relation.value?.currentPage ?? 1;
      final initialIndex = (savedPage - 1).clamp(0, totalPages.value - 1);
      currentPage.value = initialIndex + 1;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (epubPageController.hasClients) {
          epubPageController.jumpToPage(initialIndex);
        }
      });
    } else {
      throw Exception('Gagal mengunduh berkas EPUB (${response.statusCode})');
    }
  }

  // PDF Document Loaded Callback (Mendeteksi total halaman akurat)
  void onPdfDocumentLoaded(PdfDocumentLoadedDetails details) {
    totalPages.value = details.document.pages.count;
    final savedPage = relation.value?.currentPage ?? 1;
    if (savedPage > 1 && savedPage <= totalPages.value) {
      pdfViewerController.jumpToPage(savedPage);
      currentPage.value = savedPage;
    }
  }

  // PDF Page Changed
  void onPdfPageChanged(PdfPageChangedDetails details) {
    currentPage.value = details.newPageNumber;
    totalPages.value = pdfViewerController.pageCount;

    final pct = (details.newPageNumber / totalPages.value) * 100;
    _scheduleSync(page: details.newPageNumber, total: totalPages.value, pct: pct);
  }

  // EPUB Page Changed
  void onEpubPageChanged(int index) {
    currentPage.value = index + 1;
    final pct = ((index + 1) / totalPages.value) * 100;
    _scheduleSync(page: index + 1, total: totalPages.value, pct: pct);
  }

  void _scheduleSync({required int page, required int total, required double pct}) {
    if (relation.value == null) return;

    final isDone = pct >= 98.0;
    relation.value = relation.value!.copyWith(
      currentPage: page,
      totalPages: total,
      currentChapterIndex: page - 1,
      totalChapters: total,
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

  void jumpToPage(int page) {
    currentPage.value = page;
    if (isEpub.value) {
      if (epubPageController.hasClients) {
        epubPageController.jumpToPage(page - 1);
      }
    } else {
      pdfViewerController.jumpToPage(page);
    }
  }
}
