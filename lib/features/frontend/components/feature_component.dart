import 'dart:ui'; // Required for ImageFilter

import 'package:carousel_slider/carousel_slider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/models/fronted/feature_block_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class FeatureComponent extends StatefulWidget {
  final bool isVisible;
  final List<FeatureBlockModel> featureBlocks;

  const FeatureComponent({super.key, required this.isVisible, required this.featureBlocks});

  @override
  State<FeatureComponent> createState() => _FeatureComponentState();
}

class _FeatureComponentState extends State<FeatureComponent> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late AnimationController _slideController;
  late Animation<Offset> _slideAnimation;

  final CarouselSliderController _carouselController = CarouselSliderController();
  bool _isHoveringCarousel = false;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _fadeAnimation = CurvedAnimation(parent: _fadeController, curve: Curves.easeIn);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic));

    if (widget.isVisible) {
      _startAnimations();
    }
  }

  @override
  void didUpdateWidget(covariant FeatureComponent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible) {
      _startAnimations();
    }
  }

  void _startAnimations() {
    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.featureBlocks.isEmpty) return const SizedBox.shrink();

    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Column(
          children: widget.featureBlocks.map((featureBlock) {
            return _buildFeatureSection(context, featureBlock);
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildFeatureSection(BuildContext context, FeatureBlockModel featureBlock) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final blocks = featureBlock.blocks;

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: isDesktop ? 60 : 40,
      ),
      child: Column(
        children: [
          _buildSectionHeader(context, featureBlock),

          if (blocks != null && blocks.isNotEmpty) ...[
            const SizedBox(height: 40),

            if (featureBlock.sectionType == 'carousel_card')
              _buildCarouselSection(context, blocks)
            else if (blocks.length > 2 && isDesktop)
              _buildGridLayout(context, blocks)
            else
              Column(
                children: blocks.asMap().entries.map((entry) {
                  final index = entry.key;
                  final block = entry.value;
                  return _buildZigZagItem(context, block, index % 2 == 0);
                }).toList(),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildCarouselSection(BuildContext context, List<BlockItem> blocks) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double containerWidth = constraints.maxWidth;
        const double cardWidth = 300;
        const double cardHeight = 440;

        double viewportFraction = cardWidth / containerWidth;
        if (viewportFraction > 0.9) viewportFraction = 0.85;
        if (viewportFraction < 0.25) viewportFraction = 0.25;

        return MouseRegion(
          onEnter: (_) => setState(() => _isHoveringCarousel = true),
          onExit: (_) => setState(() => _isHoveringCarousel = false),
          child: Stack(
            alignment: Alignment.center,
            children: [
              CarouselSlider.builder(
                carouselController: _carouselController,
                itemCount: blocks.length,
                itemBuilder: (context, index, realIdx) {
                  final block = blocks[index];
                  return Center(
                    child: SizedBox(
                      width: cardWidth,
                      height: cardHeight,
                      child: _buildCarouselCard(block),
                    ),
                  );
                },
                options: CarouselOptions(
                  height: cardHeight + 30,
                  viewportFraction: viewportFraction,
                  enableInfiniteScroll: blocks.length > 3,
                  autoPlay: true,
                  autoPlayInterval: const Duration(seconds: 5),
                  pauseAutoPlayOnTouch: true,
                  enlargeCenterPage: true,
                  enlargeFactor: 0.15,
                  scrollPhysics: const BouncingScrollPhysics(),
                ),
              ),

              // Navigation Buttons
              Positioned(
                left: 20,
                child: _buildNavButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  onTap: () => _carouselController.previousPage(),
                ),
              ),
              Positioned(
                right: 20,
                child: _buildNavButton(
                  icon: Icons.arrow_forward_ios_rounded,
                  onTap: () => _carouselController.nextPage(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNavButton({required IconData icon, required VoidCallback onTap}) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: _isHoveringCarousel ? 1.0 : 0.0,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(50),
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(50),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: Center(
                  child: Icon(icon, color: kPrimaryColor, size: 20),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCarouselCard(BlockItem block) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.0,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: (block.image != null && block.image!.isNotEmpty)
                    ? ImageWidget(
                        imageUrl: block.image!,
                        width: double.infinity,
                        height: double.infinity,
                      )
                    : Container(
                        color: kPrimaryColor.withOpacity(0.05),
                        child: Icon(Icons.image, size: 60, color: kPrimaryColor.withOpacity(0.3)),
                      ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // --- BEAUTIFUL TYPOGRAPHY ---
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              block.title ?? '',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18, // Bigger
                fontWeight: FontWeight.w900, // Extra Bold
                color: kTextColor,
                height: 1.1,
                letterSpacing: -0.5, // Tight spacing for modern look
              ),
            ),
          ),

          const SizedBox(height: 10),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                block.description ?? '',
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13, // Readable size
                  fontWeight: FontWeight.w500, // Medium weight
                  color: Colors.grey.shade700, // Deeper grey for contrast
                  height: 1.5, // Comfortable reading height
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- SECTION HEADER WITH FIXED SPACING ---
  Widget _buildSectionHeader(BuildContext context, FeatureBlockModel featureBlock) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    bool isCarousel = featureBlock.sectionType == 'carousel_card';

    // Logic: Only show description if it exists AND it is NOT a carousel (as requested)
    bool showDescription = featureBlock.sectionDescription != null && featureBlock.sectionDescription!.isNotEmpty && !isCarousel;

    if ((featureBlock.sectionTitle == null || featureBlock.sectionTitle!.isEmpty) && (featureBlock.sectionSubtitle == null || featureBlock.sectionSubtitle!.isEmpty) && !showDescription) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (featureBlock.sectionSubtitle != null && featureBlock.sectionSubtitle!.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: kPrimaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text(
              featureBlock.sectionSubtitle!.toUpperCase(),
              style: TextStyle(
                color: kPrimaryColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 1.5,
              ),
            ),
          ),

        if (featureBlock.sectionTitle != null && featureBlock.sectionTitle!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Text(
              featureBlock.sectionTitle!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: isDesktop ? 42 : 32,
                fontWeight: FontWeight.w800,
                color: kTextColor,
                height: 1.2,
              ),
            ),
          ),

        // Show description only if valid and not carousel
        if (showDescription)
          Container(
            constraints: BoxConstraints(maxWidth: isDesktop ? 700 : double.infinity),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              featureBlock.sectionDescription!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
                height: 1.6,
              ),
            ),
          ),

        // Dynamic Spacing: Small gap if description hidden, larger if visible
        SizedBox(height: showDescription ? 20 : 10),

        Container(
          width: 60,
          height: 4,
          decoration: BoxDecoration(
            color: kSecondaryColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }

  Widget _buildZigZagItem(BuildContext context, BlockItem block, bool isImageLeft) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    if (!isDesktop) {
      return Container(
        margin: const EdgeInsets.only(bottom: 60),
        child: Column(
          children: [
            _buildImageContainer(context, block),
            const SizedBox(height: 30),
            _buildTextContent(context, block, TextAlign.center),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 1,
            child: isImageLeft
                ? _buildImageContainer(context, block)
                : Padding(
                    padding: const EdgeInsets.only(right: 60),
                    child: _buildTextContent(context, block, TextAlign.start),
                  ),
          ),

          const SizedBox(width: 60),

          Expanded(
            flex: 1,
            child: isImageLeft
                ? Padding(
                    padding: const EdgeInsets.only(left: 20),
                    child: _buildTextContent(context, block, TextAlign.start),
                  )
                : _buildImageContainer(context, block),
          ),
        ],
      ),
    );
  }

  Widget _buildGridLayout(BuildContext context, List<BlockItem> blocks) {
    return Wrap(
      spacing: 30,
      runSpacing: 30,
      alignment: WrapAlignment.center,
      children: blocks.map((block) {
        return Container(
          width: 350,
          padding: const EdgeInsets.all(30),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
            border: Border.all(color: Colors.grey.shade100),
          ),
          child: Column(
            children: [
              if (block.image != null && block.image!.isNotEmpty)
                Container(
                  height: 80,
                  width: 80,
                  decoration: BoxDecoration(
                    color: kPrimaryColor.withOpacity(0.05),
                    shape: BoxShape.circle,
                  ),
                  child: ClipOval(
                    child: ImageWidget(
                      imageUrl: block.image!,
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              Text(
                block.title ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: kTextColor,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                block.description ?? '',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.6,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildImageContainer(BuildContext context, BlockItem block) {
    if (block.image == null || block.image!.isEmpty) {
      return Container(
        height: 300,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Center(child: Icon(Icons.image, size: 50, color: Colors.grey)),
      );
    }

    return Container(
      constraints: const BoxConstraints(maxHeight: 400),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: ImageWidget(
          imageUrl: block.image!,
          width: double.infinity,
        ),
      ),
    );
  }

  Widget _buildTextContent(BuildContext context, BlockItem block, TextAlign align) {
    final bool isCenter = align == TextAlign.center;

    return Column(
      crossAxisAlignment: isCenter ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: kPrimaryColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            AppHelper.translate("feature_caps"),
            style: TextStyle(
              color: kPrimaryColor,
              fontWeight: FontWeight.bold,
              fontSize: 11,
              letterSpacing: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 16),

        Text(
          block.title ?? AppHelper.translate("feature_title"),
          textAlign: align,
          style: TextStyle(
            fontSize: ResponsiveBuilder.isDesktop(context) ? 36 : 28,
            fontWeight: FontWeight.w800,
            color: kTextColor,
            height: 1.2,
          ),
        ),

        const SizedBox(height: 16),

        Container(
          height: 4,
          width: 60,
          decoration: BoxDecoration(
            color: kSecondaryColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),

        const SizedBox(height: 24),

        Text(
          block.description ?? AppHelper.translate("description_goes_here_hint"),
          textAlign: align,
          style: TextStyle(
            fontSize: 16,
            height: 1.6,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}
