import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import '../../../components/main_button.dart';
import '../../../constants.dart';

class Jumbotron extends StatefulWidget {
  final String bannerTitle;
  final String bannerSubtitle;
  final String bannerSubtitle2;
  final String bannerImageUrl;

  const Jumbotron({
    super.key,
    required this.bannerTitle,
    required this.bannerSubtitle,
    required this.bannerSubtitle2,
    required this.bannerImageUrl,
  });

  @override
  State<Jumbotron> createState() => _JumbotronState();
}

class _JumbotronState extends State<Jumbotron> with TickerProviderStateMixin {
  final ValueNotifier<bool> showMedia = ValueNotifier(false);
  final ValueNotifier<bool> showSekolah = ValueNotifier(false);
  final ValueNotifier<bool> showTitle1 = ValueNotifier(false);
  final ValueNotifier<bool> showTitle2 = ValueNotifier(false);
  final ValueNotifier<bool> showDescription = ValueNotifier(false);
  final ValueNotifier<bool> showButtons = ValueNotifier(false);
  final ValueNotifier<bool> showImage = ValueNotifier(false);

  late AnimationController _imageController;
  late Animation<double> _imageScale;
  late AnimationController _imageSlideController;
  late Animation<Offset> _imageSlide;

  @override
  void initState() {
    super.initState();
    _startAnimations();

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

    _imageController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    _imageScale = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _imageController, curve: Curves.easeInOut),
    );
  }

  void _startAnimations() async {
    await Future.delayed(const Duration(milliseconds: 200));
    showMedia.value = true;

    await Future.delayed(const Duration(milliseconds: 300));
    showSekolah.value = true;

    await Future.delayed(const Duration(milliseconds: 300));
    showTitle1.value = true;

    await Future.delayed(const Duration(milliseconds: 300));
    showTitle2.value = true;

    await Future.delayed(const Duration(milliseconds: 300));
    showDescription.value = true;

    await Future.delayed(const Duration(milliseconds: 300));
    showButtons.value = true;

    await Future.delayed(const Duration(milliseconds: 300));
    showImage.value = true;

    _imageSlideController.forward().whenComplete(() {
      _imageController.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _imageController.dispose();
    _imageSlideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Size size = MediaQuery.of(context).size;

    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            mainAxisAlignment: ResponsiveBuilder.isDesktop(context) ? MainAxisAlignment.start : MainAxisAlignment.center,
            crossAxisAlignment: ResponsiveBuilder.isDesktop(context) ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: <Widget>[
              if (!ResponsiveBuilder.isDesktop(context)) _buildAnimatedImage(size.height * 0.3),
              Row(
                mainAxisAlignment: ResponsiveBuilder.isDesktop(context) ? MainAxisAlignment.start : MainAxisAlignment.center,
                children: [
                  _buildAnimatedText("${widget.bannerTitle.split(" ")[0]} ", kPrimaryColor, showMedia),
                  _buildAnimatedText(widget.bannerTitle.split(" ").skip(1).join(" "), kSecondaryColor, showSekolah),
                ],
              ),
              _buildAnimatedTitle(widget.bannerSubtitle, showTitle1),
              const SizedBox(height: 10),
              _buildAnimatedDescription(
                widget.bannerSubtitle2,
                showDescription,
              ),
              const SizedBox(height: 10),
              _buildAnimatedButtons(showButtons),
            ],
          ),
        ),
        if (ResponsiveBuilder.isDesktop(context)) _buildAnimatedImage(size.height * 0.7),
      ],
    );
  }

  Widget _buildAnimatedText(String text, Color color, ValueNotifier<bool> isVisible) {
    return ValueListenableBuilder<bool>(
      valueListenable: isVisible,
      builder: (_, visible, __) => AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 600),
        child: AnimatedSlide(
          offset: visible ? Offset.zero : const Offset(0, 0.5),
          duration: const Duration(milliseconds: 600),
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: ResponsiveBuilder.isDesktop(context) ? 64 : 42, color: color, height: 1, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedTitle(String text, ValueNotifier<bool> isVisible) {
    return ValueListenableBuilder<bool>(
      valueListenable: isVisible,
      builder: (_, visible, __) => AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 700),
        child: AnimatedSlide(
          offset: visible ? Offset.zero : const Offset(0, 0.5),
          duration: const Duration(milliseconds: 700),
          child: Text(
            text,
            textAlign: ResponsiveBuilder.isMobile(context) ? TextAlign.center : TextAlign.left,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: ResponsiveBuilder.isDesktop(context) ? 54 : 26, height: 1, fontWeight: FontWeight.w700),
          ),
        ),
      ),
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
            textAlign: !ResponsiveBuilder.isDesktop(context) ? TextAlign.center : TextAlign.start,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 13),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedImage(double height) {
    return ValueListenableBuilder<bool>(
      valueListenable: showImage,
      builder: (_, isVisible, __) => AnimatedOpacity(
        opacity: isVisible ? 1 : 0,
        duration: const Duration(milliseconds: 1000),
        child: SlideTransition(
          position: _imageSlide,
          child: AnimatedBuilder(
            animation: _imageController,
            builder: (_, child) => Transform.scale(
              scale: _imageScale.value,
              child: child,
            ),
            child: widget.bannerImageUrl.isNotEmpty
                ? SizedBox(
                    height: height,
                    child: ImageWidget(imageUrl: widget.bannerImageUrl),
                  )
                : Image.asset('assets/images/main.png', height: height),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedButtons(ValueNotifier<bool> isVisible) {
    return ValueListenableBuilder<bool>(
      valueListenable: isVisible,
      builder: (_, visible, __) => AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 900),
        child: Row(
          mainAxisAlignment: ResponsiveBuilder.isDesktop(context) ? MainAxisAlignment.start : MainAxisAlignment.center,
          children: [
            MainButton(title: AppHelper.translate('get_started').toUpperCase(), color: kPrimaryColor, tapEvent: () => context.go(AppUrl.dashboard)),
          ],
        ),
      ),
    );
  }
}
