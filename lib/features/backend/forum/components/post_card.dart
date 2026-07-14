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
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: InkWell(
        hoverColor: Colors.transparent,
        splashColor: Colors.transparent,
        onTap: () => context.push('${AppUrl.forum}/details?id=${widget.post.id}'),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.all(isDesktop ? 20 : 16), // Padding dioptimalkan (Compact)
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16), // Radius diperkecil dan rapi
            boxShadow: [
              BoxShadow(
                color: theme.shadowColor.withOpacity(isHovered ? (isDark ? 0.15 : 0.05) : (isDark ? 0.03 : 0.02)),
                blurRadius: isHovered ? 16 : 8,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(
              color: isHovered ? theme.colorScheme.primary.withOpacity(0.2) : theme.dividerColor.withOpacity(0.04),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header (Author, Time, Badges)
              _buildHeader(theme),

              const SizedBox(height: 12),

              // 2. Title (Hero)
              Text(
                widget.post.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: isDesktop ? 16 : 15, // Ukuran diatur proporsional
                  color: theme.colorScheme.onSurface.withOpacity(0.9),
                  height: 1.3,
                  letterSpacing: -0.3,
                ),
              ),

              const SizedBox(height: 10),

              // 3. Content Body (Teks dan Galeri Gambar)
              _buildContentBody(theme),

              // 4. Tags (Kecil, soft pastel)
              if ((widget.post.tags).where((e) => e != '' && e != ' ').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.post.tags.map((tag) => _buildDynamicTag(tag, theme)).toList(),
                  ),
                ),

              const SizedBox(height: 14),
              Divider(height: 1, color: theme.dividerColor.withOpacity(0.04)),
              const SizedBox(height: 12),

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
          width: 36, // Ukuran avatar diperkecil sedikit
          height: 36,
          borderRadius: 12,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.post.authorName.isNotEmpty ? widget.post.authorName : 'Unknown',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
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
                  fontSize: 11, // Tanggal dibuat lebih subtle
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
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.teal.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                child: Row(
                  children: const [
                    Icon(EvaIcons.checkmarkCircle2, size: 14, color: Colors.teal),
                    SizedBox(width: 4),
                    Text(
                      'Solved',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.teal),
                    ),
                  ],
                ),
              ),
            if (widget.post.isLocked)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: theme.colorScheme.error.withOpacity(0.06), shape: BoxShape.circle),
                child: Icon(EvaIcons.lockOutline, size: 14, color: theme.colorScheme.error),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), // Padding sangat compact
      decoration: BoxDecoration(
        color: color.withOpacity(0.06), // Warna lebih soft pastel
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.03)),
      ),
      child: Text(
        '#$tag',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color.withOpacity(0.9)), // Size tulisan proporsional
      ),
    );
  }

  Widget _buildFooter(ThemeData theme) {
    int netVotes = widget.post.upvotes - widget.post.downvotes;
    Color voteColor = theme.colorScheme.onSurface.withOpacity(0.7);
    if (netVotes > 0) voteColor = Colors.green.withOpacity(0.8);
    if (netVotes < 0) voteColor = Colors.red.withOpacity(0.8);

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), // Wrapper counter diperkecil
          decoration: BoxDecoration(color: voteColor == theme.colorScheme.onSurface.withOpacity(0.7) ? theme.colorScheme.surfaceVariant.withOpacity(0.3) : voteColor.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(netVotes >= 0 ? EvaIcons.arrowUpOutline : EvaIcons.arrowDownOutline, size: 16, color: voteColor),
              const SizedBox(width: 4),
              Text(
                '$netVotes',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: voteColor),
              ),
            ],
          ),
        ),
        const Spacer(),
        _iconStat(icon: EvaIcons.messageCircleOutline, label: '${widget.post.replies ?? 0}', theme: theme),
        const SizedBox(width: 16), // Jarak antar icon diperkecil sedikit
        _iconStat(icon: EvaIcons.eyeOutline, label: '${widget.post.views ?? 0}', theme: theme),
      ],
    );
  }

  Widget _iconStat({required IconData icon, required String label, required ThemeData theme}) {
    return Row(
      children: [
        Icon(icon, color: theme.colorScheme.onSurface.withOpacity(0.4), size: 18), // Icon size lebih compact
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 12,
            color: theme.colorScheme.onSurface.withOpacity(0.5),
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
              fontSize: 12,
              height: 1.5,
              color: theme.colorScheme.onSurface.withOpacity(0.65),
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),

        if (images.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: _buildImageGallery(images),
            ),
          ),
      ],
    );
  }

  // =========================================================================
  // GALERI GAMBAR
  // =========================================================================

  Widget _buildImageGallery(List<dynamic> images) {
    int count = images.length;
    const double spacing = 2.0;

    if (count == 1) {
      return _buildImageItem(images[0]['content'], height: 200);
    } else if (count == 2) {
      return Row(
        children: [
          Expanded(child: _buildImageItem(images[0]['content'], height: 200)),
          const SizedBox(width: spacing),
          Expanded(child: _buildImageItem(images[1]['content'], height: 200)),
        ],
      );
    } else if (count == 3) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildImageItem(images[0]['content'], height: 120)),
              const SizedBox(width: spacing),
              Expanded(child: _buildImageItem(images[1]['content'], height: 120)),
            ],
          ),
          const SizedBox(height: spacing),
          _buildImageItem(images[2]['content'], height: 120),
        ],
      );
    } else {
      int remaining = count > 4 ? count - 4 : 0;
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildImageItem(images[0]['content'], height: 120)),
              const SizedBox(width: spacing),
              Expanded(child: _buildImageItem(images[1]['content'], height: 120)),
            ],
          ),
          const SizedBox(height: spacing),
          Row(
            children: [
              Expanded(child: _buildImageItem(images[2]['content'], height: 120)),
              const SizedBox(width: spacing),
              Expanded(child: _buildImageItem(images[3]['content'], height: 120, remainingCount: remaining)),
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
            borderRadius: 0,
          ),
          if (remainingCount > 0)
            Container(
              color: Colors.black.withOpacity(0.55),
              alignment: Alignment.center,
              child: Text(
                '+$remainingCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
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
