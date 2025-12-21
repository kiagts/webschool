import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fullscreen/flutter_fullscreen.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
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
  final RxDouble _documentAspectRatio = 0.7.obs; // Defaults to A4 ratio
  final TextEditingController _pageInputController = TextEditingController();

  // State for Search
  final RxBool _isSearchActive = false.obs;
  final TextEditingController _searchController = TextEditingController();
  final Rx<PdfTextSearchResult> _searchResult = PdfTextSearchResult().obs;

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

  // --- Search Logic ---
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

  // --- Page Input Logic ---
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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Obx(() {
      // 1. FULLSCREEN MODE
      if (isFullscreen.value) {
        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              // PDF Viewer Centered
              Center(
                child: _buildPdfViewer(
                  context,
                  bgColor: Colors.black,
                  layoutMode: PdfPageLayoutMode.single,
                ),
              ),

              // Search Overlay (Top Center)
              if (_isSearchActive.value)
                Positioned(
                  top: 50,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: SizedBox(
                      width: 400,
                      child: _buildSearchBar(context, isDark: true),
                    ),
                  ),
                ),

              // Navigation Controls (Bottom Center)
              Positioned(
                bottom: 30,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey[900],
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: _buildNavigationRow(context, isDark: true),
                  ),
                ),
              ),

              // Top Right Action Buttons (Close / Search)
              Positioned(
                top: 40,
                right: 20,
                child: Row(
                  children: [
                    if (!_isSearchActive.value)
                      _buildCircleButton(
                        icon: Remix.search_line,
                        onTap: () => _isSearchActive.value = true,
                        color: Colors.white.withOpacity(0.2),
                        iconColor: Colors.white,
                      ),
                    const SizedBox(width: 12),
                    _buildCircleButton(
                      icon: Remix.close_line,
                      onTap: _toggleFullscreen,
                      color: Colors.white.withOpacity(0.2),
                      iconColor: Colors.white,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      // 2. STANDARD MODE
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverAppBar(
              expandedHeight: 60.0,
              floating: true,
              pinned: false,
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: BackButton(color: colorScheme.onSurface),
              centerTitle: true,
              title: Text(
                "Material View",
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: ResponsiveBuilder.isDesktop(context) ? 1000 : double.infinity,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: kSpacing),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center, // Horizontal Center
                      children: [
                        // PDF Container
                        _buildAdaptivePdfContainer(context),

                        const SizedBox(height: 16),

                        // Navigation Bar (Centered)
                        Center(child: _buildControlBar(context)),

                        const SizedBox(height: 30),

                        // Notes (Left Aligned text inside)
                        _buildNotesCard(context, theme, colorScheme),

                        const SizedBox(height: 50),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  // --- WIDGETS ---

  Widget _buildAdaptivePdfContainer(BuildContext context) {
    return Obx(
      () => SizedBox(
        width: double.infinity,
        child: AspectRatio(
          aspectRatio: _documentAspectRatio.value,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // The Viewer
                _buildPdfViewer(context, bgColor: Colors.white, layoutMode: PdfPageLayoutMode.single),

                // Top Bar Overlay (Search + Fullscreen)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _isSearchActive.value
                      ? _buildSearchBar(context) // Shows Search Bar
                      : _buildToolbar(context), // Shows standard buttons
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.black.withOpacity(0.05), Colors.transparent],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          _buildMiniButton(
            context,
            icon: Remix.search_line,
            onTap: () => _isSearchActive.value = true,
            tooltip: "Find in document",
          ),
          const SizedBox(width: 8),
          _buildMiniButton(
            context,
            icon: Remix.fullscreen_line,
            onTap: _toggleFullscreen,
            tooltip: "Fullscreen",
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context, {bool isDark = false}) {
    final bgColor = isDark ? Colors.grey[800]! : Theme.of(context).cardColor;
    final textColor = isDark ? Colors.white : Theme.of(context).textTheme.bodyMedium?.color;

    return Container(
      color: bgColor,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Remix.arrow_left_line, color: textColor),
            onPressed: _clearSearch,
            tooltip: "Close Search",
          ),
          Expanded(
            child: TextField(
              controller: _searchController,
              style: TextStyle(color: Colors.black38),
              decoration: InputDecoration(
                hintText: "Find...",
                hintStyle: TextStyle(color: Colors.black38),
                border: InputBorder.none,
              ),
              onSubmitted: (_) => _performSearch(),
              textInputAction: TextInputAction.search,
            ),
          ),
          IconButton(
            icon: Icon(Remix.search_line, color: textColor),
            onPressed: _performSearch,
            tooltip: "Search",
          ),
          // Search Navigation arrows
          if (_searchResult.value.hasResult) ...[
            Container(height: 20, width: 1, color: Colors.grey),
            IconButton(
              icon: Icon(Remix.arrow_up_s_line, color: textColor),
              onPressed: () => _searchResult.value.previousInstance(),
              tooltip: "Previous Match",
            ),
            IconButton(
              icon: Icon(Remix.arrow_down_s_line, color: textColor),
              onPressed: () => _searchResult.value.nextInstance(),
              tooltip: "Next Match",
            ),
            Text(
              "${_searchResult.value.currentInstanceIndex} / ${_searchResult.value.totalInstanceCount}",
              style: TextStyle(color: textColor, fontSize: 12),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildPdfViewer(BuildContext context, {required Color bgColor, required PdfPageLayoutMode layoutMode}) {
    // NUCLEAR OPTION: Override ScrollbarTheme to be transparent and 0 width
    // This forces the horizontal scrollbar to disappear visually even if it exists logic-wise.
    return SfPdfViewer.network(
      widget.activity.lessonDocumentUrl ?? '',
      key: _pdfViewerKey,
      controller: _pdfController,
      pageLayoutMode: layoutMode,
      enableDoubleTapZooming: true,

      // Disable Syncfusion internal scroll indicators
      // canShowScrollHead: false,
      // canShowScrollStatus: false,
      onDocumentLoaded: (PdfDocumentLoadedDetails details) {
        _totalPages.value = details.document.pages.count;

        // Calculate Aspect Ratio from the first page size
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

  Widget _buildControlBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(50), // Pill shape
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 2))],
      ),
      child: _buildNavigationRow(context),
    );
  }

  Widget _buildNavigationRow(BuildContext context, {bool isDark = false}) {
    final color = isDark ? Colors.white : Theme.of(context).colorScheme.onSurface;

    return Row(
      mainAxisSize: MainAxisSize.min, // Shrink to fit content (Centers it)
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: () => _pdfController.previousPage(),
          icon: Icon(Remix.arrow_left_s_line, color: color),
          tooltip: "Previous",
        ),

        const SizedBox(width: 12),

        Text(
          "Page ",
          style: TextStyle(color: color, fontWeight: FontWeight.w500),
        ),
        SizedBox(
          width: 30,
          child: TextField(
            controller: _pageInputController,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600, fontSize: 12),
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              border: UnderlineInputBorder(),
            ),
            onSubmitted: _handlePageInput,
          ),
        ),
        Text(
          " / ${_totalPages.value}",
          style: TextStyle(color: color, fontWeight: FontWeight.w500),
        ),

        const SizedBox(width: 12),

        IconButton(
          onPressed: () => _pdfController.nextPage(),
          icon: Icon(Remix.arrow_right_s_line, color: color),
          tooltip: "Next",
        ),
      ],
    );
  }

  Widget _buildNotesCard(BuildContext context, ThemeData theme, ColorScheme colorScheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.onSurface.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.activity.title,
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1, color: theme.dividerColor),
          ),
          Text(
            widget.activity.lessonNote ?? 'No description available.',
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.6,
              color: colorScheme.onSurface.withOpacity(0.8),
            ),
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
          padding: const EdgeInsets.all(10.0),
          child: Icon(icon, color: iconColor, size: 20),
        ),
      ),
    );
  }

  Widget _buildMiniButton(BuildContext context, {required IconData icon, required VoidCallback onTap, required String tooltip}) {
    return Container(
      margin: const EdgeInsets.only(left: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor.withOpacity(0.8),
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)],
      ),
      child: IconButton(
        icon: Icon(icon, size: 18),
        onPressed: onTap,
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
