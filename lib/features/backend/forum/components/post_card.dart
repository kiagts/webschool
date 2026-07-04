// post_card.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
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

    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: InkWell(
        hoverColor: Colors.transparent,
        splashColor: Colors.transparent,
        onTap: () => context.push('${AppUrl.forum}/details?id=${widget.post.id}'),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(24),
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

              const SizedBox(height: 16),
              // 2. Title (Hero)
              InkWell(
                onTap: () => context.push('${AppUrl.forum}/details?id=${widget.post.id}'),
                splashColor: Colors.transparent,
                hoverColor: Colors.transparent,
                child: Text(
                  widget.post.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 15,
                    color: theme.colorScheme.onSurface,
                    height: 1.3,
                    letterSpacing: -0.5,
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // 3. Content Body (Teks dan Galeri Gambar)
              _buildContentBody(theme),

              // 4. Tags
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

              // 5. Footer Stats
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
          bgColor: AppHelper.getBgImageColor(widget.post.authorId),
          initial: AppHelper.getInitials(widget.post.authorName),
          imageUrl: widget.post.authorAvatar,
          width: 40,
          height: 40,
          borderRadius: 14,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.post.authorName.isNotEmpty ? widget.post.authorName : 'Unknown',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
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
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildFooter(ThemeData theme) {
    int netVotes = widget.post.upvotes - widget.post.downvotes;
    Color voteColor = theme.colorScheme.onSurface.withOpacity(0.7);
    if (netVotes > 0) voteColor = Colors.green;
    if (netVotes < 0) voteColor = Colors.red;

    return Row(
      children: [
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
        _iconStat(icon: EvaIcons.messageCircleOutline, label: '${widget.post.replies ?? 0}', color: Colors.blueAccent, theme: theme),
        const SizedBox(width: 24),
        _iconStat(icon: EvaIcons.eyeOutline, label: '${widget.post.views ?? 0}', color: Colors.orange, theme: theme),
      ],
    );
  }

  Widget _iconStat({required IconData icon, required String label, required Color color, required ThemeData theme}) {
    return Row(
      children: [
        Icon(icon, color: theme.colorScheme.onSurface.withOpacity(0.5), size: 22),
        const SizedBox(width: 8),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: theme.colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
      ],
    );
  }

  // =========================================================================
  // LOGIKA KONTEN (TEKS & GAMBAR)
  // =========================================================================

  Widget _buildContentBody(ThemeData theme) {
    List<String> texts = widget.post.body.where((e) => e['type'] == 'text').map((e) => AppHelper.deltaStringToPlain(e['content'] ?? '')).toList();
    var images = widget.post.body.where((e) => e['type'] == 'image').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (texts.isNotEmpty)
          Text(
            texts.join('\n').trim(),
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13,
              height: 1.6,
              color: theme.colorScheme.onSurface.withOpacity(0.75),
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),

        if (images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: ClipRRect(
              // Curve luar saja, border dalam diatur lurus oleh layout galeri
              borderRadius: BorderRadius.circular(18),
              child: _buildImageGallery(images),
            ),
          ),
      ],
    );
  }

  // =========================================================================
  // GALERI GAMBAR DINAMIS ALA FACEBOOK/INSTAGRAM
  // =========================================================================

  Widget _buildImageGallery(List<dynamic> images) {
    int count = images.length;
    const double spacing = 2.0; // Garis pembatas antar gambar

    if (count == 1) {
      return _buildImageItem(images[0]['content'], height: 250);
    } else if (count == 2) {
      return Row(
        children: [
          Expanded(child: _buildImageItem(images[0]['content'], height: 250)),
          const SizedBox(width: spacing),
          Expanded(child: _buildImageItem(images[1]['content'], height: 250)),
        ],
      );
    } else if (count == 3) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildImageItem(images[0]['content'], height: 160)),
              const SizedBox(width: spacing),
              Expanded(child: _buildImageItem(images[1]['content'], height: 160)),
            ],
          ),
          const SizedBox(height: spacing),
          _buildImageItem(images[2]['content'], height: 160), // Full width bottom
        ],
      );
    } else {
      // 4 Gambar atau lebih (Grid 2x2)
      int remaining = count > 4 ? count - 4 : 0;
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildImageItem(images[0]['content'], height: 160)),
              const SizedBox(width: spacing),
              Expanded(child: _buildImageItem(images[1]['content'], height: 160)),
            ],
          ),
          const SizedBox(height: spacing),
          Row(
            children: [
              Expanded(child: _buildImageItem(images[2]['content'], height: 160)),
              const SizedBox(width: spacing),
              // Berikan overlay +X di gambar ke 4 jika ada lebih dari 4 gambar
              Expanded(child: _buildImageItem(images[3]['content'], height: 160, remainingCount: remaining)),
            ],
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
            borderRadius: 0, // Radius 0 karena ClipRRect luarlah yang akan melengkungkan ujung-ujungnya
          ),
          // Overlay jika jumlah gambar > 4
          if (remainingCount > 0)
            Container(
              color: Colors.black.withOpacity(0.55),
              alignment: Alignment.center,
              child: Text(
                '+$remainingCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
