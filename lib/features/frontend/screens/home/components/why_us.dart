import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../../../constants.dart';
import '../../../text_style.dart';

class WhyUs extends StatefulWidget {
  final bool isVisible;
  final List<Map<String, dynamic>> featureBlocks;

  const WhyUs({super.key, required this.isVisible, required this.featureBlocks});

  @override
  State<WhyUs> createState() => _WhyUsState();
}

class _WhyUsState extends State<WhyUs> with TickerProviderStateMixin {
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Size size = MediaQuery.of(context).size;
    // Limit to 3 feature blocks
    final limitedFeatureBlocks = widget.featureBlocks.take(3).toList();

    return StaggeredGrid.count(
      crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
      children: [
        StaggeredGridTile.fit(
          crossAxisCellCount: 2,
          child: Container(
            height: !ResponsiveBuilder.isDesktop(context) ? 250 : 400,
            padding: EdgeInsets.all(!ResponsiveBuilder.isDesktop(context) ? 20 : 40),
            color: Colors.orange,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildAnimatedTitle(limitedFeatureBlocks[0]['title'], showTitle1),
                const SizedBox(height: 10),
                Flexible(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 500),
                    child: _buildAnimatedDescription(
                      limitedFeatureBlocks[0]['description'],
                      showDescription,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        StaggeredGridTile.fit(
          crossAxisCellCount: 1,
          child: Container(
            height: !ResponsiveBuilder.isDesktop(context) ? 250 : 400,
            padding: EdgeInsets.all(!ResponsiveBuilder.isDesktop(context) ? 20 : 40),
            color: Colors.blue,
            child: Row(
              children: [
                Expanded(child: _buildAnimatedImage(size.height * 0.5, limitedFeatureBlocks[1]['image'])),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    children: <Widget>[
                      _buildAnimatedTitle(limitedFeatureBlocks[1]['title'], showTitle1),
                      const SizedBox(height: 10),
                      Flexible(
                        child: _buildAnimatedDescription(
                          limitedFeatureBlocks[1]['description'],
                          showDescription,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        StaggeredGridTile.fit(
          crossAxisCellCount: 1,
          child: Container(
            height: !ResponsiveBuilder.isDesktop(context) ? 250 : 400,
            padding: EdgeInsets.all(!ResponsiveBuilder.isDesktop(context) ? 20 : 40),
            color: kPrimaryColor,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: <Widget>[
                      _buildAnimatedTitle(limitedFeatureBlocks[2]['title'], showTitle1),
                      const SizedBox(height: 10),
                      Flexible(
                        child: _buildAnimatedDescription(
                          limitedFeatureBlocks[2]['description'],
                          showDescription,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 10),
                Expanded(child: _buildAnimatedImage(size.height * 0.5, limitedFeatureBlocks[2]['image'])),
              ],
            ),
          ),
        ),
        // StaggeredGridTile.fit(
        //   crossAxisCellCount: 2,
        //   child: SizedBox(
        //     height: !ResponsiveBuilder.isDesktop(context) ? 150 : 300,
        //     child: ParallaxItem(
        //       height: 800,
        //       imageUrl: 'assets/images/bg15.jpg',
        //       isAsset: true,
        //     ),
        //   ),
        // ),
      ],
    );
  }

  Widget _buildAnimatedTitle(String text, ValueNotifier<bool> isVisible) {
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
              style: bodyBlack(fontSize: ResponsiveBuilder.isDesktop(context) ? 48 : 24, color: Colors.white),
              textAlign: TextAlign.center,
            ),
          ),
        );
      },
    );
  }

  Widget _buildAnimatedDescription(String text, ValueNotifier<bool> isVisible) {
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
            textAlign: TextAlign.center,
            style: bodyLight(fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 14, color: Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedImage(double height, String? imageUrl) {
    return ValueListenableBuilder<bool>(
      valueListenable: showImage,
      builder: (_, isVisible, __) => AnimatedOpacity(
        opacity: isVisible ? 1 : 0,
        duration: const Duration(milliseconds: 1000),
        child: SlideTransition(
          position: _imageSlide,
          child: imageUrl != null && imageUrl.isNotEmpty
              ? Image.network(
                  imageUrl,
                  height: height,
                  errorBuilder: (_, __, ___) => Image.asset('assets/images/whyBestImg.png', height: height),
                )
              : Image.asset('assets/images/whyBestImg.png', height: height),
        ),
      ),
    );
  }
}
