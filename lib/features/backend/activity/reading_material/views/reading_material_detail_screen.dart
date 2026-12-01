import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fullscreen/flutter_fullscreen.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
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

  late final PdfViewerController _pdfController;
  PdfViewerController? _fsPdfController;

  final RxInt _currentPage = 1.obs;
  final RxInt _totalPages = 0.obs;
  final RxDouble _documentAspectRatio = 0.72.obs;
  final RxDouble _zoomLevel = 1.0.obs;
  final TextEditingController _pageInputController = TextEditingController();

  final RxBool _isSearchActive = false.obs;
  final TextEditingController _searchController = TextEditingController();
  final Rx<PdfTextSearchResult> _searchResult = PdfTextSearchResult().obs;

  final Color _primarySoft = const Color(0xFF6366F1);
  final Color _cyanSoft = const Color(0xFF06B6D4);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    FullScreen.addListener(this);
    _pdfController = PdfViewerController();
    _pageInputController.text = "1";

    Future.delayed(const Duration(milliseconds: 300), () {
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
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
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
    if (page != null && _totalPages.value > 0) {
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
    final double hPadding = isDesktop ? 32.0 : 18.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      // No AppBar or Back Button — handled seamlessly by ActivityDetailWrapper
      body: Obx(() {
        if (_firstLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.fromLTRB(
                isDesktop ? 24 : 0,
                isDesktop ? 16 : 0,
                isDesktop ? 24 : 0,
                0,
              ),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverList(
                      delegate: SliverChildListDelegate([
                        _buildPdfViewerContainer(isDesktop),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            hPadding,
                            18,
                            hPadding,
                            90,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildFuturisticControls(),
                              const SizedBox(height: 20),
                              _buildFuturisticInfoSection(isDesktop),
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
      aspectRatio: _documentAspectRatio.value == 0 ? 0.72 : _documentAspectRatio.value,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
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
                  key: ValueKey(widget.activity.id),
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
              top: 14,
              right: 14,
              left: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_isSearchActive.value)
                    Expanded(child: _buildFloatingSearchBar())
                  else
                    _buildFloatingButton(
                      Remix.search_line,
                      () => _isSearchActive.value = true,
                    ),
                  if (!_isSearchActive.value) ...[
                    const SizedBox(width: 8),
                    _buildFloatingButton(
                      Remix.fullscreen_line,
                      _toggleFullscreen,
                    ),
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
      color: Colors.black.withOpacity(0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.white.withOpacity(0.12)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9.0),
          child: Icon(icon, color: Colors.white.withOpacity(0.92), size: 18),
        ),
      ),
    );
  }

  Widget _buildFloatingSearchBar() {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.75),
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
                hintStyle: TextStyle(
                  color: Colors.white.withOpacity(0.5),
                  fontSize: 13,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
              onSubmitted: (_) => _performSearch(),
              textInputAction: TextInputAction.search,
            ),
          ),
          if (_searchResult.value.hasResult) ...[
            Container(
              height: 14,
              width: 1,
              color: Colors.white.withOpacity(0.3),
              margin: const EdgeInsets.symmetric(horizontal: 10),
            ),
            Text(
              "${_searchResult.value.currentInstanceIndex} / ${_searchResult.value.totalInstanceCount}",
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: () => _searchResult.value.previousInstance(),
              child: const Icon(
                Remix.arrow_up_s_line,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => _searchResult.value.nextInstance(),
              child: const Icon(
                Remix.arrow_down_s_line,
                color: Colors.white,
                size: 20,
              ),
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
            border: Border.all(color: _primarySoft.withOpacity(0.2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppHelper.translate("page_label").toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: _primarySoft,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 28,
                child: TextField(
                  controller: _pageInputController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _primarySoft,
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                  ),
                  onSubmitted: _handlePageInput,
                ),
              ),
              Text(
                '${AppHelper.translate("of_label").toUpperCase()} ${_totalPages.value}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: _primarySoft,
                  letterSpacing: 1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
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

  Widget _buildFuturisticInfoSection(bool isDesktop) {
    final hasNotes = widget.activity.lessonNote != null && widget.activity.lessonNote!.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Divider(height: 1, color: _borderColor),
        const SizedBox(height: 18),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: _cyanSoft.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _cyanSoft.withOpacity(0.2)),
              ),
              child: Icon(Remix.file_text_line, color: _cyanSoft, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.activity.title,
                style: TextStyle(
                  fontSize: isDesktop ? 20 : 17,
                  fontWeight: FontWeight.w800,
                  color: _textMain,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _scaffoldBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderColor),
          ),
          child: Text(
            hasNotes ? widget.activity.lessonNote!.trim() : AppHelper.translate("no_description_available"),
            style: TextStyle(
              fontSize: 13,
              height: 1.6,
              color: _textSub,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFullscreenMode(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: _documentAspectRatio.value == 0 ? 0.72 : _documentAspectRatio.value,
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
                  color: Colors.black.withOpacity(0.75),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Remix.arrow_left_s_line,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: _previousPage,
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Obx(
                        () => Text(
                          '${AppHelper.translate("page_label").toUpperCase()} ${_currentPage.value} ${AppHelper.translate("of_label").toUpperCase()} ${_totalPages.value}',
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
                      icon: const Icon(
                        Remix.arrow_right_s_line,
                        color: Colors.white,
                        size: 20,
                      ),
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
                  _buildFloatingButton(
                    Remix.search_line,
                    () => _isSearchActive.value = true,
                  ),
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
