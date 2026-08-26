import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fullscreen/flutter_fullscreen.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class ReadingMaterialDetailScreen extends StatefulWidget {
  final Activity activity;
  const ReadingMaterialDetailScreen({super.key, required this.activity});

  @override
  State<ReadingMaterialDetailScreen> createState() => _ReadingMaterialDetailScreenState();
}

class _ReadingMaterialDetailScreenState extends State<ReadingMaterialDetailScreen> with FullScreenListener {
  final RxBool isFullscreen = false.obs;
  final RxBool _firstLoading = true.obs;

  // PDF Controllers
  late final PdfViewerController _pdfController;
  PdfViewerController? _fsPdfController;

  // State for Pages, Zoom & Sizing
  final RxInt _currentPage = 1.obs;
  final RxInt _totalPages = 0.obs;
  final RxDouble _documentAspectRatio = 0.7.obs;
  final RxDouble _zoomLevel = 1.0.obs;
  final TextEditingController _pageInputController = TextEditingController();

  // State for Search
  final RxBool _isSearchActive = false.obs;
  final TextEditingController _searchController = TextEditingController();
  final Rx<PdfTextSearchResult> _searchResult = PdfTextSearchResult().obs;

  // ── Futuristic Soft Palette ───────────────────────────────────────────────
  final Color _primarySoft = const Color(0xFF7BAAF7);
  final Color _cyanSoft = const Color(0xFF5EEAD4);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    FullScreen.addListener(this);
    _pdfController = PdfViewerController();
    _pageInputController.text = "1";

    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _firstLoading.value = false;
    });
  }

  @override
  void dispose() {
    FullScreen.removeListener(this);
    _pdfController.dispose();
    _fsPdfController?.dispose();
    _pageInputController.dispose();
    _searchController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    super.dispose();
  }

  @override
  void onFullScreenChanged(bool enabled, SystemUiMode? systemUiMode) {
    if (!enabled && isFullscreen.value) {
      Navigator.of(context).pop();
    }
  }

  void _toggleFullscreen() {
    if (isFullscreen.value) {
      Navigator.of(context).pop();
    } else {
      isFullscreen.value = true;
      FullScreen.setFullScreen(true);

      _fsPdfController = PdfViewerController();
      _zoomLevel.value = 1.0;

      Navigator.of(context)
          .push(
            PageRouteBuilder(
              opaque: false,
              pageBuilder: (context, animation, secondaryAnimation) => _buildFullscreenMode(context),
              transitionsBuilder: (context, animation, secondaryAnimation, child) => FadeTransition(opacity: animation, child: child),
            ),
          )
          .then((_) {
            isFullscreen.value = false;
            FullScreen.setFullScreen(false);
            _zoomLevel.value = _pdfController.zoomLevel;

            _pdfController.jumpToPage(_currentPage.value);

            _fsPdfController?.dispose();
            _fsPdfController = null;
          });
    }
  }

  // ── CONTROLS LOGIC ────────────────────────────────────────────────────────
  void _performSearch() {
    if (_searchController.text.isNotEmpty) {
      final activeController = isFullscreen.value ? _fsPdfController : _pdfController;
      _searchResult.value = activeController?.searchText(_searchController.text) ?? PdfTextSearchResult();
    }
  }

  void _clearSearch() {
    _searchController.clear();
    _isSearchActive.value = false;
    _pdfController.clearSelection();
    _fsPdfController?.clearSelection();
  }

  void _previousPage() {
    final activeController = isFullscreen.value ? _fsPdfController : _pdfController;
    activeController?.previousPage();
  }

  void _nextPage() {
    final activeController = isFullscreen.value ? _fsPdfController : _pdfController;
    activeController?.nextPage();
  }

  void _handlePageInput(String value) {
    int? page = int.tryParse(value);
    if (page != null) {
      if (page < 1) page = 1;
      if (page > _totalPages.value) page = _totalPages.value;

      final activeController = isFullscreen.value ? _fsPdfController : _pdfController;
      activeController?.jumpToPage(page);

      _pageInputController.text = page.toString();
      FocusScope.of(context).unfocus();
    } else {
      _pageInputController.text = _currentPage.value.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: _textMain),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Text(
          "MATERIAL VIEW",
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textSub,
            letterSpacing: 1.5,
          ),
        ),
      ),
      body: Obx(() {
        if (_firstLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              height: double.infinity, // Wrapper penuh ke bawah
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: _borderColor, width: 1),
                boxShadow: [
                  if (isDesktop && !_isDark)
                    BoxShadow(
                      color: _primarySoft.withOpacity(0.08),
                      blurRadius: 40,
                      spreadRadius: 0,
                      offset: const Offset(0, 10),
                    ),
                ],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // Hapus SliverPadding di sini agar PDF bisa menembus tepi (edge-to-edge)
                    SliverList(
                      delegate: SliverChildListDelegate([
                        _buildPdfViewerContainer(isDesktop),
                        // Beri padding untuk kontrol dan informasi
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: hPadding),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 20),
                              _buildFuturisticControls(),
                              const SizedBox(height: 24),
                              _buildFuturisticInfoSection(),
                              const SizedBox(height: 50),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildPdfViewerContainer(bool isDesktop) {
    return AspectRatio(
      aspectRatio: _documentAspectRatio.value == 0 ? 0.7 : _documentAspectRatio.value,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          // Rounded corners pada bagian atas hanya di desktop agar sejajar dengan outer card wrapper
          borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
          boxShadow: [
            if (!_isDark)
              BoxShadow(
                color: _primarySoft.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 5),
              ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: GestureDetector(
                onHorizontalDragUpdate: _zoomLevel.value <= 1.0 ? (details) {} : null,
                child: SfPdfViewer.network(
                  widget.activity.lessonDocumentUrl ?? '',
                  controller: _pdfController,
                  pageLayoutMode: PdfPageLayoutMode.single,
                  enableDoubleTapZooming: true,
                  canShowScrollHead: false,
                  onDocumentLoaded: (details) {
                    if (details.document.pages.count > 0) {
                      _totalPages.value = details.document.pages.count;
                      final size = details.document.pages[0].size;
                      if (size.height > 0) {
                        _documentAspectRatio.value = size.width / size.height;
                      }
                    }
                  },
                  onPageChanged: (details) {
                    _currentPage.value = details.newPageNumber;
                    _pageInputController.text = details.newPageNumber.toString();
                  },
                  onZoomLevelChanged: (details) {
                    _zoomLevel.value = details.newZoomLevel;
                  },
                ),
              ),
            ),

            Positioned(
              top: 16,
              right: 16,
              left: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_isSearchActive.value) Expanded(child: _buildFloatingSearchBar()) else _buildFloatingButton(Remix.search_line, () => _isSearchActive.value = true),

                  if (!_isSearchActive.value) ...[
                    const SizedBox(width: 8),
                    _buildFloatingButton(Remix.fullscreen_line, _toggleFullscreen),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.black.withOpacity(0.4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.white.withOpacity(0.1)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10.0),
          child: Icon(icon, color: Colors.white.withOpacity(0.9), size: 18),
        ),
      ),
    );
  }

  Widget _buildFloatingSearchBar() {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: AppHelper.translate("find_in_document_hint"),
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13),
                border: InputBorder.none,
                isDense: true,
              ),
              onSubmitted: (_) => _performSearch(),
              textInputAction: TextInputAction.search,
            ),
          ),
          if (_searchResult.value.hasResult) ...[
            Container(height: 14, width: 1, color: Colors.white.withOpacity(0.3), margin: const EdgeInsets.symmetric(horizontal: 10)),
            Text(
              "${_searchResult.value.currentInstanceIndex} / ${_searchResult.value.totalInstanceCount}",
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => _searchResult.value.previousInstance(),
              child: const Icon(Remix.arrow_up_s_line, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => _searchResult.value.nextInstance(),
              child: const Icon(Remix.arrow_down_s_line, color: Colors.white, size: 20),
            ),
          ],
          const SizedBox(width: 8),
          InkWell(
            onTap: _clearSearch,
            child: const Icon(Remix.close_line, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildFuturisticControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        InkWell(
          onTap: _previousPage,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Icon(Remix.arrow_left_s_line, color: _textMain, size: 20),
          ),
        ),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: _primarySoft.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'PAGE',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: _primarySoft,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 24,
                child: TextField(
                  controller: _pageInputController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _primarySoft, fontWeight: FontWeight.w700, fontSize: 11, fontFeatures: const [FontFeature.tabularFigures()]),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                  ),
                  onSubmitted: _handlePageInput,
                ),
              ),
              Text(
                'OF ${_totalPages.value}',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _primarySoft, letterSpacing: 1, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
        ),

        InkWell(
          onTap: _nextPage,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Icon(Remix.arrow_right_s_line, color: _textMain, size: 20),
          ),
        ),
      ],
    );
  }

  Widget _buildFuturisticInfoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Divider(height: 1, color: _borderColor),
        const SizedBox(height: 24),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _cyanSoft.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Remix.file_text_line, color: _cyanSoft, size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.activity.title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _textMain,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          widget.activity.lessonNote ?? 'No description available.',
          style: TextStyle(
            fontSize: 13,
            height: 1.6,
            color: _textSub,
          ),
        ),
      ],
    );
  }

  // ── FULLSCREEN OVERLAY ───────────────────────────────────────────────────
  Widget _buildFullscreenMode(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: _documentAspectRatio.value == 0 ? 0.7 : _documentAspectRatio.value,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: GestureDetector(
                  onHorizontalDragUpdate: _zoomLevel.value <= 1.0 ? (details) {} : null,
                  child: SfPdfViewer.network(
                    widget.activity.lessonDocumentUrl ?? '',
                    controller: _fsPdfController,
                    pageLayoutMode: PdfPageLayoutMode.single,
                    enableDoubleTapZooming: true,
                    canShowScrollHead: false,
                    onDocumentLoaded: (details) {
                      _fsPdfController?.jumpToPage(_currentPage.value);
                    },
                    onPageChanged: (details) {
                      _currentPage.value = details.newPageNumber;
                    },
                    onZoomLevelChanged: (details) {
                      _zoomLevel.value = details.newZoomLevel;
                    },
                  ),
                ),
              ),
            ),
          ),

          if (_isSearchActive.value)
            Positioned(
              top: 50,
              left: 16,
              right: 16,
              child: Center(
                child: SizedBox(
                  width: 400,
                  child: _buildFloatingSearchBar(),
                ),
              ),
            ),

          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white.withOpacity(0.1)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Remix.arrow_left_s_line, color: Colors.white, size: 20),
                      onPressed: _previousPage,
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Obx(
                        () => Text(
                          'PAGE ${_currentPage.value} OF ${_totalPages.value}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Remix.arrow_right_s_line, color: Colors.white, size: 20),
                      onPressed: _nextPage,
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (!_isSearchActive.value)
            Positioned(
              top: 40,
              right: 20,
              child: Row(
                children: [
                  _buildFloatingButton(Remix.search_line, () => _isSearchActive.value = true),
                  const SizedBox(width: 12),
                  _buildFloatingButton(Remix.close_line, _toggleFullscreen),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
