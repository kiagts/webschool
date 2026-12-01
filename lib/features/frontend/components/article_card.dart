import 'package:material_ui/material_ui.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/article/article_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../constants.dart';

class ArticleCard extends StatelessWidget {
  final ArticleModel article;
  final VoidCallback onClick;

  const ArticleCard({
    super.key,
    required this.article,
    required this.onClick,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onClick,
      hoverColor: Colors.transparent,
      splashColor: Colors.transparent,
      child: CustomCardWidget(
        color: Colors.white,
        borderRadius: 16, // Softer corners
        padding: 10,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Meta Header (Date & Time)
            Row(
              children: [
                Icon(Remix.calendar_line, size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 6),
                Text(
                  article.publishedAt != null ? AppHelper.dateFormat(timestamp: article.publishedAt!, format: 'dd MMM yyyy') : AppHelper.translate('draft'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade500,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // 2. Title
            Text(
              article.title,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 18, // Larger title
                height: 1.3,
                color: Color(0xFF1A1A1A), // Darker black for better contrast
                fontFamily: 'Inter', // Or your default app font
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),

            const SizedBox(height: 12),

            // 3. Content Preview (Images & Text)
            _buildContent(article),

            const SizedBox(height: 16),

            // 4. Footer (Tags & Action)
            if (article.tags.any((e) => e.trim().isNotEmpty))
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: article.tags
                          .where((e) => e.trim().isNotEmpty)
                          .take(3) // Limit to 3 tags to keep card clean
                          .map((tag) => _buildTag(tag))
                          .toList(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Subtle "Read More" indicator
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: kPrimaryColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Remix.arrow_right_up_line, size: 16, color: kPrimaryColor),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String tag) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Text(
        tag.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildContent(ArticleModel article) {
    // Extract first image and text for preview
    final images = article.body.where((e) => e['type'] == 'image').toList();
    final texts = article.body.where((e) => e['type'] == 'text').map((e) => AppHelper.deltaStringToPlain(e['content'] ?? '')).join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Text Snippet
        if (texts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              texts,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Colors.grey.shade700,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),

        // Image Grid
        if (images.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 180, // Fixed height for consistency
              width: double.infinity,
              child: _buildImageGrid(images),
            ),
          ),
      ],
    );
  }

  Widget _buildImageGrid(List<dynamic> images) {
    int count = images.length;

    if (count == 1) {
      return ImageWidget(
        imageUrl: images[0]['content'],
        width: double.infinity,
        height: double.infinity,
      );
    }

    // Grid Logic for multiple images (up to 4)
    return Row(
      children: [
        Expanded(
          child: ImageWidget(
            imageUrl: images[0]['content'],
            height: double.infinity,
          ),
        ),
        if (count >= 2) ...[
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: ImageWidget(
                    imageUrl: images[1]['content'],
                    width: double.infinity,
                  ),
                ),
                if (count >= 3) ...[
                  const SizedBox(height: 2),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ImageWidget(
                          imageUrl: images[2]['content'],
                          width: double.infinity,
                        ),
                        if (count > 3)
                          Container(
                            color: Colors.black.withOpacity(0.5),
                            child: Center(
                              child: Text(
                                '+${count - 3}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
