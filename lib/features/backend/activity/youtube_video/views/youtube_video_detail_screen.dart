import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fullscreen/flutter_fullscreen.dart';
import 'package:get/get.dart';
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

class _YoutubeVideoDetailScreenState extends State<YoutubeVideoDetailScreen> with FullScreenListener {
  final isFullscreen = RxBool(false);

  @override
  void initState() {
    super.initState();
    FullScreen.addListener(this);
  }

  @override
  void dispose() {
    FullScreen.removeListener(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    super.dispose();
  }

  @override
  void onFullScreenChanged(bool enabled, SystemUiMode? systemUiMode) {
    isFullscreen.value = enabled;
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(context),
      desktopBuilder: (context, constraints) => desktopBuilder(context),
    );
  }

  Widget mobileBuilder(BuildContext context) => Obx(
    () => Scaffold(
      backgroundColor: Theme.of(context).cardColor,

      appBar: !isFullscreen.value
          ? AppBar(
              backgroundColor: Colors.transparent,
            )
          : null,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            YoutubeVideoPlayerWidget(youtubeUrl: widget.activity.lessonVideoUrl ?? ''),
            if (!isFullscreen.value) ...[
              Divider(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              ),
              Padding(
                padding: EdgeInsets.all(kSpacing),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: kSpacing,
                  children: [
                    Text(
                      widget.activity.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      widget.activity.lessonNote ?? '',
                      textAlign: TextAlign.justify,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  Widget desktopBuilder(BuildContext context) => Obx(
    () => Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: !isFullscreen.value ? AppBar() : null,
      body: SingleChildScrollView(
        padding: isFullscreen.value
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(
                vertical: kSpacing,
                horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: kSpacing,
          children: [
            YoutubeVideoPlayerWidget(youtubeUrl: widget.activity.lessonVideoUrl ?? ''),
            if (!isFullscreen.value) ...[
              Text(
                widget.activity.title,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                widget.activity.lessonNote ?? '',
                textAlign: TextAlign.justify,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
