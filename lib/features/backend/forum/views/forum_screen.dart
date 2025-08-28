import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/slivers/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/custom_floating_menu_button.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/horizontal_filter_menu.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/pagination_widget.dart';
import 'package:skulhub/shared_components/backend/widget/sticky_header_delegate.dart';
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
  late ForumController controller;
  final ScrollController _scrollController = ScrollController();
  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);
  bool _isUpdatingFab = false;
  bool _isDisposed = false;
  late TabController _tabController;

  TaskType? filter;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ForumController());

    _tabController = TabController(length: 5, vsync: this);

    _fabController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _scrollController.addListener(() {
      if (_isUpdatingFab) return;
      _isUpdatingFab = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final offset = _scrollController.offset;
        //debugPrint('Parent scroll offset: $offset, FAB visible: ${isFabVisible.value}');
        if (offset <= 150 && !isFabVisible.value) {
          //debugPrint('Showing FAB');
          isFabVisible.value = true;
        } else if (offset > 150 && isFabVisible.value) {
          //debugPrint('Hiding FAB');
          isFabVisible.value = false;
        }
        _isUpdatingFab = false;
      });
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    Get.delete<ForumController>();
    _scrollController.dispose();
    _fabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ResponsiveBuilder(
        mobileBuilder: mobileBuilder,
        tabletBuilder: mobileBuilder,
        desktopBuilder: desktopBuilder,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: floatingButton(),
    );
  }

  Widget mobileBuilder(BuildContext context, BoxConstraints constrain) => CustomScrollView(
    controller: _scrollController,
    slivers: [
      MobileSliverAppbar(),
      SliverToBoxAdapter(child: buildHeader()),
      SliverStickyHeader.builder(
        builder: (context, state) {
          return buildTabsAndFilter();
        },
        sliver: SliverToBoxAdapter(
          child: _buildPostList(),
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
      SliverToBoxAdapter(child: SafeArea(top: false, child: SizedBox())),
    ],
  );

  Widget desktopBuilder(BuildContext context, BoxConstraints constrain) => CustomScrollView(
    controller: _scrollController,
    slivers: [
      MobileSliverAppbar(),
      SliverToBoxAdapter(child: buildHeader()),
      SliverStickyHeader.builder(
        builder: (context, state) {
          return buildTabsAndFilter();
        },
        sliver: SliverToBoxAdapter(
          child: _buildPostList(),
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
      SliverToBoxAdapter(child: SafeArea(top: false, child: SizedBox())),
    ],
  );

  Widget buildHeader() {
    return Container(
      color: Theme.of(context).cardColor,
      padding: EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SizedBox(
            width: ResponsiveBuilder.isMobile(context) ? 200 : 250,
            height: 35,
            child: TextField(
              controller: controller.searchController,
              onChanged: (value) {
                controller.fetchPosts(
                  page: 1,
                );
              },
              decoration: InputDecoration(
                hintText: AppHelper.translate('search').toTitleCase(),
                hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                prefixIcon: Icon(Icons.search, size: 20),
                filled: true,
                fillColor: Theme.of(context).cardColor,
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3), width: 1),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3), width: 1),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: BorderSide(color: Theme.of(context).primaryColor, width: 1),
                ),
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
      ),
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
          onTap: () => AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen()),
        ),
        FloatingMenuItem(
          icon: Icon(EvaIcons.bookmarkOutline, color: theme.colorScheme.onSurface),
          label: floatingText(AppHelper.translate('bookmark')),
          onTap: () => AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen()),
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
      () => Container(
        color: Theme.of(context).cardColor,
        padding: EdgeInsets.fromLTRB(kSpacing, kSpacing * 2, kSpacing, kSpacing),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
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
                  TextStyle? textStyle(itemValue) => Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: itemValue == controller.selectedSort.value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6));
                  return [
                    PopupMenuItem(
                      value: 'highest_score',
                      child: Text(AppHelper.translate('highest_score').toSentenceCase(), style: textStyle('highest_score')),
                    ),
                    PopupMenuItem(
                      value: 'most_frequent',
                      child: Text(
                        AppHelper.translate('most_frequent').toSentenceCase(),
                        style: textStyle('most_frequent'),
                      ),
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
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: ['highest_score', 'most_frequent'].contains(controller.selectedSort.value) ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: controller.selectedSort.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
          ),
        ),
      ),
    );
  }

  Widget _buildPostList() {
    return Obx(
      () => controller.firstLoading.value
          ? SizedBox(
              height: 300,
              child: LoadingAnimationWidget(),
            )
          : controller.posts.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(AppHelper.translate('no_questions_found').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15)),
            )
          : ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.all(10),
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.posts.length,
              separatorBuilder: (context, index) => SizedBox(height: 10),
              itemBuilder: (context, index) {
                UserModel? author = controller.authors[controller.posts[index].authorId];
                return PostCard(post: controller.posts[index], author: author);
              },
            ),
    );
  }
}
