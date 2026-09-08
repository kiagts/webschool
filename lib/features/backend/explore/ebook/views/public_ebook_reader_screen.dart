import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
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

  Color _getBg(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.sepia:
        return const Color(0xFFFBF0D9); // Warm Apple Books Sepia
      case ReaderThemeMode.dark:
        return const Color(0xFF141414);
      case ReaderThemeMode.light:
        return const Color(0xFFFAFBFD);
    }
  }

  Color _getText(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.sepia:
        return const Color(0xFF382E25);
      case ReaderThemeMode.dark:
        return const Color(0xFFE5E7EB);
      case ReaderThemeMode.light:
        return const Color(0xFF1F2937);
    }
  }

  Color _getBarBg(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.sepia:
        return const Color(0xFFF4E5C5).withOpacity(0.97);
      case ReaderThemeMode.dark:
        return const Color(0xFF1E1E1E).withOpacity(0.97);
      case ReaderThemeMode.light:
        return Colors.white.withOpacity(0.97);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Obx(() {
      final theme = controller.selectedTheme.value;
      final bg = _getBg(theme);
      final txt = _getText(theme);
      final barBg = _getBarBg(theme);

      if (controller.isLoading.value) {
        return Scaffold(
          backgroundColor: bg,
          body: const Center(child: LoadingAnimationWidget()),
        );
      }

      if (controller.errorMessage.isNotEmpty) {
        return Scaffold(
          backgroundColor: bg,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.error_warning_line, size: 36, color: txt.withOpacity(0.5)),
                const SizedBox(height: 12),
                Text(controller.errorMessage.value, style: TextStyle(color: txt, fontSize: 13)),
                const SizedBox(height: 16),
                TextButton(onPressed: () => context.pop(), child: const Text('Kembali')),
              ],
            ),
          ),
        );
      }

      final ebook = controller.ebook.value!;
      final isEpub = controller.isEpub.value;

      return Scaffold(
        backgroundColor: bg,
        body: Stack(
          children: [
            // 1. AREA MEMBACA (MAX-WIDTH 860px DI DESKTOP)
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isDesktop ? 860 : double.infinity),
                child: GestureDetector(
                  onTap: isEpub ? controller.toggleControls : null,
                  behavior: HitTestBehavior.translucent,
                  child: isEpub ? _buildEpubEngine(txt) : _buildPdfEngine(ebook.pdfUrl ?? '', bg),
                ),
              ),
            ),

            // 2. FLOATING BACK BUTTON MINIMALIS KHUSUS PDF (Saat AppBar sedang disembunyikan)
            if (!isEpub && !controller.showControls.value)
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 12,
                child: SafeArea(
                  child: InkWell(
                    onTap: () => context.pop(),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: barBg,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 6, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: Icon(Remix.arrow_left_s_line, size: 20, color: txt),
                    ),
                  ),
                ),
              ),

            // 3. TOP APPBAR OVERLAY DENGAN INDIKATOR HALAMAN DI TENGAH & PROGRESS TIPIS DI DASAR
            AnimatedPositioned(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              top: controller.showControls.value ? 0 : -110,
              left: 0,
              right: 0,
              child: _buildTopBarWithLinearProgress(ebook.title ?? 'Buku Digital', barBg, txt),
            ),
          ],
        ),
      );
    });
  }

  // TOP BAR LENGKAP: TITLE + "HAL. X DARI Y" + SLIM LINEAR PROGRESS
  Widget _buildTopBarWithLinearProgress(String title, Color barBg, Color txt) {
    return Container(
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
          Padding(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 4,
              left: 8,
              right: 12,
              bottom: 6,
            ),
            child: Row(
              children: [
                // Tombol Back
                IconButton(
                  onPressed: () => context.pop(),
                  icon: Icon(Remix.arrow_left_s_line, color: txt, size: 22),
                  tooltip: 'Kembali',
                ),

                // Bagian Tengah: Judul Buku & Indikator Halaman
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: txt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 2),
                      Obx(() {
                        final page = controller.currentPage.value;
                        final total = controller.totalPages.value;
                        return Text(
                          'Hal. $page dari $total',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF059669),
                            letterSpacing: 0.2,
                          ),
                          textAlign: TextAlign.center,
                        );
                      }),
                    ],
                  ),
                ),

                // Tombol Layar Penuh
                IconButton(
                  onPressed: controller.toggleFullScreen,
                  icon: Obx(
                    () => Icon(
                      controller.isFullScreen.value ? Remix.fullscreen_exit_line : Remix.fullscreen_line,
                      color: txt,
                      size: 19,
                    ),
                  ),
                  tooltip: 'Layar Penuh',
                ),

                // Tombol Daftar Isi / Halaman
                IconButton(
                  onPressed: _showTableOfContents,
                  icon: Icon(Remix.list_check_3, color: txt, size: 19),
                  tooltip: 'Daftar Halaman',
                ),

                // Tombol Pengaturan Tema & Font
                IconButton(
                  onPressed: _showAppearanceSheet,
                  icon: Icon(Remix.font_size_2, color: txt, size: 19),
                  tooltip: 'Ukuran & Tema',
                ),
              ],
            ),
          ),

          // PROGRESS TIPIS DI BAWAH APPBAR (2.5 px)
          Obx(() {
            final page = controller.currentPage.value;
            final total = controller.totalPages.value;
            final double value = (total > 0) ? (page / total).clamp(0.0, 1.0) : 0.0;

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
    );
  }

  // --- ENGINE 1: PDF Viewer ---
  Widget _buildPdfEngine(String url, Color bg) {
    if (url.isEmpty) return const Center(child: Text('URL PDF tidak tersedia.'));

    return Container(
      color: bg,
      child: SfPdfViewer.network(
        url,
        controller: controller.pdfViewerController,
        onDocumentLoaded: controller.onPdfDocumentLoaded,
        onPageChanged: controller.onPdfPageChanged,
        pageSpacing: 8,
        canShowScrollHead: false,
        canShowScrollStatus: false,
      ),
    );
  }

  // --- ENGINE 2: EPUB Viewer (epub_plus) ---
  Widget _buildEpubEngine(Color txt) {
    if (controller.epubChapters.isEmpty) {
      return const Center(child: Text('Tidak ada halaman yang dapat ditampilkan.'));
    }

    return PageView.builder(
      controller: controller.epubPageController,
      itemCount: controller.epubChapters.length,
      onPageChanged: controller.onEpubPageChanged,
      itemBuilder: (context, index) {
        final chapter = controller.epubChapters[index];
        final htmlContent = chapter.htmlContent ?? '<p>Halaman kosong</p>';

        return SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 28,
            right: 28,
            top: MediaQuery.of(context).padding.top + 60,
            bottom: MediaQuery.of(context).padding.bottom + 40, // Ruang bawah nyaman tanpa halangan
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Obx(
                () => HtmlWidget(
                  htmlContent,
                  textStyle: TextStyle(
                    fontSize: controller.fontSize.value,
                    height: 1.75,
                    color: txt,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }

  // BOTTOM SHEET DAFTAR ISI & HALAMAN
  void _showTableOfContents() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final currentTheme = controller.selectedTheme.value;
        final barBg = _getBarBg(currentTheme);
        final txtCol = _getText(currentTheme);
        final isEpub = controller.isEpub.value;

        return Container(
          height: MediaQuery.of(context).size.height * 0.7,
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
              const SizedBox(height: 16),
              Text(
                'Daftar Halaman',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: txtCol),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  itemCount: controller.totalPages.value,
                  separatorBuilder: (_, __) => Divider(color: txtCol.withOpacity(0.06)),
                  itemBuilder: (ctx, i) {
                    final pageNum = i + 1;
                    final isCurrent = controller.currentPage.value == pageNum;
                    final titleText = isEpub ? (controller.epubChapters[i].title ?? 'Halaman $pageNum') : 'Halaman $pageNum';

                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        titleText,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                          color: isCurrent ? const Color(0xFF059669) : txtCol,
                        ),
                      ),
                      onTap: () {
                        controller.jumpToPage(pageNum);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // BOTTOM SHEET PENGATURAN TEMA & UKURAN TEKS
  void _showAppearanceSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Obx(() {
        final currentTheme = controller.selectedTheme.value;
        final barBg = _getBarBg(currentTheme);
        final txtCol = _getText(currentTheme);

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: barBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: txtCol.withOpacity(0.2), borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildThemeBtn('Terang', ReaderThemeMode.light, const Color(0xFFFAFBFD), const Color(0xFF1F2937)),
                  _buildThemeBtn('Sepia', ReaderThemeMode.sepia, const Color(0xFFFBF0D9), const Color(0xFF382E25)),
                  _buildThemeBtn('Gelap', ReaderThemeMode.dark, const Color(0xFF1E1E1E), Colors.white),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: () {
                      if (controller.fontSize.value > 12) controller.fontSize.value -= 1;
                    },
                    icon: Icon(Remix.text, size: 16, color: txtCol),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    '${controller.fontSize.value.toInt()} pt',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: txtCol),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    onPressed: () {
                      if (controller.fontSize.value < 30) controller.fontSize.value += 1;
                    },
                    icon: Icon(Remix.text, size: 24, color: txtCol),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildThemeBtn(String label, ReaderThemeMode mode, Color fill, Color text) {
    final isSelected = controller.selectedTheme.value == mode;
    return InkWell(
      onTap: () => controller.selectedTheme.value = mode,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSelected ? const Color(0xFF059669) : Colors.black12, width: isSelected ? 2 : 1),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: text),
        ),
      ),
    );
  }
}
