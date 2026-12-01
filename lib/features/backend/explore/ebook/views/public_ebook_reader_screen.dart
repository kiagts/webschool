import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../controllers/public_ebook_reader_controller.dart';

class PublicEbookReaderScreen extends StatefulWidget {
  final String ebookId;
  const PublicEbookReaderScreen({super.key, required this.ebookId});

  @override
  State<PublicEbookReaderScreen> createState() => _PublicEbookReaderScreenState();
}

class _PublicEbookReaderScreenState extends State<PublicEbookReaderScreen> {
  late final PublicEbookReaderController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(PublicEbookReaderController(ebookId: widget.ebookId), tag: widget.ebookId);
  }

  @override
  void dispose() {
    Get.delete<PublicEbookReaderController>(tag: widget.ebookId);
    super.dispose();
  }

  Color _getViewportBg(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.sepia:
        return const Color(0xFFEADBBE);
      case ReaderThemeMode.dark:
        return const Color(0xFF0F1013);
      case ReaderThemeMode.light:
        return const Color(0xFFECEEF2);
    }
  }

  Color _getPaperBg(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.sepia:
        return const Color(0xFFFAF1DC);
      case ReaderThemeMode.dark:
        return const Color(0xFF1B1D22);
      case ReaderThemeMode.light:
        return const Color(0xFFFFFFFF);
    }
  }

  Color _getText(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.sepia:
        return const Color(0xFF382E25);
      case ReaderThemeMode.dark:
        return const Color(0xFFE2E8F0);
      case ReaderThemeMode.light:
        return const Color(0xFF1E293B);
    }
  }

  Color _getBarBg(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.sepia:
        return const Color(0xFFF3E3C6).withOpacity(0.96);
      case ReaderThemeMode.dark:
        return const Color(0xFF16181D).withOpacity(0.96);
      case ReaderThemeMode.light:
        return Colors.white.withOpacity(0.96);
    }
  }

  List<BoxShadow>? _getPaperShadow(ReaderThemeMode mode) {
    final isDark = mode == ReaderThemeMode.dark;
    final shadowColor = isDark ? Colors.black : (mode == ReaderThemeMode.sepia ? const Color(0xFF2C2216) : const Color(0xFF0F172A));

    return [
      BoxShadow(
        color: shadowColor.withOpacity(isDark ? 0.40 : (mode == ReaderThemeMode.sepia ? 0.08 : 0.06)),
        blurRadius: 24,
        spreadRadius: 0,
        offset: const Offset(0, 0),
      ),
      BoxShadow(
        color: shadowColor.withOpacity(isDark ? 0.20 : (mode == ReaderThemeMode.sepia ? 0.04 : 0.03)),
        blurRadius: 8,
        spreadRadius: 0,
        offset: const Offset(0, 0),
      ),
    ];
  }

  Border? _getPaperBorder(ReaderThemeMode mode) {
    final isDark = mode == ReaderThemeMode.dark;
    return Border.symmetric(
      vertical: BorderSide(
        color: isDark ? Colors.white.withOpacity(0.06) : (mode == ReaderThemeMode.sepia ? const Color(0xFF382E25).withOpacity(0.06) : Colors.black.withOpacity(0.05)),
        width: 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWideScreen = screenWidth >= 600;

    return Obx(() {
      final theme = controller.selectedTheme.value;
      final viewportBg = _getViewportBg(theme);
      final paperBg = _getPaperBg(theme);
      final txt = _getText(theme);
      final barBg = _getBarBg(theme);

      if (controller.isLoading.value) {
        final statusTxt = controller.loadingStatusText.value;
        final dlProg = controller.downloadProgress.value;
        return Scaffold(
          backgroundColor: viewportBg,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LoadingAnimationWidget(),
                  if (statusTxt.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      statusTxt,
                      style: TextStyle(color: txt.withOpacity(0.75), fontSize: 12, fontWeight: FontWeight.w500),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (dlProg > 0.01 && dlProg < 1.0) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: 220,
                      height: 4,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: dlProg,
                          backgroundColor: txt.withOpacity(0.08),
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF059669)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }

      if (controller.errorMessage.isNotEmpty) {
        return Scaffold(
          backgroundColor: viewportBg,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.error_warning_line, size: 36, color: txt.withOpacity(0.5)),
                  const SizedBox(height: 12),
                  Text(
                    controller.errorMessage.value,
                    style: TextStyle(color: txt, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  TextButton(onPressed: () => context.pop(), child: const Text('Kembali')),
                ],
              ),
            ),
          ),
        );
      }

      final ebook = controller.ebook.value!;
      final isEpub = controller.isEpub.value;
      final showBars = controller.showControls.value;

      return PopScope(
        canPop: !controller.isFullScreen.value,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (controller.isFullScreen.value) {
            controller.toggleFullScreen();
          }
        },
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: viewportBg,
          appBar: showBars ? _buildTopAppBar(ebook.title ?? 'Buku Digital', barBg, txt) : null,
          body: Stack(
            alignment: Alignment.center,
            children: [
              // 🌟 LOGIKA RASIO DINAMIS & RESPONSIF MENGGUNAKAN LAYOUT BUILDER
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final availableHeight = constraints.maxHeight;
                    final availableWidth = constraints.maxWidth;

                    final isFitCard = controller.layoutMode.value == EpubLayoutMode.fitCard;
                    final maxAllowedWidth = isFitCard ? (availableHeight * 0.75).clamp(320.0, 620.0) : (availableHeight * 0.88).clamp(320.0, 820.0);

                    final finalWidth = availableWidth > maxAllowedWidth ? maxAllowedWidth : availableWidth;
                    final applyPaperEffect = finalWidth < availableWidth;

                    return Center(
                      child: Container(
                        width: finalWidth,
                        height: availableHeight,
                        decoration: BoxDecoration(
                          color: paperBg,
                          boxShadow: applyPaperEffect ? _getPaperShadow(theme) : null,
                          border: applyPaperEffect ? _getPaperBorder(theme) : null,
                        ),
                        child: isEpub ? _buildCustomEpubViewer(paperBg) : _buildPdfEngine(ebook.pdfUrl ?? '', paperBg),
                      ),
                    );
                  },
                ),
              ),

              Obx(() {
                final isReady = controller.isDocumentReady.value;
                return IgnorePointer(
                  ignoring: isReady,
                  child: AnimatedOpacity(
                    opacity: isReady ? 0.0 : 1.0,
                    duration: const Duration(milliseconds: 250),
                    child: Container(
                      color: viewportBg,
                      child: const Center(
                        child: LoadingAnimationWidget(),
                      ),
                    ),
                  ),
                );
              }),

              // Tombol Navigasi Desktop & Tablet
              if (isWideScreen) ...[
                Positioned(
                  left: 16,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: PointerInterceptor(
                      child: _buildFloatingNavButton(
                        icon: Remix.arrow_left_s_line,
                        tooltip: 'Halaman Sebelumnya',
                        barBg: barBg,
                        txt: txt,
                        onTap: controller.prevPage,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 16,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: PointerInterceptor(
                      child: _buildFloatingNavButton(
                        icon: Remix.arrow_right_s_line,
                        tooltip: 'Halaman Berikutnya',
                        barBg: barBg,
                        txt: txt,
                        onTap: controller.nextPage,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          bottomNavigationBar: showBars ? _buildBottomBar(barBg, txt) : null,
        ),
      );
    });
  }

  Widget _buildFloatingNavButton({
    required IconData icon,
    required String tooltip,
    required Color barBg,
    required Color txt,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: barBg,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
              border: Border.all(color: txt.withOpacity(0.06)),
            ),
            child: Icon(icon, color: txt, size: 22),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildTopAppBar(String title, Color barBg, Color txt) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight + 3),
      child: Container(
        decoration: BoxDecoration(
          color: barBg,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              centerTitle: true,
              leading: IconButton(
                onPressed: () {
                  if (controller.isFullScreen.value) {
                    controller.toggleFullScreen();
                  }
                  context.pop();
                },
                icon: Icon(Remix.arrow_left_s_line, color: txt, size: 22),
                tooltip: 'Kembali',
              ),
              title: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: txt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Obx(() {
                    final isEpub = controller.isEpub.value;
                    final current = controller.currentPage.value;
                    final total = controller.totalPages.value;
                    final pct = controller.readingPercentage.value.toStringAsFixed(0);
                    final subTotal = controller.totalChapterSubPages.value;
                    final subCur = controller.currentChapterSubPage.value;

                    final subPageBadge = (isEpub && subTotal > 1) ? ' • Layar $subCur/$subTotal' : '';

                    return Text(
                      isEpub ? 'Hal $current / $total$subPageBadge ($pct%)' : 'Hal. $current / $total',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF059669),
                        letterSpacing: 0.2,
                      ),
                    );
                  }),
                ],
              ),
              actions: [
                IconButton(
                  onPressed: controller.toggleFullScreen,
                  icon: Obx(
                    () => Icon(
                      controller.isFullScreen.value ? Remix.fullscreen_exit_line : Remix.fullscreen_line,
                      color: controller.isFullScreen.value ? const Color(0xFF059669) : txt,
                      size: 20,
                    ),
                  ),
                  tooltip: controller.isFullScreen.value ? 'Kecilkan / Minimize' : 'Layar Penuh',
                ),
                IconButton(
                  onPressed: _showTableOfContents,
                  icon: Icon(Remix.list_check_3, color: txt, size: 19),
                  tooltip: 'Daftar Isi',
                ),
                IconButton(
                  onPressed: _showAppearanceSheet,
                  icon: Icon(Remix.font_size_2, color: txt, size: 19),
                  tooltip: 'Pengaturan Tampilan, Animasi & Ukuran Huruf',
                ),
              ],
            ),
            Obx(() {
              final isEpub = controller.isEpub.value;
              final double value = isEpub ? (controller.readingPercentage.value / 100.0).clamp(0.0, 1.0) : (controller.totalPages.value > 0 ? (controller.currentPage.value / controller.totalPages.value).clamp(0.0, 1.0) : 0.0);

              return SizedBox(
                height: 2.5,
                child: LinearProgressIndicator(
                  value: value,
                  backgroundColor: txt.withOpacity(0.06),
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF059669)),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(Color barBg, Color txt) {
    return Container(
      color: barBg,
      child: SafeArea(
        top: false,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: txt.withOpacity(0.07))),
          ),
          child: Row(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: controller.prevPage,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: txt.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.arrow_left_s_line, color: txt, size: 18),
                        const SizedBox(width: 4),
                        Text(
                          'Sebelumnya',
                          style: TextStyle(color: txt, fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Obx(() {
                  final isEpub = controller.isEpub.value;
                  final current = controller.currentPage.value;
                  final total = controller.totalPages.value;
                  final pct = controller.readingPercentage.value.toStringAsFixed(0);
                  final chapters = controller.epubChapters;
                  final currentTitle = (isEpub && current >= 1 && current <= chapters.length) ? chapters[current - 1].title : 'Hal. $current / $total';

                  return InkWell(
                    onTap: _showTableOfContents,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isEpub ? 'Hal. $current / $total' : 'Hal. $current / $total',
                            style: TextStyle(color: txt, fontSize: 11, fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isEpub ? '$pct% selesai • $currentTitle' : '$pct% selesai',
                            style: TextStyle(color: txt.withOpacity(0.55), fontSize: 9.5, fontWeight: FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: controller.nextPage,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF059669).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Berikutnya',
                          style: TextStyle(color: Color(0xFF059669), fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                        SizedBox(width: 4),
                        Icon(Remix.arrow_right_s_line, color: Color(0xFF059669), size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- ENGINE 1: CUSTOM DART EPUB SPA VIEWER (MOUNT SEKALI • ZERO RELOAD • TRANSISI 60FPS) ---
  Widget _buildCustomEpubViewer(Color paperBg) {
    return Obx(() {
      final htmlContent = controller.spaBookHtml.value;
      final webBlobUrl = controller.spaBookWebUrl.value;

      if (kIsWeb ? webBlobUrl.isEmpty : htmlContent.isEmpty) {
        return const Center(child: LoadingAnimationWidget());
      }

      return Container(
        color: paperBg,
        child: InAppWebView(
          key: ValueKey('custom_epub_spa_${widget.ebookId}'),
          initialUrlRequest: kIsWeb ? URLRequest(url: WebUri(webBlobUrl)) : null,
          initialData: kIsWeb
              ? null
              : InAppWebViewInitialData(
                  data: htmlContent,
                  mimeType: 'text/html',
                  encoding: 'utf-8',
                  baseUrl: WebUri(PublicEbookReaderController.virtualBaseOrigin),
                ),
          initialSettings: InAppWebViewSettings(
            javaScriptEnabled: true,
            mediaPlaybackRequiresUserGesture: false,
            allowsInlineMediaPlayback: true,
            transparentBackground: true,
            supportZoom: true,
            builtInZoomControls: false,
            displayZoomControls: false,
            verticalScrollBarEnabled: true,
            horizontalScrollBarEnabled: false,
            disableHorizontalScroll: true,
          ),
          shouldInterceptRequest: controller.onShouldInterceptRequest,
          onWebViewCreated: controller.onWebViewCreated,
          onLoadStop: (webCtrl, _) => controller.onWebViewLoadStop(webCtrl),
          onConsoleMessage: (_, consoleMessage) => controller.onWebViewConsoleMessage(consoleMessage),
        ),
      );
    });
  }

  // --- ENGINE 2: PDF Viewer ---
  Widget _buildPdfEngine(String url, Color bg) {
    if (url.isEmpty) return const Center(child: Text('URL PDF tidak tersedia.'));

    return Container(
      color: bg,
      child: SfPdfViewer.network(
        url,
        controller: controller.pdfViewerController,
        initialPageNumber: controller.relation.value?.currentPage ?? 1,
        onDocumentLoaded: controller.onPdfDocumentLoaded,
        onPageChanged: controller.onPdfPageChanged,
        onTap: (_) => controller.toggleControls(),
        pageSpacing: 8,
        canShowScrollHead: false,
        canShowScrollStatus: false,
      ),
    );
  }

  void _showTableOfContents() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return PointerInterceptor(
          child: Obx(() {
            final currentTheme = controller.selectedTheme.value;
            final barBg = _getBarBg(currentTheme);
            final txtCol = _getText(currentTheme);
            final isEpub = controller.isEpub.value;

            return Container(
              height: MediaQuery.of(context).size.height * 0.72,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: barBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(color: txtCol.withOpacity(0.2), borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isEpub ? 'Daftar Isi & Halaman (${controller.epubChapters.length})' : 'Daftar Halaman',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: txtCol),
                      ),
                      IconButton(
                        icon: Icon(Remix.close_line, color: txtCol, size: 20),
                        tooltip: 'Tutup',
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: isEpub
                        ? ListView.separated(
                            itemCount: controller.epubChapters.length,
                            separatorBuilder: (_, __) => Divider(color: txtCol.withOpacity(0.06), height: 1),
                            itemBuilder: (ctx, i) {
                              final chap = controller.epubChapters[i];
                              final chapNum = i + 1;
                              final isCurrent = controller.currentPage.value == chapNum;

                              return ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                leading: Container(
                                  width: 26,
                                  height: 26,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isCurrent ? const Color(0xFF059669).withOpacity(0.15) : txtCol.withOpacity(0.06),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '$chapNum',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isCurrent ? const Color(0xFF059669) : txtCol.withOpacity(0.7),
                                    ),
                                  ),
                                ),
                                title: Text(
                                  chap.title.isNotEmpty ? chap.title : 'Bab $chapNum',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                                    color: isCurrent ? const Color(0xFF059669) : txtCol,
                                  ),
                                ),
                                trailing: isCurrent ? const Icon(Remix.checkbox_circle_fill, color: Color(0xFF059669), size: 18) : null,
                                onTap: () {
                                  controller.jumpToChapter(chap.href, chapNum);
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          )
                        : ListView.separated(
                            itemCount: controller.totalPages.value,
                            separatorBuilder: (_, __) => Divider(color: txtCol.withOpacity(0.06)),
                            itemBuilder: (ctx, i) {
                              final pageNum = i + 1;
                              final isCurrent = controller.currentPage.value == pageNum;

                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  'Halaman $pageNum',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                                    color: isCurrent ? const Color(0xFF059669) : txtCol,
                                  ),
                                ),
                                onTap: () {
                                  controller.pdfViewerController.jumpToPage(pageNum);
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          }),
        );
      },
    );
  }

  void _showAppearanceSheet() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return PointerInterceptor(
          child: Obx(() {
            final currentTheme = controller.selectedTheme.value;
            final barBg = _getBarBg(currentTheme);
            final txtCol = _getText(currentTheme);
            final isEpub = controller.isEpub.value;
            final scalePct = (controller.fontScale.value * 100).round();

            return Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              decoration: BoxDecoration(
                color: barBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(color: txtCol.withOpacity(0.2), borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pengaturan Tampilan Baca',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: txtCol),
                        ),
                        IconButton(
                          icon: Icon(Remix.close_line, color: txtCol, size: 20),
                          tooltip: 'Tutup',
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Tema Warna Kertas',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: txtCol.withOpacity(0.75)),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildThemeBtn(
                            'Terang',
                            ReaderThemeMode.light,
                            const Color(0xFFFFFFFF),
                            const Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildThemeBtn(
                            'Sepia',
                            ReaderThemeMode.sepia,
                            const Color(0xFFFAF1DC),
                            const Color(0xFF382E25),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildThemeBtn(
                            'Gelap',
                            ReaderThemeMode.dark,
                            const Color(0xFF1B1D22),
                            const Color(0xFFE2E8F0),
                          ),
                        ),
                      ],
                    ),
                    if (isEpub) ...[
                      const SizedBox(height: 16),
                      Text(
                        'Gaya Animasi Pergantian Halaman',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: txtCol.withOpacity(0.75)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _buildAnimStyleBtn(
                              label: '3D Buku',
                              style: EpubPageTransitionStyle.bookCurl3D,
                              icon: Remix.book_open_line,
                              txtCol: txtCol,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildAnimStyleBtn(
                              label: 'Geser Halus',
                              style: EpubPageTransitionStyle.smoothSlide,
                              icon: Remix.slideshow_line,
                              txtCol: txtCol,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildAnimStyleBtn(
                              label: 'Fokus Sinematik',
                              style: EpubPageTransitionStyle.gentleMorph,
                              icon: Remix.sparkling_line,
                              txtCol: txtCol,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Mode Tata Letak EPUB',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: txtCol.withOpacity(0.75)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _buildLayoutModeBtn(
                              label: 'Mengalir (Panjang)',
                              subtitle: 'Bebas scroll & anti-terpotong',
                              mode: EpubLayoutMode.reflowable,
                              txtCol: txtCol,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildLayoutModeBtn(
                              label: 'Kartu A5 Proporsional',
                              subtitle: 'Ukuran buku A5 + scroll',
                              mode: EpubLayoutMode.fitCard,
                              txtCol: txtCol,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Skala Huruf & Konten ($scalePct%)',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: txtCol.withOpacity(0.75)),
                          ),
                          if (scalePct != 95)
                            InkWell(
                              onTap: controller.resetFontScale,
                              child: const Text(
                                'Reset 95% (Ideal)',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF059669)),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildZoomButton(
                            label: 'A-',
                            onTap: () => controller.adjustFontScale(-0.05),
                            txtCol: txtCol,
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                activeTrackColor: const Color(0xFF059669),
                                inactiveTrackColor: txtCol.withOpacity(0.12),
                                thumbColor: const Color(0xFF059669),
                                overlayColor: const Color(0xFF059669).withOpacity(0.15),
                              ),
                              child: Slider(
                                value: controller.fontScale.value.clamp(0.75, 1.45),
                                min: 0.75,
                                max: 1.45,
                                divisions: 14,
                                onChanged: (val) {
                                  final delta = val - controller.fontScale.value;
                                  controller.adjustFontScale(delta);
                                },
                              ),
                            ),
                          ),
                          _buildZoomButton(
                            label: 'A+',
                            onTap: () => controller.adjustFontScale(0.05),
                            txtCol: txtCol,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: const Color(0xFF059669),
                        title: Text(
                          'Scroll Layar Bertahap pada Bab Panjang',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: txtCol),
                        ),
                        subtitle: Text(
                          'Tombol Berikutnya menggulir isi bab ke bawah lebih dulu sebelum pindah bab',
                          style: TextStyle(fontSize: 11, color: txtCol.withOpacity(0.65)),
                        ),
                        value: controller.smartScrollNavigation.value,
                        onChanged: controller.toggleSmartScrollNavigation,
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildThemeBtn(String label, ReaderThemeMode mode, Color fill, Color text) {
    final isSelected = controller.selectedTheme.value == mode;
    return InkWell(
      onTap: () => controller.changeTheme(mode),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? const Color(0xFF059669) : Colors.black12,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: text),
        ),
      ),
    );
  }

  Widget _buildAnimStyleBtn({
    required String label,
    required EpubPageTransitionStyle style,
    required IconData icon,
    required Color txtCol,
  }) {
    final isSelected = controller.transitionStyle.value == style;
    return InkWell(
      onTap: () => controller.changeTransitionStyle(style),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF059669).withOpacity(0.10) : txtCol.withOpacity(0.04),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? const Color(0xFF059669) : txtCol.withOpacity(0.12),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: isSelected ? const Color(0xFF059669) : txtCol.withOpacity(0.75),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isSelected ? const Color(0xFF059669) : txtCol,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLayoutModeBtn({
    required String label,
    required String subtitle,
    required EpubLayoutMode mode,
    required Color txtCol,
  }) {
    final isSelected = controller.layoutMode.value == mode;
    return InkWell(
      onTap: () => controller.changeLayoutMode(mode),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF059669).withOpacity(0.10) : txtCol.withOpacity(0.04),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? const Color(0xFF059669) : txtCol.withOpacity(0.12),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected ? const Color(0xFF059669) : txtCol,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(fontSize: 10.5, color: txtCol.withOpacity(0.65)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildZoomButton({
    required String label,
    required VoidCallback onTap,
    required Color txtCol,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: txtCol.withOpacity(0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: txtCol.withOpacity(0.12)),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: txtCol),
        ),
      ),
    );
  }
}
