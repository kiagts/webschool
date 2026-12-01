// forum_screen.dart
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/features/backend/forum/views/my_post_screen.dart';
import 'package:skulhub/shared_components/backend/widget/custom_floating_menu_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../components/post_card.dart';
import 'forum_bookmark_screen.dart';
import 'post_form_screen.dart';

class ForumScreen extends StatefulWidget {
  const ForumScreen({super.key});

  @override
  State<ForumScreen> createState() => _ForumScreenState();
}

class _ForumScreenState extends State<ForumScreen> with TickerProviderStateMixin {
  late final ForumController controller;
  final ScrollController _scrollController = ScrollController();

  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);
  bool _isUpdatingFab = false;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<ForumController>()) {
      controller = Get.find<ForumController>();
    } else {
      controller = Get.put(ForumController());
    }

    _fabController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _scrollController.addListener(() {
      if (!_isUpdatingFab) {
        _isUpdatingFab = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final offset = _scrollController.offset;
          if (offset <= 150 && !isFabVisible.value) {
            isFabVisible.value = true;
          } else if (offset > 150 && isFabVisible.value) {
            isFabVisible.value = false;
          }
          _isUpdatingFab = false;
        });
      }

      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 240) {
        if (!controller.isFetchingMore.value && controller.hasMore.value) {
          controller.fetchPosts(isRefresh: false);
        }
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _fabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildLayout(isMobile: true),
      desktopBuilder: (context, constraints) => _buildLayout(isMobile: false),
    );
  }

  Widget _buildLayout({required bool isMobile}) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color borderColor = isDark ? Colors.white10 : Colors.grey.shade200;
    final Color textMain = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final Color textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: isMobile ? _buildMobileFabMenu() : null,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: borderColor, width: 0.5),
          boxShadow: isMobile
              ? []
              : [
                  BoxShadow(
                    color: theme.shadowColor.withOpacity(0.02),
                    blurRadius: 15,
                    offset: const Offset(0, -2),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: isMobile
                ? _buildMobileContent(
                    isDark: isDark,
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                  )
                : _buildDesktopContent(
                    isDark: isDark,
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                  ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // MOBILE CONTENT LAYOUT
  // ==========================================
  Widget _buildMobileContent({
    required bool isDark,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return RefreshIndicator(
      onRefresh: () async => controller.fetchPosts(isRefresh: true),
      color: const Color(0xFF1A73E8),
      backgroundColor: Theme.of(context).cardColor,
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          // 1. Header Toolbar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTitleSection(textMain: textMain, textSub: textSub),
                  const SizedBox(height: 12),
                  _buildSearchAndAskRow(
                    isMobile: true,
                    isDark: isDark,
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                  ),
                  const SizedBox(height: 10),
                  _buildTopicPills(borderColor: borderColor, textSub: textSub),
                  _buildActiveTagBanner(borderColor: borderColor),
                ],
              ),
            ),
          ),

          // 2. Sticky Sort Tabs Header
          SliverPersistentHeader(
            pinned: true,
            delegate: _ForumStickyHeaderDelegate(
              height: 50.0,
              child: ClipRRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    color: Theme.of(context).cardColor.withOpacity(0.92),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: _buildSortTabsRow(
                      borderColor: borderColor,
                      textSub: textSub,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 3. Posts Feed
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: _buildPostsFeed(isMobile: true),
            ),
          ),

          // 4. Mobile Bottom Sidebar Widgets (Popular discussions & tags)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
              child: Column(
                children: [
                  _buildPopularDiscussionsCard(
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                  ),
                  const SizedBox(height: 12),
                  _buildTrendingTagsCard(
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // DESKTOP CONTENT LAYOUT
  // ==========================================
  Widget _buildDesktopContent({
    required bool isDark,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Main Feed (Left)
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => controller.fetchPosts(isRefresh: true),
            color: const Color(0xFF1A73E8),
            backgroundColor: Theme.of(context).cardColor,
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                // 1. Header Toolbar
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _buildTitleSection(
                                textMain: textMain,
                                textSub: textSub,
                              ),
                            ),
                            const SizedBox(width: 20),
                            SizedBox(
                              width: 390,
                              child: _buildSearchAndAskRow(
                                isMobile: false,
                                isDark: isDark,
                                borderColor: borderColor,
                                textMain: textMain,
                                textSub: textSub,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildTopicPills(
                          borderColor: borderColor,
                          textSub: textSub,
                        ),
                        _buildActiveTagBanner(borderColor: borderColor),
                      ],
                    ),
                  ),
                ),

                // 2. Sticky Sort Tabs Header
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _ForumStickyHeaderDelegate(
                    height: 52.0,
                    child: ClipRRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: Container(
                          color: Theme.of(context).cardColor.withOpacity(0.92),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 8,
                          ),
                          child: _buildSortTabsRow(
                            borderColor: borderColor,
                            textSub: textSub,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Posts Feed
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 60),
                    child: _buildPostsFeed(isMobile: false),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Sidebar (Right, Width: 310)
        Container(
          width: 310,
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: borderColor, width: 0.5),
            ),
            color: isDark ? const Color(0xFF0F172A).withOpacity(0.4) : const Color(0xFFF8FAFC).withOpacity(0.6),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
            child: Column(
              children: [
                _buildQuickNavigationCard(
                  borderColor: borderColor,
                  textMain: textMain,
                  textSub: textSub,
                ),
                const SizedBox(height: 14),
                _buildPopularDiscussionsCard(
                  borderColor: borderColor,
                  textMain: textMain,
                  textSub: textSub,
                ),
                const SizedBox(height: 14),
                _buildTrendingTagsCard(
                  borderColor: borderColor,
                  textMain: textMain,
                  textSub: textSub,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // SHARED HEADER COMPONENTS
  // ==========================================

  Widget _buildTitleSection({
    required Color textMain,
    required Color textSub,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("community_forum"),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
            color: textMain,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          AppHelper.translate("forum_description"),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w400,
            color: textSub,
            height: 1.3,
          ),
        ),
      ],
    );
  }

  // --- SEARCH AND ASK ROW (FIXED SHRINK BUTTON & REFINED WEIGHT) ---
  Widget _buildSearchAndAskRow({
    required bool isMobile,
    required bool isDark,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final inputBg = isDark ? const Color(0xFF1E293B) : Colors.white;

    return Row(
      children: [
        // Search Input Field (Height 40)
        Expanded(
          child: SizedBox(
            height: 40,
            child: TextField(
              controller: controller.searchController,
              onChanged: controller.onSearchChanged,
              onSubmitted: (_) => controller.fetchPosts(isRefresh: true),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: textMain,
              ),
              decoration: InputDecoration(
                hintText: AppHelper.translate("search_topics").toSentenceCase(),
                hintStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: textSub,
                ),
                filled: true,
                fillColor: inputBg,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                prefixIcon: Icon(Remix.search_2_line, size: 16, color: textSub),
                suffixIcon: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller.searchController,
                  builder: (context, value, child) {
                    return value.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Remix.close_circle_fill,
                              size: 15,
                              color: textSub,
                            ),
                            onPressed: controller.clearSearch,
                          )
                        : const SizedBox.shrink();
                  },
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: borderColor, width: 0.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: Color(0xFF1A73E8),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),

        // Ask Button (Height 40, generous padding, refined font weight w500, toTitleCase)
        SizedBox(
          height: 40,
          child: FilledButton.icon(
            onPressed: () => AppRoutes.pushGlobalScreen(child: const PostFormScreen()),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1A73E8),
              elevation: 0,
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 16 : 20,
                vertical: 0,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Remix.add_line, size: 16, color: Colors.white),
            label: Text(
              isMobile ? AppHelper.translate("ask").toTitleCase() : AppHelper.translate("ask_question").toTitleCase(),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- TOPIC PILLS (HORIZONTAL SCROLL WITH TITLE CASE & SOFT BACKGROUND) ---
  Widget _buildTopicPills({
    required Color borderColor,
    required Color textSub,
  }) {
    return Obx(() {
      final topics = controller.topics;
      final selectedId = controller.selectedTopicId.value;

      if (topics.isEmpty) return const SizedBox.shrink();

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 2),
          child: Row(
            children: [
              _buildTopicChip(
                id: '',
                label: AppHelper.translate("all_topics").toTitleCase(),
                isSelected: selectedId.isEmpty,
                onTap: () => controller.selectTopic(''),
                borderColor: borderColor,
                textSub: textSub,
              ),
              ...topics.map(
                (topic) => Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: _buildTopicChip(
                    id: topic.id ?? 'xxx',
                    label: topic.name.toTitleCase(),
                    isSelected: selectedId == topic.id,
                    onTap: () => controller.selectTopic(topic.id ?? 'xxx'),
                    borderColor: borderColor,
                    textSub: textSub,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildTopicChip({
    required String id,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required Color borderColor,
    required Color textSub,
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color inactiveBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1A73E8).withOpacity(0.08) : inactiveBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF1A73E8) : borderColor,
            width: 0.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
            color: isSelected ? const Color(0xFF1A73E8) : textSub,
          ),
        ),
      ),
    );
  }

  // --- ACTIVE TAG FILTER BANNER ---
  Widget _buildActiveTagBanner({required Color borderColor}) {
    return Obx(() {
      final activeTag = controller.selectedTag.value;
      if (activeTag.isEmpty) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF8E24AA).withOpacity(0.08),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: const Color(0xFF8E24AA).withOpacity(0.2),
              width: 0.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Remix.hashtag,
                size: 13,
                color: Color(0xFF8E24AA),
              ),
              const SizedBox(width: 4),
              Text(
                activeTag,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF8E24AA),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: controller.clearTagFilter,
                child: const Icon(
                  Remix.close_line,
                  size: 14,
                  color: Color(0xFF8E24AA),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  // --- SORT TABS ROW (REFINED WEIGHT & NO CUT-OFF) ---
  Widget _buildSortTabsRow({
    required Color borderColor,
    required Color textSub,
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color inactiveBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);

    return Obx(() {
      final currentSort = controller.selectedSort.value;

      return Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildSortTabItem(
                    sortKey: 'newest',
                    label: AppHelper.translate("newest").toTitleCase(),
                    isSelected: currentSort == 'newest',
                    inactiveBg: inactiveBg,
                    borderColor: borderColor,
                    textSub: textSub,
                  ),
                  const SizedBox(width: 8),
                  _buildSortTabItem(
                    sortKey: 'active',
                    label: AppHelper.translate("active").toTitleCase(),
                    isSelected: currentSort == 'active',
                    inactiveBg: inactiveBg,
                    borderColor: borderColor,
                    textSub: textSub,
                  ),
                  const SizedBox(width: 8),
                  _buildSortTabItem(
                    sortKey: 'unanswered',
                    label: AppHelper.translate("unanswered").toTitleCase(),
                    isSelected: currentSort == 'unanswered',
                    inactiveBg: inactiveBg,
                    borderColor: borderColor,
                    textSub: textSub,
                  ),
                  if (currentSort != 'newest' && currentSort != 'active' && currentSort != 'unanswered') ...[
                    const SizedBox(width: 8),
                    _buildSortTabItem(
                      sortKey: currentSort,
                      label: AppHelper.translate(currentSort).toTitleCase(),
                      isSelected: true,
                      inactiveBg: inactiveBg,
                      borderColor: borderColor,
                      textSub: textSub,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Filter Popover Button (Highest score, trending, most views)
          Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: inactiveBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor, width: 0.5),
            ),
            child: PopupMenuButton<String>(
              tooltip: AppHelper.translate("filter_posts"),
              offset: const Offset(0, 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: borderColor, width: 0.5),
              ),
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              onSelected: (val) => controller.setSort(val),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'highest_score',
                  height: 36,
                  child: Text(
                    AppHelper.translate("highest_score").toTitleCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: currentSort == 'highest_score' ? FontWeight.w500 : FontWeight.w400,
                      color: currentSort == 'highest_score' ? const Color(0xFF1A73E8) : null,
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: 'trending',
                  height: 36,
                  child: Text(
                    AppHelper.translate("trending").toTitleCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: currentSort == 'trending' ? FontWeight.w500 : FontWeight.w400,
                      color: currentSort == 'trending' ? const Color(0xFF1A73E8) : null,
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: 'most_frequent',
                  height: 36,
                  child: Text(
                    AppHelper.translate("most_frequent").toTitleCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: currentSort == 'most_frequent' ? FontWeight.w500 : FontWeight.w400,
                      color: currentSort == 'most_frequent' ? const Color(0xFF1A73E8) : null,
                    ),
                  ),
                ),
              ],
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Remix.equalizer_line,
                    size: 14,
                    color: (currentSort != 'newest' && currentSort != 'active' && currentSort != 'unanswered') ? const Color(0xFF1A73E8) : textSub,
                  ),
                  const SizedBox(width: 4),
                  Icon(Remix.arrow_down_s_line, size: 14, color: textSub),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildSortTabItem({
    required String sortKey,
    required String label,
    required bool isSelected,
    required Color inactiveBg,
    required Color borderColor,
    required Color textSub,
  }) {
    return InkWell(
      onTap: () => controller.setSort(sortKey),
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1A73E8) : inactiveBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? const Color(0xFF1A73E8) : borderColor,
            width: 0.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
            color: isSelected ? Colors.white : textSub,
          ),
        ),
      ),
    );
  }

  // --- POSTS FEED ---
  Widget _buildPostsFeed({required bool isMobile}) {
    return Obx(() {
      final loading = controller.isLoading.value;
      final first = controller.firstLoading.value;
      final posts = controller.posts;

      if (loading && first) {
        return _buildShimmerGrid(isMobile: isMobile);
      }

      if (posts.isEmpty) {
        return _buildEmptyState();
      }

      return Column(
        children: [
          StaggeredGrid.count(
            crossAxisCount: isMobile ? 1 : 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: posts.map((post) => PostCard(post: post)).toList(),
          ),
          const SizedBox(height: 16),

          // Infinite Pagination Indicator
          Obx(() {
            if (controller.isFetchingMore.value) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CupertinoActivityIndicator(radius: 9),
                  ),
                ),
              );
            }
            if (!controller.hasMore.value && posts.length >= 10) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    AppHelper.translate("no_more_posts"),
                    style: TextStyle(
                      fontSize: 10.5,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                    ),
                  ),
                ),
              );
            }
            return const SizedBox.shrink();
          }),
        ],
      );
    });
  }

  Widget _buildShimmerGrid({required bool isMobile}) {
    return StaggeredGrid.count(
      crossAxisCount: isMobile ? 1 : 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: List.generate(
        4,
        (index) => Shimmer.fromColors(
          baseColor: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.4),
          highlightColor: Theme.of(context).cardColor,
          child: Container(
            height: 140,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF1A73E8).withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Remix.question_answer_line,
              size: 22,
              color: Color(0xFF1A73E8),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppHelper.translate("no_questions_found"),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            AppHelper.translate("try_changing_search"),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SIDEBAR RIGHT WIDGETS
  // ==========================================

  Widget _buildQuickNavigationCard({
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate("quick_menu"),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: textMain,
            ),
          ),
          const SizedBox(height: 8),
          _buildQuickActionTile(
            icon: Remix.file_list_2_line,
            label: AppHelper.translate("my_posts").toTitleCase(),
            color: const Color(0xFF1A73E8),
            onTap: () => AppRoutes.pushGlobalScreen(child: const MyPostScreen()),
          ),
          const SizedBox(height: 6),
          _buildQuickActionTile(
            icon: Remix.bookmark_line,
            label: AppHelper.translate("bookmark").toTitleCase(),
            color: const Color(0xFFE37400),
            onTap: () => AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen()),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionTile({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withOpacity(0.06),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  color: color,
                ),
              ),
            ),
            Icon(
              Remix.arrow_right_s_line,
              size: 14,
              color: color.withOpacity(0.7),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPopularDiscussionsCard({
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Remix.fire_line,
                size: 15,
                color: Color(0xFFD93025),
              ),
              const SizedBox(width: 6),
              Text(
                AppHelper.translate("popular_posts"),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: textMain,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Obx(() {
            final popular = controller.popularPosts;
            if (popular.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  AppHelper.translate("no_questions_found"),
                  style: TextStyle(fontSize: 11, color: textSub),
                ),
              );
            }
            return Column(
              children: popular.asMap().entries.map((entry) {
                final idx = entry.key;
                final post = entry.value;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () {
                      final postId = post.id;
                      if (postId != null && postId.isNotEmpty && AppUrl.forum.isNotEmpty) {
                        try {
                          context.push('${AppUrl.forum}/details?id=$postId');
                          return;
                        } catch (_) {}
                      }
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: idx == 0 ? const Color(0xFFD93025).withOpacity(0.1) : Colors.transparent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${idx + 1}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: idx == 0 ? const Color(0xFFD93025) : textSub,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            post.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              height: 1.3,
                              color: textMain,
                            ),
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

  Widget _buildTrendingTagsCard({
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Remix.hashtag,
                size: 15,
                color: Color(0xFF8E24AA),
              ),
              const SizedBox(width: 6),
              Text(
                AppHelper.translate("trending_tags"),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: textMain,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildTagChipsSection(
            label: AppHelper.translate("today_trending"),
            tags: controller.dailyTags,
            textSub: textSub,
          ),
          const SizedBox(height: 10),
          _buildTagChipsSection(
            label: AppHelper.translate("weekly_trending"),
            tags: controller.weeklyTags,
            textSub: textSub,
          ),
        ],
      ),
    );
  }

  Widget _buildTagChipsSection({
    required String label,
    required List<dynamic> tags,
    required Color textSub,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
            color: textSub,
          ),
        ),
        const SizedBox(height: 6),
        Obx(() {
          if (tags.isEmpty) {
            return Text(
              AppHelper.translate("no_tags_yet"),
              style: TextStyle(fontSize: 10.5, color: textSub),
            );
          }
          return Wrap(
            spacing: 5,
            runSpacing: 5,
            children: tags.map((t) {
              final tagName = t['tag']?.toString() ?? '';
              return InkWell(
                onTap: () => controller.filterByTag(tagName),
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8E24AA).withOpacity(0.06),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: const Color(0xFF8E24AA).withOpacity(0.18),
                      width: 0.5,
                    ),
                  ),
                  child: Text(
                    '#$tagName',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF8E24AA),
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        }),
      ],
    );
  }

  // --- MOBILE FAB MENU (RESTORED CUSTOM FLOATING MENU BUTTON WITH HIDE-ON-SCROLL) ---
  Widget _buildMobileFabMenu() {
    return CustomFloatingMenuButton(
      animationController: _fabController,
      isVisible: isFabVisible,
      items: [
        FloatingMenuItem(
          icon: const Icon(Remix.chat_3_line, size: 18),
          label: Text(
            AppHelper.translate('my_posts').toTitleCase(),
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          onTap: () => AppRoutes.pushGlobalScreen(child: const MyPostScreen()),
        ),
        FloatingMenuItem(
          icon: const Icon(Remix.bookmark_line, size: 18),
          label: Text(
            AppHelper.translate('bookmark').toTitleCase(),
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          onTap: () => AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen()),
        ),
        FloatingMenuItem(
          icon: const Icon(Remix.add_line, size: 18),
          label: Text(
            AppHelper.translate('ask_question').toTitleCase(),
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          onTap: () => AppRoutes.pushGlobalScreen(child: const PostFormScreen()),
        ),
      ],
    );
  }
}

// ==========================================
// STICKY HEADER DELEGATE
// ==========================================
class _ForumStickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _ForumStickyHeaderDelegate({
    required this.child,
    this.height = 50.0,
  });

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _ForumStickyHeaderDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}
