import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart' as la;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/slide_deck_form_controller.dart';

class ReplaceImageDialog extends StatefulWidget {
  final SlideDeckFormController controller;
  final int slideIndex;

  const ReplaceImageDialog({
    super.key,
    required this.controller,
    required this.slideIndex,
  });

  @override
  State<ReplaceImageDialog> createState() => _ReplaceImageDialogState();
}

class _ReplaceImageDialogState extends State<ReplaceImageDialog> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final slide = widget.controller.slides[widget.slideIndex];
    widget.controller.imageSearchController.text = slide.imageQuery ?? slide.title;
    widget.controller.searchPexelsImages(widget.controller.imageSearchController.text);

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200 && !widget.controller.isLoadingMore.value) {
        widget.controller.loadMorePexelsImages();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    widget.controller.imageSearchController.clear();
    widget.controller.pexelsSearchResults.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: ResponsiveBuilder.isDesktop(context) ? const EdgeInsets.symmetric(horizontal: 280, vertical: 50) : const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.only(top: 8, left: 18, right: 18),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: TabBar(
                      controller: _tabController,
                      unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                      labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      indicatorSize: TabBarIndicatorSize.label,
                      dividerColor: Colors.transparent,

                      indicator: BoxDecoration(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(8),
                          topRight: Radius.circular(8),
                        ),
                        color: Theme.of(context).canvasColor,
                      ),
                      tabs: [
                        Tab(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Remix.search_line, size: 20),
                                const SizedBox(width: 8),
                                Text(AppHelper.translate('search')),
                              ],
                            ),
                          ),
                        ),
                        Tab(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Remix.upload_cloud_2_line, size: 20),
                                const SizedBox(width: 8),
                                Text(AppHelper.translate('upload')),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18, color: Colors.grey),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).canvasColor,
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
                ),
                padding: const EdgeInsets.all(18),
                child: TabBarView(
                  controller: _tabController,
                  physics: NeverScrollableScrollPhysics(),
                  children: [
                    _buildSearchTab(),
                    _buildUploadTab(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchTab() {
    return Column(
      children: [
        FormBuilderTextField(
          name: 'title',
          controller: widget.controller.imageSearchController,
          decoration: AppDecoration.muiCustomInputDecoration(
            context,
            hintText: AppHelper.translate('search').toTitleCase(),
            suffixIcon: IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {
                widget.controller.searchPexelsImages(widget.controller.imageSearchController.text);
              },
            ),
          ),
          onSubmitted: (value) => widget.controller.searchPexelsImages(value ?? ''),
          style: AppDecoration.inputTextStyle(context),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Obx(() {
            if (widget.controller.isSearchingImages.value) {
              return const Center(child: LoadingAnimationWidget());
            }
            if (widget.controller.pexelsSearchResults.isEmpty) {
              return Center(
                child: Text(
                  AppHelper.translate('no_images_found'),
                ),
              );
            }
            return Column(
              children: [
                Expanded(
                  child: MasonryGridView.count(
                    controller: _scrollController,
                    crossAxisCount: 4,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    itemCount: widget.controller.pexelsSearchResults.length,
                    itemBuilder: (context, imageIndex) {
                      final imageUrl = widget.controller.pexelsSearchResults[imageIndex];
                      return GestureDetector(
                        onTap: () {
                          widget.controller.updateSlide(
                            widget.slideIndex,
                            image: imageUrl,
                            imageQuery: widget.controller.imageSearchController.text,
                          );
                          Navigator.pop(context);
                        },
                        child: ImageWidget(imageUrl: imageUrl, borderRadius: 8),
                      );
                    },
                  ),
                ),
                if (widget.controller.isLoadingMore.value)
                  Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Center(
                      child: la.LoadingAnimationWidget.staggeredDotsWave(
                        color: Theme.of(context).primaryColor,
                        size: 30,
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
      ],
    );
  }

  Widget _buildUploadTab() {
    return Obx(() {
      if (widget.controller.isUploading.value) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const LoadingAnimationWidget(),
              const SizedBox(height: 16),
              Text(AppHelper.translate('uploading')),
            ],
          ),
        );
      }
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.cloud_upload_outlined, size: 80, color: Colors.grey),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () {
              widget.controller.uploadImage(widget.slideIndex, context);
            },
            child: Text(AppHelper.translate('browse_files'), style: Theme.of(context).textTheme.bodySmall?.copyWith()),
          ),
        ],
      );
    });
  }
}
