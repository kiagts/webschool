import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/public_competition_controller.dart';

class PublicCompetitionScreen extends StatefulWidget {
  const PublicCompetitionScreen({super.key});

  @override
  State<PublicCompetitionScreen> createState() => _PublicCompetitionScreenState();
}

class _PublicCompetitionScreenState extends State<PublicCompetitionScreen> {
  late final PublicCompetitionController controller;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(PublicCompetitionController());

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
        if (!controller.isFetchingMore.value && controller.hasMore.value) {
          controller.fetchCompetitions(isRefresh: false);
        }
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    Get.delete<PublicCompetitionController>();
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
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Kompetisi & Lomba',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        elevation: 0,
        centerTitle: false,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000), // 🔹 Max Width 1000px Desktop
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
              border: isDesktop ? Border.all(color: theme.dividerColor.withOpacity(0.12), width: 1) : null,
              boxShadow: isDesktop
                  ? [
                      BoxShadow(
                        color: isDark ? Colors.black.withOpacity(0.3) : theme.primaryColor.withOpacity(0.04),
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
                    'Jelajahi Kompetisi',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Obx(
                    () => Text(
                      '${controller.competitionList.length} kompetisi tersedia',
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
                  color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                  border: Border(right: BorderSide(color: theme.dividerColor.withOpacity(0.08))),
                ),
                child: _buildCanvaDesktopSidebar(),
              ),

              // 🔹 Main Competitions Area
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => controller.fetchCompetitions(isRefresh: true),
                  color: theme.primaryColor,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildActiveFilterChipsBar(),
                        _buildGridContent(crossAxisCount: 3), // Desktop 3 Kolom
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
        _sidebarSectionTitle('BIAYA & AKSES'),
        const SizedBox(height: 6),
        Obx(
          () => Column(
            children: [
              _canvaSidebarTile(
                title: 'Semua Kompetisi',
                icon: Remix.apps_2_line,
                isSelected: controller.selectedFilter.value == 'all',
                onTap: () => controller.applyFilter('all'),
              ),
              _canvaSidebarTile(
                title: 'Kompetisi Gratis',
                icon: Remix.gift_line,
                isSelected: controller.selectedFilter.value == 'free',
                onTap: () => controller.applyFilter('free'),
                activeColor: AppTheme.successColor,
              ),
              _canvaSidebarTile(
                title: 'Eksklusif Premium',
                icon: Remix.vip_crown_2_line,
                isSelected: controller.selectedFilter.value == 'premium',
                onTap: () => controller.applyFilter('premium'),
                activeColor: AppTheme.orange,
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
        Divider(height: 1, color: theme.dividerColor.withOpacity(0.08)),
        const SizedBox(height: 18),

        _sidebarSectionTitle('URUTKAN BERDASARKAN'),
        const SizedBox(height: 6),
        Obx(
          () => Column(
            children: [
              _canvaSidebarTile(
                title: 'Paling Baru',
                icon: Remix.time_line,
                isSelected: controller.selectedSort.value == 'newest',
                onTap: () => controller.applySort('newest'),
              ),
              _canvaSidebarTile(
                title: 'Paling Populer',
                icon: Remix.fire_line,
                isSelected: controller.selectedSort.value == 'popular',
                onTap: () => controller.applySort('popular'),
                activeColor: theme.colorScheme.secondary, // 🔹 Menggunakan theme.colorScheme.secondary
              ),
              _canvaSidebarTile(
                title: 'Hadiah Terbesar',
                icon: Remix.trophy_line,
                isSelected: controller.selectedSort.value == 'prize',
                onTap: () => controller.applySort('prize'),
                activeColor: AppTheme.orange,
              ),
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
  }) {
    final theme = Theme.of(context);
    final active = activeColor ?? theme.primaryColor;

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: isSelected ? active.withOpacity(0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected ? active : theme.disabledColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? active : theme.colorScheme.onSurface.withOpacity(0.85),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // MOBILE LAYOUT (SEARCH BERJAJAR DENGAN TOMBOL FILTER -> BOTTOMSHEET)
  // ===========================================================================
  Widget _buildMobileLayout() {
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async => controller.fetchCompetitions(isRefresh: true),
      color: theme.primaryColor,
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
              child: _buildGridContent(crossAxisCount: 2), // Mobile 2 Kolom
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
            color: hasActive ? theme.primaryColor : theme.cardColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasActive ? theme.primaryColor : theme.dividerColor.withOpacity(0.12),
            ),
            boxShadow: hasActive
                ? [
                    BoxShadow(color: theme.primaryColor.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 2)),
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
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: Text(
                    '$count',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: theme.primaryColor),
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
                    'Filter & Pengurutan',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface),
                  ),
                  TextButton(
                    onPressed: () {
                      controller.resetFilters();
                      Navigator.pop(ctx);
                    },
                    child: Text(
                      'Reset',
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.error, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              Text(
                'BIAYA & AKSES',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: theme.disabledColor, letterSpacing: 0.5),
              ),
              const SizedBox(height: 8),
              Obx(
                () => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _filterPill(label: 'Semua Akses', isSelected: controller.selectedFilter.value == 'all', onTap: () => controller.applyFilter('all')),
                    _filterPill(label: 'Gratis', isSelected: controller.selectedFilter.value == 'free', onTap: () => controller.applyFilter('free'), activeColor: AppTheme.successColor),
                    _filterPill(label: 'Eksklusif Premium', isSelected: controller.selectedFilter.value == 'premium', onTap: () => controller.applyFilter('premium'), activeColor: AppTheme.orange),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              Text(
                'URUTKAN BERDASARKAN',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: theme.disabledColor, letterSpacing: 0.5),
              ),
              const SizedBox(height: 8),
              Obx(
                () => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _filterPill(label: 'Paling Baru', isSelected: controller.selectedSort.value == 'newest', onTap: () => controller.applySort('newest')),
                    _filterPill(label: 'Paling Populer', isSelected: controller.selectedSort.value == 'popular', onTap: () => controller.applySort('popular'), activeColor: theme.colorScheme.secondary),
                    _filterPill(label: 'Hadiah Terbesar', isSelected: controller.selectedSort.value == 'prize', onTap: () => controller.applySort('prize'), activeColor: AppTheme.orange),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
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
    final active = activeColor ?? theme.primaryColor;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? active : theme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? active : theme.dividerColor.withOpacity(0.12),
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

  // ===========================================================================
  // SHARED UI HELPERS DENGAN APPDECORATION
  // ===========================================================================
  Widget _buildCompactSearchField({double? width}) {
    final theme = Theme.of(context);

    return SizedBox(
      width: width,
      height: 40,
      child: TextField(
        controller: controller.searchController,
        onSubmitted: controller.onSearch,
        style: AppDecoration.inputTextStyle(context), // 🔹 Menggunakan AppDecoration input text style
        decoration:
            AppDecoration.customInputDecoration(
              context,
              hintText: 'Cari kompetisi, lomba, olimpiade...',
              prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: theme.disabledColor),
              borderRadius: 10,
              bgColor: theme.scaffoldBackgroundColor.withOpacity(0.6),
              suffixIcon: controller.searchController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(Remix.close_circle_fill, size: 14, color: theme.disabledColor),
                      onPressed: () {
                        controller.searchController.clear();
                        controller.onSearch('');
                      },
                    )
                  : null,
            ).copyWith(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
      ),
    );
  }

  Widget _buildActiveFilterChipsBar() {
    final theme = Theme.of(context);

    return Obx(() {
      final filterActive = controller.selectedFilter.value != 'all';
      final sortActive = controller.selectedSort.value != 'newest';

      if (!filterActive && !sortActive) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Filter Aktif:', style: TextStyle(fontSize: 11, color: theme.disabledColor)),
            if (filterActive)
              _activeChip(
                label: controller.selectedFilter.value == 'free' ? 'Kompetisi Gratis' : 'Eksklusif Premium',
                onRemove: () => controller.applyFilter('all'),
              ),
            if (sortActive)
              _activeChip(
                label: controller.currentSortLabel,
                onRemove: () => controller.applySort('newest'),
              ),
            InkWell(
              onTap: controller.resetFilters,
              child: Text(
                'Hapus Semua',
                style: TextStyle(fontSize: 11, color: theme.colorScheme.error, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _activeChip({required String label, required VoidCallback onRemove}) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.only(left: 10, right: 6, top: 4, bottom: 4),
      decoration: BoxDecoration(
        color: theme.primaryColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.primaryColor.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: theme.primaryColor),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: onRemove,
            child: Icon(Remix.close_line, size: 13, color: theme.primaryColor),
          ),
        ],
      ),
    );
  }

  Widget _buildGridContent({required int crossAxisCount}) {
    final theme = Theme.of(context);

    return Obx(() {
      if (controller.firstLoading.value) {
        return const Padding(
          padding: EdgeInsets.all(50),
          child: Center(child: LoadingAnimationWidget()),
        );
      }

      if (controller.competitionList.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(50),
          alignment: Alignment.center,
          child: Column(
            children: [
              Icon(Remix.trophy_line, size: 40, color: theme.disabledColor.withOpacity(0.4)),
              const SizedBox(height: 10),
              Text(
                'Tidak ada kompetisi yang ditemukan.',
                style: TextStyle(fontSize: 13, color: theme.disabledColor),
              ),
            ],
          ),
        );
      }

      return StaggeredGrid.count(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        children: controller.competitionList.map((item) => _buildCompetitionCard(item)).toList(),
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
  // MODERN COMPETITION CARD (Disesuaikan dengan AppTheme)
  // ===========================================================================
  Widget _buildCompetitionCard(PublicCompetitionModel item) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('${AppUrl.explore}/competition?id=${item.id}'),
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
              // Banner 16:9 dengan Badge Overlay
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: ImageWidget(
                        imageUrl: item.bannerImage,
                        initial: 'LOMBA',
                        borderRadius: 0,
                        bgColor: theme.primaryColor.withOpacity(0.05),
                      ),
                    ),
                  ),
                  // Biaya Chip (Gratis / Rp)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: item.isFree == true ? AppTheme.successColor : Colors.black.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        item.isFree == true ? 'GRATIS' : 'Rp ${_fmt(item.fee)}',
                        style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  // Premium Crown Chip
                  if (item.isPremium == true)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.orange,
                          borderRadius: BorderRadius.circular(5),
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
                    if (item.organizer != null && item.organizer!.isNotEmpty) ...[
                      Text(
                        item.organizer!,
                        style: TextStyle(fontSize: 9, color: theme.disabledColor, fontWeight: FontWeight.w500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      item.title ?? 'Untitled Competition',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'HADIAH',
                              style: TextStyle(fontSize: 7, color: theme.disabledColor, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Rp ${_fmt(item.prizePool)}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.successColor),
                            ),
                          ],
                        ),
                        if ((item.totalRegistered ?? 0) > 0)
                          Row(
                            children: [
                              Icon(Remix.user_3_line, size: 10, color: theme.disabledColor),
                              const SizedBox(width: 3),
                              Text(
                                '${item.totalRegistered}',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: theme.disabledColor),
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
  }
}
