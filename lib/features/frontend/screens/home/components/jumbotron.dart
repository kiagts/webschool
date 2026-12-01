import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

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
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutQuart));

    // Start animation after build
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    // Predefined heights to solve the "0 height" issue
    final double height = isDesktop ? 600 : 550;

    return Container(
      height: height,
      width: double.infinity,
      padding: EdgeInsets.all(10),
      // Clean light background color
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          // 1. IMAGE LAYER
          // Placed at the bottom of the stack (visually behind text if they overlap)
          Positioned.fill(
            child: _buildImage(isDesktop),
          ),

          // 2. TEXT CONTENT LAYER
          // Removed Gradient Container as requested
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 100.0 : 20.0,
                vertical: 40,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: isDesktop ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                children: [
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: _buildTextContent(isDesktop),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImage(bool isDesktop) {
    if (widget.bannerImageUrl.isEmpty) {
      return Opacity(
        opacity: 0.5, // Reduced opacity for placeholder so text pops
        child: Image.asset(
          'assets/images/main.png',
          fit: BoxFit.cover,
        ),
      );
    }

    return Align(
      // Desktop: Align Right. Mobile: Align Top Center (or Center)
      alignment: isDesktop ? Alignment.centerRight : Alignment.topCenter,
      child: Image.network(
        widget.bannerImageUrl,
        fit: BoxFit.fitHeight,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Center(
            child: CircularProgressIndicator(
              value: loadingProgress.expectedTotalBytes != null ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes! : null,
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return const SizedBox.shrink(); // Hide if error, showing background color
        },
      ),
    );
  }

  Widget _buildTextContent(bool isDesktop) {
    // UPDATED: Used dark colors consistently since background is light (0xFFF5F7FA)
    const textColor = kPrimaryColor;
    const subTextColor = Colors.orange;
    final descColor = kTextColor.withOpacity(0.8);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: isDesktop ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        // Badge / Tag line
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            widget.bannerSubtitle,
            style: TextStyle(
              color: subTextColor,
              fontWeight: FontWeight.bold,
              fontSize: isDesktop ? 14 : 12,
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Main Title
        Text(
          widget.bannerTitle,
          textAlign: isDesktop ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontSize: isDesktop ? 54 : 42,
            fontWeight: FontWeight.w900, // Extra bold for impact
            color: textColor,
            height: 1.1,
            letterSpacing: -1.0,
          ),
        ),
        const SizedBox(height: 20),

        // Description / Subtitle 2
        SizedBox(
          width: isDesktop ? 550 : double.infinity,
          child: Text(
            widget.bannerSubtitle2,
            textAlign: isDesktop ? TextAlign.left : TextAlign.center,
            style: TextStyle(
              fontSize: isDesktop ? 18 : 16,
              color: descColor,
              height: 1.6,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),

        const SizedBox(height: 40),

        // Action Buttons
        Wrap(
          spacing: 16,
          runSpacing: 16,
          alignment: WrapAlignment.center,
          children: [
            ElevatedButton(
              onPressed: () => context.go(AppUrl.dashboard),
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 22),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 4,
                shadowColor: kPrimaryColor.withOpacity(0.4),
              ),
              child: Text(AppHelper.translate("get_started"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            if (ResponsiveBuilder.isDesktop(context))
              OutlinedButton(
                onPressed: () => context.go(AppUrl.dashboard),
                style: OutlinedButton.styleFrom(
                  foregroundColor: kPrimaryColor,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Colors.transparent),
                  padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 22),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 2,
                  shadowColor: Colors.black.withOpacity(0.05),
                ),
                child: Text(AppHelper.translate("learn_more"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ],
    );
  }
}
