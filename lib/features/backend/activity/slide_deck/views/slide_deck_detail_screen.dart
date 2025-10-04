import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fullscreen/flutter_fullscreen.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/slide_deck_item.dart';
import 'package:skulhub/shared_components/backend/widget/bounding_box_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/markdown_helper.dart';

import '../controllers/slide_deck_detail_controller.dart';

class SlideDeckDetailScreen extends StatefulWidget {
  final Activity activity;

  const SlideDeckDetailScreen({super.key, required this.activity});

  @override
  State<SlideDeckDetailScreen> createState() => _SlideDeckDetailScreenState();
}

class _SlideDeckDetailScreenState extends State<SlideDeckDetailScreen> with FullScreenListener {
  late final SlideDeckDetailController controller;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    FullScreen.addListener(this);
    _pageController = PageController(initialPage: 0);
    controller = Get.put(SlideDeckDetailController(activity: widget.activity), tag: widget.activity.id);
  }

  @override
  void dispose() {
    _pageController.dispose();
    FullScreen.removeListener(this);
    Get.delete<SlideDeckDetailController>(tag: widget.activity.id);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    super.dispose();
  }

  @override
  void onFullScreenChanged(bool enabled, SystemUiMode? systemUiMode) {
    controller.isFullscreen.value = enabled;
  }

  void _toggleFullscreen() {
    controller.isFullscreen.value = !controller.isFullscreen.value;
    FullScreen.setFullScreen(controller.isFullscreen.value);
  }

  Widget _buildSlideContent(SlideItem slide, int index) {
    final hasImage = slide.image != null && slide.image!.isNotEmpty;

    Widget titleWidget({Offset? position, Size? size}) => BoundingBoxWidget(
      position: position ?? Offset(80, 80),
      size: size ?? Size(1120, 100.0),
      enable: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fontSize = AppHelper.calculateFontSize(
            text: slide.title,
            constraints: constraints,
            baseFontSize: 18,
            minFontSize: 10.0,
            maxFontSize: 48.0,
            textScaleFactor: MediaQuery.textScaleFactorOf(context).clamp(0.8, 1.2),
            multiplier: 200,
          );
          return Text(
            slide.title,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize, fontWeight: FontWeight.bold, color: Colors.black87),
          );
        },
      ),
    );

    Widget descriptionWidget({Offset? position, Size? size}) => BoundingBoxWidget(
      position: position ?? Offset(80, 220),
      size: size ?? Size(660, 440),
      enable: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fontSize = AppHelper.calculateFontSize(
            text: slide.description ?? '',
            constraints: constraints,
            baseFontSize: 18.0,
            minFontSize: 4.0,
            maxFontSize: 24.0,
            textScaleFactor: MediaQuery.textScaleFactorOf(context).clamp(0.4, 1.2),
            multiplier: 300,
          );
          return Markdown(
            data: slide.description ?? '',
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
              p: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize, color: Colors.black87),
              listBullet: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize, color: Colors.black87),
              strong: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize, fontWeight: FontWeight.w700, color: Colors.black87),
              em: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize, fontStyle: FontStyle.italic, color: Colors.black87),
            ),
          );
        },
      ),
    );

    Widget? imageWidget({Offset? position, Size? size}) => hasImage
        ? BoundingBoxWidget(
            position: position ?? Offset(800, 220),
            size: size ?? Size(400, 440),
            enable: false,
            child: ImageWidget(
              imageUrl: slide.image!,
              borderRadius: 8,
              width: double.infinity,
              height: double.infinity,
              bgColor: Colors.transparent,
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

  void _previousSlide() {
    if (controller.currentSlideIndex.value > 0) {
      controller.currentSlideIndex.value--;
      _pageController.animateToPage(
        controller.currentSlideIndex.value,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _nextSlide() {
    if (controller.currentSlideIndex.value < ((controller.activity.aiSlides ?? []).length - 1)) {
      controller.currentSlideIndex.value++;
      _pageController.animateToPage(
        controller.currentSlideIndex.value,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(context),
      desktopBuilder: (context, constraints) => desktopBuilder(context),
    );
  }

  Widget mobileBuilder(BuildContext context) => Obx(
    () => Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: !controller.isFullscreen.value
          ? AppBar(
              leading: IconButton(
                icon: Icon(EvaIcons.arrowBack, color: Theme.of(context).colorScheme.onSurface),
                onPressed: () => AppRoutes.goBack(context: context),
              ),
            )
          : null,
      body: controller.firstLoading.value
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: controller.isFullscreen.value
                  ? EdgeInsets.zero
                  : EdgeInsets.symmetric(
                      horizontal: kSpacing,
                      vertical: kSpacing,
                    ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(controller.isFullscreen.value ? 0 : 10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (controller.activity.aiSlides == null || controller.activity.aiSlides!.isEmpty) ...[
                          Padding(
                            padding: EdgeInsets.all(kSpacing),
                            child: Text(
                              'No slides available',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ] else ...[
                          AspectRatio(
                            aspectRatio: 16 / 9,
                            child: PageView.builder(
                              controller: _pageController,
                              itemCount: controller.activity.aiSlides!.length,
                              physics: const NeverScrollableScrollPhysics(),
                              itemBuilder: (context, index) {
                                final slide = controller.activity.aiSlides![index];
                                return Obx(
                                  () {
                                    final theme = controller.themes.firstWhereOrNull((t) => t.id == controller.activity.slideDeckTheme);
                                    return FittedBox(
                                      fit: BoxFit.contain,
                                      child: Container(
                                        width: 1280,
                                        height: 720,
                                        key: Key(slide.id),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context).cardColor,
                                          borderRadius: BorderRadius.vertical(top: Radius.circular(controller.isFullscreen.value ? 0 : 10)),
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.vertical(top: Radius.circular(controller.isFullscreen.value ? 0 : 10)),
                                          child: Stack(
                                            children: [
                                              LayoutBuilder(
                                                builder: (context, constraints) {
                                                  final slideTheme = theme?.slides ?? [];
                                                  if (slideTheme.isEmpty) {
                                                    return (theme?.image ?? '') != ''
                                                        ? ImageWidget(
                                                            imageUrl: theme!.image,
                                                            height: double.infinity,
                                                            width: double.infinity,
                                                            borderRadius: 0,
                                                            bgColor: Colors.white,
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
                                                      bgColor: Colors.white,
                                                    );
                                                  }
                                                },
                                              ),
                                              _buildSlideContent(slide, index),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 10),
                          Obx(
                            () => SizedBox(
                              width: double.infinity,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  if (controller.activity.aiSlides != null)
                                    for (int i = 0; i < controller.activity.aiSlides!.length; i++)
                                      Expanded(
                                        child: Container(
                                          margin: EdgeInsets.only(right: i + 1 < controller.activity.aiSlides!.length ? 4 : 0),
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: controller.currentSlideIndex.value == i ? Colors.green : Colors.grey.shade300,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                        ),
                                      ),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  icon: const Icon(Remix.arrow_left_line, size: 20),
                                  onPressed: _previousSlide,
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  child: Text(
                                    '${controller.currentSlideIndex.value + 1}/${controller.activity.aiSlides!.length}',
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Remix.arrow_right_line, size: 20),
                                  onPressed: _nextSlide,
                                ),
                                const Spacer(),
                                Obx(
                                  () => IconButton(
                                    icon: Icon(
                                      controller.isFullscreen.value ? Remix.ri_collapse_diagonal_line : Remix.ri_expand_diagonal_line,
                                      size: 20,
                                    ),
                                    onPressed: _toggleFullscreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!controller.isFullscreen.value) ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          controller.activity.title,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: kSpacing),
                        Text(
                          controller.activity.briefDescription ?? '',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
    ),
  );

  Widget desktopBuilder(BuildContext context) => Obx(
    () => Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: !controller.isFullscreen.value
          ? AppBar(
              leading: IconButton(
                icon: Icon(EvaIcons.arrowBack, color: Theme.of(context).colorScheme.onSurface),
                onPressed: () => AppRoutes.goBack(context: context),
              ),
            )
          : null,
      body: Padding(
        padding: controller.isFullscreen.value
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(
                vertical: kSpacing,
                horizontal: desktopContentPadding,
              ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (controller.activity.aiSlides == null || controller.activity.aiSlides!.isEmpty) ...[
                      Padding(
                        padding: EdgeInsets.all(kSpacing),
                        child: Text(
                          'No slides available',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ] else ...[
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: controller.activity.aiSlides!.length,
                          physics: const NeverScrollableScrollPhysics(),
                          itemBuilder: (context, index) {
                            final slide = controller.activity.aiSlides![index];
                            return Obx(
                              () {
                                final theme = controller.themes.firstWhereOrNull((t) => t.id == controller.activity.slideDeckTheme);
                                return FittedBox(
                                  fit: BoxFit.contain,
                                  child: Container(
                                    width: 1280,
                                    height: 720,
                                    key: Key(slide.id),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).cardColor,
                                      borderRadius: BorderRadius.vertical(top: Radius.circular(controller.isFullscreen.value ? 0 : 10)),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.vertical(top: Radius.circular(controller.isFullscreen.value ? 0 : 10)),
                                      child: Stack(
                                        children: [
                                          LayoutBuilder(
                                            builder: (context, constraints) {
                                              final slideTheme = theme?.slides ?? [];
                                              if (slideTheme.isEmpty) {
                                                return (theme?.image ?? '') != ''
                                                    ? ImageWidget(
                                                        imageUrl: theme!.image,
                                                        height: double.infinity,
                                                        width: double.infinity,
                                                        borderRadius: 0,
                                                        bgColor: Colors.white,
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
                                                  bgColor: Colors.white,
                                                );
                                              }
                                            },
                                          ),
                                          _buildSlideContent(slide, index),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Obx(
                        () => SizedBox(
                          width: double.infinity,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (controller.activity.aiSlides != null)
                                for (int i = 0; i < controller.activity.aiSlides!.length; i++)
                                  Expanded(
                                    child: Container(
                                      margin: EdgeInsets.only(right: i + 1 < controller.activity.aiSlides!.length ? 4 : 0),
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: controller.currentSlideIndex.value == i ? Colors.green : Colors.grey.shade300,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              icon: const Icon(Remix.arrow_left_line, size: 20),
                              onPressed: _previousSlide,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              child: Text(
                                '${controller.currentSlideIndex.value + 1}/${controller.activity.aiSlides!.length}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Remix.arrow_right_line, size: 20),
                              onPressed: _nextSlide,
                            ),
                            const Spacer(),
                            Obx(
                              () => IconButton(
                                icon: Icon(
                                  controller.isFullscreen.value ? Remix.ri_collapse_diagonal_line : Remix.ri_expand_diagonal_line,
                                  size: 20,
                                ),
                                onPressed: _toggleFullscreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (!controller.isFullscreen.value) ...[
              SizedBox(width: 30),
              Expanded(
                flex: 2,
                child: SingleChildScrollView(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: kSpacing * 2,
                    children: [
                      Text(
                        controller.activity.title,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        controller.activity.briefDescription ?? '',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
