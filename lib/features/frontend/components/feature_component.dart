import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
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
            // Section title, subtitle, and description (for all section types)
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
            // Conditional rendering based on section type
            section.sectionType == 'carousel_card' ? _buildHorizontalCardSection(section, size) : _buildFlyerSection(section, size),
            const SizedBox(height: 40), // Space between sections
          ],
        );
      }).toList(),
    );
  }

  Widget _buildFlyerSection(FeatureBlockModel section, Size size) {
    return Column(
      spacing: 60,
      children:
          section.blocks?.asMap().entries.map<Widget>((blockEntry) {
            int blockIndex = blockEntry.key;
            BlockItem block = blockEntry.value;
            if (ResponsiveBuilder.isDesktop(context)) {
              return Row(
                children: [
                  if (blockIndex.isOdd) ...[
                    Expanded(
                      child: blockImage(block: block, size: size, isOdd: blockIndex.isOdd),
                    ),
                    SizedBox(width: 40),
                  ],

                  Expanded(
                    child: blockDescription(block: block, isOdd: blockIndex.isOdd),
                  ),
                  if (blockIndex.isEven) ...[
                    SizedBox(width: 40),
                    Expanded(
                      child: blockImage(block: block, size: size, isOdd: blockIndex.isOdd),
                    ),
                  ],
                ],
              );
            }

            return Column(
              spacing: 20,
              children: [
                blockDescription(block: block, isOdd: blockIndex.isOdd),
                blockImage(block: block, size: size, isOdd: blockIndex.isOdd),
              ],
            );
          }).toList() ??
          [],
    );
  }

  Widget _buildHorizontalCardSection(FeatureBlockModel section, Size size) {
    final blocks = section.blocks ?? [];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Total available width for the carousel
        final double containerWidth = constraints.maxWidth;

        // 👇 Define your card width and desired gap
        const double cardWidth = 220;
        const double gap = kSpacing * 2;

        // Calculate how many cards roughly fit into the container
        final double totalItemWidth = cardWidth + gap;

        // Compute viewport fraction dynamically (card size relative to container)
        final double viewportFraction = totalItemWidth / containerWidth;

        return CarouselSlider.builder(
          itemCount: blocks.length,
          itemBuilder: (context, index, realIdx) {
            final block = blocks[index];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: gap / 2, vertical: 10),
              child: SizedBox(
                width: cardWidth,
                child: _buildCard(block, size),
              ),
            );
          },
          options: CarouselOptions(
            height: 280,
            viewportFraction: viewportFraction.clamp(0.1, 1.0), // prevent overflow
            enableInfiniteScroll: true,
            padEnds: false,
            autoPlay: true,
            enlargeCenterPage: false,
          ),
        );
      },
    );
  }

  Widget _buildCard(BlockItem block, Size size) {
    return ValueListenableBuilder<bool>(
      valueListenable: showImage,
      builder: (_, isVisible, __) => AnimatedOpacity(
        opacity: isVisible ? 1 : 0,
        duration: const Duration(milliseconds: 1000),
        child: SlideTransition(
          position: _imageSlide,
          child: Container(
            padding: EdgeInsets.all(kSpacing),
            width: 220, // Fixed width for cards
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(kBorderRadius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
              border: block.imageStrokeWidth != null && block.imageStrokeWidth! > 0 && block.imageStrokeColor != null && block.imageStrokeColor!.isNotEmpty
                  ? Border.all(
                      width: block.imageStrokeWidth!,
                      color: Color(int.parse(block.imageStrokeColor!.replaceFirst('#', '0xFF'))),
                    )
                  : null,
            ),
            child: Column(
              children: [
                SizedBox(height: kSpacing * 1.2),
                // Image at the top
                ImageWidget(
                  imageUrl: block.image,
                  height: 100,
                  width: 100,
                  borderRadius: 80,
                ),
                SizedBox(height: kSpacing * 1.5),
                _buildAnimatedTitle(
                  block.title ?? '',
                  showTitle1,
                  kPrimaryColor,
                  TextAlign.center,
                  fontSize: 16,
                ),
                SizedBox(height: kSpacing * 0.5),
                _buildAnimatedDescription(
                  block.description ?? '',
                  showDescription,
                  kTextColor,
                  TextAlign.center,
                  fontSize: 13,
                  maxLines: 4,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget blockImage({required BlockItem block, required Size size, required bool isOdd}) => _buildAnimatedImage(
    ResponsiveBuilder.isDesktop(context) ? size.height * 0.4 : size.width,
    block.image,
    block.imageShape,
    block.imageStrokeWidth,
    block.imageStrokeColor,
    isOdd ? Alignment.topRight : Alignment.topLeft,
  );

  Widget blockDescription({required BlockItem block, required bool isOdd}) {
    return Column(
      crossAxisAlignment: ResponsiveBuilder.isDesktop(context) ? (isOdd ? CrossAxisAlignment.start : CrossAxisAlignment.end) : CrossAxisAlignment.center,
      children: [
        _buildAnimatedTitle(
          block.title ?? '',
          showTitle1,
          kPrimaryColor,
          ResponsiveBuilder.isDesktop(context) ? (isOdd ? TextAlign.start : TextAlign.end) : TextAlign.center,
        ),
        const SizedBox(height: 10),
        _buildAnimatedDescription(
          block.description ?? '',
          showDescription,
          kTextColor,
          ResponsiveBuilder.isDesktop(context) ? (isOdd ? TextAlign.start : TextAlign.end) : TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildAnimatedTitle(String text, ValueNotifier<bool> isVisible, Color color, TextAlign textAlign, {double fontSize = 0}) {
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
                fontSize: fontSize > 0 ? fontSize : (ResponsiveBuilder.isDesktop(context) ? 32 : 24),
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

  Widget _buildAnimatedDescription(String text, ValueNotifier<bool> isVisible, Color color, TextAlign textAlign, {double fontSize = 0, int maxLines = 0}) {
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
            maxLines: maxLines > 0 ? maxLines : null,
            overflow: maxLines > 0 ? TextOverflow.ellipsis : null,
            style: bodyLight(
              fontSize: fontSize > 0 ? fontSize : (ResponsiveBuilder.isDesktop(context) ? 16 : 14),
              color: color,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedImage(
    double size,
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
                      ? size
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
                height: ResponsiveBuilder.isDesktop(context) || imageShape == BlockItem.imageShapeString(ImageShape.circular) ? size : null,
                width: !ResponsiveBuilder.isDesktop(context) || imageShape == BlockItem.imageShapeString(ImageShape.circular) ? size : null,
                borderRadius: imageShape == BlockItem.imageShapeString(ImageShape.circular)
                    ? size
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
