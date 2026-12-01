import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../components/article_card.dart';
import '../controllers/article_controller.dart';

class ArticlePage extends StatefulWidget {
  const ArticlePage({super.key});

  @override
  State<ArticlePage> createState() => _ArticlePageState();
}

class _ArticlePageState extends State<ArticlePage> with SingleTickerProviderStateMixin {
  late ArticleController controller;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ArticleController(context: context));
    // Initialize fade animation for that smooth entry
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnimation = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    Get.delete<ArticleController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double headerHeight = isDesktop ? 380 : 320;

    // Use a consistent header image (same fallback as Feature screen for consistency)
    const String headerImage = 'assets/images/raster/bg-3.jpg';

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Stack(
        children: [
          // ─── 1. HEADER SECTION (Image + Gradient) ───
          Container(
            height: headerHeight,
            width: double.infinity,
            decoration: const BoxDecoration(
              color: kPrimaryColor,
              image: DecorationImage(
                image: AssetImage(headerImage),
                fit: BoxFit.cover,
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    kPrimaryColor.withOpacity(0.9),
                    kPrimaryColor.withOpacity(0.7),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Badge / Label
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: Colors.white.withOpacity(0.2)),
                      ),
                      child: Text(
                        AppHelper.translate('news_feed').toUpperCase(), // Or "ARTICLES"
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: kSecondaryColor,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                    // Title
                    Text(
                      AppHelper.translate('latest_articles').toTitleCase(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: isDesktop ? 48 : 32,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.5,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Subtitle
                    Text(
                      AppHelper.translate("explore_insights_updates_stories"),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 60),
                  ],
                ),
              ),
            ),
          ),

          // ─── 2. MAIN CONTENT (Floating Card) ───
          SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(height: headerHeight - 80),

                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isDesktop ? desktopContentPadding : kSpacing,
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      vertical: isDesktop ? 40 : 20,
                      horizontal: isDesktop ? 40 : 20,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 40,
                          offset: const Offset(0, 15),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // ── Search Bar ──
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 600),
                          child: TextField(
                            controller: controller.searchController,
                            style: AppDecoration.inputTextStyle(context),
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              hintText: AppHelper.translate('search_articles_here').toTitleCase(),
                              borderRadius: 50,
                              prefixIcon: const Icon(Remix.search_2_line, color: Colors.black45),
                              bgColor: Colors.grey.shade50, // Slightly lighter bg for search inside card
                            ),
                          ),
                        ),

                        const SizedBox(height: 40),

                        // ── Content Grid ──
                        Obx(() {
                          if (controller.firstLoading.value) {
                            return const SizedBox(
                              height: 300,
                              child: LoadingAnimationWidget(),
                            );
                          }

                          if (controller.visibleItems.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 50),
                              child: Column(
                                children: [
                                  Icon(Remix.article_line, size: 48, color: Colors.grey.shade300),
                                  const SizedBox(height: 16),
                                  Text(
                                    AppHelper.translate('no_articles_found'),
                                    style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
                                  ),
                                ],
                              ),
                            );
                          }

                          return Column(
                            children: [
                              StaggeredGrid.count(
                                crossAxisCount: _crossAxisCount(context),
                                mainAxisSpacing: kSpacing,
                                crossAxisSpacing: kSpacing,
                                children: controller.visibleItems.map((article) {
                                  return ArticleCard(
                                    article: article,
                                    onClick: () => context.go('${AppUrl.article}/details?id=${article.id}'),
                                  );
                                }).toList(),
                              ),

                              // ── Load More Button ──
                              if (controller.hasMore.value)
                                Padding(
                                  padding: const EdgeInsets.only(top: 50, bottom: 10),
                                  child: DynamicButton(
                                    onTap: controller.loadMore,
                                    minimumSize: const Size(140, 48),
                                    borderRadius: BorderRadius.circular(30),
                                    backgroundColor: kPrimaryColor.withOpacity(0.05),
                                    hoverColor: kPrimaryColor.withOpacity(0.1),
                                    strokeColor: kPrimaryColor,
                                    builder: (isHovered) {
                                      return Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Remix.arrow_down_line, color: kPrimaryColor, size: 18),
                                          const SizedBox(width: 8),
                                          Text(
                                            AppHelper.translate('load_more').toUpperCase(),
                                            style: const TextStyle(
                                              color: kPrimaryColor,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                    isLoading: controller.isLoadingMore.value,
                                    loadingColor: kPrimaryColor,
                                  ),
                                ),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 100),
              ],
            ),
          ),
        ],
      ),
    );
  }

  int _crossAxisCount(BuildContext ctx) {
    final width = MediaQuery.of(ctx).size.width;
    return width >= 1400
        ? 3
        : width >=
              1000 // Fixed typo from '100' to '1000'
        ? 2
        : 1;
  }
}
