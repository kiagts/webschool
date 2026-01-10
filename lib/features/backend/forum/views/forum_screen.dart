import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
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
import 'package:skulhub/utils/helpers/task_helper.dart';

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
  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);
  bool _isUpdatingFab = false;

  TaskType? filter;

  @override
  void initState() {
    super.initState();

    _fabController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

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
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: mobileBuilder,
        tabletBuilder: tabletBuilder,
        desktopBuilder: desktopBuilder,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: floatingButton(),
    );
  }

  Widget mobileBuilder(BuildContext context, BoxConstraints constrain) => Obx(
    () => CustomScrollView(
      controller: _scrollController,
      slivers: [
        MobileSliverAppbar(),
        SliverToBoxAdapter(
          child: Container(color: Theme.of(context).cardColor, padding: EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0), child: buildHeader()),
        ),
        SliverStickyHeader.builder(
          builder: (context, state) {
            return Container(color: Theme.of(context).cardColor, padding: EdgeInsets.fromLTRB(kSpacing, kSpacing * 2, kSpacing, kSpacing), child: buildTabsAndFilter());
          },
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: _buildPostList(),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Obx(
            () => controller.totalPages > 1 && !controller.firstLoading.value
                ? PaginationWidget(
                    currentPage: controller.currentPage,
                    totalPages: controller.totalPages,
                    pageSize: controller.pageSize,
                    isMobile: true,
                    primary: Theme.of(context).colorScheme.primary,
                    selectedSort: controller.selectedSort.value,
                    onFetchPosts: ({required page, required sortBy}) {
                      controller.fetchPosts(page: page);
                    },
                  )
                : SizedBox(),
          ),
        ),
        if (!controller.firstLoading.value) ...[
          SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.all(kSpacing),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(kBorderRadius),
                color: Theme.of(context).cardColor,
              ),
              child: _buildPopularPost(),
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: kSpacing)),
          SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.all(kSpacing),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(kBorderRadius),
                color: Theme.of(context).cardColor,
              ),
              child: _popularTags(),
            ),
          ),
        ],
        SliverToBoxAdapter(child: SafeArea(top: false, child: SizedBox())),
      ],
    ),
  );

  Widget tabletBuilder(BuildContext context, BoxConstraints constrain) {
    return Column(
      children: [
        MobileAppbar(),
        SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              child: ListView(
                controller: _scrollController,
                padding: EdgeInsets.zero,
                children: [
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: kSpacing * 2),
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        buildTabsAndFilter(),
                        Spacer(),
                        SizedBox(width: 400, child: buildHeader()),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: kSpacing * 2, vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              _buildPostList(),
                              SizedBox(height: 10),
                              Obx(
                                () => controller.totalPages > 1 && !controller.firstLoading.value
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 30),
                                        child: PaginationWidget(
                                          currentPage: controller.currentPage,
                                          totalPages: controller.totalPages,
                                          pageSize: controller.pageSize,
                                          isMobile: false,
                                          primary: Theme.of(context).colorScheme.primary,
                                          selectedSort: controller.selectedSort.value,
                                          onFetchPosts: ({required page, required sortBy}) {
                                            controller.fetchPosts(page: page);
                                          },
                                        ),
                                      )
                                    : SizedBox(),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: kSpacing),
                        SizedBox(
                          width: 220,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: double.infinity,
                                constraints: BoxConstraints(minHeight: 100),
                                padding: EdgeInsets.all(kSpacing),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(5),
                                  color: Theme.of(context).cardColor,
                                ),
                                child: _buildPopularPost(),
                              ),
                              SizedBox(height: kSpacing),
                              Container(
                                width: double.infinity,
                                constraints: BoxConstraints(minHeight: 100),
                                padding: EdgeInsets.all(kSpacing),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(5),
                                  color: Theme.of(context).cardColor,
                                ),
                                child: _popularTags(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget desktopBuilder(BuildContext context, BoxConstraints constrain) {
    return Column(
      children: [
        DesktopAppBar(),
        SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              child: ListView(
                controller: _scrollController,
                padding: EdgeInsets.zero,
                children: [
                  Container(
                    margin: EdgeInsets.symmetric(horizontal: kSpacing * 2),
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        buildTabsAndFilter(),
                        Spacer(),
                        SizedBox(width: 400, child: buildHeader()),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: kSpacing * 2, vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              _buildPostList(),
                              SizedBox(height: 10),
                              Obx(
                                () => controller.totalPages > 1 && !controller.firstLoading.value
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 30),
                                        child: PaginationWidget(
                                          currentPage: controller.currentPage,
                                          totalPages: controller.totalPages,
                                          pageSize: controller.pageSize,
                                          isMobile: false,
                                          primary: Theme.of(context).colorScheme.primary,
                                          selectedSort: controller.selectedSort.value,
                                          onFetchPosts: ({required page, required sortBy}) {
                                            controller.fetchPosts(page: page);
                                          },
                                        ),
                                      )
                                    : SizedBox(),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: kSpacing),
                        SizedBox(
                          width: 280,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: double.infinity,
                                constraints: BoxConstraints(minHeight: 100),
                                padding: EdgeInsets.all(kSpacing),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(5),
                                  color: Theme.of(context).cardColor,
                                ),
                                child: _buildPopularPost(),
                              ),
                              SizedBox(height: kSpacing),
                              Container(
                                width: double.infinity,
                                constraints: BoxConstraints(minHeight: 100),
                                padding: EdgeInsets.all(kSpacing),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(5),
                                  color: Theme.of(context).cardColor,
                                ),
                                child: _popularTags(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox(
          width: ResponsiveBuilder.isMobile(context) ? 200 : 250,
          height: 35,
          child: TextField(
            controller: controller.searchController,
            onChanged: (value) {
              controller.fetchPosts(page: 1);
            },
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate('search').toTitleCase(),
              prefixIcon: Icon(Icons.search, size: 20),
            ),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
          ),
        ),
        ElevatedButton(
          onPressed: () => AppRoutes.pushGlobalScreen(child: PostFormScreen()),
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).primaryColor,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          ),
          child: Text(
            AppHelper.translate('ask_question').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget floatingButton() {
    final userController = Get.find<UserController>();
    String userRole = userController.userData.value?.role ?? 'student';
    final isAdmin = userRole == 'admin';
    final theme = Theme.of(context);

    return CustomFloatingMenuButton(
      animationController: _fabController,
      isVisible: isFabVisible,
      padding: ResponsiveBuilder.isDesktop(context) ? EdgeInsets.zero : null,
      items: [
        if (isAdmin)
          FloatingMenuItem(
            icon: Icon(EvaIcons.folderOutline, color: theme.colorScheme.onSurface),
            label: floatingText(AppHelper.translate('topics')),
            onTap: () => AppRoutes.pushGlobalScreen(child: const TopicsScreen()),
          ),
        FloatingMenuItem(
          icon: Icon(EvaIcons.paperPlaneOutline, color: theme.colorScheme.onSurface),
          label: floatingText(AppHelper.translate('my_posts')),
          onTap: () => AppRoutes.pushGlobalScreen(child: const MyPostScreen()),
        ),
        FloatingMenuItem(
          icon: Icon(EvaIcons.bookmarkOutline, color: theme.colorScheme.onSurface),
          label: floatingText(AppHelper.translate('bookmark')),
          onTap: () => AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen()),
        ),
        FloatingMenuItem(
          icon: Icon(EvaIcons.plus, color: theme.colorScheme.onSurface),
          label: floatingText(AppHelper.translate('ask_question')),
          onTap: () => AppRoutes.pushGlobalScreen(child: const PostFormScreen()),
        ),
      ],
    );
  }

  Widget floatingText(String text) => Text(
    text.toTitleCase(),
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurface,
    ),
  );

  Widget buildTabsAndFilter() {
    return Obx(
      () => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        child: Row(
          children: [
            _buildSortTab('newest', AppHelper.translate('newest').toSentenceCase()),
            const SizedBox(width: 8),
            _buildSortTab('active', AppHelper.translate('active').toSentenceCase()),
            const SizedBox(width: 8),
            _buildSortTab('unanswered', AppHelper.translate('unanswered').toSentenceCase()),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              onSelected: (value) {
                controller.selectedSort.value = value;
                controller.fetchPosts(page: 1);
              },
              itemBuilder: (context) {
                TextStyle? textStyle(itemValue) => Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  color: itemValue == controller.selectedSort.value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                );
                return [
                  PopupMenuItem(
                    value: 'highest_score',
                    child: Text(AppHelper.translate('highest_score').toSentenceCase(), style: textStyle('highest_score')),
                  ),
                  PopupMenuItem(
                    value: 'most_frequent',
                    child: Text(AppHelper.translate('most_frequent').toSentenceCase(), style: textStyle('most_frequent')),
                  ),
                ];
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: ['highest_score', 'most_frequent'].contains(controller.selectedSort.value) ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.transparent,
                  border: Border.all(color: ['highest_score', 'most_frequent'].contains(controller.selectedSort.value) ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
                  borderRadius: BorderRadius.circular(kBorderRadius),
                ),
                child: Row(
                  children: [
                    Text(
                      AppHelper.translate('more').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        color: ['highest_score', 'most_frequent'].contains(controller.selectedSort.value) ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.arrow_drop_down, size: 16, color: ['highest_score', 'most_frequent'].contains(controller.selectedSort.value) ? Theme.of(context).primaryColor : null),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortTab(String value, String label) {
    return Obx(
      () => InkWell(
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onTap: () {
          controller.selectedSort.value = value;
          controller.fetchPosts(page: 1);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: controller.selectedSort.value == value ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.transparent,
            border: Border.all(color: controller.selectedSort.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
            borderRadius: BorderRadius.circular(kBorderRadius),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              color: controller.selectedSort.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPostList() {
    return Obx(
      () => controller.firstLoading.value
          ? StaggeredGrid.count(
              crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
              mainAxisSpacing: kSpacing,
              crossAxisSpacing: kSpacing,
              children: List.generate(
                6,
                (index) => StaggeredGridTile.fit(
                  crossAxisCellCount: 1,
                  child: Shimmer.fromColors(
                    baseColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
                    highlightColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: [200.0, 180.0, 190.0, 260.0, 200.0, 220.0][index], // Varying heights
                      ),
                    ),
                  ),
                ),
              ),
            )
          : controller.posts.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                AppHelper.translate('no_questions_found').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15),
              ),
            )
          : StaggeredGrid.count(
              crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 2,
              mainAxisSpacing: kSpacing,
              crossAxisSpacing: kSpacing,
              children: controller.posts.map((post) {
                UserModel? author = controller.authors[post.authorId];
                return StaggeredGridTile.fit(
                  crossAxisCellCount: 1,
                  child: ResponsiveBuilder.isMobile(context)
                      ? Column(
                          children: [
                            PostCard(post: post, author: author),
                            Divider(
                              thickness: 5,
                              color: Theme.of(context).canvasColor,
                            ),
                          ],
                        )
                      : PostCard(post: post, author: author),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildPopularPost() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('popular_posts').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 12),
        Obx(() {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: controller.popularPosts.map((post) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  hoverColor: Colors.transparent,
                  onTap: () => context.go('${AppUrl.forum}/details?id=${post.id}'),
                  child: Text(
                    post.title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              );
            }).toList(),
          );
        }),
      ],
    );
  }

  Widget _popularTags() => SizedBox(
    width: double.infinity,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('trending_tags').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Text(
          AppHelper.translate('today').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        Obx(() {
          if (controller.dailyTags.isEmpty) {
            return Text(
              AppHelper.translate('no_tags_available').toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            );
          }
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: controller.dailyTags.map((tagData) {
              return InkWell(
                splashColor: Colors.transparent,
                hoverColor: Colors.transparent,
                onTap: () => context.go('${AppUrl.forum}/tags?value=${tagData['tag']}'),
                child: Text(
                  '#${tagData['tag']} ${tagData['count']}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              );
            }).toList(),
          );
        }),
        const SizedBox(height: 12),
        Text(
          AppHelper.translate('weekly').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        Obx(() {
          if (controller.weeklyTags.isEmpty) {
            return Text(
              AppHelper.translate('no_tags_available').toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            );
          }
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: controller.weeklyTags.map((tagData) {
              return InkWell(
                splashColor: Colors.transparent,
                hoverColor: Colors.transparent,
                onTap: () => context.go('${AppUrl.forum}/tags?value=${tagData['tag']}'),
                child: Text(
                  '#${tagData['tag']} ${tagData['count']}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              );
            }).toList(),
          );
        }),
        const SizedBox(height: 12),
        Text(
          AppHelper.translate('monthly').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        Obx(() {
          if (controller.monthlyTags.isEmpty) {
            return Text(
              AppHelper.translate('no_tags_available').toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            );
          }
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: controller.monthlyTags.map((tagData) {
              return InkWell(
                splashColor: Colors.transparent,
                hoverColor: Colors.transparent,
                onTap: () => context.go('${AppUrl.forum}/tags?value=${tagData['tag']}'),
                child: Text(
                  '#${tagData['tag']} ${tagData['count']}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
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
