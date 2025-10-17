import 'package:easy_separator/easy_separator.dart';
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
    final userController = Get.find<UserController>();
    int netVotes = answer.upvotes - answer.downvotes;

    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle body = Theme.of(context).textTheme.bodyMedium!;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Parent post title (clickable, blue)
          if (post != null)
            InkWell(
              splashColor: Colors.transparent,
              onTap: () => context.push('${AppUrl.forum}/details?id=${post!.id}'),
              child: Text(
                post!.title,
                style: body.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (post != null) const SizedBox(height: 8),
          // Answer content (text and images)
          buildContent(),
          const SizedBox(height: 10),
          // Author info
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              EasySeparatedColumn(
                crossAxisAlignment: CrossAxisAlignment.end,
                separatorBuilder: (context, index) => SizedBox(height: 12),
                children: [
                  Text(
                    '$netVotes votes',
                    style: body.copyWith(fontSize: 13, color: netVotes >= 0 ? null : Colors.red),
                    textAlign: TextAlign.right,
                  ),
                  if (answer.isAccepted) Icon(Icons.check, color: Colors.green, size: 24),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ImageWidget(
                    bgColor: AppHelper.getBgImageColor(author?.id),
                    initial: AppHelper.getInitials(author?.name),
                    imageUrl: author?.image ?? '',
                    height: 30,
                    width: 30,
                    borderRadius: 5,
                  ),
                  const SizedBox(width: 5),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        author?.name ?? 'Unknown',
                        style: body.copyWith(fontSize: 12, color: primary, fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${AppHelper.translate('answered').toSentenceCase()} ${timeago.format((answer.createdAt).toDate(), allowFromNow: true, locale: 'en_short')}',
                        style: body.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildContent() {
    // Filter body content into images and texts
    List<Map<String, dynamic>> images = answer.body.where((e) => e['type'] == 'image').toList();
    List<String> texts = answer.body.where((e) => e['type'] == 'text').map((e) => AppHelper.deltaStringToPlain(e['content'] ?? '')).toList();

    int imageCount = images.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Display joined text content
        if (texts.isNotEmpty)
          Text(
            texts.join('\n\n').trim(),
            style: const TextStyle(fontSize: 14, height: 1.5),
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
                                color: Colors.black.withOpacity(0.7),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text(
                                  '+${imageCount - 4} more',
                                  style: const TextStyle(color: Colors.white, fontSize: 14),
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
