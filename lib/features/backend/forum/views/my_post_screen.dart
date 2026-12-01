// my_posts_screen.dart
import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/pagination_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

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
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<MyPostsController>();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBuilder.isMobile(context);

    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(EvaIcons.arrowBack),
        ),
        title: Text(
          AppHelper.translate('my_posts').toTitleCase(),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const LoadingAnimationWidget();
        }
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (controller.posts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    AppHelper.translate('no_posts_found'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                StaggeredGrid.count(
                  crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 3 : 1,
                  crossAxisSpacing: kSpacing,
                  mainAxisSpacing: kSpacing,
                  children: controller.posts.map((post) {
                    // Cukup render PostCard menggunakan data dari post itu sendiri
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
                ),
              const SizedBox(height: 16),
              if (controller.totalPages.value > 1) _buildPagination(isMobile: isMobile),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildPagination({required bool isMobile}) {
    return PaginationWidget(
      currentPage: controller.currentPage,
      totalPages: controller.totalPages,
      pageSize: controller.pageSize,
      isMobile: !ResponsiveBuilder.isDesktop(context),
      primary: Theme.of(context).colorScheme.primary,
      selectedSort: '',
      onFetchPosts: ({required page, required sortBy}) => controller.goToPage(page),
    );
  }
}
