import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:easy_separator/easy_separator.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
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
  final UserController userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title (clickable)
          DynamicButton(
            onTap: () => context.push('${AppUrl.forum}/details?id=${widget.post.id}'),
            backgroundColor: Colors.transparent,
            hoverColor: Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            padding: EdgeInsets.zero,
            builder: (isHovered) => Text(
              widget.post.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: ResponsiveBuilder.isDesktop(context) ? 17 : 15,
                color: isHovered ? Theme.of(context).colorScheme.primary.withOpacity(0.8) : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Body content (text and images)
          buildContent(),
          // Tags
          if ((widget.post.tags).where((e) => e != '' && e != ' ').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: widget.post.tags
                    .map(
                      (tag) => GestureDetector(
                        onTap: () {
                          //forumController.fetchPosts(tag: tag);
                        },
                        child: Text(
                          tag,
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),

          const SizedBox(height: 10),

          infoButton(),
          // Author info
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (widget.post.isLocked)
                  Row(
                    children: [
                      Icon(
                        Icons.lock,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                        size: 20,
                      ),
                      SizedBox(width: 4),
                      Text(
                        AppHelper.translate('closed').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3), fontWeight: FontWeight.w600),
                      ),
                    ],
                  )
                else
                  SizedBox(),

                Container(
                  constraints: const BoxConstraints(maxWidth: 220),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).canvasColor,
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
                                fontSize: 11,
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              widget.author?.name ?? '',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: Theme.of(context).colorScheme.onSurface,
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
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget infoButton() {
    int netVotes = widget.post.upvotes - widget.post.downvotes;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        textIcon(Icons.how_to_vote, '$netVotes'),
        textIcon(Icons.message, '${widget.post.replies ?? 0}'),
        textIcon(Icons.play_arrow, '${widget.post.views ?? 0}'),
        textIcon(Icons.check, widget.post.isAccepted ? 'Solved' : 'Unsolved', color: widget.post.isAccepted ? Colors.green : null),
      ],
    );
  }

  Widget textIcon(IconData icon, String label, {Color? color}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: color ?? Theme.of(context).colorScheme.onSurface.withOpacity(0.3), size: 18),
      SizedBox(width: 8),
      Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w400,
          fontSize: 13,
          color: color ?? Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
        ),
      ),
    ],
  );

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
              fontSize: 13,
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
