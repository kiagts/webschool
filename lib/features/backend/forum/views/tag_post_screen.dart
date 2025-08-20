import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import '../components/post_card.dart';
import '../controllers/tag_posts_controller.dart';

class TagPostScreen extends StatefulWidget {
  final String tag;
  const TagPostScreen({super.key, required this.tag});

  @override
  State<TagPostScreen> createState() => _TagPostScreenState();
}

class _TagPostScreenState extends State<TagPostScreen> {
  late TagPostsController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(TagPostsController(tag: widget.tag), tag: widget.tag);
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<TagPostsController>(tag: widget.tag);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: Icon(EvaIcons.arrowBack),
        ),
        title: Text('Posts tagged with "${widget.tag}"'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 1200),
          child: Column(
            children: [
              Expanded(
                child: Obx(() {
                  if (controller.isLoading.value) {
                    return const LoadingAnimationWidget();
                  }
                  if (controller.posts.isEmpty) {
                    return const Center(child: Text('No posts found for this tag.'));
                  }
                  return ListView.builder(
                    padding: EdgeInsets.all(10),
                    itemCount: controller.posts.length,
                    itemBuilder: (context, index) {
                      final post = controller.posts[index];
                      final author = controller.getAuthorById(post.authorId);
                      return PostCard(
                        post: post,
                        author: author,
                      );
                    },
                  );
                }),
              ),
              // Pagination Controls
              Obx(() {
                if (controller.totalPages.value <= 1) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: controller.currentPage.value > 1 ? () => controller.goToPage(controller.currentPage.value - 1) : null,
                        child: const Text('Prev'),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        'Page ${controller.currentPage.value} of ${controller.totalPages.value}',
                      ),
                      const SizedBox(width: 16),
                      TextButton(
                        onPressed: controller.currentPage.value < controller.totalPages.value ? () => controller.goToPage(controller.currentPage.value + 1) : null,
                        child: const Text('Next'),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
