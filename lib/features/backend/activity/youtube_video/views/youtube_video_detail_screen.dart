import 'package:flutter/material.dart';
import 'package:get/get.dart';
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
  // ── Futuristic Soft Palette ───────────────────────────────────────────────
  final Color _primarySoft = const Color(0xFF7BAAF7);
  final Color _cyanSoft = const Color(0xFF5EEAD4);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: _textMain),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Text(
          AppHelper.translate("video_lesson"),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textSub,
            letterSpacing: 1.5,
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity, // Wrapper penuh ke bawah
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: _borderColor, width: 1),
              boxShadow: [
                if (isDesktop && !_isDark)
                  BoxShadow(
                    color: _primarySoft.withOpacity(0.08),
                    blurRadius: 40,
                    spreadRadius: 0,
                    offset: const Offset(0, 10),
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  // Hapus SliverPadding di sini agar child bisa menembus tepi (edge-to-edge)
                  SliverList(
                    delegate: SliverChildListDelegate([
                      _buildVideoContainer(isDesktop),
                      // Beri padding hanya untuk bagian deskripsi
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: hPadding),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 24),
                            _buildFuturisticInfoSection(),
                            const SizedBox(height: 50),
                          ],
                        ),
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
          // Rounded corners pada bagian atas hanya di desktop agar sejajar dengan outer card wrapper
          borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(24)) : BorderRadius.zero,
          boxShadow: [
            if (!_isDark)
              BoxShadow(
                color: _primarySoft.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 5),
              ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: YoutubeVideoPlayerWidget(
          youtubeUrl: widget.activity.lessonVideoUrl ?? '',
        ),
      ),
    );
  }

  Widget _buildFuturisticInfoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _primarySoft.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Remix.play_circle_line, color: _primarySoft, size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.activity.title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _textMain,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Divider(height: 1, color: _borderColor),
        const SizedBox(height: 20),
        Text(
          widget.activity.lessonNote ?? 'No notes available.',
          style: TextStyle(
            fontSize: 13,
            height: 1.6,
            color: _textSub,
          ),
        ),
      ],
    );
  }
}
