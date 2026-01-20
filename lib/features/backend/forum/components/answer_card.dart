import 'package:easy_separator/easy_separator.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart'; // Added for consistent icons
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_answer_model.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:timeago/timeago.dart' as timeago;

class AnswerCard extends StatelessWidget {
  final ForumAnswerModel answer;
  final ForumPostModel? post; // Parent post for context
  final UserModel? author;

  const AnswerCard({super.key, required this.answer, this.post, this.author});

  @override
  Widget build(BuildContext context) {
    // Visual Getters for Soft UI consistency
    Color cardColor = Theme.of(context).cardColor;
    Color primary = Theme.of(context).colorScheme.primary;
    Color outline = Theme.of(context).colorScheme.outline;
    TextStyle body = Theme.of(context).textTheme.bodyMedium!;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: outline.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).shadowColor.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- HEADER: Parent Post Title ---
          if (post != null) ...[
            InkWell(
              onTap: () => context.push('${AppUrl.forum}/details?id=${post!.id}'),
              borderRadius: BorderRadius.circular(8),
              child: Row(
                children: [
                  Icon(EvaIcons.questionMarkCircleOutline, size: 18, color: primary.withOpacity(0.7)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      post!.title,
                      style: body.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(EvaIcons.arrowIosForward, size: 16, color: Theme.of(context).disabledColor),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, thickness: 1, color: outline.withOpacity(0.05)),
            ),
          ],

          // --- CONTENT: Text & Images ---
          buildContent(context),

          const SizedBox(height: 20),

          // --- FOOTER: Status & Author ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left: Status Badges (Votes + Accepted)
              Row(
                children: [
                  _buildStatusBadge(
                    context,
                    icon: EvaIcons.arrowCircleUpOutline,
                    label: '${answer.upvotes - answer.downvotes}',
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                    bgColor: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
                  ),
                  if (answer.isAccepted) ...[
                    const SizedBox(width: 8),
                    _buildStatusBadge(
                      context,
                      icon: EvaIcons.checkmarkCircle2,
                      label: 'Accepted',
                      color: Colors.green,
                      bgColor: Colors.green.withOpacity(0.1),
                    ),
                  ],
                ],
              ),

              // Right: Author Info
              _buildAuthorInfo(context),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildContent(BuildContext context) {
    // Filter body content into images and plain text
    List<Map<String, dynamic>> images = answer.body.where((e) => e['type'] == 'image').toList();
    List<String> texts = answer.body.where((e) => e['type'] == 'text').map((e) => AppHelper.deltaStringToPlain(e['content'] ?? '')).toList();

    int imageCount = images.length;
    String fullText = texts.join('\n\n').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Text Content
        if (fullText.isNotEmpty)
          Text(
            fullText,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              height: 1.6,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),

        // Image Gallery
        if (images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: SizedBox(
              height: 120, // Fixed height for neat row
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: imageCount > 4 ? 4 : imageCount,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  bool isLastVisibleImage = index == 3 && imageCount > 4;
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                      children: [
                        ImageWidget(
                          imageUrl: images[index]['content'],
                          width: 120,
                          height: 120,
                          borderRadius: 0, // Border radius handled by ClipRRect
                        ),
                        if (isLastVisibleImage)
                          Container(
                            width: 120,
                            height: 120,
                            color: Colors.black.withOpacity(0.6),
                            child: Center(
                              child: Text(
                                '+${imageCount - 4}',
                                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStatusBadge(BuildContext context, {required IconData icon, required String label, required Color color, required Color bgColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthorInfo(BuildContext context) {
    Color primary = Theme.of(context).colorScheme.primary;

    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              author?.name ?? 'Unknown',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
            ),
            Text(
              timeago.format((answer.createdAt).toDate(), allowFromNow: true, locale: 'en_short'),
              style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
            ),
          ],
        ),
        const SizedBox(width: 10),
        ImageWidget(
          bgColor: AppHelper.getBgImageColor(author?.id),
          initial: AppHelper.getInitials(author?.name),
          imageUrl: author?.image ?? '',
          height: 36,
          width: 36,
          borderRadius: 10,
        ),
      ],
    );
  }
}
