import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/features/frontend/text_style.dart';
import 'package:skulhub/models/fronted/feature_block_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

class FeatureComponent extends StatefulWidget {
  final bool isVisible;
  final List<FeatureBlockModel> featureBlocks;

  const FeatureComponent({super.key, required this.isVisible, required this.featureBlocks});

  @override
  State<FeatureComponent> createState() => _FeatureComponentState();
}

class _FeatureComponentState extends State<FeatureComponent> with TickerProviderStateMixin {
  final ValueNotifier<bool> showTitle1 = ValueNotifier(false);
  final ValueNotifier<bool> showDescription = ValueNotifier(false);
  final ValueNotifier<bool> showImage = ValueNotifier(false);

  late AnimationController _imageSlideController;
  late Animation<Offset> _imageSlide;

  @override
  void initState() {
    super.initState();

    if (widget.isVisible) _startAnimations();

    _imageSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _imageSlide =
        Tween<Offset>(
          begin: const Offset(0, 0.5),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(
            parent: _imageSlideController,
            curve: Curves.easeOut,
          ),
        );
  }

  void _startAnimations() async {
    await Future.delayed(const Duration(milliseconds: 300));
    showTitle1.value = true;

    await Future.delayed(const Duration(milliseconds: 300));
    showDescription.value = true;

    await Future.delayed(const Duration(milliseconds: 300));
    showImage.value = true;

    _imageSlideController.forward();
  }

  @override
  void dispose() {
    _imageSlideController.dispose();
    showTitle1.dispose();
    showDescription.dispose();
    showImage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Size size = MediaQuery.of(context).size;

    return Column(
      children: widget.featureBlocks.asMap().entries.map<Widget>((sectionEntry) {
        int sectionIndex = sectionEntry.key;
        FeatureBlockModel section = sectionEntry.value;

        return Column(
          children: [
            // Section title, subtitle, and description
            if (section.sectionTitle != null && section.sectionTitle!.isNotEmpty)
              _buildAnimatedTitle(
                section.sectionTitle!,
                showTitle1,
                kPrimaryColor,
                TextAlign.center,
              ),
            if (section.sectionSubtitle != null && section.sectionSubtitle!.isNotEmpty)
              _buildAnimatedSubtitle(
                section.sectionSubtitle!,
                showDescription,
                kSecondaryColor,
                TextAlign.center,
              ),
            if (section.sectionDescription != null && section.sectionDescription!.isNotEmpty) SizedBox(height: 12),
            if (section.sectionDescription != null && section.sectionDescription!.isNotEmpty)
              _buildAnimatedDescription(
                section.sectionDescription!,
                showDescription,
                kTextColor,
                TextAlign.center,
              ),
            const SizedBox(height: 40),
            // Section blocks in StaggeredGrid
            Column(
              spacing: 70,
              children:
                  section.blocks?.asMap().entries.map<Widget>((blockEntry) {
                    int blockIndex = blockEntry.key;
                    BlockItem block = blockEntry.value;

                    return StaggeredGrid.count(
                      crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                      mainAxisSpacing: kSpacing,
                      crossAxisSpacing: kSpacing,
                      children: [
                        if (blockIndex.isOdd)
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: _buildAnimatedImage(
                              size.height * 0.4,
                              block.image,
                              block.imageShape,
                              block.imageStrokeWidth,
                              block.imageStrokeColor,
                              Alignment.topRight,
                            ),
                          ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 1,
                          child: Column(
                            crossAxisAlignment: ResponsiveBuilder.isDesktop(context) ? (blockIndex.isOdd ? CrossAxisAlignment.start : CrossAxisAlignment.end) : CrossAxisAlignment.center,
                            children: [
                              _buildAnimatedTitle(
                                block.title ?? '',
                                showTitle1,
                                kPrimaryColor,
                                ResponsiveBuilder.isDesktop(context) ? (blockIndex.isOdd ? TextAlign.start : TextAlign.end) : TextAlign.center,
                              ),
                              const SizedBox(height: 10),
                              _buildAnimatedDescription(
                                block.description ?? '',
                                showDescription,
                                kTextColor,
                                ResponsiveBuilder.isDesktop(context) ? (blockIndex.isOdd ? TextAlign.start : TextAlign.end) : TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                        if (blockIndex.isEven)
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: _buildAnimatedImage(
                              size.height * 0.4,
                              block.image,
                              block.imageShape,
                              block.imageStrokeWidth,
                              block.imageStrokeColor,
                              Alignment.topLeft,
                            ),
                          ),
                      ],
                    );
                  }).toList() ??
                  [],
              // children: [
              //   StaggeredGrid.count(
              //     crossAxisCount: 1,
              //     mainAxisSpacing: kSpacing * 2,
              //     crossAxisSpacing: kSpacing * 2,
              //     children:
              //         section.blocks?.asMap().entries.map<Widget>((blockEntry) {
              //           int blockIndex = blockEntry.key;
              //           BlockItem block = blockEntry.value;
              //
              //           return StaggeredGridTile.fit(
              //             crossAxisCellCount: 1,
              //             child: Row(
              //               children: [
              //                 if (blockIndex.isOdd) ...[
              //                   Expanded(
              //                     child: _buildAnimatedImage(
              //                       size.height * 0.4,
              //                       block.image,
              //                       block.imageShape,
              //                       block.imageStrokeWidth,
              //                       block.imageStrokeColor,
              //                       Alignment.topRight,
              //                     ),
              //                   ),
              //                   const SizedBox(width: 20),
              //                   Expanded(
              //                     child: Column(
              //                       crossAxisAlignment: CrossAxisAlignment.start,
              //                       children: [
              //                         _buildAnimatedTitle(
              //                           block.title ?? '',
              //                           showTitle1,
              //                           kPrimaryColor,
              //                           TextAlign.start,
              //                         ),
              //                         const SizedBox(height: 10),
              //                         _buildAnimatedDescription(
              //                           block.description ?? '',
              //                           showDescription,
              //                           kTextColor,
              //                           TextAlign.start,
              //                         ),
              //                       ],
              //                     ),
              //                   ),
              //                 ] else ...[
              //                   Expanded(
              //                     child: Column(
              //                       crossAxisAlignment: CrossAxisAlignment.end,
              //                       children: [
              //                         _buildAnimatedTitle(
              //                           block.title ?? '',
              //                           showTitle1,
              //                           kPrimaryColor,
              //                           TextAlign.end,
              //                         ),
              //                         const SizedBox(height: 10),
              //                         _buildAnimatedDescription(
              //                           block.description ?? '',
              //                           showDescription,
              //                           kTextColor,
              //                           TextAlign.end,
              //                         ),
              //                       ],
              //                     ),
              //                   ),
              //                   const SizedBox(width: 20),
              //                   Expanded(
              //                     child: _buildAnimatedImage(
              //                       size.height * 0.4,
              //                       block.image,
              //                       block.imageShape,
              //                       block.imageStrokeWidth,
              //                       block.imageStrokeColor,
              //                       Alignment.topLeft,
              //                     ),
              //                   ),
              //                 ],
              //               ],
              //             ),
              //           );
              //         }).toList() ??
              //         [],
              //   ),
              // ],
            ),
            const SizedBox(height: 40), // Space between sections
          ],
        );
      }).toList(),
    );
  }

  Widget _buildAnimatedTitle(String text, ValueNotifier<bool> isVisible, Color color, TextAlign textAlign) {
    return ValueListenableBuilder<bool>(
      valueListenable: isVisible,
      builder: (_, visible, __) {
        return AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 700),
          child: AnimatedSlide(
            offset: visible ? Offset.zero : const Offset(0, 0.5),
            duration: const Duration(milliseconds: 700),
            child: Text(
              text,
              style: bodyBold(
                fontSize: ResponsiveBuilder.isDesktop(context) ? 32 : 18,
                color: color,
                height: 0.8,
              ),
              textAlign: textAlign,
            ),
          ),
        );
      },
    );
  }

  Widget _buildAnimatedSubtitle(String text, ValueNotifier<bool> isVisible, Color color, TextAlign textAlign) {
    return ValueListenableBuilder<bool>(
      valueListenable: isVisible,
      builder: (_, visible, __) => AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 800),
        child: AnimatedSlide(
          offset: visible ? Offset.zero : const Offset(0, 0.5),
          duration: const Duration(milliseconds: 800),
          child: Text(
            text,
            textAlign: textAlign,
            style: bodyBold(
              fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
              color: color,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedDescription(String text, ValueNotifier<bool> isVisible, Color color, TextAlign textAlign) {
    return ValueListenableBuilder<bool>(
      valueListenable: isVisible,
      builder: (_, visible, __) => AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 800),
        child: AnimatedSlide(
          offset: visible ? Offset.zero : const Offset(0, 0.5),
          duration: const Duration(milliseconds: 800),
          child: Text(
            text,
            textAlign: textAlign,
            style: bodyLight(
              fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14,
              color: color,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedImage(
    double height,
    String? imageUrl,
    String? imageShape,
    double? imageStrokeWidth,
    String? imageStrokeColor,
    AlignmentGeometry? alignment,
  ) {
    return ValueListenableBuilder<bool>(
      valueListenable: showImage,
      builder: (_, isVisible, __) => AnimatedOpacity(
        opacity: isVisible ? 1 : 0,
        duration: const Duration(milliseconds: 1000),
        child: SlideTransition(
          position: _imageSlide,
          child: Align(
            alignment: alignment ?? Alignment.topRight,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  imageShape == BlockItem.imageShapeString(ImageShape.circular)
                      ? height
                      : imageShape == BlockItem.imageShapeString(ImageShape.rounded)
                      ? kBorderRadius
                      : 0,
                ),
                border: imageStrokeWidth != null && imageStrokeWidth > 0 && imageStrokeColor != null && imageStrokeColor.isNotEmpty
                    ? Border.all(
                        width: imageStrokeWidth,
                        color: Color(int.parse(imageStrokeColor.replaceFirst('#', '0xFF'))),
                      )
                    : null,
              ),
              child: ImageWidget(
                imageUrl: imageUrl,
                height: height,
                width: imageShape == BlockItem.imageShapeString(ImageShape.circular) ? height : null,
                borderRadius: imageShape == BlockItem.imageShapeString(ImageShape.circular)
                    ? height
                    : imageShape == BlockItem.imageShapeString(ImageShape.rounded)
                    ? kBorderRadius
                    : 0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
