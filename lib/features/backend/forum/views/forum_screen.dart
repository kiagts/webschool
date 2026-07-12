// forum_screen.dart
import 'dart:ui';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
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
  final ForumController controller = Get.find<ForumController>();
  final ScrollController _scrollController = ScrollController();

  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);
  bool _isUpdatingFab = false;

  @override
  void initState() {
    super.initState();
    _fabController = AnimationController(duration: const Duration(milliseconds: 500), vsync: this);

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

      // Infinite scroll logic
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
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
    return Scaffold(
      backgroundColor: Colors.transparent, // Transparan agar mengikuti BackendWrapper
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // === GLOBAL HEADER TITLE ===
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Community Forum',
                  style: TextStyle(
                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Discuss, share knowledge, and connect with your academic community',
                  style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
                ),
              ],
            ),
          ),

          // === MAIN CONTENT (Scrollable Area) ===
          Expanded(
            child: ResponsiveBuilder(
              mobileBuilder: (context, constraints) => mobileBuilder(context, constraints),
              desktopBuilder: (context, constraints) => desktopBuilder(context, constraints),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: floatingButton(),
    );
  }

  Widget mobileBuilder(BuildContext context, BoxConstraints constrain) => Obx(
    () => RefreshIndicator(
      onRefresh: () async => controller.fetchPosts(isRefresh: true),
      color: Theme.of(context).colorScheme.primary,
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: buildHeader(),
            ),
          ),
          SliverStickyHeader.builder(
            builder: (context, state) {
              return ClipRRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    // Membuat sticky header sedikit transparan dan serasi dengan warna scaffold
                    color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.85),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: buildTabsAndFilter(),
                  ),
                ),
              );
            },
            sliver: SliverList(delegate: SliverChildListDelegate([_buildPostList()])),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 100), // Ruang bawah untuk FAB
              child: Column(
                children: [
                  if (controller.isFetchingMore.value)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
                    ),

                  if (!controller.firstLoading.value && controller.posts.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildSideCard(child: _buildPopularPost()),
                    const SizedBox(height: 16),
                    _buildSideCard(child: _popularTags()),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget desktopBuilder(BuildContext context, BoxConstraints constrain) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // AREA POSTING UTAMA
        Expanded(
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16, right: 20),
                  child: buildHeader(),
                ),
              ),
              SliverStickyHeader(
                header: ClipRRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      padding: const EdgeInsets.only(bottom: 16, right: 20, top: 4),
                      color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.85),
                      child: buildTabsAndFilter(),
                    ),
                  ),
                ),
                sliver: SliverPadding(
                  padding: const EdgeInsets.only(right: 20),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _buildPostList(),
                      Obx(() {
                        if (controller.isFetchingMore.value) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
                            ),
                          );
                        }
                        return const SizedBox(height: 30);
                      }),
                      const SizedBox(height: 50),
                    ]),
                  ),
                ),
              ),
            ],
          ),
        ),
        // AREA SIDEBAR KANAN (POPULAR POSTS & TAGS)
        SizedBox(
          width: 300,
          child: SingleChildScrollView(
            child: Column(
              children: [
                _buildSideCard(child: _buildPopularPost()),
                const SizedBox(height: 16),
                _buildSideCard(child: _popularTags()),
                const SizedBox(height: 50), // Ruang untuk scroll
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --- KUMPULAN WIDGET PENDUKUNG ---

  Widget _buildSideCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16), // Radius disamakan dengan panel lain
        border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.05), width: 1.5),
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

  Widget buildHeader() {
    bool isMobile = ResponsiveBuilder.isMobile(context);
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12), // Menggunakan radius card biasa
              border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.05), width: 1.5),
              boxShadow: [BoxShadow(color: Theme.of(context).shadowColor.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2))],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(EvaIcons.searchOutline, size: 20, color: Theme.of(context).colorScheme.primary.withOpacity(0.7)),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: controller.searchController,
                    onSubmitted: (value) => controller.fetchPosts(isRefresh: true),
                    decoration: InputDecoration(
                      hintText: AppHelper.translate('search_topics').toSentenceCase(),
                      enabledBorder: InputBorder.none,
                      border: InputBorder.none,
                      hintStyle: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
                    ),
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        ElevatedButton.icon(
          onPressed: () => AppRoutes.pushGlobalScreen(child: const PostFormScreen()),
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size(44, 44),
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 20, vertical: 0),
            elevation: 0, // Dibuat flat
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: Icon(EvaIcons.editOutline, size: isMobile ? 16 : 18),
          label: Text(
            isMobile ? AppHelper.translate('ask').toTitleCase() : AppHelper.translate('ask_question').toTitleCase(),
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: isMobile ? 12 : 13),
          ),
        ),
      ],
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
                  _buildPillTab('newest', AppHelper.translate('newest').toSentenceCase()),
                  const SizedBox(width: 8),
                  _buildPillTab('active', AppHelper.translate('active').toSentenceCase()),
                  const SizedBox(width: 8),
                  _buildPillTab('unanswered', AppHelper.translate('unanswered').toSentenceCase()),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            height: 36,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              shape: BoxShape.circle,
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
            ),
            child: PopupMenuButton<String>(
              icon: Icon(Icons.filter_list_rounded, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              onSelected: (value) {
                controller.selectedSort.value = value;
                controller.fetchPosts(isRefresh: true);
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'highest_score',
                  child: Text(AppHelper.translate('highest_score'), style: const TextStyle(fontSize: 13)),
                ),
                PopupMenuItem(
                  value: 'most_frequent',
                  child: Text(AppHelper.translate('most_frequent'), style: const TextStyle(fontSize: 13)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillTab(String value, String label) {
    final bool isActive = controller.selectedSort.value == value;
    final primary = Theme.of(context).colorScheme.primary;

    return InkWell(
      onTap: () {
        controller.selectedSort.value = value;
        controller.fetchPosts(isRefresh: true);
      },
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? primary : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isActive ? primary : Theme.of(context).dividerColor.withOpacity(0.1), width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : Theme.of(context).disabledColor,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildPostList() {
    return Obx(
      () => controller.firstLoading.value
          ? _buildShimmerGrid()
          : controller.posts.isEmpty
          ? _buildEmptyState()
          : StaggeredGrid.count(
              crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: controller.posts.map((post) {
                return PostCard(post: post);
              }).toList(),
            ),
    );
  }

  Widget _buildShimmerGrid() {
    return StaggeredGrid.count(
      crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: List.generate(
        4,
        (index) => Shimmer.fromColors(
          baseColor: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
          highlightColor: Theme.of(context).cardColor,
          child: Container(
            height: 180,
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
              decoration: BoxDecoration(color: Theme.of(context).disabledColor.withOpacity(0.08), shape: BoxShape.circle),
              child: Icon(EvaIcons.inboxOutline, size: 40, color: Theme.of(context).disabledColor),
            ),
            const SizedBox(height: 16),
            Text(
              AppHelper.translate('no_questions_found').toTitleCase(),
              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPopularPost() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
              child: const Icon(EvaIcons.trendingUpOutline, color: Colors.orange, size: 16),
            ),
            const SizedBox(width: 10),
            Text(
              AppHelper.translate('popular_posts').toTitleCase(),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Obx(() {
          return Column(
            children: controller.popularPosts.asMap().entries.map((entry) {
              final post = entry.value;
              final index = entry.key;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => context.go('${AppUrl.forum}/details?id=${post.id}'),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${index + 1}",
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary.withOpacity(0.3)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          post.title,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, height: 1.4, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.85)),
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

  Widget _popularTags() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: Colors.purple.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
            child: const Icon(EvaIcons.hashOutline, color: Colors.purple, size: 16),
          ),
          const SizedBox(width: 10),
          Text(
            AppHelper.translate('trending_tags').toSentenceCase(),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
        ],
      ),
      const SizedBox(height: 16),
      _buildTagSection('Today', controller.dailyTags),
      Divider(height: 24, color: Theme.of(context).dividerColor.withOpacity(0.05)),
      _buildTagSection('Weekly', controller.weeklyTags),
    ],
  );

  Widget _buildTagSection(String title, List<dynamic> tags) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: Theme.of(context).disabledColor),
        ),
        const SizedBox(height: 10),
        Obx(() {
          if (tags.isEmpty) return Text("No tags yet", style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor));
          return Wrap(
            spacing: 6,
            runSpacing: 8,
            children: tags
                .map(
                  (t) => InkWell(
                    onTap: () => context.go('${AppUrl.forum}/tags?value=${t['tag']}'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6), // Radius diperkecil agar rapi
                        border: Border.all(color: Theme.of(context).colorScheme.secondary.withOpacity(0.1)),
                      ),
                      child: Text(
                        '#${t['tag']}',
                        style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                )
                .toList(),
          );
        }),
      ],
    );
  }

  Widget floatingButton() {
    final userController = Get.find<UserController>();
    String userRole = userController.userData.value?.role ?? 'student';
    final isAdmin = userRole == 'admin';

    return CustomFloatingMenuButton(
      animationController: _fabController,
      isVisible: isFabVisible,
      items: [
        FloatingMenuItem(
          icon: const Icon(EvaIcons.paperPlaneOutline),
          label: Text(AppHelper.translate('my_posts'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13)),
          onTap: () => AppRoutes.pushGlobalScreen(child: const MyPostScreen()),
        ),
        FloatingMenuItem(
          icon: const Icon(EvaIcons.bookmarkOutline),
          label: Text(AppHelper.translate('bookmark'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13)),
          onTap: () => AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen()),
        ),
        FloatingMenuItem(
          icon: const Icon(EvaIcons.plus),
          label: Text(AppHelper.translate('ask_question'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13)),
          onTap: () => AppRoutes.pushGlobalScreen(child: const PostFormScreen()),
        ),
      ],
    );
  }
}
