import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/public_ebook_controller.dart';

class PublicEbookScreen extends StatefulWidget {
  const PublicEbookScreen({super.key});

  @override
  State<PublicEbookScreen> createState() => _PublicEbookScreenState();
}

class _PublicEbookScreenState extends State<PublicEbookScreen> {
  late final PublicEbookController controller;
  final ScrollController _scrollController = ScrollController();

  final Color _primarySoft = const Color(0xFF059669);

  @override
  void initState() {
    super.initState();
    controller = Get.put(PublicEbookController());

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
        if (!controller.isFetchingMore.value && controller.hasMore.value) {
          controller.fetchEbooks(isRefresh: false);
        }
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    Get.delete<PublicEbookController>();
    super.dispose();
  }

  String _fmt(num? value) {
    if (value == null) return '0';
    return value.toStringAsFixed(0).replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), '.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Perpustakaan E-Book', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        elevation: 0,
        centerTitle: false,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
              border: isDesktop ? Border.all(color: theme.dividerColor.withOpacity(0.08), width: 1) : null,
              boxShadow: isDesktop
                  ? [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ]
                  : null,
            ),
            child: ClipRRect(
              borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
              child: isDesktop ? _buildDesktopLayout() : _buildMobileLayout(),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // DESKTOP LAYOUT (CANVA SIDEBAR + COMPACT SEARCH + 3 COLUMNS GRID)
  // ===========================================================================
  Widget _buildDesktopLayout() {
    final theme = Theme.of(context);

    return Column(
      children: [
        // Top Header Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.08))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Katalog E-Book',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Obx(
                    () => Text(
                      '${controller.ebookList.length} buku ditampilkan',
                      style: TextStyle(fontSize: 11, color: theme.disabledColor),
                    ),
                  ),
                ],
              ),
              _buildCompactSearchField(width: 300),
            ],
          ),
        ),

        // Body: Sidebar Canva + Main Grid
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 🔹 Canva-Style Sidebar Kiri (Width 220)
              Container(
                width: 220,
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor.withOpacity(0.4),
                  border: Border(right: BorderSide(color: theme.dividerColor.withOpacity(0.08))),
                ),
                child: _buildCanvaDesktopSidebar(),
              ),

              // 🔹 Main Ebook Grid
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => controller.fetchEbooks(isRefresh: true),
                  color: _primarySoft,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildActiveFilterChipsBar(),
                        _buildGridContent(crossAxisCount: 3),
                        _buildBottomLoading(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCanvaDesktopSidebar() {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      physics: const BouncingScrollPhysics(),
      children: [
        _sidebarSectionTitle('AKSES & PERPUSTAKAAN'),
        const SizedBox(height: 6),
        Obx(
          () => Column(
            children: [
              _canvaSidebarTile(
                title: 'Semua Buku',
                icon: Remix.apps_2_line,
                isSelected: controller.selectedFilter.value == 'all',
                onTap: () => controller.applyFilter('all'),
              ),
              // 🔹 Menu Buku Saya (Hanya tampil jika user login)
              if (controller.userId != null)
                _canvaSidebarTile(
                  title: 'Buku Saya',
                  icon: Remix.bookmark_3_line,
                  isSelected: controller.selectedFilter.value == 'my_books',
                  onTap: () => controller.applyFilter('my_books'),
                  badgeCount: controller.userReadersMap.length,
                ),
              _canvaSidebarTile(
                title: 'Buku Gratis',
                icon: Remix.gift_line,
                isSelected: controller.selectedFilter.value == 'free',
                onTap: () => controller.applyFilter('free'),
              ),
              _canvaSidebarTile(
                title: 'Akses Premium',
                icon: Remix.vip_crown_2_line,
                isSelected: controller.selectedFilter.value == 'premium',
                onTap: () => controller.applyFilter('premium'),
                activeColor: const Color(0xFFD97706),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
        Divider(height: 1, color: theme.dividerColor.withOpacity(0.08)),
        const SizedBox(height: 18),

        _sidebarSectionTitle('KATEGORI'),
        const SizedBox(height: 6),
        Obx(
          () => Column(
            children: [
              _canvaSidebarTile(
                title: 'Semua Kategori',
                icon: Remix.book_3_line,
                isSelected: controller.selectedCategoryId.value == 'all',
                onTap: () => controller.selectCategory('all'),
              ),
              ...controller.categories.map((c) {
                final isSelected = controller.selectedCategoryId.value == c.id;
                return _canvaSidebarTile(
                  title: c.name,
                  icon: Remix.bookmark_line,
                  isSelected: isSelected,
                  onTap: () => controller.selectCategory(c.id),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sidebarSectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: Theme.of(context).disabledColor,
        ),
      ),
    );
  }

  Widget _canvaSidebarTile({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    Color? activeColor,
    int? badgeCount,
  }) {
    final theme = Theme.of(context);
    final color = activeColor ?? _primarySoft;

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected ? color : theme.disabledColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? color : theme.colorScheme.onSurface.withOpacity(0.85),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (badgeCount != null && badgeCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isSelected ? color : theme.disabledColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.7),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // MOBILE LAYOUT
  // ===========================================================================
  Widget _buildMobileLayout() {
    return RefreshIndicator(
      onRefresh: () async => controller.fetchEbooks(isRefresh: true),
      color: _primarySoft,
      child: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: _buildCompactSearchField()),
                      const SizedBox(width: 8),
                      _buildMobileFilterButton(),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildActiveFilterChipsBar(),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            sliver: SliverToBoxAdapter(
              child: _buildGridContent(crossAxisCount: 2),
            ),
          ),
          SliverToBoxAdapter(
            child: _buildBottomLoading(),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileFilterButton() {
    final theme = Theme.of(context);

    return Obx(() {
      final count = controller.activeFilterCount;
      final bool hasActive = count > 0;

      return InkWell(
        onTap: _showMobileFilterBottomSheet,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: hasActive ? _primarySoft : theme.cardColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasActive ? _primarySoft : theme.dividerColor.withOpacity(0.1),
            ),
            boxShadow: hasActive
                ? [
                    BoxShadow(color: _primarySoft.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 2)),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Icon(
                Remix.filter_3_line,
                size: 16,
                color: hasActive ? Colors.white : theme.colorScheme.onSurface,
              ),
              const SizedBox(width: 6),
              Text(
                'Filter',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: hasActive ? Colors.white : theme.colorScheme.onSurface,
                ),
              ),
              if (hasActive) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: Text(
                    '$count',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: _primarySoft),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    });
  }

  void _showMobileFilterBottomSheet() {
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Filter & Kategori',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface),
                  ),
                  TextButton(
                    onPressed: () {
                      controller.resetFilters();
                      Navigator.pop(ctx);
                    },
                    child: const Text(
                      'Reset',
                      style: TextStyle(fontSize: 12, color: Colors.redAccent, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Filter Tipe Akses
              Text(
                'TIPE AKSES & PERPUSTAKAAN',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: theme.disabledColor, letterSpacing: 0.5),
              ),
              const SizedBox(height: 8),
              Obx(
                () => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _filterPill(label: 'Semua Buku', isSelected: controller.selectedFilter.value == 'all', onTap: () => controller.applyFilter('all')),
                    if (controller.userId != null)
                      _filterPill(
                        label: 'Buku Saya (${controller.userReadersMap.length})',
                        isSelected: controller.selectedFilter.value == 'my_books',
                        onTap: () => controller.applyFilter('my_books'),
                      ),
                    _filterPill(label: 'Buku Gratis', isSelected: controller.selectedFilter.value == 'free', onTap: () => controller.applyFilter('free')),
                    _filterPill(label: 'Akses Premium', isSelected: controller.selectedFilter.value == 'premium', onTap: () => controller.applyFilter('premium'), activeColor: const Color(0xFFD97706)),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Filter Kategori
              Text(
                'KATEGORI BUKU',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: theme.disabledColor, letterSpacing: 0.5),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Obx(
                    () => Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _filterPill(label: 'Semua Kategori', isSelected: controller.selectedCategoryId.value == 'all', onTap: () => controller.selectCategory('all')),
                        ...controller.categories.map(
                          (c) => _filterPill(label: c.name, isSelected: controller.selectedCategoryId.value == c.id, onTap: () => controller.selectCategory(c.id)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primarySoft,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  child: const Text('Terapkan Filter', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _filterPill({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    Color? activeColor,
  }) {
    final theme = Theme.of(context);
    final color = activeColor ?? _primarySoft;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? color : theme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color : theme.dividerColor.withOpacity(0.12),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _buildCompactSearchField({double? width}) {
    final theme = Theme.of(context);

    return Container(
      width: width,
      height: 40,
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
      ),
      child: TextField(
        controller: controller.searchController,
        onSubmitted: controller.onSearch,
        style: const TextStyle(fontSize: 12),
        decoration: InputDecoration(
          hintText: 'Cari judul, penulis, materi...',
          hintStyle: TextStyle(fontSize: 11, color: theme.disabledColor),
          prefixIcon: const Icon(EvaIcons.searchOutline, size: 16),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          isDense: true,
          suffixIcon: controller.searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Remix.close_circle_fill, size: 14),
                  onPressed: () {
                    controller.searchController.clear();
                    controller.onSearch('');
                  },
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildActiveFilterChipsBar() {
    return Obx(() {
      final catActive = controller.selectedCategoryId.value != 'all';
      final filterActive = controller.selectedFilter.value != 'all';

      if (!catActive && !filterActive) return const SizedBox.shrink();

      String filterText = '';
      if (controller.selectedFilter.value == 'my_books') filterText = 'Buku Saya';
      if (controller.selectedFilter.value == 'free') filterText = 'Buku Gratis';
      if (controller.selectedFilter.value == 'premium') filterText = 'Akses Premium';

      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Filter Aktif:', style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
            if (filterActive)
              _activeChip(
                label: filterText,
                onRemove: () => controller.applyFilter('all'),
              ),
            if (catActive)
              _activeChip(
                label: controller.selectedCategoryName,
                onRemove: () => controller.selectCategory('all'),
              ),
            InkWell(
              onTap: controller.resetFilters,
              child: const Text(
                'Hapus Semua',
                style: TextStyle(fontSize: 11, color: Colors.redAccent, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _activeChip({required String label, required VoidCallback onRemove}) {
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 6, top: 4, bottom: 4),
      decoration: BoxDecoration(
        color: _primarySoft.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primarySoft.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _primarySoft),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: onRemove,
            child: Icon(Remix.close_line, size: 13, color: _primarySoft),
          ),
        ],
      ),
    );
  }

  Widget _buildGridContent({required int crossAxisCount}) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return const Padding(
          padding: EdgeInsets.all(50),
          child: Center(child: LoadingAnimationWidget()),
        );
      }

      if (controller.ebookList.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(50),
          alignment: Alignment.center,
          child: Column(
            children: [
              Icon(Remix.book_open_line, size: 40, color: Theme.of(context).disabledColor.withOpacity(0.4)),
              const SizedBox(height: 10),
              Text(
                controller.selectedFilter.value == 'my_books' ? 'Anda belum memiliki riwayat membaca buku.' : 'Tidak ada e-book yang ditemukan.',
                style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
              ),
            ],
          ),
        );
      }

      return StaggeredGrid.count(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        children: controller.ebookList.map((item) => _buildEbookCard(item)).toList(),
      );
    });
  }

  Widget _buildBottomLoading() {
    return Obx(() {
      if (controller.isFetchingMore.value) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: LoadingAnimationWidget()),
        );
      }
      return const SizedBox(height: 30);
    });
  }

  // ===========================================================================
  // EBOOK CARD (DENGAN INDIKATOR PROGRES BACA DARI TOP COLLECTION)
  // ===========================================================================
  Widget _buildEbookCard(PublicEbookModel item) {
    final theme = Theme.of(context);

    return Obx(() {
      // 🔹 Ambil status membaca pengguna secara real-time dari map
      final relation = controller.userReadersMap[item.id];
      final bool hasReadProgress = relation != null && relation.progressPercentage > 0;

      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('${AppUrl.explore}/ebook?id=${item.id}'),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    AspectRatio(
                      aspectRatio: 3 / 4,
                      child: ImageWidget(
                        imageUrl: item.coverImage,
                        borderRadius: 14,
                        initial: 'Buku',
                        bgColor: _primarySoft.withOpacity(0.06),
                      ),
                    ),
                    if (item.format != null && item.format!.isNotEmpty)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.65),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.format!.toUpperCase(),
                            style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    if (item.isPremium == true)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD97706),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Remix.vip_crown_2_fill, size: 9, color: Colors.white),
                              SizedBox(width: 3),
                              Text(
                                'PREMIUM',
                                style: TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title ?? 'Untitled',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.author ?? 'Unknown Author',
                        style: TextStyle(fontSize: 10, color: theme.disabledColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      // 🔹 Indikator Progres Membaca Pengguna (Jika Ada)
                      if (hasReadProgress) ...[
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Hal. ${relation.currentPage}',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: _primarySoft),
                            ),
                            Text(
                              '${relation.progressPercentage.toStringAsFixed(0)}%',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: _primarySoft),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: (relation.progressPercentage / 100).clamp(0.0, 1.0),
                            minHeight: 3,
                            backgroundColor: _primarySoft.withOpacity(0.15),
                            valueColor: AlwaysStoppedAnimation<Color>(_primarySoft),
                          ),
                        ),
                      ],

                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            item.isFree == true ? 'GRATIS' : 'Rp ${_fmt(item.price)}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: _primarySoft,
                            ),
                          ),
                          if ((item.averageRating ?? 0) > 0)
                            Row(
                              children: [
                                const Icon(Remix.star_fill, size: 10, color: Color(0xFFF59E0B)),
                                const SizedBox(width: 2),
                                Text(
                                  item.averageRating!.toStringAsFixed(1),
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
