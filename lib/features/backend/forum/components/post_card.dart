import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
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
  bool isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: InkWell(
        hoverColor: Colors.transparent,
        splashColor: Colors.transparent,
        onTap: () => context.push('${AppUrl.forum}/details?id=${widget.post.id}'),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          //margin: const EdgeInsets.only(bottom: 16), // More vertical separation between cards
          padding: const EdgeInsets.all(24), // Increased padding for a spacious look
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(24), // Softer, larger radius
            boxShadow: [
              BoxShadow(
                color: theme.shadowColor.withOpacity(isHovered ? (isDark ? 0.2 : 0.08) : (isDark ? 0.05 : 0.04)),
                blurRadius: isHovered ? 24 : 12,
                offset: const Offset(0, 6),
              ),
            ],
            border: Border.all(
              color: isHovered ? theme.colorScheme.primary.withOpacity(0.3) : theme.dividerColor.withOpacity(0.05),
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header (Author, Time, Badges)
              _buildHeader(theme),

              const SizedBox(height: 16), // Relaxed spacing
              // 2. Title (Hero)
              InkWell(
                onTap: () => context.push('${AppUrl.forum}/details?id=${widget.post.id}'),
                splashColor: Colors.transparent,
                hoverColor: Colors.transparent,
                child: Text(
                  widget.post.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                    color: theme.colorScheme.onSurface,
                    height: 1.3,
                    letterSpacing: -0.5,
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // 3. Content Body
              _buildContentBody(theme),

              // 4. Tags (More spacious pills)
              if ((widget.post.tags).where((e) => e != '' && e != ' ').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: widget.post.tags.map((tag) => _buildDynamicTag(tag, theme)).toList(),
                  ),
                ),

              const SizedBox(height: 16),

              Divider(height: 1, color: theme.dividerColor.withOpacity(0.05)),

              const SizedBox(height: 16),

              // 5. Footer Stats (Beautiful Icons)
              _buildFooter(theme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ImageWidget(
          bgColor: AppHelper.getBgImageColor(widget.author?.id),
          initial: AppHelper.getInitials(widget.author?.name),
          imageUrl: widget.author?.image,
          width: 40, // Back to a standard comfortable size
          height: 40,
          borderRadius: 14,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.author?.name ?? 'Unknown',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: theme.colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                timeago.format((widget.post.createdAt ?? Timestamp.now()).toDate(), allowFromNow: true),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
        ),

        // Modern Status Badges
        Row(
          children: [
            if (widget.post.isAccepted)
              Container(
                margin: const EdgeInsets.only(left: 10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.teal.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: const [
                    Icon(EvaIcons.checkmarkCircle2, size: 16, color: Colors.teal),
                    SizedBox(width: 4),
                    Text(
                      'Solved',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.teal),
                    ),
                  ],
                ),
              ),

            if (widget.post.isLocked)
              Container(
                margin: const EdgeInsets.only(left: 10),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.error.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(EvaIcons.lockOutline, size: 16, color: theme.colorScheme.error),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDynamicTag(String tag, ThemeData theme) {
    final colors = [Colors.blue, Colors.purple, Colors.pink, Colors.orange, Colors.teal, Colors.indigo];
    final color = colors[tag.hashCode.abs() % colors.length];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.1)),
      ),
      child: Text(
        '#$tag',
        style: TextStyle(
          fontSize: 13, // Readable size
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildFooter(ThemeData theme) {
    int netVotes = widget.post.upvotes - widget.post.downvotes;

    // Determine color based on vote count
    Color voteColor = theme.colorScheme.onSurface.withOpacity(0.7);
    if (netVotes > 0) voteColor = Colors.green;
    if (netVotes < 0) voteColor = Colors.red;

    return Row(
      children: [
        // 1. Beautiful Vote Pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: voteColor == theme.colorScheme.onSurface.withOpacity(0.7) ? theme.colorScheme.surfaceVariant.withOpacity(0.5) : voteColor.withOpacity(0.1), borderRadius: BorderRadius.circular(14)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(netVotes >= 0 ? EvaIcons.arrowUpOutline : EvaIcons.arrowDownOutline, size: 20, color: voteColor),
              const SizedBox(width: 6),
              Text(
                '$netVotes',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: voteColor,
                ),
              ),
            ],
          ),
        ),

        const Spacer(),

        // 2. Modern Action Icons
        // Comments
        _iconStat(icon: EvaIcons.messageCircleOutline, label: '${widget.post.replies ?? 0}', color: Colors.blueAccent, theme: theme),

        const SizedBox(width: 24),

        // Views
        _iconStat(icon: EvaIcons.eyeOutline, label: '${widget.post.views ?? 0}', color: Colors.orange, theme: theme),
      ],
    );
  }

  Widget _iconStat({required IconData icon, required String label, required Color color, required ThemeData theme}) {
    return Row(
      children: [
        Icon(icon, color: theme.colorScheme.onSurface.withOpacity(0.5), size: 22), // Larger, cleaner icons
        const SizedBox(width: 8),
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: theme.colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
      ],
    );
  }

  Widget _buildContentBody(ThemeData theme) {
    List<String> texts = widget.post.body.where((e) => e['type'] == 'text').map((e) => AppHelper.deltaStringToPlain(e['content'] ?? '')).toList();
    var images = widget.post.body.where((e) => e['type'] == 'image').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (texts.isNotEmpty)
          Text(
            texts.join('\n').trim(),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              height: 1.6, // Good readability line-height
              color: theme.colorScheme.onSurface.withOpacity(0.75),
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),

        if (images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 200, // Standard prominent height
                width: double.infinity,
                child: ImageWidget(
                  imageUrl: images[0]['content'],
                  width: double.infinity,
                  height: 200,
                  borderRadius: 0,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
