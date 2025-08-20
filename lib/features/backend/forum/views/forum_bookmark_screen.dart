import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/forum/components/answer_card.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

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
    Get.delete<ForumBookmarkController>();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(EvaIcons.arrowBack),
        ),
        centerTitle: false,
        title: Text(tr('bookmarks'), style: body.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          controller.fetchBookmarkedItems(page: controller.currentPage.value);
        },
        child: Obx(
          () => controller.firstLoading.value
              ? const Center(child: LoadingAnimationWidget())
              : SingleChildScrollView(
                  controller: _scrollController,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 1200),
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
              tr('no_bookmarks_found'),
              style: body.copyWith(fontSize: 16),
            ),
          )
        : ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: controller.bookmarkedItems.length,
            separatorBuilder: (context, index) => Divider(height: 1, color: Colors.grey.shade200),
            itemBuilder: (context, index) {
              var item = controller.bookmarkedItems[index];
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

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: card),
                  IconButton(
                    icon: Icon(
                      Icons.bookmark,
                      color: primary,
                      size: 24,
                    ),
                    onPressed: () async {
                      await controller.unbookmarkItem(data.id, type, context);
                    },
                  ),
                ],
              );
            },
          );
  }

  Widget _buildPagination() {
    return Obx(
      () => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton(
            onPressed: controller.currentPage.value > 1
                ? () {
                    controller.fetchBookmarkedItems(page: controller.currentPage.value - 1);
                  }
                : null,
            child: Text(
              tr('prev'),
              style: body.copyWith(
                fontSize: 14,
                color: controller.currentPage.value > 1 ? primary : Colors.grey.shade400,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _buildPageNumbers(),
          const SizedBox(width: 8),
          TextButton(
            onPressed: controller.currentPage.value < controller.totalPages.value
                ? () {
                    controller.fetchBookmarkedItems(page: controller.currentPage.value + 1);
                  }
                : null,
            child: Text(
              tr('next'),
              style: body.copyWith(
                fontSize: 14,
                color: controller.currentPage.value < controller.totalPages.value ? primary : Colors.grey.shade400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageNumbers() {
    const int maxVisiblePages = 5;
    List<Widget> pageButtons = [];
    int currentPage = controller.currentPage.value;
    int totalPages = controller.totalPages.value;

    int startPage = (currentPage - maxVisiblePages ~/ 2).clamp(1, totalPages);
    int endPage = (startPage + maxVisiblePages - 1).clamp(1, totalPages);

    if (endPage == totalPages) {
      startPage = (endPage - maxVisiblePages + 1).clamp(1, totalPages);
    }

    if (startPage > 1) {
      pageButtons.add(_buildPageButton(1));
      if (startPage > 2) {
        pageButtons.add(const Text('...', style: TextStyle(fontSize: 14)));
      }
    }

    for (int i = startPage; i <= endPage; i++) {
      pageButtons.add(_buildPageButton(i));
    }

    if (endPage < totalPages) {
      if (endPage < totalPages - 1) {
        pageButtons.add(const Text('...', style: TextStyle(fontSize: 14)));
      }
      pageButtons.add(_buildPageButton(totalPages));
    }

    return Row(
      children: pageButtons,
    );
  }

  Widget _buildPageButton(int page) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: GestureDetector(
        onTap: () {
          controller.fetchBookmarkedItems(page: page);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: controller.currentPage.value == page ? primary : Colors.transparent,
            border: Border.all(color: controller.currentPage.value == page ? primary : Colors.grey.shade300),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            page.toString(),
            style: body.copyWith(
              fontSize: 14,
              color: controller.currentPage.value == page ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}
