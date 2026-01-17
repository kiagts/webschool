import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/frontend/constants.dart';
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
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late AnimationController _slideController;
  late Animation<Offset> _slideAnimation;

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

    if (blocks == null || blocks.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: isDesktop ? 60 : 40,
      ),
      child: Column(
        children: [
          // --- 1. SECTION HEADER (Fixed Properties) ---
          _buildSectionHeader(context, featureBlock),

          const SizedBox(height: 60),

          // --- 2. BLOCKS CONTENT ---
          if (blocks.length > 2 && isDesktop)
            _buildGridLayout(context, blocks)
          else
            Column(
              spacing: 20,
              children: blocks.asMap().entries.map((entry) {
                final index = entry.key;
                final block = entry.value;
                return _buildZigZagItem(context, block, index % 2 == 0);
              }).toList(),
            ),
        ],
      ),
    );
  }

  /// Fixed: Uses correct property names (sectionTitle, sectionSubtitle, etc.)
  Widget _buildSectionHeader(BuildContext context, FeatureBlockModel featureBlock) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    // Check if we have data to show
    if ((featureBlock.sectionTitle == null || featureBlock.sectionTitle!.isEmpty) && (featureBlock.sectionSubtitle == null || featureBlock.sectionSubtitle!.isEmpty) && (featureBlock.sectionDescription == null || featureBlock.sectionDescription!.isEmpty)) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Subtitle (Tagline)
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

        // Main Title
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

        // Description
        if (featureBlock.sectionDescription != null && featureBlock.sectionDescription!.isNotEmpty)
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

        const SizedBox(height: 20),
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
            "FEATURE",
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
          block.title ?? 'Feature Title',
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
          block.description ?? 'Description goes here...',
          textAlign: align,
          style: TextStyle(
            fontSize: 16,
            height: 1.6,
            color: Colors.grey.shade600,
          ),
        ),

        const SizedBox(height: 32),

        OutlinedButton(
          onPressed: () => context.go(AppUrl.dashboard),
          style: OutlinedButton.styleFrom(
            foregroundColor: kPrimaryColor,
            side: BorderSide(color: kPrimaryColor),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: const Text("Learn More"),
        ),
      ],
    );
  }
}
