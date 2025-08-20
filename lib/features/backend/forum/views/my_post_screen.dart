import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import '../components/post_card.dart';
import '../controllers/my_posts_controller.dart';

class MyPostScreen extends StatefulWidget {
  const MyPostScreen({super.key});

  @override
  State<MyPostScreen> createState() => _MyPostScreenState();
}

class _MyPostScreenState extends State<MyPostScreen> {
  late MyPostsController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(MyPostsController());
  }

  @override
  void dispose() {
    Get.delete<MyPostsController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBuilder.isMobile(context);

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: Icon(EvaIcons.arrowBack),
        ),
        title: Text(
          tr('my_posts'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return LoadingAnimationWidget();
        }
        return SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 1200),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (controller.posts.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          tr('no_posts_found'),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 16,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: controller.posts.length,
                        separatorBuilder: (context, index) => Divider(
                          height: 1,
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                        itemBuilder: (context, index) {
                          final post = controller.posts[index];
                          final author = controller.getAuthorById(post.authorId);
                          return PostCard(
                            post: post,
                            author: author,
                          );
                        },
                      ),
                    const SizedBox(height: 16),
                    if (controller.totalPages.value > 1) _buildPagination(isMobile: isMobile),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildPagination({required bool isMobile}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TextButton(
          onPressed: controller.currentPage.value > 1 ? () => controller.goToPage(controller.currentPage.value - 1) : null,
          child: Text(
            tr('prev'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: controller.currentPage.value > 1 ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.5),
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (!isMobile) ...[
          _buildPageNumbers(),
          const SizedBox(width: 8),
        ],
        TextButton(
          onPressed: controller.currentPage.value < controller.totalPages.value ? () => controller.goToPage(controller.currentPage.value + 1) : null,
          child: Text(
            tr('next'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: controller.currentPage.value < controller.totalPages.value ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.5),
            ),
          ),
        ),
        const SizedBox(width: 16),
        if (!isMobile) ...[
          Row(
            children: [
              Text(
                tr('per_page'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 8),
              _buildPerPageSelector(),
            ],
          ),
        ],
      ],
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
        pageButtons.add(
          Text(
            '...',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
          ),
        );
      }
    }

    for (int i = startPage; i <= endPage; i++) {
      pageButtons.add(_buildPageButton(i));
    }

    if (endPage < totalPages) {
      if (endPage < totalPages - 1) {
        pageButtons.add(
          Text(
            '...',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
          ),
        );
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
        onTap: () => controller.goToPage(page),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: controller.currentPage.value == page ? Theme.of(context).colorScheme.primary : Colors.transparent,
            border: Border.all(
              color: controller.currentPage.value == page ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outline,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            page.toString(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: controller.currentPage.value == page ? Theme.of(context).colorScheme.onPrimary : Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPerPageSelector() {
    return PopupMenuButton<int>(
      onSelected: (value) {
        controller.changePageSize(value);
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 2,
          child: Text(
            '2',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        PopupMenuItem(
          value: 15,
          child: Text(
            '15',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        PopupMenuItem(
          value: 30,
          child: Text(
            '30',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        PopupMenuItem(
          value: 50,
          child: Text(
            '50',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outline),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            Obx(
              () => Text(
                controller.pageSize.value.toString(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_drop_down,
              size: 16,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
