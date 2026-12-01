import 'package:material_ui/material_ui.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/youtube_video_player.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class YoutubeVideoDetailScreen extends StatefulWidget {
  final Activity activity;
  const YoutubeVideoDetailScreen({super.key, required this.activity});

  @override
  State<YoutubeVideoDetailScreen> createState() => _YoutubeVideoDetailScreenState();
}

class _YoutubeVideoDetailScreenState extends State<YoutubeVideoDetailScreen> {
  final Color _primarySoft = const Color(0xFF6366F1);
  final Color _roseSoft = const Color(0xFFF43F5E);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 18.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      // No AppBar or Back Button — handled seamlessly by ActivityDetailWrapper
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.fromLTRB(
              isDesktop ? 24 : 0,
              isDesktop ? 16 : 0,
              isDesktop ? 24 : 0,
              0,
            ),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverList(
                    delegate: SliverChildListDelegate([
                      _buildVideoContainer(isDesktop),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          hPadding,
                          20,
                          hPadding,
                          90,
                        ),
                        child: _buildFuturisticInfoSection(isDesktop),
                      ),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideoContainer(bool isDesktop) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
        ),
        clipBehavior: Clip.antiAlias,
        child: YoutubeVideoPlayerWidget(
          key: ValueKey(widget.activity.id),
          youtubeUrl: widget.activity.lessonVideoUrl ?? '',
        ),
      ),
    );
  }

  Widget _buildFuturisticInfoSection(bool isDesktop) {
    final hasNotes = widget.activity.lessonNote != null && widget.activity.lessonNote!.trim().isNotEmpty;
    final hasBrief = widget.activity.briefDescription != null && widget.activity.briefDescription!.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: _roseSoft.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _roseSoft.withOpacity(0.2)),
              ),
              child: Icon(Remix.play_circle_line, color: _roseSoft, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.activity.title,
                    style: TextStyle(
                      fontSize: isDesktop ? 20 : 17,
                      fontWeight: FontWeight.w800,
                      color: _textMain,
                      letterSpacing: -0.3,
                      height: 1.25,
                    ),
                  ),
                  if (hasBrief) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.activity.briefDescription!.trim(),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: _textSub,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Divider(height: 1, color: _borderColor),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _scaffoldBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Remix.sticky_note_line, size: 15, color: _primarySoft),
                  const SizedBox(width: 7),
                  Text(
                    AppHelper.translate("lesson_notes"),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _textMain,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                hasNotes ? widget.activity.lessonNote!.trim() : AppHelper.translate("no_notes_available"),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: _textSub,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
