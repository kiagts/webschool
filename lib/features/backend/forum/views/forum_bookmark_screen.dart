import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/forum/components/answer_card.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/pagination_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../components/post_card.dart';
import '../controllers/forum_bookmark_controller.dart';

class ForumBookmarkScreen extends StatefulWidget {
  const ForumBookmarkScreen({super.key});

  @override
  State<ForumBookmarkScreen> createState() => _ForumBookmarkScreenState();
}

class _ForumBookmarkScreenState extends State<ForumBookmarkScreen> {
  late ForumBookmarkController controller;
  final ScrollController _scrollController = ScrollController();

  Color get primary => Theme.of(context).colorScheme.primary;
  TextStyle get body => Theme.of(context).textTheme.bodyMedium!;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ForumBookmarkController());
  }

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<ForumBookmarkController>();
      _scrollController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor,
      appBar: AppBar(
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(EvaIcons.arrowBack),
        ),

        title: Text(AppHelper.translate('bookmarks').toSentenceCase(), style: body.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          controller.fetchBookmarkedItems(page: controller.currentPage.value);
        },
        child: Obx(
          () => controller.firstLoading.value
              ? const Center(child: LoadingAnimationWidget())
              : SingleChildScrollView(
                  padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : 0),
                  controller: _scrollController,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBookmarkList(),
                      const SizedBox(height: 16),
                      if (controller.totalPages.value > 1) _buildPagination(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildBookmarkList() {
    return controller.bookmarkedItems.isEmpty && !controller.firstLoading.value
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              AppHelper.translate('no_bookmarks_found'),
              style: body.copyWith(fontSize: 16),
            ),
          )
        : StaggeredGrid.count(
            crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 3 : 1,
            crossAxisSpacing: kSpacing,
            mainAxisSpacing: kSpacing,
            children: controller.bookmarkedItems.map((bookmark) {
              var item = bookmark;
              String type = item['type'];
              dynamic data = item['data'];
              UserModel? author = controller.getAuthorById(type == 'post' ? data.authorId : data.authorId);

              Widget card;
              if (type == 'post') {
                card = PostCard(post: data, author: author);
              } else {
                ForumPostModel? post = item['post'];
                card = AnswerCard(answer: data, post: post, author: author);
              }
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Column(
                    children: [
                      card,
                      if (!ResponsiveBuilder.isDesktop(context))
                        Divider(
                          thickness: 5,
                          color: Theme.of(context).canvasColor,
                        ),
                    ],
                  ),
                  Positioned(
                    top: -6,
                    right: -6,
                    child: IconButton(
                      icon: Icon(Icons.bookmark, color: primary, size: 24),
                      onPressed: () async {
                        await controller.unbookmarkItem(data.id, type, context);
                      },
                    ),
                  ),
                ],
              );
            }).toList(),
          );
  }

  Widget _buildPagination() {
    return PaginationWidget(
      currentPage: controller.currentPage,
      totalPages: controller.totalPages,
      pageSize: controller.pageSize,
      isMobile: !ResponsiveBuilder.isDesktop(context),
      primary: primary,
      selectedSort: '',
      onFetchPosts: ({required page, required sortBy}) => controller.fetchBookmarkedItems(page: page),
    );
  }
}
