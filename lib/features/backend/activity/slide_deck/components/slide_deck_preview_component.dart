import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart' as la;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/slide_deck_item.dart';
import 'package:skulhub/shared_components/backend/widget/TextEditing/custom_text_editor.dart';
import 'package:skulhub/shared_components/backend/widget/bounding_box_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/slide_deck_form_controller.dart';
import 'replace_image_dialog.dart';
import 'slide_description_widget.dart';

class SlideDeckPreviewComponent extends StatelessWidget {
  final SlideDeckFormController controller;
  final String? slideDeckId;

  const SlideDeckPreviewComponent({
    super.key,
    required this.controller,
    this.slideDeckId,
  });

  void _showSlideBackgroundDialog(BuildContext context, int slideIndex) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          insetPadding: ResponsiveBuilder.isDesktop(context) ? const EdgeInsets.symmetric(horizontal: 280, vertical: 50) : const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 18),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(AppHelper.translate('select_slide_background'), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 17, fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: Icon(Icons.close, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                        onPressed: () => Navigator.pop(dialogContext),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(kSpacing),
                    decoration: BoxDecoration(
                      color: Theme.of(context).canvasColor,
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(8)),
                    ),
                    child: SingleChildScrollView(
                      child: Obx(
                        () {
                          final theme = controller.themes.firstWhereOrNull((t) => t.id == controller.selectedTheme.value);
                          final slideTheme = theme?.slides ?? [];
                          return StaggeredGrid.count(
                            crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 4 : 2,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            children: List.generate(slideTheme.length, (index) {
                              final slideBackground = slideTheme[index];
                              return StaggeredGridTile.fit(
                                crossAxisCellCount: 1,
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    onTap: controller.isGenerating.value
                                        ? null
                                        : () {
                                            controller.setBackgroundIndex(slideIndex, index);
                                            Navigator.pop(dialogContext);
                                          },
                                    child: AspectRatio(
                                      aspectRatio: 16 / 9,
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(horizontal: 6),
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: controller.slides[slideIndex].backgroundIndex == index ? Colors.green : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                            width: controller.slides[slideIndex].backgroundIndex == index ? 2 : 1,
                                          ),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Stack(
                                          children: [
                                            ImageWidget(
                                              imageUrl: slideBackground,
                                              height: double.infinity,
                                              width: double.infinity,
                                              borderRadius: 8,
                                            ),
                                            if (controller.slides[slideIndex].backgroundIndex == index) Positioned(right: 5, top: 5, child: Icon(Icons.check_circle, color: Colors.green)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _toggleEditingDescription(String slideId, int index) {
    controller.toggleEditingDescription(slideId);
  }

  void _updateImagePosition(int index, String position) {
    controller.updateSlide(index, imagePosition: position);
  }

  void _replaceImage(int index, BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return ReplaceImageDialog(
          controller: controller,
          slideIndex: index,
        );
      },
    );
  }

  void _addImage(int index, BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return ReplaceImageDialog(
          controller: controller,
          slideIndex: index,
        );
      },
    );
  }

  void _deleteImage(int index) {
    controller.updateSlide(index, image: null);
  }

  void addSlide(int index) {
    final newSlide = SlideItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'New Slide',
      description: AppHelper.translate("description_here_hint"),
      imagePosition: 'right',
    );

    if (index == -1) {
      controller.slides.add(newSlide);
    } else {
      controller.slides.insert(index + 1, newSlide);
    }

    controller.titleControllers[newSlide.id] = TextEditingController(text: newSlide.title);
    controller.descriptionControllers[newSlide.id] = TextEditingController(text: newSlide.description);
    controller.titleFocusNodes[newSlide.id] = FocusNode();
    controller.descriptionFocusNodes[newSlide.id] = FocusNode();
    controller.titleEditableTextKeys[newSlide.id] = GlobalKey<EditableTextState>();
    controller.descriptionEditableTextKeys[newSlide.id] = GlobalKey<EditableTextState>();
    controller.isEditingDescription[newSlide.id] = false;
  }

  MenuStyle popUpMenuStyle(BuildContext context) => MenuStyle(
    backgroundColor: WidgetStateProperty.all<Color>(Theme.of(context).cardColor),
    elevation: WidgetStateProperty.all<double>(1.0),
    shape: WidgetStateProperty.all<OutlinedBorder>(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.0),
      ),
    ),
  );

  Widget _buildSlideContent(SlideItem slide, int index, BuildContext context) {
    final hasImage = slide.image != null && slide.image!.isNotEmpty;
    final isGenerating = slide.description == null;

    Widget titleWidget({Offset? position, Size? size}) => BoundingBoxWidget(
      position: position ?? Offset(80, 80),
      size: size ?? Size(1120, 100.0),
      onChanged: (values) {
        controller.updateBoundingBox(index, category: 'title', size: values['size'], position: values['position']);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fontSize = AppHelper.calculateFontSize(
            text: controller.titleControllers[slide.id]?.text ?? '',
            constraints: constraints,
            baseFontSize: 28.0,
            minFontSize: 12.0,
            maxFontSize: 40.0,
            textScaleFactor: MediaQuery.textScaleFactorOf(context).clamp(0.4, 1.2),
            multiplier: 150,
          );

          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth,
                maxWidth: constraints.maxWidth,
              ),
              child: Obx(
                () => CustomTextEditor(
                  key: ValueKey('title_${slide.id}'), // Fix memory & focus loss issue vs GlobalKey
                  textController: controller.titleControllers[slide.id]!,
                  focusNode: controller.titleFocusNodes[slide.id]!,
                  textStyle: Theme.of(context).textTheme.bodySmall!.copyWith(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                  maxLength: 50,
                  maxNewLines: 2,
                  placeholder: AppHelper.translate("enter_slide_title"),
                  editableTextKey: controller.titleEditableTextKeys[slide.id]!,
                ),
              ),
            ),
          );
        },
      ),
    );

    Widget descriptionWidget({Offset? position, Size? size}) => BoundingBoxWidget(
      position: position ?? Offset(80, 220),
      size: size ?? Size(660, 440),
      onChanged: (values) {
        controller.updateBoundingBox(index, category: 'description', size: values['size'], position: values['position']);
      },
      child: isGenerating
          ? Center(
              child: la.LoadingAnimationWidget.staggeredDotsWave(
                color: Theme.of(context).primaryColor,
                size: 30,
              ),
            )
          : Obx(
              () => SlideDescriptionWidget(
                description: slide.description ?? '',
                textController: controller.descriptionControllers[slide.id]!,
                focusNode: controller.descriptionFocusNodes[slide.id]!,
                editableTextKey: controller.descriptionEditableTextKeys[slide.id]!,
                isEditing: controller.isEditingDescription[slide.id]!,
                onToggleEditing: () => _toggleEditingDescription(slide.id, index),
              ),
            ),
    );

    Widget? imageWidget({Offset? position, Size? size}) => hasImage
        ? BoundingBoxWidget(
            position: position ?? Offset(800, 220),
            size: size ?? Size(400, 440),
            onChanged: (values) {
              controller.updateBoundingBox(index, category: 'image', size: values['size'], position: values['position']);
            },
            child: Stack(
              alignment: Alignment.topRight,
              children: [
                ImageWidget(
                  imageUrl: slide.image!,
                  borderRadius: 8,
                  width: double.infinity,
                  height: double.infinity,
                  bgColor: Colors.transparent,
                ),
                MenuAnchor(
                  style: popUpMenuStyle(context),
                  builder: (BuildContext context, MenuController controller, Widget? child) {
                    return IconButton(
                      onPressed: () {
                        if (controller.isOpen) {
                          controller.close();
                        } else {
                          controller.open();
                        }
                      },
                      icon: Container(
                        decoration: BoxDecoration(color: Theme.of(context).canvasColor.withOpacity(0.5), borderRadius: BorderRadius.circular(36)),
                        alignment: Alignment.center,
                        width: 36,
                        height: 36,
                        child: Icon(Icons.more_vert, size: 24),
                      ),
                    );
                  },
                  menuChildren: <Widget>[
                    MenuItemButton(
                      onPressed: () => _replaceImage(index, context),
                      child: Row(
                        children: [
                          Icon(Remix.refresh_line, size: 18),
                          SizedBox(width: 8),
                          Text(AppHelper.translate('replace').toSentenceCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith()),
                        ],
                      ),
                    ),
                    MenuItemButton(
                      onPressed: () => _deleteImage(index),
                      child: Row(
                        children: [
                          Icon(Remix.delete_bin_line, color: Colors.red, size: 18),
                          SizedBox(width: 8),
                          Text(AppHelper.translate('delete').toSentenceCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        : null;

    return Stack(
      children: [
        descriptionWidget(
          position: slide.descriptionOffset != null ? Offset(slide.descriptionOffset!['x'] ?? 80, slide.descriptionOffset!['y'] ?? 220) : null,
          size: slide.descriptionSize != null ? Size(slide.descriptionSize!['width'] ?? 660, slide.descriptionSize!['height'] ?? 440) : null,
        ),
        titleWidget(
          position: slide.titleOffset != null ? Offset(slide.titleOffset!['x'] ?? 80, slide.titleOffset!['y'] ?? 80) : null,
          size: slide.titleSize != null ? Size(slide.titleSize!['width'] ?? 1120, slide.titleSize!['height'] ?? 100) : null,
        ),
        if (hasImage)
          imageWidget(
            position: slide.imageOffset != null ? Offset(slide.imageOffset!['x'] ?? 800, slide.imageOffset!['y'] ?? 220) : null,
            size: slide.imageSize != null ? Size(slide.imageSize!['width'] ?? 400, slide.imageSize!['height'] ?? 440) : null,
          )!,
      ],
    );
  }

  Widget _buildSlidePreviewPage(BuildContext context) {
    return Obx(
      () => Column(
        spacing: 10,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate('slides').toSentenceCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: controller.slides.length,
            itemBuilder: (context, index) {
              final slide = controller.slides[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: MouseRegion(
                  onEnter: (_) => controller.setHoverIndex(index),
                  onExit: (_) => controller.setHoverIndex(-1),
                  child: Stack(
                    alignment: Alignment.topCenter,
                    clipBehavior: Clip.none,
                    children: [
                      FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: 1280,
                          height: 720,
                          child: Container(
                            key: Key(slide.id),
                            decoration: BoxDecoration(border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1))),
                            child: Stack(
                              children: [
                                Obx(() {
                                  final theme = controller.themes.firstWhereOrNull((t) => t.id == controller.selectedTheme.value);
                                  final slideTheme = theme?.slides ?? [];
                                  if (slideTheme.isEmpty) {
                                    return (theme?.image ?? '') != ''
                                        ? ImageWidget(
                                            imageUrl: theme!.image,
                                            height: double.infinity,
                                            width: double.infinity,
                                            borderRadius: 0,
                                          )
                                        : SizedBox();
                                  } else {
                                    final bgIndex = slide.backgroundIndex ?? index;
                                    final validIndex = bgIndex < slideTheme.length ? bgIndex : (index < slideTheme.length ? index : slideTheme.length - 1);
                                    slide.backgroundIndex = validIndex;

                                    return ImageWidget(
                                      imageUrl: slideTheme[validIndex],
                                      height: double.infinity,
                                      width: double.infinity,
                                      borderRadius: 0,
                                    );
                                  }
                                }),
                                Obx(
                                  () => Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.max,
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context).cardColor,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                                          ),
                                          child: Text(
                                            '${index + 1}',
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        if (controller.hoverIndex.value == index) ...[
                                          Row(
                                            children: [
                                              if (index > 0)
                                                IconButton(
                                                  icon: const Icon(Icons.arrow_upward, size: 20),
                                                  onPressed: controller.isGenerating.value
                                                      ? null
                                                      : () async {
                                                          controller.reorderSlide(index, true);
                                                        },
                                                ),
                                              if (index < controller.slides.length - 1)
                                                IconButton(
                                                  icon: const Icon(Icons.arrow_downward, size: 20),
                                                  onPressed: controller.isGenerating.value
                                                      ? null
                                                      : () async {
                                                          controller.reorderSlide(index, false);
                                                        },
                                                ),
                                            ],
                                          ),
                                        ] else ...[
                                          SizedBox(),
                                        ],
                                        PopupMenuButton<String>(
                                          constraints: BoxConstraints(minWidth: 180),
                                          menuPadding: EdgeInsets.symmetric(vertical: 0),
                                          color: Theme.of(context).cardColor,
                                          icon: Container(
                                            decoration: BoxDecoration(color: Theme.of(context).canvasColor.withOpacity(0.5), borderRadius: BorderRadius.circular(36)),
                                            alignment: Alignment.center,
                                            width: 36,
                                            height: 36,
                                            child: Icon(Icons.more_vert, size: 24),
                                          ),
                                          onSelected: (value) {
                                            if (value == 'background') {
                                              _showSlideBackgroundDialog(context, index);
                                            } else if (value == 'regenerate') {
                                              controller.showRegenerateDialog(context, index);
                                            } else if (value == 'delete') {
                                              controller.deleteSlide(index);
                                            } else if (value == 'add_image') {
                                              _addImage(index, context);
                                            }
                                          },
                                          itemBuilder: (context) => [
                                            PopupMenuItem<String>(
                                              value: 'background',
                                              child: Row(
                                                children: [
                                                  Icon(Icons.image, size: 18),
                                                  SizedBox(width: 8),
                                                  Text(AppHelper.translate('slide_background'), style: Theme.of(context).textTheme.bodySmall?.copyWith()),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem<String>(
                                              value: 'regenerate',
                                              child: Row(
                                                children: [
                                                  controller.regeneratingSlideIndex.value == index
                                                      ? la.LoadingAnimationWidget.staggeredDotsWave(
                                                          color: Theme.of(context).primaryColor,
                                                          size: 18,
                                                        )
                                                      : Icon(Icons.refresh, size: 18),
                                                  SizedBox(width: 8),
                                                  Text(AppHelper.translate('regenerate_slide'), style: Theme.of(context).textTheme.bodySmall?.copyWith()),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem<String>(
                                              value: 'delete',
                                              child: Row(
                                                children: [
                                                  Icon(Icons.delete, color: Colors.red, size: 18),
                                                  SizedBox(width: 8),
                                                  Text(AppHelper.translate('delete_slide'), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.red)),
                                                ],
                                              ),
                                            ),
                                            if (slide.image == null || slide.image!.isEmpty)
                                              PopupMenuItem<String>(
                                                value: 'add_image',
                                                child: Row(
                                                  children: [
                                                    Icon(Icons.add_photo_alternate, size: 18),
                                                    SizedBox(width: 8),
                                                    Text(AppHelper.translate('add_image'), style: Theme.of(context).textTheme.bodySmall?.copyWith()),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                _buildSlideContent(slide, index, context),
                                Obx(
                                  () => controller.regeneratingSlideIndex.value == index
                                      ? Center(
                                          child: la.LoadingAnimationWidget.staggeredDotsWave(
                                            color: Theme.of(context).primaryColor,
                                            size: 40,
                                          ),
                                        )
                                      : SizedBox.shrink(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Obx(
                        () => (controller.hoverIndex.value == index && index < controller.slides.length - 1)
                            ? Positioned(
                                bottom: -15,
                                child: DynamicButton(
                                  hoverColor: Theme.of(context).cardColor,
                                  strokeColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                  backgroundColor: Theme.of(context).cardColor,
                                  minimumSize: Size(40, 40),
                                  borderRadius: BorderRadius.circular(25),
                                  builder: (isHovered) {
                                    return Row(
                                      children: [
                                        Icon(
                                          Icons.add,
                                          size: 20,
                                          color: Theme.of(context).colorScheme.onSurface,
                                        ),
                                        if (isHovered) ...[
                                          SizedBox(width: 8),
                                          Text(AppHelper.translate('add_slides'), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
                                        ],
                                      ],
                                    );
                                  },
                                  onTap: controller.isGenerating.value || controller.isSavingSlideDeck.value ? null : () => addSlide(index),
                                ),
                              )
                            : SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (controller.isGenerating.value)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(
                  backgroundColor: Theme.of(context).canvasColor,
                  color: Theme.of(context).primaryColor,
                  value: controller.progress.value > 0 ? controller.progress.value / (controller.slides.length) : 0.0,
                ),
                const SizedBox(height: 10),
                Text(
                  AppHelper.translate('generating_slides', args: [controller.progress.value.toString(), (controller.slides.length ?? controller.getExpectedSlideCount().$2).toString()]),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(),
                ),
              ],
            ),
          const SizedBox(height: 20),
          Obx(
            () => controller.isGenerating.value || controller.isSavingSlideDeck.value
                ? const SizedBox()
                : Row(
                    mainAxisSize: MainAxisSize.max,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      DynamicButton(
                        hoverColor: Theme.of(context).cardColor,
                        strokeColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                        backgroundColor: Theme.of(context).cardColor,
                        minimumSize: Size(40, 40),
                        borderRadius: BorderRadius.circular(25),
                        builder: (isHovered) {
                          return Row(
                            children: [
                              Icon(
                                Icons.add,
                                size: 20,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                              SizedBox(width: 8),
                              Text(AppHelper.translate('add_slides'), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
                            ],
                          );
                        },
                        onTap: () => addSlide(-1),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _buildSlidePreviewPage(context);
  }
}
