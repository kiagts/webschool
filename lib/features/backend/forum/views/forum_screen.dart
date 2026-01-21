import 'dart:ui'; // Required for ImageFilter

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/features/backend/forum/views/my_post_screen.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/custom_floating_menu_button.dart';
import 'package:skulhub/shared_components/backend/widget/pagination_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../components/post_card.dart';
import 'forum_bookmark_screen.dart';
import 'post_form_screen.dart';
import 'topics_screen.dart';

class ForumScreen extends StatefulWidget {
  const ForumScreen({super.key});

  @override
  State<ForumScreen> createState() => _ForumScreenState();
}

class _ForumScreenState extends State<ForumScreen> with TickerProviderStateMixin {
  final ForumController controller = Get.find<ForumController>();
  final ScrollController _scrollController = ScrollController();

  // -- Restored FAB Logic --
  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);
  bool _isUpdatingFab = false;

  @override
  void initState() {
    super.initState();
    _fabController = AnimationController(duration: const Duration(milliseconds: 500), vsync: this);

    // Original scroll listener for FAB visibility
    _scrollController.addListener(() {
      if (_isUpdatingFab) return;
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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: ResponsiveBuilder(
        mobileBuilder: mobileBuilder,
        tabletBuilder: tabletBuilder,
        desktopBuilder: desktopBuilder,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: floatingButton(), // Restored original FAB
    );
  }

  // --- MOBILE BUILDER ---
  Widget mobileBuilder(BuildContext context, BoxConstraints constrain) => Obx(
    () => CustomScrollView(
      controller: _scrollController,
      slivers: [
        MobileSliverAppbar(),

        // Header: Search + Ask Button (Restored)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: buildHeader(),
          ),
        ),

        // Sticky Tabs
        SliverStickyHeader.builder(
          builder: (context, state) {
            return ClipRRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.9),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: buildTabsAndFilter(),
                ),
              ),
            );
          },
          sliver: SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(delegate: SliverChildListDelegate([_buildPostList()])),
          ),
        ),

        // Bottom Content
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                if (controller.totalPages > 1 && !controller.firstLoading.value)
                  PaginationWidget(
                    currentPage: controller.currentPage,
                    totalPages: controller.totalPages,
                    pageSize: controller.pageSize,
                    isMobile: true,
                    primary: Theme.of(context).colorScheme.primary,
                    selectedSort: controller.selectedSort.value,
                    onFetchPosts: ({required page, required sortBy}) => controller.fetchPosts(page: page),
                  ),
                const SizedBox(height: 30),
                if (!controller.firstLoading.value) ...[
                  _buildSideCard(child: _buildPopularPost()),
                  const SizedBox(height: 20),
                  _buildSideCard(child: _popularTags()),
                ],
                // Extra bottom space
                const SizedBox(height: 80),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  // --- DESKTOP BUILDER (2 Columns) ---
  Widget desktopBuilder(BuildContext context, BoxConstraints constrain) {
    return Column(
      children: [
        DesktopAppBar(),
        const SizedBox(height: 20),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Main Content
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 20),
                          child: buildHeader(),
                        ),
                      ),
                      SliverStickyHeader(
                        header: Container(color: Theme.of(context).scaffoldBackgroundColor, padding: const EdgeInsets.only(bottom: 20), child: buildTabsAndFilter()),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                            _buildPostList(),
                            const SizedBox(height: 30),
                            Obx(
                              () => controller.totalPages > 1 && !controller.firstLoading.value
                                  ? PaginationWidget(
                                      currentPage: controller.currentPage,
                                      totalPages: controller.totalPages,
                                      pageSize: controller.pageSize,
                                      isMobile: false,
                                      primary: Theme.of(context).colorScheme.primary,
                                      selectedSort: controller.selectedSort.value,
                                      onFetchPosts: ({required page, required sortBy}) => controller.fetchPosts(page: page),
                                    )
                                  : const SizedBox(),
                            ),
                            const SizedBox(height: 50),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Sidebar
              SizedBox(
                width: 340,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(right: 20, bottom: 20),
                  child: Column(
                    children: [
                      _buildSideCard(child: _buildPopularPost()),
                      const SizedBox(height: 20),
                      _buildSideCard(child: _popularTags()),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget tabletBuilder(BuildContext context, BoxConstraints constrain) => desktopBuilder(context, constrain);

  // --- WIDGETS ---

  Widget _buildSideCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.05)),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  // Restored Header Layout (Search + Button)
  Widget buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 50,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(30), // Restored 30 radius
              border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.05)),
              boxShadow: [BoxShadow(color: Theme.of(context).shadowColor.withOpacity(0.04), blurRadius: 16, offset: const Offset(0, 4))],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.primary.withOpacity(0.7)),
                const SizedBox(width: 14),
                Expanded(
                  child: TextField(
                    controller: controller.searchController,
                    onChanged: (value) => controller.fetchPosts(page: 1),
                    decoration: InputDecoration(
                      hintText: AppHelper.translate('search_topics').toSentenceCase(),
                      enabledBorder: InputBorder.none,
                      border: InputBorder.none,
                      hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 14),
                    ),
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Restored Ask Button
        ElevatedButton.icon(
          onPressed: () => AppRoutes.pushGlobalScreen(child: PostFormScreen()),
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
            minimumSize: Size(50, 50),
            padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isMobile(context) ? 16 : 24, vertical: 16),
            elevation: 8,
            shadowColor: Theme.of(context).colorScheme.primary.withOpacity(0.3),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          ),
          icon: const Icon(EvaIcons.editOutline, size: 18),
          label: Text(
            ResponsiveBuilder.isMobile(context) ? AppHelper.translate('ask').toTitleCase() : AppHelper.translate('ask_question').toTitleCase(),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget buildTabsAndFilter() {
    return Obx(
      () => Row(
        children: [
          // Tabs
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  _buildPillTab('newest', AppHelper.translate('newest').toSentenceCase()),
                  const SizedBox(width: 10),
                  _buildPillTab('active', AppHelper.translate('active').toSentenceCase()),
                  const SizedBox(width: 10),
                  _buildPillTab('unanswered', AppHelper.translate('unanswered').toSentenceCase()),
                ],
              ),
            ),
          ),

          const SizedBox(width: 12),

          // Filter Button
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              shape: BoxShape.circle,
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
              boxShadow: [BoxShadow(color: Theme.of(context).shadowColor.withOpacity(0.05), blurRadius: 10)],
            ),
            child: PopupMenuButton<String>(
              icon: Icon(Icons.filter_list_rounded, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              onSelected: (value) {
                controller.selectedSort.value = value;
                controller.fetchPosts(page: 1);
              },
              itemBuilder: (context) => [
                PopupMenuItem(value: 'highest_score', child: Text(AppHelper.translate('highest_score'))),
                PopupMenuItem(value: 'most_frequent', child: Text(AppHelper.translate('most_frequent'))),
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
        controller.fetchPosts(page: 1);
      },
      borderRadius: BorderRadius.circular(30),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? primary : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: isActive ? primary : Theme.of(context).dividerColor.withOpacity(0.1), width: 1),
          boxShadow: isActive ? [BoxShadow(color: primary.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 2))] : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            fontSize: 13,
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
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              children: controller.posts.map((post) {
                UserModel? author = controller.authors[post.authorId];
                return PostCard(post: post, author: author);
              }).toList(),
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
          highlightColor: Theme.of(context).colorScheme.surface,
          child: Container(
            height: 220,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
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
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Theme.of(context).disabledColor.withOpacity(0.08), shape: BoxShape.circle),
              child: Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor),
            ),
            const SizedBox(height: 20),
            Text(
              AppHelper.translate('no_questions_found').toTitleCase(),
              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 16, fontWeight: FontWeight.w600),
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
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(EvaIcons.trendingUpOutline, color: Colors.orange, size: 18),
            ),
            const SizedBox(width: 12),
            Text(
              AppHelper.translate('popular_posts').toTitleCase(),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Obx(() {
          return Column(
            children: controller.popularPosts.asMap().entries.map((entry) {
              final post = entry.value;
              final index = entry.key;
              return Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: InkWell(
                  onTap: () => context.go('${AppUrl.forum}/details?id=${post.id}'),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${index + 1}",
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.primary.withOpacity(0.15)),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          post.title,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.5, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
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
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.purple.withOpacity(0.1), shape: BoxShape.circle),
            child: const Icon(EvaIcons.hashOutline, color: Colors.purple, size: 18),
          ),
          const SizedBox(width: 12),
          Text(
            AppHelper.translate('trending_tags').toSentenceCase(),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
        ],
      ),
      const SizedBox(height: 24),
      _buildTagSection('Today', controller.dailyTags),
      Divider(height: 48, color: Theme.of(context).dividerColor.withOpacity(0.05)),
      _buildTagSection('Weekly', controller.weeklyTags),
    ],
  );

  Widget _buildTagSection(String title, List<dynamic> tags) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Theme.of(context).disabledColor),
        ),
        const SizedBox(height: 16),
        Obx(() {
          if (tags.isEmpty) return Text("No tags yet", style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor));
          return Wrap(
            spacing: 8,
            runSpacing: 10,
            children: tags
                .map(
                  (t) => InkWell(
                    onTap: () => context.go('${AppUrl.forum}/tags?value=${t['tag']}'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Theme.of(context).colorScheme.secondary.withOpacity(0.1)),
                      ),
                      child: Text(
                        '#${t['tag']}',
                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.w700),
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

  // --- Restored Original CustomFloatingMenuButton ---
  Widget floatingButton() {
    final userController = Get.find<UserController>();
    String userRole = userController.userData.value?.role ?? 'student';
    final isAdmin = userRole == 'admin';

    return CustomFloatingMenuButton(
      animationController: _fabController,
      isVisible: isFabVisible,
      items: [
        if (isAdmin)
          FloatingMenuItem(
            icon: const Icon(EvaIcons.folderOutline),
            label: Text(AppHelper.translate('topics'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
            onTap: () => AppRoutes.pushGlobalScreen(child: const TopicsScreen()),
          ),
        FloatingMenuItem(
          icon: const Icon(EvaIcons.paperPlaneOutline),
          label: Text(AppHelper.translate('my_posts'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          onTap: () => AppRoutes.pushGlobalScreen(child: const MyPostScreen()),
        ),
        FloatingMenuItem(
          icon: const Icon(EvaIcons.bookmarkOutline),
          label: Text(AppHelper.translate('bookmark'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          onTap: () => AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen()),
        ),
        FloatingMenuItem(
          icon: const Icon(EvaIcons.plus),
          label: Text(AppHelper.translate('ask_question'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          onTap: () => AppRoutes.pushGlobalScreen(child: const PostFormScreen()),
        ),
      ],
    );
  }
}
