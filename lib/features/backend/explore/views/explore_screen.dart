import 'dart:ui';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/models/marketplace/course/public_course_model.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/models/marketplace/explore_promo_banner_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/explore_controller.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  late final ExploreController controller;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(ExploreController());

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
        if (!controller.isFetchingMore.value && controller.hasMore.value && controller.selectedCategory.value != 'all') {
          controller.fetchExploreItems(isRefresh: false);
        }
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    Get.delete<ExploreController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildBody(isMobile: true),
        desktopBuilder: (context, constraints) => _buildDesktopWrapper(),
      ),
    );
  }

  Widget _buildDesktopWrapper() {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildBody(isMobile: false)),
            _buildDesktopSidebar(),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({required bool isMobile}) {
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async => controller.fetchExploreItems(isRefresh: true),
      color: theme.colorScheme.primary,
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // 1. Header, Search & Promo Banner
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 20, isMobile ? 16 : 24, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate("global_explore"),
                              style: TextStyle(
                                fontSize: isMobile ? 16 : 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Temukan kompetisi, kelas online, dan buku referensi terbaik',
                              style: TextStyle(fontSize: 12, color: theme.disabledColor),
                            ),
                          ],
                        ),
                      ),
                      if (!isMobile)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 380),
                          child: _buildSearchBar(),
                        ),
                    ],
                  ),
                  if (isMobile) ...[
                    const SizedBox(height: 14),
                    _buildSearchBar(),
                  ],
                  const SizedBox(height: 16),
                  _buildFlexiblePromoBanner(isMobile: isMobile),
                ],
              ),
            ),
          ),

          // 2. STICKY CANVA-STYLE CATEGORY & FILTER BAR
          SliverPersistentHeader(
            pinned: true,
            delegate: _CanvaStickyHeaderDelegate(
              height: 52.0,
              child: ClipRRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Container(
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: theme.cardColor.withOpacity(0.92),
                      border: Border(
                        bottom: BorderSide(color: theme.dividerColor.withOpacity(0.06)),
                      ),
                    ),
                    child: _buildCanvaScrollableBar(isMobile: isMobile),
                  ),
                ),
              ),
            ),
          ),

          // 3. Main Content Grid & Sections
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 14),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildContent(isMobile: isMobile),
                Obx(() {
                  if (controller.isFetchingMore.value) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: LoadingAnimationWidget()),
                    );
                  }
                  return const SizedBox(height: 60);
                }),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SEARCH BAR DENGAN SCOPE DROPDOWN
  // ===========================================================================
  Widget _buildSearchBar() {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Obx(() {
            final scope = controller.searchScope.value;
            String label = 'Semua';
            if (scope == 'competition') label = 'Kompetisi';
            if (scope == 'course') label = 'Kursus';
            if (scope == 'ebook') label = 'E-Book';

            return PopupMenuButton<String>(
              initialValue: scope,
              onSelected: controller.updateSearchScope,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'all',
                  child: Text('Semua Jenis', style: TextStyle(fontSize: 12)),
                ),
                const PopupMenuItem(
                  value: 'competition',
                  child: Text('Kompetisi', style: TextStyle(fontSize: 12)),
                ),
                const PopupMenuItem(
                  value: 'course',
                  child: Text('Kursus', style: TextStyle(fontSize: 12)),
                ),
                const PopupMenuItem(
                  value: 'ebook',
                  child: Text('E-Book', style: TextStyle(fontSize: 12)),
                ),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  border: Border(right: BorderSide(color: theme.dividerColor.withOpacity(0.1))),
                ),
                child: Row(
                  children: [
                    Text(
                      label,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: primary),
                    ),
                    const SizedBox(width: 4),
                    Icon(Remix.arrow_down_s_line, size: 14, color: primary),
                  ],
                ),
              ),
            );
          }),

          Expanded(
            child: Obx(
              () => TextField(
                controller: controller.searchController,
                onSubmitted: (_) => controller.fetchExploreItems(isRefresh: true),
                style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                decoration: InputDecoration(
                  hintText: controller.searchScope.value == 'competition'
                      ? 'Cari nama kompetisi...'
                      : controller.searchScope.value == 'course'
                      ? 'Cari kursus atau materi...'
                      : controller.searchScope.value == 'ebook'
                      ? 'Cari judul e-book & penulis...'
                      : 'Cari konten publik...',
                  hintStyle: TextStyle(fontSize: 12, color: theme.disabledColor),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: const Icon(EvaIcons.searchOutline, size: 18),
                    color: theme.disabledColor,
                    onPressed: () => controller.fetchExploreItems(isRefresh: true),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // PROMO BANNER (FLEXIBLE HEIGHT TANPA OVERFLOW)
  // ===========================================================================
  Widget _buildFlexiblePromoBanner({required bool isMobile}) {
    final banners = controller.promoBanners;
    if (banners.isEmpty) return const SizedBox.shrink();

    return Obx(() {
      final activeIdx = controller.activeBanner.value;
      final b = banners[activeIdx % banners.length];

      return GestureDetector(
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity != null) {
            if (details.primaryVelocity! < 0) {
              controller.activeBanner.value = (activeIdx + 1) % banners.length;
            } else if (details.primaryVelocity! > 0) {
              controller.activeBanner.value = (activeIdx - 1 + banners.length) % banners.length;
            }
          }
        },
        child: Column(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
              child: Container(
                key: ValueKey<String>(b.id),
                width: double.infinity,
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 18 : 24,
                  vertical: isMobile ? 16 : 18,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [b.bgStart, b.bgEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: b.bgEnd.withOpacity(0.25),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              b.tag,
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            b.title,
                            style: TextStyle(
                              fontSize: isMobile ? 14 : 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            b.description,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white.withOpacity(0.9),
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 12),
                          InkWell(
                            onTap: () => context.push(b.route),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    b.cta,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: b.bgStart,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(Remix.arrow_right_line, size: 12, color: b.bgStart),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Icon(b.icon, size: isMobile ? 48 : 60, color: Colors.white.withOpacity(0.2)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                banners.length,
                (i) => GestureDetector(
                  onTap: () => controller.activeBanner.value = i,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: activeIdx == i ? 16 : 6,
                    height: 4,
                    decoration: BoxDecoration(
                      color: activeIdx == i ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(2),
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

  // ===========================================================================
  // CANVA-STYLE STICKY NAVIGATION BAR (RATA KIRI & SCROLLABLE)
  // ===========================================================================
  Widget _buildCanvaScrollableBar({required bool isMobile}) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    final categories = [
      {'id': 'all', 'label': 'Semua', 'icon': Remix.apps_2_line},
      {'id': 'competition', 'label': 'Kompetisi', 'icon': Remix.trophy_line},
      {'id': 'course', 'label': 'Kursus', 'icon': Remix.graduation_cap_line},
      {'id': 'ebook', 'label': 'E-Book', 'icon': Remix.book_open_line},
      // {'id': 'exam', 'label': 'Ujian Publik', 'icon': Remix.file_list_3_line}, // SEMENTARA DI-COMMENT
    ];

    final sorts = [
      {'id': 'all', 'label': 'Semua'},
      {'id': 'popular', 'label': 'Populer'},
      {'id': 'free', 'label': 'Gratis'},
      {'id': 'featured', 'label': 'Featured'},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
      child: Obx(() {
        final currentCat = controller.selectedCategory.value;

        return Row(
          children: [
            // Category Pills
            ...categories.map((cat) {
              final isSelected = currentCat == cat['id'];
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  onTap: () => controller.switchCategory(cat['id'] as String),
                  borderRadius: BorderRadius.circular(24),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: isSelected ? primary : theme.scaffoldBackgroundColor.withOpacity(0.8),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isSelected ? primary : theme.dividerColor.withOpacity(0.08),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          cat['icon'] as IconData,
                          size: 13,
                          color: isSelected ? Colors.white : theme.disabledColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          cat['label'] as String,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            // Filter Sort Chips (Hanya muncul jika bukan tab 'all')
            if (currentCat != 'all') ...[
              Container(
                height: 18,
                width: 1,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: theme.dividerColor.withOpacity(0.15),
              ),
              ...sorts.map((s) {
                final isSortActive = controller.selectedSort.value == s['id'];
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () {
                      controller.selectedSort.value = s['id'] as String;
                      controller.fetchExploreItems(isRefresh: true);
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isSortActive ? primary.withOpacity(0.12) : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSortActive ? primary : theme.dividerColor.withOpacity(0.1),
                        ),
                      ),
                      child: Text(
                        s['label'] as String,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isSortActive ? FontWeight.w700 : FontWeight.w500,
                          color: isSortActive ? primary : theme.disabledColor,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ],
        );
      }),
    );
  }

  // ===========================================================================
  // CONTENT RENDERER
  // ===========================================================================
  Widget _buildContent({required bool isMobile}) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return _buildShimmer(isMobile);
      }

      final cat = controller.selectedCategory.value;

      if (cat == 'all') {
        return _buildAllHub(isMobile);
      } else if (cat == 'competition') {
        return _buildGrid(
          crossAxisCount: isMobile ? 1 : 3, // Desktop 3 kolom
          children: controller.competitionItems.map((e) => _CompetitionCard(item: e)).toList(),
          emptyMsg: 'Belum ada kompetisi yang ditemukan.',
        );
      } else if (cat == 'course') {
        return _buildGrid(
          crossAxisCount: isMobile ? 1 : 3, // Desktop 3 kolom
          children: controller.courseItems.map((e) => _CourseCard(item: e)).toList(),
          emptyMsg: 'Belum ada kursus yang ditemukan.',
        );
      } else if (cat == 'ebook') {
        return _buildGrid(
          crossAxisCount: isMobile ? 1 : 2, // E-Book 2 kolom
          children: controller.ebookItems.map((e) => _EbookCard(item: e)).toList(),
          emptyMsg: 'Belum ada e-book yang ditemukan.',
        );
      }

      return const SizedBox.shrink();
    });
  }

  Widget _buildAllHub(bool isMobile) {
    final comps = controller.competitionItems;
    final courses = controller.courseItems;
    final ebooks = controller.ebookItems;

    if (comps.isEmpty && courses.isEmpty && ebooks.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Text('Belum ada konten publik yang tersedia.'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (comps.isNotEmpty) ...[
          _buildSectionHeader(
            title: 'Kompetisi Pilihan',
            icon: Remix.trophy_line,
            color: const Color(0xFFD97706),
            onShowAll: () => controller.switchCategory('competition'),
          ),
          StaggeredGrid.count(
            crossAxisCount: isMobile ? 1 : 3, // Desktop 3 Kolom
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            children: comps.take(3).map((e) => _CompetitionCard(item: e)).toList(),
          ),
          const SizedBox(height: 28),
        ],
        if (courses.isNotEmpty) ...[
          _buildSectionHeader(
            title: 'Kursus & Pelatihan',
            icon: Remix.graduation_cap_line,
            color: const Color(0xFF7C3AED),
            onShowAll: () => controller.switchCategory('course'),
          ),
          StaggeredGrid.count(
            crossAxisCount: isMobile ? 1 : 3, // Desktop 3 Kolom
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            children: courses.take(3).map((e) => _CourseCard(item: e)).toList(),
          ),
          const SizedBox(height: 28),
        ],
        if (ebooks.isNotEmpty) ...[
          _buildSectionHeader(
            title: 'Perpustakaan E-Book',
            icon: Remix.book_open_line,
            color: const Color(0xFF059669),
            onShowAll: () => controller.switchCategory('ebook'),
          ),
          StaggeredGrid.count(
            crossAxisCount: isMobile ? 1 : 2, // E-Book 2 Kolom
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            children: ebooks.take(4).map((e) => _EbookCard(item: e)).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onShowAll,
  }) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          InkWell(
            onTap: onShowAll,
            child: Row(
              children: [
                Text(
                  'Show All',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primary),
                ),
                Icon(Remix.arrow_right_s_line, size: 14, color: primary),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGrid({
    required int crossAxisCount,
    required List<Widget> children,
    required String emptyMsg,
  }) {
    if (children.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Text(emptyMsg, style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
        ),
      );
    }

    return StaggeredGrid.count(
      crossAxisCount: crossAxisCount,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      children: children,
    );
  }

  Widget _buildShimmer(bool isMobile) {
    return StaggeredGrid.count(
      crossAxisCount: isMobile ? 1 : 3,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      children: List.generate(
        6,
        (_) => Shimmer.fromColors(
          baseColor: Theme.of(context).dividerColor.withOpacity(0.06),
          highlightColor: Theme.of(context).cardColor,
          child: Container(
            height: 180,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopSidebar() {
    final theme = Theme.of(context);
    return Container(
      width: 280,
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
        color: theme.scaffoldBackgroundColor.withOpacity(0.3),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(EvaIcons.trendingUpOutline, size: 16, color: Colors.orange),
              const SizedBox(width: 8),
              const Text('Trending Sekarang', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 14),
          Obx(() {
            return Column(
              children: controller.popularCompetitions.asMap().entries.map((entry) {
                final item = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () => context.push('${AppUrl.explore}/competition?id=${item.id}'),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${entry.key + 1}",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.primary.withOpacity(0.4),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.title ?? '-',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          }),
        ],
      ),
    );
  }
}

// =============================================================================
// STICKY HEADER DELEGATE
// =============================================================================
class _CanvaStickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _CanvaStickyHeaderDelegate({
    required this.child,
    this.height = 52.0,
  });

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _CanvaStickyHeaderDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}

// =============================================================================
// REUSABLE HELPER
// =============================================================================
Widget _chipBadge({required String label, required Color color, required Color bg}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(5)),
    child: Text(
      label,
      style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: color),
    ),
  );
}

String _fmtCurrency(num? value) {
  if (value == null) return '0';
  return value.toStringAsFixed(0).replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), '.');
}

// =============================================================================
// 1. KARTU KOMPETISI (DAPAT DIKLIK SELURUH KARTU ATAU DYNAMIC BUTTON)
// =============================================================================
class _CompetitionCard extends StatelessWidget {
  final PublicCompetitionModel item;
  const _CompetitionCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('${AppUrl.explore}/competition?id=${item.id}'),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: (item.bannerImage != null && item.bannerImage!.isNotEmpty)
                      ? Image.network(item.bannerImage!, fit: BoxFit.cover)
                      : Container(
                          color: primary.withOpacity(0.06),
                          child: Icon(Remix.trophy_line, color: primary.withOpacity(0.4), size: 28),
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title ?? 'Untitled Competition',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 5,
                      children: [
                        _chipBadge(label: 'KOMPETISI', color: const Color(0xFFD97706), bg: const Color(0xFFFEF3C7)),
                        _chipBadge(
                          label: item.isFree == true ? 'GRATIS' : 'Rp ${_fmtCurrency(item.fee)}',
                          color: theme.colorScheme.onSurface,
                          bg: theme.scaffoldBackgroundColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'HADIAH',
                              style: TextStyle(fontSize: 8, color: theme.disabledColor, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Rp ${_fmtCurrency(item.prizePool)}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF059669)),
                            ),
                          ],
                        ),
                        DynamicButton(
                          onTap: () => context.push('${AppUrl.explore}/competition?id=${item.id}'),
                          minimumSize: const Size(85, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          borderRadius: BorderRadius.circular(8),
                          backgroundColor: primary,
                          hoverColor: primary.withOpacity(0.88),
                          builder: (isHovered) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Detail',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                              ),
                              const SizedBox(width: 3),
                              Icon(Remix.arrow_right_s_line, size: 14, color: Colors.white.withOpacity(isHovered ? 1.0 : 0.8)),
                            ],
                          ),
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

// =============================================================================
// 2. KARTU KURSUS (DAPAT DIKLIK SELURUH KARTU ATAU DYNAMIC BUTTON)
// =============================================================================
class _CourseCard extends StatelessWidget {
  final PublicCourseModel item;
  const _CourseCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('${AppUrl.explore}/course?id=${item.id}'),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: (item.thumbnail != null && item.thumbnail!.isNotEmpty)
                      ? Image.network(item.thumbnail!, fit: BoxFit.cover)
                      : Container(
                          color: const Color(0xFF7C3AED).withOpacity(0.06),
                          child: const Icon(Remix.graduation_cap_line, color: Color(0xFF7C3AED), size: 28),
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title ?? 'Untitled Course',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.instructorName ?? 'Instruktur Skulhub',
                      style: TextStyle(fontSize: 10, color: theme.disabledColor),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 5,
                      children: [
                        _chipBadge(label: 'KURSUS', color: const Color(0xFF7C3AED), bg: const Color(0xFFF3E8FF)),
                        if (item.level != null) _chipBadge(label: item.level!, color: const Color(0xFF0284C7), bg: const Color(0xFFE0F2FE)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          item.isFree == true ? 'GRATIS' : 'Rp ${_fmtCurrency(item.price)}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        DynamicButton(
                          onTap: () => context.push('${AppUrl.explore}/course?id=${item.id}'),
                          minimumSize: const Size(85, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          borderRadius: BorderRadius.circular(8),
                          backgroundColor: const Color(0xFF7C3AED),
                          hoverColor: const Color(0xFF6D28D9),
                          builder: (isHovered) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Detail',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                              ),
                              const SizedBox(width: 3),
                              Icon(Remix.arrow_right_s_line, size: 14, color: Colors.white.withOpacity(isHovered ? 1.0 : 0.8)),
                            ],
                          ),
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

// =============================================================================
// 3. KARTU E-BOOK (DAPAT DIKLIK SELURUH KARTU ATAU DYNAMIC BUTTON)
// =============================================================================
class _EbookCard extends StatelessWidget {
  final PublicEbookModel item;
  const _EbookCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('${AppUrl.explore}/ebook?id=${item.id}'),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 75,
                  height: 105,
                  color: const Color(0xFF059669).withOpacity(0.08),
                  child: (item.coverImage != null && item.coverImage!.isNotEmpty) ? Image.network(item.coverImage!, fit: BoxFit.cover) : const Center(child: Icon(Remix.book_open_line, size: 24, color: Color(0xFF059669))),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _chipBadge(label: 'E-BOOK', color: const Color(0xFF059669), bg: const Color(0xFFECFDF5)),
                        const Spacer(),
                        if ((item.averageRating ?? 0) > 0)
                          Row(
                            children: [
                              const Icon(Remix.star_fill, size: 10, color: Color(0xFFF59E0B)),
                              const SizedBox(width: 2),
                              Text((item.averageRating!).toStringAsFixed(1), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title ?? 'Untitled E-Book',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.author ?? item.publisher ?? 'Penulis E-Book',
                      style: TextStyle(fontSize: 10, color: theme.disabledColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          item.isFree == true ? 'GRATIS' : 'Rp ${_fmtCurrency(item.price)}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        DynamicButton(
                          onTap: () => context.push('${AppUrl.explore}/ebook?id=${item.id}'),
                          minimumSize: const Size(75, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          borderRadius: BorderRadius.circular(8),
                          backgroundColor: const Color(0xFF059669),
                          hoverColor: const Color(0xFF047857),
                          builder: (isHovered) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Baca',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                              const SizedBox(width: 3),
                              Icon(Remix.book_open_line, size: 12, color: Colors.white.withOpacity(isHovered ? 1.0 : 0.85)),
                            ],
                          ),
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
