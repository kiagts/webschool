import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/models/article/article_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import 'article_card.dart';

class ArticleNewsComponent extends StatefulWidget {
  const ArticleNewsComponent({super.key});

  @override
  State<ArticleNewsComponent> createState() => _ArticleNewsComponentState();
}

class _ArticleNewsComponentState extends State<ArticleNewsComponent> {
  final dbRefs = Get.find<FirestoreReferences>();
  final articles = RxList<ArticleModel>();

  @override
  void initState() {
    super.initState();
    getArticles();
  }

  void getArticles() async {
    try {
      QuerySnapshot querySnapshot = await dbRefs.articlesRef.where('status', isEqualTo: 'published').orderBy('published_at', descending: true).limit(6).get();

      articles.value = querySnapshot.docs.map((e) => ArticleModel.fromFirestore(e)).toList();
    } catch (e) {
      debugPrint("Error fetching articles: $e");
    }
  }

  int _crossAxisCount(BuildContext ctx) {
    final width = MediaQuery.of(ctx).size.width;
    return width >= 1400
        ? 3
        : width >= 1000
        ? 2
        : 1;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (articles.isEmpty) return const SizedBox.shrink();

      final bool isDesktop = ResponsiveBuilder.isDesktop(context);

      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? desktopContentPadding : kSpacing,
          vertical: kSpacing * 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header Section ──
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: kPrimaryColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Text(
                          AppHelper.translate('news_feed').toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: kPrimaryColor,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppHelper.translate('latest_updates').toTitleCase(),
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: Colors.black87,
                          height: 1.1,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Shortened, punchy subtitle
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: Text(
                          "Discover the latest stories and updates from our vibrant community.",
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.5,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Desktop Button (Hidden on mobile)
                if (isDesktop || MediaQuery.of(context).size.width > 600)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0, left: 16),
                    child: _buildShadowButton(context),
                  ),
              ],
            ),

            const SizedBox(height: 40),

            // ── Grid Content ──
            StaggeredGrid.count(
              crossAxisCount: _crossAxisCount(context),
              mainAxisSpacing: 24,
              crossAxisSpacing: 24,
              children: articles.map((article) {
                return ArticleCard(
                  article: article,
                  onClick: () => context.go('${AppUrl.news}/${article.id}'),
                );
              }).toList(),
            ),

            // Mobile Button (Visible only on mobile)
            if (!isDesktop && MediaQuery.of(context).size.width <= 600)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Center(child: _buildShadowButton(context)),
              ),
          ],
        ),
      );
    });
  }

  /// Custom "Shadow Emerge" Semi-Transparent Button
  Widget _buildShadowButton(BuildContext context) {
    return InkWell(
      onTap: () => context.go(AppUrl.news),
      borderRadius: BorderRadius.circular(50),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.8), // Semi-transparent background
          borderRadius: BorderRadius.circular(50),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06), // Subtle emerging shadow
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: -4,
            ),
          ],
          border: Border.all(color: Colors.grey.shade100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppHelper.translate('view_all').toTitleCase(),
              style: const TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Remix.arrow_right_line,
              size: 18,
              color: Colors.black87,
            ),
          ],
        ),
      ),
    );
  }
}
