import 'dart:ui';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart'; // 🔹 DIPASTIKAN IMPORT GO_ROUTER
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/routes/app_url.dart'; // 🔹 IMPORT APP URL
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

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
        if (!controller.isFetchingMore.value && controller.hasMore.value) {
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
        mobileBuilder: (context, constraints) => _buildMobileWrapper(context),
        desktopBuilder: (context, constraints) => desktopBuilder(context, constraints),
      ),
    );
  }

  // ===========================================================================
  // MOBILE & TABLET LAYOUT
  // ===========================================================================
  Widget _buildMobileWrapper(BuildContext context) {
    return mobileBuilder(context, const BoxConstraints());
  }

  Widget mobileBuilder(BuildContext context, BoxConstraints constrain) => Obx(
    () => RefreshIndicator(
      onRefresh: () async => controller.fetchExploreItems(isRefresh: true),
      color: Theme.of(context).colorScheme.primary,
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: buildHeader(),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildCategoryPills(),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyHeaderDelegate(
              height: 56.0,
              child: ClipRRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Container(
                    color: Theme.of(context).cardColor.withOpacity(0.9),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: buildTabsAndFilter(),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            sliver: SliverList(delegate: SliverChildListDelegate([_buildContentGrid()])),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
              child: Column(
                children: [
                  if (controller.isFetchingMore.value)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: LoadingAnimationWidget(),
                    ),
                  if (!controller.firstLoading.value && controller.competitionItems.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildSideCard(child: _buildPopularItemsWidget()),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  // ===========================================================================
  // DESKTOP LAYOUT
  // ===========================================================================
  Widget desktopBuilder(BuildContext context, BoxConstraints constrain) {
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
            Expanded(
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Global Explore',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -0.5,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Discover public competitions, online exams, e-books, and premium courses',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: theme.disabledColor,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 24),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 320),
                                child: buildHeader(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          _buildCategoryPills(),
                        ],
                      ),
                    ),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _StickyHeaderDelegate(
                      height: 56.0,
                      child: ClipRRect(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                            color: theme.cardColor.withOpacity(0.9),
                            child: buildTabsAndFilter(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _buildContentGrid(),
                        Obx(() {
                          if (controller.isFetchingMore.value) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: LoadingAnimationWidget(),
                              ),
                            );
                          }
                          return const SizedBox(height: 30);
                        }),
                        const SizedBox(height: 50),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 320,
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
                color: theme.scaffoldBackgroundColor.withOpacity(0.3),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _buildSideCard(child: _buildPopularItemsWidget()),
                    const SizedBox(height: 16),
                    _buildSideCard(child: _buildCategoryStatsWidget()),
                    const SizedBox(height: 50),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // WIDGET COMPONENTS
  // ===========================================================================

  Widget buildHeader() {
    final theme = Theme.of(context);

    return SizedBox(
      height: 40,
      child: TextField(
        controller: controller.searchController,
        onSubmitted: (_) => controller.fetchExploreItems(isRefresh: true),
        decoration: AppDecoration.customInputDecoration(
          context,
          prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: theme.disabledColor),
          hintText: 'Search competitions, courses, exams...',
        ),
        style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 12),
      ),
    );
  }

  Widget _buildCategoryPills() {
    final theme = Theme.of(context);
    final categories = [
      {'id': 'all', 'label': 'All Contents', 'icon': Remix.apps_2_line},
      {'id': 'competition', 'label': 'Competitions', 'icon': Remix.trophy_line},
      {'id': 'exam', 'label': 'Public Exams', 'icon': Remix.file_list_3_line},
      {'id': 'ebook', 'label': 'E-Books', 'icon': Remix.book_open_line},
      {'id': 'course', 'label': 'Courses', 'icon': Remix.graduation_cap_line},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Obx(
        () => Row(
          children: categories.map((cat) {
            final isSelected = controller.selectedCategory.value == cat['id'];
            final primary = theme.colorScheme.primary;

            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                onTap: () {
                  controller.selectedCategory.value = cat['id'] as String;
                  controller.fetchExploreItems(isRefresh: true);
                },
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? primary.withOpacity(0.12) : theme.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? primary : theme.dividerColor.withOpacity(0.08),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        cat['icon'] as IconData,
                        size: 15,
                        color: isSelected ? primary : theme.disabledColor,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        cat['label'] as String,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected ? primary : theme.colorScheme.onSurface.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget buildTabsAndFilter() {
    return Obx(
      () => Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  _buildPillTab('all', 'All Items'),
                  const SizedBox(width: 8),
                  _buildPillTab('popular', 'Popular'),
                  const SizedBox(width: 8),
                  _buildPillTab('free', 'Free Access'),
                  const SizedBox(width: 8),
                  _buildPillTab('featured', 'Featured'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillTab(String value, String label) {
    final bool isActive = controller.selectedSort.value == value;
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return InkWell(
      onTap: () {
        controller.selectedSort.value = value;
        controller.fetchExploreItems(isRefresh: true);
      },
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? primary : theme.scaffoldBackgroundColor.withOpacity(0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isActive ? primary : theme.dividerColor.withOpacity(0.05), width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : theme.disabledColor,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
            fontSize: 12,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }

  Widget _buildContentGrid() {
    return Obx(() {
      if (controller.firstLoading.value) {
        return _buildShimmerGrid();
      }

      final cat = controller.selectedCategory.value;
      if (cat == 'exam' || cat == 'ebook' || cat == 'course') {
        return _buildComingSoonState(cat);
      }

      if (controller.competitionItems.isEmpty) {
        return _buildEmptyState();
      }

      return StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        children: controller.competitionItems.map((item) => _CompetitionExploreCard(item: item)).toList(),
      );
    });
  }

  Widget _buildComingSoonState(String category) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(Remix.tools_line, size: 40, color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(height: 16),
            Text(
              '${category.toTitleCase()} Feature is Coming Soon!',
              style: TextStyle(
                color: Theme.of(context).disabledColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShimmerGrid() {
    return StaggeredGrid.count(
      crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      children: List.generate(
        4,
        (index) => Shimmer.fromColors(
          baseColor: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
          highlightColor: Theme.of(context).cardColor,
          child: Container(
            height: 200,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).disabledColor.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(Remix.compass_3_line, size: 40, color: Theme.of(context).disabledColor),
            ),
            const SizedBox(height: 16),
            Text(
              'No items found in this section',
              style: TextStyle(
                color: Theme.of(context).disabledColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSideCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06), width: 1),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildPopularItemsWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
              child: const Icon(EvaIcons.trendingUpOutline, color: Colors.orange, size: 16),
            ),
            const SizedBox(width: 10),
            Text(AppHelper.translate("trending_events"), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          ],
        ),
        const SizedBox(height: 16),
        Obx(() {
          if (controller.popularCompetitions.isEmpty) {
            return Text(AppHelper.translate("no_trending_items"), style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor));
          }
          return Column(
            children: controller.popularCompetitions.asMap().entries.map((entry) {
              final item = entry.value;
              final index = entry.key;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () {
                    // 🔹 NAVIGASI DETAIL DARI SIDEBAR TRENDING
                    context.push('${AppUrl.explore}/competition?id=${item.id}');
                  },
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${index + 1}",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).colorScheme.primary.withOpacity(0.4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item.title ?? '-',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.85),
                          ),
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
    );
  }

  Widget _buildCategoryStatsWidget() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
              child: const Icon(Remix.radar_line, color: Colors.blue, size: 16),
            ),
            const SizedBox(width: 10),
            Text(AppHelper.translate("categories_hub"), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          ],
        ),
        const SizedBox(height: 16),
        _buildCategoryStatRow('Competitions', 'Active Stage', Remix.trophy_line, Colors.amber),
        const SizedBox(height: 10),
        _buildCategoryStatRow('Public Exams', 'Certified', Remix.file_list_3_line, Colors.blue),
        const SizedBox(height: 10),
        _buildCategoryStatRow('E-Books', 'Digital Library', Remix.book_open_line, Colors.green),
        const SizedBox(height: 10),
        _buildCategoryStatRow('Courses', 'Video & Quiz', Remix.graduation_cap_line, Colors.purple),
      ],
    );
  }

  Widget _buildCategoryStatRow(String title, String subtitle, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: color, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              Text(subtitle, style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// CARD ITEM COMPETITION WIDGET
// =============================================================================
class _CompetitionExploreCard extends StatelessWidget {
  final PublicCompetitionModel item;
  const _CompetitionExploreCard({required this.item});

  String _formatNumber(num? value) {
    if (value == null) return '0';
    return value.toStringAsFixed(0).replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), '.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner Image
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: AspectRatio(
              aspectRatio: 16 / 8,
              child: (item.bannerImage != null && item.bannerImage!.isNotEmpty)
                  ? Image.network(
                      item.bannerImage!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: primary.withOpacity(0.05),
                        child: Icon(Remix.image_line, color: theme.disabledColor),
                      ),
                    )
                  : Container(
                      color: primary.withOpacity(0.05),
                      child: Icon(Remix.trophy_line, color: primary.withOpacity(0.4), size: 32),
                    ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title
                Text(
                  item.title ?? 'Untitled Event',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),

                // Description
                Text(
                  item.description ?? '',
                  style: TextStyle(fontSize: 12, color: theme.disabledColor, height: 1.4),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),

                // Badges Row
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (item.isPremium == true) _badge(text: 'Premium', color: const Color(0xFFF59E0B), bgColor: const Color(0xFFFFF4E5)),
                    _badge(
                      text: item.isFree == true ? 'FREE' : 'Rp ${_formatNumber(item.fee)}',
                      color: theme.colorScheme.onSurface,
                      bgColor: theme.scaffoldBackgroundColor,
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Footer Row: Prize & Action Button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PRIZE POOL',
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: theme.disabledColor),
                        ),
                        Text(
                          'Rp ${_formatNumber(item.prizePool)}',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF23C16B)),
                        ),
                      ],
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () {
                        // 🔹 NAVIGASI DETAIL DARI KARTU GRID
                        context.push('${AppUrl.explore}/competition?id=${item.id}');
                      },
                      child: Text(AppHelper.translate("view_detail"), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge({required String text, required Color color, required Color bgColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(6)),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
}

// =============================================================================
// DELEGATE UNTUK NATIVE STICKY HEADER
// =============================================================================
class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyHeaderDelegate({
    required this.child,
    this.height = 56.0,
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
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}
