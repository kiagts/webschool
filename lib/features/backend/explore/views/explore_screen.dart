import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../competition/views/public_competition_screen.dart';
import '../controllers/explore_controller.dart';
import '../ebook/views/public_ebook_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  late final ExploreController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ExploreController());
  }

  @override
  void dispose() {
    Get.delete<ExploreController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
      onRefresh: () async => controller.fetchExploreItems(),
      color: theme.primaryColor,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // 1. Header Bersih & Promo Banner
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(isMobile ? 16 : 28, 24, isMobile ? 16 : 28, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate("global_explore"),
                    style: TextStyle(
                      fontSize: isMobile ? 22 : 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Temukan kompetisi bergengsi dan e-book referensi digital terbaik',
                    style: TextStyle(fontSize: 12, color: theme.disabledColor),
                  ),
                  const SizedBox(height: 20),

                  // Hero Promo Banner
                  _buildFlexiblePromoBanner(isMobile: isMobile),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),

          // 2. Main Showcase Sections (Kompetisi & Ebook)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 28),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildContent(isMobile: isMobile),
                const SizedBox(height: 60),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // PROMO BANNER CAROUSEL
  // ===========================================================================
  Widget _buildFlexiblePromoBanner({required bool isMobile}) {
    final banners = controller.promoBanners;
    if (banners.isEmpty) return const SizedBox.shrink();

    return Obx(() {
      final activeIdx = controller.activeBanner.value;
      final b = banners[activeIdx % banners.length];

      return Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 20 : 28,
              vertical: isMobile ? 18 : 22,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [b.bgStart, b.bgEnd],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: b.bgEnd.withOpacity(0.28),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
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
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        b.title,
                        style: TextStyle(
                          fontSize: isMobile ? 15 : 18,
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
                      const SizedBox(height: 14),
                      InkWell(
                        onTap: () {
                          if (b.route.contains('competition')) {
                            AppRoutes.pushGlobalScreen(child: const PublicCompetitionScreen());
                          } else if (b.route.contains('ebook')) {
                            AppRoutes.pushGlobalScreen(child: const PublicEbookScreen());
                          } else {
                            context.push(b.route);
                          }
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                b.cta,
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: b.bgStart),
                              ),
                              const SizedBox(width: 4),
                              Icon(Remix.arrow_right_line, size: 13, color: b.bgStart),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Icon(b.icon, size: isMobile ? 54 : 70, color: Colors.white.withOpacity(0.22)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              banners.length,
                  (i) => GestureDetector(
                onTap: () => controller.activeBanner.value = i,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: activeIdx == i ? 18 : 6,
                  height: 4,
                  decoration: BoxDecoration(
                    color: activeIdx == i ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    });
  }

  // ===========================================================================
  // CONTENT SHOWCASE (KOMPETISI & E-BOOK)
  // ===========================================================================
  Widget _buildContent({required bool isMobile}) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return _buildShimmer(isMobile);
      }

      final comps = controller.competitionItems;
      final ebooks = controller.ebookItems;

      if (comps.isEmpty && ebooks.isEmpty) {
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
          // Section 1: Kompetisi Pilihan
          if (comps.isNotEmpty) ...[
            _buildSectionHeader(
              title: 'Kompetisi Pilihan',
              icon: Remix.trophy_line,
              color: AppTheme.orange,
              onShowAll: () => AppRoutes.pushGlobalScreen(child: const PublicCompetitionScreen()),
            ),
            StaggeredGrid.count(
              crossAxisCount: isMobile ? 2 : 3, // Mobile 2 Kolom, Desktop 3 Kolom
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              children: comps.take(isMobile ? 4 : 6).map((e) => _CompetitionCard(item: e, isCompact: isMobile)).toList(),
            ),
            const SizedBox(height: 38),
          ],

          // Section 2: Perpustakaan E-Book
          if (ebooks.isNotEmpty) ...[
            _buildSectionHeader(
              title: 'Perpustakaan E-Book',
              icon: Remix.book_open_line,
              color: AppTheme.successColor,
              onShowAll: () => AppRoutes.pushGlobalScreen(child: const PublicEbookScreen()),
            ),
            StaggeredGrid.count(
              crossAxisCount: isMobile ? 2 : 4, // Mobile 2 Kolom, Desktop 4 Kolom
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              children: ebooks.take(isMobile ? 4 : 8).map((e) => _ModernEbookCard(item: e)).toList(),
            ),
          ],
        ],
      );
    });
  }

  // 🔹 Header Section dengan tombol "Lihat Semua" Modern Pill Style
  Widget _buildSectionHeader({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onShowAll,
  }) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          // 🔹 Tombol "Lihat Semua" Modern Pill
          InkWell(
            onTap: onShowAll,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: theme.dividerColor.withOpacity(0.15)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Lihat Semua',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface.withOpacity(0.85),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Remix.arrow_right_s_line,
                    size: 14,
                    color: theme.disabledColor,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmer(bool isMobile) {
    return StaggeredGrid.count(
      crossAxisCount: isMobile ? 2 : 4,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      children: List.generate(
        6,
            (_) => Shimmer.fromColors(
          baseColor: Theme.of(context).dividerColor.withOpacity(0.06),
          highlightColor: Theme.of(context).cardColor,
          child: Container(
            height: 200,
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
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(EvaIcons.trendingUpOutline, size: 17, color: AppTheme.orange),
              const SizedBox(width: 8),
              const Text('Trending Sekarang', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 16),
          Obx(() {
            return Column(
              children: controller.popularCompetitions.asMap().entries.map((entry) {
                final item = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    onTap: () => context.push('${AppUrl.explore}/competition?id=${item.id}'),
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: theme.primaryColor.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            "${entry.key + 1}",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: theme.primaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.title ?? '-',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: theme.colorScheme.onSurface),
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

String _fmtCurrency(num? value) {
  if (value == null) return '0';
  return value.toStringAsFixed(0).replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), '.');
}

// =============================================================================
// 1. KARTU KOMPETISI (2 KOLOM MOBILE & DESKTOP RESPONSIF)
// =============================================================================
class _CompetitionCard extends StatelessWidget {
  final PublicCompetitionModel item;
  final bool isCompact;

  const _CompetitionCard({required this.item, this.isCompact = false});

  @override
  Widget build(BuildContext context) {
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
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ImageWidget(
                    imageUrl: item.bannerImage,
                    borderRadius: 0,
                    initial: 'LOMBA',
                    bgColor: theme.primaryColor.withOpacity(0.05),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(isCompact ? 10 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title ?? 'Untitled Competition',
                      style: TextStyle(fontSize: isCompact ? 11 : 13, fontWeight: FontWeight.bold),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: item.isFree == true ? AppTheme.successColor.withOpacity(0.12) : theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.isFree == true ? 'GRATIS' : 'Rp ${_fmtCurrency(item.fee)}',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: item.isFree == true ? AppTheme.successColor : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'TOTAL HADIAH',
                              style: TextStyle(fontSize: 7, color: theme.disabledColor, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Rp ${_fmtCurrency(item.prizePool)}',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.successColor),
                            ),
                          ],
                        ),
                        Icon(Remix.arrow_right_s_line, size: 16, color: theme.primaryColor),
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
// 2. KARTU E-BOOK MODERN
// =============================================================================
class _ModernEbookCard extends StatelessWidget {
  final PublicEbookModel item;

  const _ModernEbookCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
                      initial: 'EBOOK',
                      bgColor: AppTheme.successColor.withOpacity(0.06),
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
                          color: AppTheme.orange,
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
                      item.title ?? 'Untitled E-Book',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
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
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          item.isFree == true ? 'GRATIS' : 'Rp ${_fmtCurrency(item.price)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.successColor,
                          ),
                        ),
                        if ((item.averageRating ?? 0) > 0)
                          Row(
                            children: [
                              Icon(Remix.star_fill, size: 10, color: AppTheme.orange),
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
  }
}