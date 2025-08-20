import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:easy_separator/easy_separator.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:timeago/timeago.dart' as timeago;

class PostCard extends StatefulWidget {
  final ForumPostModel post;
  final UserModel? author;

  const PostCard({super.key, required this.post, this.author});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  final ForumController forumController = Get.find<ForumController>();
  final UserController userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;

  @override
  Widget build(BuildContext context) {
    int netVotes = widget.post.upvotes - widget.post.downvotes;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Votes column on the left
          Container(
            padding: const EdgeInsets.only(right: 12),
            width: 80,
            child: EasySeparatedColumn(
              crossAxisAlignment: CrossAxisAlignment.end,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              children: [
                Text(
                  '$netVotes votes',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: netVotes >= 0 ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.error,
                  ),
                  textAlign: TextAlign.right,
                ),
                Text(
                  '${widget.post.replies} answers',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.right,
                ),
                Text(
                  '${widget.post.views} views',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.right,
                ),
                EasySeparatedRow(
                  separatorBuilder: (context, index) => const SizedBox(width: 8),
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (widget.post.isLocked)
                      Icon(
                        Icons.lock,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 24,
                      ),
                    if (widget.post.isAccepted)
                      Icon(
                        Icons.check,
                        color: Colors.green,
                        size: 24,
                      ),
                  ],
                ),
              ],
            ),
          ),
          // Main content column
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title (clickable)
                DynamicButton(
                  onTap: () => context.push('${AppUrl.forum}/details?id=${widget.post.id}'),
                  backgroundColor: Colors.transparent,
                  hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  padding: const EdgeInsets.all(4),
                  builder: (isHovered) => Text(
                    widget.post.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                      color: isHovered ? Theme.of(context).colorScheme.primary.withOpacity(0.8) : Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Body content (text and images)
                buildContent(),
                // Tags
                if (widget.post.tags.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: widget.post.tags
                          .map(
                            (tag) => DynamicButton(
                              onTap: () {
                                forumController.fetchPosts(tag: tag);
                                AppSnackbar.info(context, tr('filtering_posts_by_tag', args: [tag]));
                              },
                              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                              strokeColor: Theme.of(context).colorScheme.outline,
                              hoverStrokeColor: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(12),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              builder: (isHovered) => Text(
                                tag,
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: isHovered ? Theme.of(context).colorScheme.onPrimaryContainer : Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                // Author info
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 220, minWidth: 180),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ImageWidget(
                            imageUrl: widget.author?.image ?? 'https://via.placeholder.com/32',
                            width: 36,
                            height: 36,
                            borderRadius: 5,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Asked ${timeago.format((widget.post.createdAt ?? Timestamp.now()).toDate(), allowFromNow: true, locale: 'en_short')}',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontSize: 12,
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  widget.author?.name ?? '',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildContent() {
    List<Map<String, dynamic>> images = widget.post.body.where((e) => e['type'] == 'image').toList();
    List<String> texts = widget.post.body.where((e) => e['type'] == 'text').map((e) => AppHelper.deltaStringToPlain(e['content'] ?? '')).toList();

    int imageCount = images.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Display joined text content
        if (texts.isNotEmpty)
          Text(
            texts.join('\n\n').trim(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              height: 1.5,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        // Display images
        if (images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              children: List.generate(
                imageCount > 4 ? 4 : imageCount,
                (index) {
                  bool isLastVisibleImage = index == 3 && imageCount > 4;
                  return FractionallySizedBox(
                    widthFactor: 0.5,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Stack(
                        children: [
                          ImageWidget(
                            imageUrl: images[index]['content'],
                            width: double.infinity,
                            height: 180,
                            borderRadius: 10,
                          ),
                          if (isLastVisibleImage)
                            Container(
                              width: double.infinity,
                              height: 180,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text(
                                  '+${imageCount - 4} more',
                                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: Theme.of(context).colorScheme.surface,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
