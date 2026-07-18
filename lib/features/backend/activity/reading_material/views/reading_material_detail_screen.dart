import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fullscreen/flutter_fullscreen.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class ReadingMaterialDetailScreen extends StatefulWidget {
  final Activity activity;
  const ReadingMaterialDetailScreen({super.key, required this.activity});

  @override
  State<ReadingMaterialDetailScreen> createState() => _ReadingMaterialDetailScreenState();
}

class _ReadingMaterialDetailScreenState extends State<ReadingMaterialDetailScreen> with FullScreenListener {
  final isFullscreen = RxBool(false);

  // PDF Controllers
  final PdfViewerController _pdfController = PdfViewerController();
  final GlobalKey<SfPdfViewerState> _pdfViewerKey = GlobalKey();

  // State for Pages & Sizing
  final RxInt _currentPage = 1.obs;
  final RxInt _totalPages = 0.obs;
  final RxDouble _documentAspectRatio = 0.7.obs;
  final TextEditingController _pageInputController = TextEditingController();

  // State for Search
  final RxBool _isSearchActive = false.obs;
  final TextEditingController _searchController = TextEditingController();
  final Rx<PdfTextSearchResult> _searchResult = PdfTextSearchResult().obs;

  // Colorful Soft Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    FullScreen.addListener(this);
    _pageInputController.text = "1";
  }

  @override
  void dispose() {
    FullScreen.removeListener(this);
    _pageInputController.dispose();
    _searchController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    super.dispose();
  }

  @override
  void onFullScreenChanged(bool enabled, SystemUiMode? systemUiMode) {
    isFullscreen.value = enabled;
  }

  void _toggleFullscreen() {
    isFullscreen.value = !isFullscreen.value;
    FullScreen.setFullScreen(isFullscreen.value);
  }

  void _performSearch() {
    if (_searchController.text.isNotEmpty) {
      _searchResult.value = _pdfController.searchText(_searchController.text);
    }
  }

  void _clearSearch() {
    _searchController.clear();
    _isSearchActive.value = false;
    _pdfController.clearSelection();
  }

  void _handlePageInput(String value) {
    int? page = int.tryParse(value);
    if (page != null) {
      if (page < 1) page = 1;
      if (page > _totalPages.value) page = _totalPages.value;
      _pdfController.jumpToPage(page);
      _pageInputController.text = page.toString();
      FocusScope.of(context).unfocus();
    } else {
      _pageInputController.text = _currentPage.value.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Obx(() {
      // 1. FULLSCREEN MODE
      if (isFullscreen.value) {
        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Center(
                child: _buildPdfViewer(bgColor: Colors.black, layoutMode: PdfPageLayoutMode.single),
              ),
              if (_isSearchActive.value)
                Positioned(
                  top: 50,
                  left: 0,
                  right: 0,
                  child: Center(child: SizedBox(width: 400, child: _buildSearchBar(isDark: true))),
                ),
              Positioned(
                bottom: 30,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(50)),
                    child: _buildNavigationRow(isDark: true),
                  ),
                ),
              ),
              Positioned(
                top: 40,
                right: 20,
                child: Row(
                  children: [
                    if (!_isSearchActive.value) _buildCircleButton(icon: Remix.search_line, onTap: () => _isSearchActive.value = true, color: Colors.white.withOpacity(0.2), iconColor: Colors.white),
                    const SizedBox(width: 12),
                    _buildCircleButton(icon: Remix.close_line, onTap: _toggleFullscreen, color: Colors.white.withOpacity(0.2), iconColor: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      // 2. STANDARD COMPACT MODE
      return Scaffold(
        backgroundColor: _scaffoldBg,
        appBar: _buildCompactAppBar(),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          _buildAdaptivePdfContainer(),
                          const SizedBox(height: 20),
                          _buildNotesCard(),
                          const SizedBox(height: 50),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: Icon(Remix.arrow_left_s_line, size: 22, color: _textMain),
      ),
      title: Text(
        "MATERIAL VIEW",
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
      ),
    );
  }

  Widget _buildAdaptivePdfContainer() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Toolbar (Search / Fullscreen)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _primarySoft.withOpacity(0.05),
              border: Border(bottom: BorderSide(color: _borderColor)),
            ),
            child: _isSearchActive.value ? _buildSearchBar() : _buildToolbar(),
          ),

          // PDF Document Viewer
          AspectRatio(
            aspectRatio: _documentAspectRatio.value,
            child: _buildPdfViewer(bgColor: Colors.white, layoutMode: PdfPageLayoutMode.single),
          ),

          // Footer Controls (Pagination)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
              border: Border(top: BorderSide(color: _borderColor)),
            ),
            child: _buildNavigationRow(),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        _buildMiniButton(icon: Remix.search_line, onTap: () => _isSearchActive.value = true, tooltip: "Find in document"),
        const SizedBox(width: 8),
        _buildMiniButton(icon: Remix.fullscreen_line, onTap: _toggleFullscreen, tooltip: "Fullscreen"),
      ],
    );
  }

  Widget _buildSearchBar({bool isDark = false}) {
    final textColor = isDark ? Colors.white : _textMain;
    return Row(
      children: [
        IconButton(
          icon: Icon(Remix.arrow_left_line, color: textColor, size: 18),
          onPressed: _clearSearch,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _searchController,
            style: TextStyle(color: textColor, fontSize: 12),
            decoration: InputDecoration(
              hintText: "Find...",
              hintStyle: TextStyle(color: _textSub, fontSize: 12),
              border: InputBorder.none,
              isDense: true,
            ),
            onSubmitted: (_) => _performSearch(),
            textInputAction: TextInputAction.search,
          ),
        ),
        IconButton(
          icon: Icon(Remix.search_line, color: textColor, size: 18),
          onPressed: _performSearch,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
        if (_searchResult.value.hasResult) ...[
          Container(height: 14, width: 1, color: _borderColor, margin: const EdgeInsets.symmetric(horizontal: 8)),
          IconButton(
            icon: Icon(Remix.arrow_up_s_line, color: textColor, size: 18),
            onPressed: () => _searchResult.value.previousInstance(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Remix.arrow_down_s_line, color: textColor, size: 18),
            onPressed: () => _searchResult.value.nextInstance(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 8),
          Text(
            "${_searchResult.value.currentInstanceIndex} / ${_searchResult.value.totalInstanceCount}",
            style: TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ],
    );
  }

  Widget _buildPdfViewer({required Color bgColor, required PdfPageLayoutMode layoutMode}) {
    return SfPdfViewer.network(
      widget.activity.lessonDocumentUrl ?? '',
      key: _pdfViewerKey,
      controller: _pdfController,
      pageLayoutMode: layoutMode,
      enableDoubleTapZooming: true,
      onDocumentLoaded: (PdfDocumentLoadedDetails details) {
        _totalPages.value = details.document.pages.count;
        final Size pageSize = details.document.pages[0].size;
        if (pageSize.height > 0) {
          _documentAspectRatio.value = pageSize.width / pageSize.height;
        }
      },
      onPageChanged: (PdfPageChangedDetails details) {
        _currentPage.value = details.newPageNumber;
        _pageInputController.text = details.newPageNumber.toString();
      },
    );
  }

  Widget _buildNavigationRow({bool isDark = false}) {
    final color = isDark ? Colors.white : _textMain;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: () => _pdfController.previousPage(),
          icon: Icon(Remix.arrow_left_s_line, color: color, size: 18),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        ),
        const SizedBox(width: 12),
        Text(
          "Page ",
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w500),
        ),
        SizedBox(
          width: 30,
          child: TextField(
            controller: _pageInputController,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 11),
            decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 4), border: UnderlineInputBorder()),
            onSubmitted: _handlePageInput,
          ),
        ),
        Text(
          " / ${_totalPages.value}",
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w500),
        ),
        const SizedBox(width: 12),
        IconButton(
          onPressed: () => _pdfController.nextPage(),
          icon: Icon(Remix.arrow_right_s_line, color: color, size: 18),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        ),
      ],
    );
  }

  Widget _buildNotesCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.activity.title,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 12),
          Text(
            widget.activity.lessonNote ?? 'No description available.',
            style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleButton({required IconData icon, required VoidCallback onTap, required Color color, required Color iconColor}) {
    return Material(
      color: color,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Icon(icon, color: iconColor, size: 18),
        ),
      ),
    );
  }

  Widget _buildMiniButton({required IconData icon, required VoidCallback onTap, required String tooltip}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: _textSub.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, size: 16, color: _textMain),
      ),
    );
  }
}
