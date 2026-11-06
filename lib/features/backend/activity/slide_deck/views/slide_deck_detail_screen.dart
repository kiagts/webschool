import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fullscreen/flutter_fullscreen.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/slide_deck_item.dart';
import 'package:skulhub/shared_components/backend/widget/bounding_box_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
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

  late PageController _pageController;
  PageController? _fsPageController;

  final TransformationController _zoomController = TransformationController();
  final TransformationController _fsZoomController = TransformationController();

  static const _kDuration = Duration(milliseconds: 520);
  static const _kCurve = Curves.easeOutQuart;

  final Color _primarySoft = const Color(0xFF6366F1);
  final Color _roseSoft = const Color(0xFFE56A63);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    FullScreen.addListener(this);
    controller = Get.put(
      SlideDeckDetailController(activity: widget.activity),
      tag: widget.activity.id,
    );

    _pageController = PageController(initialPage: controller.currentSlideIndex.value);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _fsPageController?.dispose();
    _zoomController.dispose();
    _fsZoomController.dispose();
    FullScreen.removeListener(this);
    Get.delete<SlideDeckDetailController>(tag: widget.activity.id);
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  void onFullScreenChanged(bool enabled, SystemUiMode? systemUiMode) {
    if (!enabled && controller.isFullscreen.value) {
      Navigator.of(context).pop();
    }
  }

  void _toggleFullscreen() {
    if (controller.isFullscreen.value) {
      Navigator.of(context).pop();
    } else {
      controller.isFullscreen.value = true;
      FullScreen.setFullScreen(true);

      _fsPageController = PageController(initialPage: controller.currentSlideIndex.value);

      Navigator.of(context)
          .push(
            PageRouteBuilder(
              opaque: false,
              pageBuilder: (context, animation, secondaryAnimation) {
                return _buildFullscreenMode(context);
              },
              transitionsBuilder: (context, animation, secondaryAnimation, child) {
                return FadeTransition(opacity: animation, child: child);
              },
            ),
          )
          .then((_) {
            controller.isFullscreen.value = false;
            FullScreen.setFullScreen(false);
            _fsPageController?.dispose();
            _fsPageController = null;

            if (_pageController.hasClients) {
              _pageController.jumpToPage(controller.currentSlideIndex.value);
            }
          });
    }
  }

  void _resetZoom() {
    final activeZoomController = controller.isFullscreen.value ? _fsZoomController : _zoomController;
    if (activeZoomController.value != Matrix4.identity()) {
      activeZoomController.value = Matrix4.identity();
    }
  }

  void _jumpToSlide(int index) {
    final total = (controller.activity.aiSlides ?? []).length;
    if (index < 0 || index >= total) return;
    _resetZoom();
    controller.currentSlideIndex.value = index;
    _animateActiveController();
  }

  void _previousSlide() {
    if (controller.currentSlideIndex.value > 0) {
      _jumpToSlide(controller.currentSlideIndex.value - 1);
    }
  }

  void _nextSlide() {
    if (controller.currentSlideIndex.value < ((controller.activity.aiSlides ?? []).length - 1)) {
      _jumpToSlide(controller.currentSlideIndex.value + 1);
    }
  }

  void _animateActiveController() {
    final targetController = controller.isFullscreen.value ? _fsPageController : _pageController;
    if (targetController != null && targetController.hasClients) {
      targetController.animateToPage(
        controller.currentSlideIndex.value,
        duration: _kDuration,
        curve: _kCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final hasSlides = controller.activity.aiSlides != null && controller.activity.aiSlides!.isNotEmpty;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      // No AppBar or Back Button — handled seamlessly by ActivityDetailWrapper
      body: Obx(() {
        if (controller.firstLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      isDesktop ? 24 : 0,
                      isDesktop ? 16 : 0,
                      isDesktop ? 24 : 0,
                      90,
                    ),
                    child: _buildFuturisticMasterCard(
                      context,
                      hasSlides,
                      isDesktop,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildFullscreenMode(BuildContext context) {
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
                pageController: _fsPageController!,
              ),
            ),
          ),
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.75),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Remix.arrow_left_s_line,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: _previousSlide,
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Obx(
                        () => Text(
                          '${controller.currentSlideIndex.value + 1} / ${controller.activity.aiSlides?.length ?? 0}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Remix.arrow_right_s_line,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: _nextSlide,
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 40,
            right: 20,
            child: IconButton(
              onPressed: _toggleFullscreen,
              icon: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.45),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
                child: const Icon(
                  Remix.close_line,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFuturisticMasterCard(
    BuildContext context,
    bool hasSlides,
    bool isDesktop,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: isDesktop ? BorderRadius.circular(24) : BorderRadius.zero,
        border: Border.all(color: _borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStandardSlideContainer(context, hasSlides, isDesktop),
          if (hasSlides) _buildFuturisticControls(isDesktop),
          _buildFuturisticInfoSection(isDesktop),
        ],
      ),
    );
  }

  Widget _buildStandardSlideContainer(
    BuildContext context,
    bool hasSlides,
    bool isDesktop,
  ) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
        ),
        clipBehavior: Clip.antiAlias,
        child: hasSlides
            ? Stack(
                children: [
                  _buildSmoothFlipView(
                    context,
                    isFullscreen: false,
                    pageController: _pageController,
                  ),
                  Positioned(
                    top: 14,
                    right: 14,
                    child: Material(
                      color: Colors.black.withOpacity(0.45),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.white.withOpacity(0.12)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _toggleFullscreen,
                        child: Padding(
                          padding: const EdgeInsets.all(9.0),
                          child: Icon(
                            Remix.fullscreen_line,
                            color: Colors.white.withOpacity(0.92),
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Center(
                child: Text(
                  AppHelper.translate('no_slides_available'),
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.55),
                    fontSize: 13,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildFuturisticControls(bool isDesktop) {
    final slidesCount = controller.activity.aiSlides!.length;

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final vx = details.primaryVelocity ?? 0;
        if (vx < -180) {
          _nextSlide();
        } else if (vx > 180) {
          _previousSlide();
        }
      },
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          isDesktop ? 24 : 16,
          18,
          isDesktop ? 24 : 16,
          8,
        ),
        child: Column(
          children: [
            Row(
              children: [
                for (int i = 0; i < slidesCount; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _jumpToSlide(i),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Obx(
                          () => AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            margin: EdgeInsets.only(
                              right: i < slidesCount - 1 ? 5 : 0,
                            ),
                            height: controller.currentSlideIndex.value == i ? 5 : 4,
                            decoration: BoxDecoration(
                              color: controller.currentSlideIndex.value == i ? _roseSoft : (controller.currentSlideIndex.value > i ? _roseSoft.withOpacity(0.35) : _borderColor),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                InkWell(
                  onTap: _previousSlide,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Icon(
                      Remix.arrow_left_s_line,
                      color: _textMain,
                      size: 20,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _primarySoft.withOpacity(0.2)),
                  ),
                  child: Obx(
                    () => Text(
                      '${AppHelper.translate("slide_label").toUpperCase()} ${controller.currentSlideIndex.value + 1} ${AppHelper.translate("of_label").toUpperCase()} $slidesCount',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _primarySoft,
                        letterSpacing: 1,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                InkWell(
                  onTap: _nextSlide,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Icon(
                      Remix.arrow_right_s_line,
                      color: _textMain,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFuturisticInfoSection(bool isDesktop) {
    final hasDesc = controller.activity.briefDescription != null && controller.activity.briefDescription!.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.all(isDesktop ? 24 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 18),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: _roseSoft.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _roseSoft.withOpacity(0.2)),
                ),
                child: Icon(Remix.slideshow_line, color: _roseSoft, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  controller.activity.title,
                  style: TextStyle(
                    fontSize: isDesktop ? 20 : 17,
                    fontWeight: FontWeight.w800,
                    color: _textMain,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            hasDesc ? controller.activity.briefDescription!.trim() : AppHelper.translate('no_description_available'),
            style: TextStyle(
              fontSize: 13,
              height: 1.6,
              color: _textSub,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmoothFlipView(
    BuildContext context, {
    required bool isFullscreen,
    required PageController pageController,
  }) {
    final bgColor = isFullscreen ? Colors.grey[900] : _cardBg;

    return PageView.builder(
      controller: pageController,
      itemCount: controller.activity.aiSlides!.length,
      onPageChanged: (idx) {
        controller.currentSlideIndex.value = idx;
      },
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
        return AnimatedBuilder(
          animation: pageController,
          builder: (context, child) {
            double value = 0.0;
            if (pageController.position.haveDimensions) {
              value = index.toDouble() - (pageController.page ?? 0);
              value = (value * 1).clamp(-1, 1);
            }

            final rotation = value * math.pi / 2;
            final opacity = 1.0 - (value.abs() * 0.5).clamp(0.0, 1.0);

            return Transform(
              alignment: value > 0 ? Alignment.centerLeft : Alignment.centerRight,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001)
                ..rotateY(rotation),
              child: Opacity(
                opacity: opacity,
                child: _buildInteractiveSlide(index, bgColor, isFullscreen),
              ),
            );
          },
          child: const SizedBox.shrink(),
        );
      },
    );
  }

  Widget _buildInteractiveSlide(
    int index,
    Color? bgColor,
    bool isFullscreen,
  ) {
    if (index < 0 || index >= (controller.activity.aiSlides?.length ?? 0)) {
      return const SizedBox();
    }

    final slide = controller.activity.aiSlides![index];

    return Obx(() {
      final theme = controller.themes.firstWhereOrNull(
        (t) => t.id == controller.activity.slideDeckTheme,
      );
      final activeZoomController = isFullscreen ? _fsZoomController : _zoomController;

      return InteractiveViewer(
        transformationController: activeZoomController,
        minScale: 1.0,
        maxScale: 4.0,
        panEnabled: true,
        scaleEnabled: true,
        child: FittedBox(
          fit: BoxFit.contain,
          child: Container(
            width: 1280,
            height: 720,
            key: Key('${slide.id}_$isFullscreen'),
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
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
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
              p: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: fontSize,
                color: Colors.black87,
              ),
              listBullet: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: fontSize,
                color: Colors.black87,
              ),
              strong: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
              em: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: fontSize,
                fontStyle: FontStyle.italic,
                color: Colors.black87,
              ),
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
          position: slide.descriptionOffset != null
              ? Offset(
                  slide.descriptionOffset!['x'] ?? 80,
                  slide.descriptionOffset!['y'] ?? 220,
                )
              : null,
          size: slide.descriptionSize != null
              ? Size(
                  slide.descriptionSize!['width'] ?? 660,
                  slide.descriptionSize!['height'] ?? 440,
                )
              : null,
        ),
        titleWidget(
          position: slide.titleOffset != null
              ? Offset(
                  slide.titleOffset!['x'] ?? 80,
                  slide.titleOffset!['y'] ?? 80,
                )
              : null,
          size: slide.titleSize != null
              ? Size(
                  slide.titleSize!['width'] ?? 1120,
                  slide.titleSize!['height'] ?? 100,
                )
              : null,
        ),
        if (hasImage)
          imageWidget(
            position: slide.imageOffset != null
                ? Offset(
                    slide.imageOffset!['x'] ?? 800,
                    slide.imageOffset!['y'] ?? 220,
                  )
                : null,
            size: slide.imageSize != null
                ? Size(
                    slide.imageSize!['width'] ?? 400,
                    slide.imageSize!['height'] ?? 440,
                  )
                : null,
          )!,
      ],
    );
  }
}
