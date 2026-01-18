import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
// Ensure kSpacing/kBorderRadius are here
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/article/article_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../controllers/article_list_controller.dart';
import 'article_form_screen.dart';

class ArticleManagementScreen extends StatefulWidget {
  const ArticleManagementScreen({super.key});

  @override
  State<ArticleManagementScreen> createState() => _ArticleManagementScreenState();
}

class _ArticleManagementScreenState extends State<ArticleManagementScreen> {
  late ArticleListController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  UserModel? user = Get.find<UserController>().userData.value;

  // Fallback constant if not in app_constants
  static const double _defaultSpacing = 16.0;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(ArticleListController(context: context));

    // Initialize search text if controller has existing query
    if (controller.searchController.text.isNotEmpty) {
      _searchTextController.text = controller.searchController.text;
    }

    _searchTextController.addListener(() {
      if (_searchTextController.text.isEmpty || _searchTextController.text.length >= 3) {
        _onSearchTextChanged(_searchTextController.text);
      }
    });
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.searchController.text = text;
      // Trigger search in controller if it listens to its own controller,
      // otherwise manually trigger refresh or filter
      controller.refreshData();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<ArticleListController>();
    super.dispose();
  }

  int _crossAxisCount(BuildContext ctx) {
    final width = MediaQuery.of(ctx).size.width;
    return width >= 1400
        ? 3
        : width >= 1000
        ? 2
        : width >= 700
        ? 2
        : 1;
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget mobileBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(_defaultSpacing),
          child: Column(
            spacing: 12,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: searchWidget()),
                  const SizedBox(width: 12),
                  topMenu(isMobile: true),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _buildBodyContent(),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(_defaultSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 280, child: searchWidget()),
              topMenu(),
            ],
          ),
        ),
        Expanded(
          child: _buildBodyContent(),
        ),
      ],
    );
  }

  // -----------------------------------------------------------------
  // Widgets recreated to match EventManagementScreen style
  // -----------------------------------------------------------------

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: _searchTextController,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_articles').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: _searchTextController.text.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _searchTextController.clear();
                  controller.searchController.clear();
                  controller.refreshData();
                  setState(() {});
                },
                icon: Icon(EvaIcons.close, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              )
            : null,
      ),
    ),
  );

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodyMedium;

    return Wrap(
      spacing: _defaultSpacing,
      children: [
        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: const ArticleFormScreen());
            controller.refreshData();
          },
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white),
              if (!isMobile) ...[
                const SizedBox(width: 4),
                Text(
                  AppHelper.translate('new_article').toTitleCase(),
                  style: body?.copyWith(color: Colors.white, fontSize: 13),
                ),
              ],
            ],
          ),
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
        ),
        // Add more menu items here if needed (e.g. Filter)
        // Kept simple as per Article requirements
      ],
    );
  }

  Widget _buildBodyContent() {
    return Obx(() {
      if (controller.firstLoading.value) {
        return const LoadingAnimationWidget();
      }

      if (controller.filteredItems.isEmpty) {
        return Center(
          child: Text(
            controller.searchController.text.isEmpty ? AppHelper.translate('no_articles_yet') : AppHelper.translate('no_results_found'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        );
      }

      return RefreshIndicator(
        onRefresh: controller.refreshData,
        child: MasonryGridView.count(
          padding: const EdgeInsets.symmetric(horizontal: _defaultSpacing, vertical: 8),
          crossAxisCount: _crossAxisCount(context),
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          itemCount: controller.filteredItems.length,
          itemBuilder: (ctx, idx) {
            final article = controller.filteredItems[idx];
            return _ArticleCard(
              article: article,
              onEdit: () async {
                await AppRoutes.pushGlobalScreen(
                  child: ArticleFormScreen(articleId: article.id),
                );
                controller.refreshData();
              },
              onDelete: () {
                AppDialog.show(
                  context: context,
                  title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                  content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                  confirmText: AppHelper.translate('yes').toSentenceCase(),
                  cancelText: AppHelper.translate('cancel').toSentenceCase(),
                  onConfirm: () async {
                    final success = await controller.deleteData(
                      article: article,
                      context: context,
                    );
                    if (success) controller.refreshData();
                  },
                );
              },
            );
          },
        ),
      );
    });
  }
}

// -----------------------------------------------------------------
// Article Card (Preserved from original file to maintain rich preview)
// -----------------------------------------------------------------
class _ArticleCard extends StatelessWidget {
  final ArticleModel article;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ArticleCard({
    required this.article,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return CustomCardWidget(
      color: Colors.white,
      borderRadius: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(
            article.title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          buildContent(article),
          if ((article.tags).where((e) => e != '' && e != ' ').isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: article.tags
                  .map(
                    (tag) => Text(
                      tag,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                      ),
                    ),
                  )
                  .toList(),
            ),
          Row(
            children: [
              Text(
                article.publishedAt != null ? AppHelper.dateFormat(timestamp: article.publishedAt!, format: 'dd MMM yyyy') : AppHelper.translate('draft'),
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(EvaIcons.editOutline, size: 18),
                tooltip: AppHelper.translate('edit'),
                onPressed: onEdit,
              ),
              IconButton(
                icon: const Icon(EvaIcons.trashOutline, size: 18),
                tooltip: AppHelper.translate('delete'),
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildContent(ArticleModel article) {
    List<Map<String, dynamic>> images = article.body.where((e) => e['type'] == 'image').toList();
    List<String> texts = article.body.where((e) => e['type'] == 'text').map((e) => AppHelper.deltaStringToPlain(e['content'] ?? '')).toList();

    int imageCount = images.length;

    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Display joined text content
        if (texts.isNotEmpty)
          Text(
            texts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        // Display images
        if (images.isNotEmpty)
          Wrap(
            children: List.generate(
              imageCount > 4 ? 4 : imageCount,
              (index) {
                bool isLastVisibleImage = index == 3 && imageCount > 4;
                return FractionallySizedBox(
                  widthFactor: 0.5,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Stack(
                      children: [
                        ImageWidget(
                          imageUrl: images[index]['content'],
                          width: double.infinity,
                          height: 180,
                          borderRadius: 10,
                        ),
                        if (isLastVisibleImage)
                          Container(
                            width: double.infinity,
                            height: 180,
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.3),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Text(
                                '+${imageCount - 4} more',
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
