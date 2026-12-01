// post_card.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:timeago/timeago.dart' as timeago;

class PostCard extends StatefulWidget {
  final ForumPostModel post;

  const PostCard({super.key, required this.post});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  final UserController userController = Get.find<UserController>();
  bool isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          hoverColor: Colors.transparent,
          splashColor: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            final postId = widget.post.id;
            if (postId != null && postId.isNotEmpty && AppUrl.forum.isNotEmpty) {
              try {
                context.push('${AppUrl.forum}/details?id=$postId');
                return;
              } catch (_) {}
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.all(isDesktop ? 16 : 14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isHovered ? const Color(0xFF1A73E8).withOpacity(0.35) : borderColor,
                width: 0.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(
                    isHovered ? (isDark ? 0.2 : 0.05) : (isDark ? 0.08 : 0.02),
                  ),
                  blurRadius: isHovered ? 12 : 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Header (Author, Time, Status Badges)
                _buildHeader(textMain: textMain, textSub: textSub, isDark: isDark),

                const SizedBox(height: 10),

                // 2. Title (Refined Minimalist Typography)
                Text(
                  widget.post.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: isDesktop ? 13.5 : 13,
                    color: textMain,
                    height: 1.25,
                    letterSpacing: -0.15,
                  ),
                ),

                const SizedBox(height: 6),

                // 3. Content Excerpt & Image Preview
                _buildContentBody(textSub: textSub),

                // 4. Tags Chips
                if ((widget.post.tags).where((e) => e.trim().isNotEmpty).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: widget.post.tags.where((t) => t.trim().isNotEmpty).map((tag) => _buildTagChip(tag, isDark)).toList(),
                    ),
                  ),

                const SizedBox(height: 10),
                Divider(height: 1, thickness: 0.5, color: borderColor),
                const SizedBox(height: 8),

                // 5. Interactive Footer (Vote counter, Replies, Views)
                _buildFooter(
                  textMain: textMain,
                  textSub: textSub,
                  isDark: isDark,
                  borderColor: borderColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- 1. HEADER ROW ---
  Widget _buildHeader({
    required Color textMain,
    required Color textSub,
    required bool isDark,
  }) {
    final createdAt = (widget.post.createdAt ?? Timestamp.now()).toDate();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ImageWidget(
          bgColor: AppHelper.getBgImageColor(widget.post.authorId),
          initial: AppHelper.getInitials(widget.post.authorName),
          imageUrl: widget.post.authorAvatar,
          width: 30,
          height: 30,
          borderRadius: 6,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.post.authorName.trim().isNotEmpty ? widget.post.authorName : AppHelper.translate("unknown_author"),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  color: textMain,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 1),
              Text(
                timeago.format(createdAt, allowFromNow: true),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w400,
                  color: textSub,
                ),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.post.isAccepted)
              Container(
                margin: const EdgeInsets.only(left: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F9D58).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: const Color(0xFF0F9D58).withOpacity(0.2),
                    width: 0.5,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Remix.checkbox_circle_line,
                      size: 11,
                      color: Color(0xFF0F9D58),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      AppHelper.translate("solved_label"),
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F9D58),
                      ),
                    ),
                  ],
                ),
              ),
            if (widget.post.isLocked)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(Remix.lock_line, size: 13, color: textSub),
              ),
          ],
        ),
      ],
    );
  }

  // --- 2. TAG CHIP ---
  Widget _buildTagChip(String tag, bool isDark) {
    final colors = [
      const Color(0xFF1A73E8),
      const Color(0xFF0F9D58),
      const Color(0xFF8E24AA),
      const Color(0xFFE37400),
      const Color(0xFF0284C7),
      const Color(0xFF3F51B5),
    ];
    final color = colors[tag.hashCode.abs() % colors.length];

    return InkWell(
      onTap: () {
        if (Get.isRegistered<ForumController>()) {
          Get.find<ForumController>().filterByTag(tag);
        }
      },
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
        decoration: BoxDecoration(
          color: color.withOpacity(isDark ? 0.15 : 0.06),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: color.withOpacity(0.2),
            width: 0.5,
          ),
        ),
        child: Text(
          '#$tag',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ),
    );
  }

  // --- 3. CONTENT BODY (PLAIN TEXT & IMAGES) ---
  Widget _buildContentBody({required Color textSub}) {
    final texts = widget.post.body.where((e) => e['type'] == 'text').map((e) => AppHelper.deltaStringToPlain(e['content'] ?? '')).toList();
    final images = widget.post.body.where((e) => e['type'] == 'image').toList();
    final plainText = texts.join('\n').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (plainText.isNotEmpty)
          Text(
            plainText,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: textSub,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        if (images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _buildImageGallery(images),
            ),
          ),
      ],
    );
  }

  // --- 4. IMAGE GALLERY ---
  Widget _buildImageGallery(List<dynamic> images) {
    final int count = images.length;
    const double spacing = 2.0;

    if (count == 1) {
      return _buildImageItem(images[0]['content'], height: 140);
    } else if (count == 2) {
      return Row(
        children: [
          Expanded(child: _buildImageItem(images[0]['content'], height: 110)),
          const SizedBox(width: spacing),
          Expanded(child: _buildImageItem(images[1]['content'], height: 110)),
        ],
      );
    } else {
      final int remaining = count > 3 ? count - 3 : 0;
      return Row(
        children: [
          Expanded(child: _buildImageItem(images[0]['content'], height: 100)),
          const SizedBox(width: spacing),
          Expanded(child: _buildImageItem(images[1]['content'], height: 100)),
          const SizedBox(width: spacing),
          Expanded(
            child: _buildImageItem(
              images[2]['content'],
              height: 100,
              remainingCount: remaining,
            ),
          ),
        ],
      );
    }
  }

  Widget _buildImageItem(String url, {required double height, int remainingCount = 0}) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImageWidget(
            imageUrl: url,
            width: double.infinity,
            height: height,
            borderRadius: 0,
          ),
          if (remainingCount > 0)
            Container(
              color: Colors.black.withOpacity(0.5),
              alignment: Alignment.center,
              child: Text(
                '+$remainingCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // --- 5. INTERACTIVE FOOTER (UPVOTE, DOWNVOTE, REPLIES, VIEWS) ---
  Widget _buildFooter({
    required Color textMain,
    required Color textSub,
    required bool isDark,
    required Color borderColor,
  }) {
    final ForumController? controller = Get.isRegistered<ForumController>() ? Get.find<ForumController>() : null;

    final String? postId = widget.post.id;
    final int delta = (postId != null && controller != null) ? (controller.postVoteDelta[postId] ?? 0) : 0;
    final int netVotes = (widget.post.upvotes - widget.post.downvotes) + delta;

    String? userVote;
    if (controller != null && postId != null) {
      userVote = controller.userVotes[postId];
    }
    final bool isUpvoted = userVote == 'upvote';
    final bool isDownvoted = userVote == 'downvote';

    Color voteColor = textSub;
    if (netVotes > 0) voteColor = const Color(0xFF0F9D58);
    if (netVotes < 0) voteColor = const Color(0xFFEF4444);

    return Row(
      children: [
        // Interactive Voting Pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 0.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () {
                  if (postId != null && postId.isNotEmpty && controller != null) {
                    controller.votePost(postId, 'upvote');
                  }
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(
                    isUpvoted ? Remix.arrow_up_fill : Remix.arrow_up_line,
                    size: 13,
                    color: isUpvoted ? const Color(0xFF0F9D58) : textSub,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  '$netVotes',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: voteColor,
                  ),
                ),
              ),
              InkWell(
                onTap: () {
                  if (postId != null && postId.isNotEmpty && controller != null) {
                    controller.votePost(postId, 'downvote');
                  }
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(
                    isDownvoted ? Remix.arrow_down_fill : Remix.arrow_down_line,
                    size: 13,
                    color: isDownvoted ? const Color(0xFFEF4444) : textSub,
                  ),
                ),
              ),
            ],
          ),
        ),

        const Spacer(),

        // Replies Count
        _buildStatItem(
          icon: Remix.chat_3_line,
          count: '${widget.post.replies ?? 0}',
          textSub: textSub,
        ),
        const SizedBox(width: 12),

        // Views Count
        _buildStatItem(
          icon: Remix.eye_line,
          count: '${widget.post.views ?? 0}',
          textSub: textSub,
        ),
        const SizedBox(width: 8),

        Icon(
          Remix.arrow_right_s_line,
          size: 14,
          color: textSub.withOpacity(0.6),
        ),
      ],
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String count,
    required Color textSub,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: textSub),
        const SizedBox(width: 4),
        Text(
          count,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: textSub,
          ),
        ),
      ],
    );
  }
}
