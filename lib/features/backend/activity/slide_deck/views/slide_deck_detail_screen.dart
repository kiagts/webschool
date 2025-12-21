import 'dart:math' as math; // Required for pi calculation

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

import '../controllers/slide_deck_detail_controller.dart';

class SlideDeckDetailScreen extends StatefulWidget {
  final Activity activity;

  const SlideDeckDetailScreen({super.key, required this.activity});

  @override
  State<SlideDeckDetailScreen> createState() => _SlideDeckDetailScreenState();
}

class _SlideDeckDetailScreenState extends State<SlideDeckDetailScreen> with FullScreenListener {
  late final SlideDeckDetailController controller;

  // SEPARATE CONTROLLERS TO AVOID "ATTACHED TO MULTIPLE VIEWS" ERROR
  late PageController _standardPageController;
  late PageController _fullscreenPageController;

  final TransformationController _zoomController = TransformationController();

  // Animation Constants
  static const _kDuration = Duration(milliseconds: 600);
  static const _kCurve = Curves.easeOutQuart;

  @override
  void initState() {
    super.initState();
    FullScreen.addListener(this);
    controller = Get.put(SlideDeckDetailController(activity: widget.activity), tag: widget.activity.id);

    // Initialize both controllers
    _standardPageController = PageController(initialPage: controller.currentSlideIndex.value);
    _fullscreenPageController = PageController(initialPage: controller.currentSlideIndex.value);
  }

  @override
  void dispose() {
    _standardPageController.dispose();
    _fullscreenPageController.dispose();
    _zoomController.dispose();
    FullScreen.removeListener(this);
    Get.delete<SlideDeckDetailController>(tag: widget.activity.id);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    super.dispose();
  }

  @override
  void onFullScreenChanged(bool enabled, SystemUiMode? systemUiMode) {
    controller.isFullscreen.value = enabled;
    _syncControllers();
  }

  void _toggleFullscreen() {
    controller.isFullscreen.value = !controller.isFullscreen.value;
    FullScreen.setFullScreen(controller.isFullscreen.value);
    // We sync immediately so the target controller has the right page before it builds
    _syncControllers();
  }

  /// Ensures the controller for the upcoming mode is set to the current index
  void _syncControllers() {
    final currentIndex = controller.currentSlideIndex.value;
    if (controller.isFullscreen.value) {
      if (_fullscreenPageController.hasClients) {
        _fullscreenPageController.jumpToPage(currentIndex);
      } else {
        _fullscreenPageController = PageController(initialPage: currentIndex);
      }
    } else {
      if (_standardPageController.hasClients) {
        _standardPageController.jumpToPage(currentIndex);
      } else {
        _standardPageController = PageController(initialPage: currentIndex);
      }
    }
  }

  void _resetZoom() {
    if (_zoomController.value != Matrix4.identity()) {
      final animation =
          Matrix4Tween(
            begin: _zoomController.value,
            end: Matrix4.identity(),
          ).animate(
            CurvedAnimation(
              parent: AnimationController(
                vsync: Navigator.of(context),
                duration: const Duration(milliseconds: 200),
              )..forward(),
              curve: Curves.easeOut,
            ),
          );

      animation.addListener(() {
        _zoomController.value = animation.value;
      });
    }
  }

  void _previousSlide() {
    _resetZoom();
    if (controller.currentSlideIndex.value > 0) {
      controller.currentSlideIndex.value--;
      _animateActiveController();
    }
  }

  void _nextSlide() {
    _resetZoom();
    if (controller.currentSlideIndex.value < ((controller.activity.aiSlides ?? []).length - 1)) {
      controller.currentSlideIndex.value++;
      _animateActiveController();
    }
  }

  void _animateActiveController() {
    final targetController = controller.isFullscreen.value ? _fullscreenPageController : _standardPageController;

    if (targetController.hasClients) {
      targetController.animateToPage(
        controller.currentSlideIndex.value,
        duration: _kDuration,
        curve: _kCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Obx(() {
      if (controller.isFullscreen.value) {
        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Center(
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: _buildSmoothFlipView(
                    context,
                    isFullscreen: true,
                    pageController: _fullscreenPageController, // Pass specific controller
                  ),
                ),
              ),
              // Floating Controls
              Positioned(
                bottom: 30,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.grey[900],
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Remix.arrow_left_s_line, color: Colors.white),
                          onPressed: _previousSlide,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            '${controller.currentSlideIndex.value + 1} / ${controller.activity.aiSlides?.length ?? 0}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Remix.arrow_right_s_line, color: Colors.white),
                          onPressed: _nextSlide,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Close
              Positioned(
                top: 40,
                right: 20,
                child: IconButton(
                  onPressed: _toggleFullscreen,
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Remix.close_line, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      }

      // Standard Mode
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: controller.firstLoading.value
            ? const Center(child: CircularProgressIndicator())
            : CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverAppBar(
                    expandedHeight: 60.0,
                    floating: true,
                    pinned: false,
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    leading: BackButton(
                      color: colorScheme.onSurface,
                      onPressed: () => AppRoutes.goBack(context: context),
                    ),
                    centerTitle: true,
                    title: Text(
                      "Slide Deck",
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: ResponsiveBuilder.isDesktop(context) ? 1000 : double.infinity,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: kSpacing),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildStandardSlideContainer(context),
                              const SizedBox(height: 24),
                              _buildInfoCard(context, theme, colorScheme),
                              const SizedBox(height: 50),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      );
    });
  }

  Widget _buildStandardSlideContainer(BuildContext context) {
    final theme = Theme.of(context);
    final hasSlides = controller.activity.aiSlides != null && controller.activity.aiSlides!.isNotEmpty;

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black, // Dark container behind the slide
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: hasSlides
                ? Stack(
                    children: [
                      _buildSmoothFlipView(
                        context,
                        isFullscreen: false,
                        pageController: _standardPageController, // Pass specific controller
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Material(
                          color: Colors.black.withOpacity(0.4),
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: _toggleFullscreen,
                            customBorder: const CircleBorder(),
                            child: const Padding(
                              padding: EdgeInsets.all(8.0),
                              child: Icon(Remix.fullscreen_line, color: Colors.white, size: 20),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Text(
                      'No slides available',
                      style: TextStyle(color: Colors.white.withOpacity(0.5)),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        if (hasSlides) _buildControlsBar(context, theme),
      ],
    );
  }

  // --- SMOOTH FLIP LOGIC ---
  Widget _buildSmoothFlipView(BuildContext context, {required bool isFullscreen, required PageController pageController}) {
    final bgColor = isFullscreen ? Colors.grey[900] : Theme.of(context).cardColor;

    return PageView.builder(
      controller: pageController, // Use passed controller
      itemCount: controller.activity.aiSlides!.length,
      physics: const NeverScrollableScrollPhysics(), // Navigation via buttons only
      itemBuilder: (context, index) {
        return AnimatedBuilder(
          animation: pageController, // Listen to passed controller
          builder: (context, child) {
            double value = 0.0;
            // Check if controller has dimensions to avoid errors during build transitions
            if (pageController.position.haveDimensions) {
              value = index.toDouble() - (pageController.page ?? 0);
              value = (value * 1).clamp(-1, 1);
            }

            // Smoother rotation calculation
            final rotation = value * math.pi / 2; // Rotate 90 degrees max per side

            // Opacity Logic: Fade out as it flips away
            final opacity = 1.0 - (value.abs() * 0.5).clamp(0.0, 1.0);

            return Transform(
              alignment: value > 0 ? Alignment.centerLeft : Alignment.centerRight, // Pivot like a book spine
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001) // Perspective
                ..rotateY(rotation),
              child: Opacity(
                opacity: opacity,
                child: _buildInteractiveSlide(index, bgColor),
              ),
            );
          },
          child: const SizedBox.shrink(),
        );
      },
    );
  }

  Widget _buildInteractiveSlide(int index, Color? bgColor) {
    // Safety check
    if (index < 0 || index >= (controller.activity.aiSlides?.length ?? 0)) {
      return const SizedBox();
    }

    final slide = controller.activity.aiSlides![index];

    return Obx(() {
      final theme = controller.themes.firstWhereOrNull((t) => t.id == controller.activity.slideDeckTheme);

      return InteractiveViewer(
        transformationController: _zoomController,
        minScale: 1.0,
        maxScale: 4.0,
        panEnabled: true,
        scaleEnabled: true,
        child: FittedBox(
          fit: BoxFit.contain,
          child: Container(
            width: 1280,
            height: 720,
            key: Key(slide.id), // Important for performance
            color: bgColor,
            child: Stack(
              children: [
                _buildSlideBackground(slide, theme, index),
                _buildSlideContent(slide, index),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildSlideBackground(SlideItem slide, dynamic theme, int index) {
    return LayoutBuilder(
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
              : const SizedBox();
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
    );
  }

  // --- Controls & Info ---

  Widget _buildControlsBar(BuildContext context, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.onSurface.withOpacity(0.05)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              for (int i = 0; i < controller.activity.aiSlides!.length; i++)
                Expanded(
                  child: Container(
                    margin: EdgeInsets.only(right: i < controller.activity.aiSlides!.length - 1 ? 4 : 0),
                    height: 4,
                    decoration: BoxDecoration(
                      color: controller.currentSlideIndex.value == i ? theme.colorScheme.primary : theme.colorScheme.onSurface.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: _previousSlide,
                icon: Icon(Remix.arrow_left_s_line, color: theme.colorScheme.onSurface),
                tooltip: "Previous Slide",
              ),
              Text(
                'Slide ${controller.currentSlideIndex.value + 1} of ${controller.activity.aiSlides!.length}',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontFeatures: [const FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                onPressed: _nextSlide,
                icon: Icon(Remix.arrow_right_s_line, color: theme.colorScheme.onSurface),
                tooltip: "Next Slide",
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context, ThemeData theme, ColorScheme colorScheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.onSurface.withOpacity(0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              "Slide Deck",
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            controller.activity.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Divider(height: 1, color: theme.dividerColor),
          ),
          Text(
            controller.activity.briefDescription ?? 'No description available.',
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.6,
              color: colorScheme.onSurface.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  // --- Content Components ---
  Widget _buildSlideContent(SlideItem slide, int index) {
    final hasImage = slide.image != null && slide.image!.isNotEmpty;

    Widget titleWidget({Offset? position, Size? size}) => BoundingBoxWidget(
      position: position ?? const Offset(80, 80),
      size: size ?? const Size(1120, 100.0),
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
      position: position ?? const Offset(80, 220),
      size: size ?? const Size(660, 440),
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
            position: position ?? const Offset(800, 220),
            size: size ?? const Size(400, 440),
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
}
