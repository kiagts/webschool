// tag_post_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<TagPostsController>(tag: widget.tag);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(EvaIcons.arrowBack),
        ),
        title: Text(
          'Posts tagged with "${widget.tag}"',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      body: ListView(
        padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : 10),
        children: [
          Obx(() {
            if (controller.isLoading.value) {
              return const SizedBox(height: 300, child: LoadingAnimationWidget());
            }
            if (controller.posts.isEmpty) {
              return SizedBox(height: 300, child: Center(child: Text(AppHelper.translate("no_posts_found_tag"))));
            }

            return StaggeredGrid.count(
              crossAxisCount: ResponsiveBuilder.isDesktop(context)
                  ? 3
                  : ResponsiveBuilder.isTablet(context)
                  ? 2
                  : 1,
              mainAxisSpacing: kSpacing,
              crossAxisSpacing: kSpacing,
              children: controller.posts.map((post) {
                // Tidak butuh author lookup lagi
                return StaggeredGridTile.fit(
                  crossAxisCellCount: 1,
                  child: Column(
                    children: [
                      PostCard(post: post),
                      if (!ResponsiveBuilder.isDesktop(context)) Divider(thickness: 5, color: Theme.of(context).canvasColor),
                    ],
                  ),
                );
              }).toList(),
            );
          }),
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
                    child: Text(AppHelper.translate("prev_label")),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    'Page ${controller.currentPage.value} of ${controller.totalPages.value}',
                  ),
                  const SizedBox(width: 16),
                  TextButton(
                    onPressed: controller.currentPage.value < controller.totalPages.value ? () => controller.goToPage(controller.currentPage.value + 1) : null,
                    child: Text(AppHelper.translate("next_label")),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
