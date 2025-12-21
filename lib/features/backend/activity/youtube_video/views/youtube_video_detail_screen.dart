import 'package:flutter/material.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/youtube_video_player.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

class YoutubeVideoDetailScreen extends StatefulWidget {
  final Activity activity;
  const YoutubeVideoDetailScreen({super.key, required this.activity});

  @override
  State<YoutubeVideoDetailScreen> createState() => _YoutubeVideoDetailScreenState();
}

class _YoutubeVideoDetailScreenState extends State<YoutubeVideoDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceVariant.withOpacity(0.2),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // 1. Standard Scrollable AppBar
          SliverAppBar(
            expandedHeight: 60.0,
            floating: true,
            snap: true,
            pinned: false,
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: BackButton(color: colorScheme.onSurface),
            centerTitle: true,
            title: Text(
              "Lesson View",
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 2. Main Content Body
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: ResponsiveBuilder.isDesktop(context) ? 1000 : double.infinity,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: kSpacing),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Video Player Container
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.15),
                              blurRadius: 25,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        // No Stack needed anymore, just the player
                        child: YoutubeVideoPlayerWidget(
                          youtubeUrl: widget.activity.lessonVideoUrl ?? '',
                        ),
                      ),
                      const SizedBox(height: 30),

                      // Study Notes Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: colorScheme.onSurface.withOpacity(0.05)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLessonHeader(colorScheme, theme),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: Divider(height: 1, color: theme.dividerColor),
                            ),
                            _buildNotesContent(colorScheme, theme),
                          ],
                        ),
                      ),
                      const SizedBox(height: 50),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLessonHeader(ColorScheme colorScheme, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            "Current Lesson",
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 16),
        IntrinsicHeight(
          child: Row(
            children: [
              VerticalDivider(thickness: 4, width: 4, color: colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.activity.title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotesContent(ColorScheme colorScheme, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.auto_stories_outlined, size: 20, color: colorScheme.primary),
            const SizedBox(width: 8),
            Text(
              "Study Notes",
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          widget.activity.lessonNote ?? 'No notes available.',
          textAlign: TextAlign.justify,
          style: theme.textTheme.bodyMedium?.copyWith(
            height: 1.8,
            fontSize: 15,
            color: colorScheme.onSurface.withOpacity(0.85),
          ),
        ),
      ],
    );
  }
}
