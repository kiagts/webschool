import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:skulhub/utils/helpers/api_helper.dart';
import 'package:skulhub/utils/helpers/duration_helper.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

class YoutubeVideoPlayerWidget extends StatefulWidget {
  final String youtubeUrl;
  final double? maxHeight;

  const YoutubeVideoPlayerWidget({super.key, required this.youtubeUrl, this.maxHeight});

  @override
  State<YoutubeVideoPlayerWidget> createState() => _YoutubeVideoPlayerWidgetState();
}

class _YoutubeVideoPlayerWidgetState extends State<YoutubeVideoPlayerWidget> {
  late YoutubePlayerController videoController;
  ValueNotifier<double> currentSliderValue = ValueNotifier(0);
  StreamSubscription? sliderController;
  // Stream to update slider every second
  Stream<int> sliderStream = Stream.periodic(const Duration(seconds: 1), (int count) => count);

  @override
  void initState() {
    super.initState();
    _initializeController();
  }

  void _initializeController() {
    videoController = YoutubePlayerController(
      params: const YoutubePlayerParams(
        playsInline: true,
        showControls: false, // We use our own controls
        strictRelatedVideos: true,
        showVideoAnnotations: false,
        mute: false,
        enableCaption: false,
        showFullscreenButton: false, // We use our own button
        loop: false,
        origin: 'https://www.youtube-nocookie.com',
      ),
    );

    String ytId = ApiHelper.convertYoutubeUrlToId(widget.youtubeUrl) ?? '';
    videoController.loadVideoById(videoId: ytId);
    videoController.stopVideo();

    sliderController = sliderStream.listen((value) async {
      double currentValueData = await videoController.currentTime;
      currentSliderValue.value = currentValueData.floorToDouble();
    });
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    sliderController?.cancel();
    videoController.close();
    super.dispose();
  }

  Future<void> _enterFullscreen() async {
    // 1. Pause current video and get position
    final currentPos = await videoController.currentTime;
    videoController.pauseVideo();

    if (!mounted) return;

    // 2. Push Fullscreen Page
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _FullscreenPlayerPage(
          videoId: ApiHelper.convertYoutubeUrlToId(widget.youtubeUrl) ?? '',
          startPosition: currentPos,
        ),
      ),
    );

    // 3. When back, sync position and resume
    if (result is Map<String, dynamic>) {
      final double endPos = result['position'] ?? currentPos;
      videoController.seekTo(seconds: endPos, allowSeekAhead: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return YoutubePlayerUI(
      controller: videoController,
      sliderValue: currentSliderValue,
      isFullScreen: false,
      onFullscreenToggle: _enterFullscreen,
    );
  }
}

/// A dedicated page for Fullscreen playback
class _FullscreenPlayerPage extends StatefulWidget {
  final String videoId;
  final double startPosition;

  const _FullscreenPlayerPage({
    required this.videoId,
    required this.startPosition,
  });

  @override
  State<_FullscreenPlayerPage> createState() => _FullscreenPlayerPageState();
}

class _FullscreenPlayerPageState extends State<_FullscreenPlayerPage> {
  late YoutubePlayerController _fsController;
  ValueNotifier<double> _fsSliderValue = ValueNotifier(0);
  StreamSubscription? _fsSliderController;

  @override
  void initState() {
    super.initState();
    // 1. Force Landscape and Hide UI bars
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    // 2. Initialize Controller
    _fsController = YoutubePlayerController(
      params: const YoutubePlayerParams(
        playsInline: true,
        showControls: false,
        strictRelatedVideos: true,
        showFullscreenButton: false,
        origin: 'https://www.youtube-nocookie.com',
      ),
    );

    _fsController.loadVideoById(videoId: widget.videoId, startSeconds: widget.startPosition);

    // 3. Sync Slider
    _fsSliderController = Stream.periodic(const Duration(seconds: 1), (int count) => count).listen((value) async {
      double current = await _fsController.currentTime;
      _fsSliderValue.value = current.floorToDouble();
    });
  }

  @override
  void dispose() {
    // Restore Portrait and UI bars
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

    _fsSliderController?.cancel();
    _fsController.close();
    super.dispose();
  }

  Future<void> _exitFullscreen() async {
    double pos = await _fsController.currentTime;
    if (mounted) {
      Navigator.pop(context, {'position': pos});
    }
  }

  @override
  Widget build(BuildContext context) {
    // WillPopScope handles the Android "Back" button
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        _exitFullscreen();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: YoutubePlayerUI(
            controller: _fsController,
            sliderValue: _fsSliderValue,
            isFullScreen: true,
            onFullscreenToggle: _exitFullscreen,
          ),
        ),
      ),
    );
  }
}

/// REUSABLE PLAYER UI (Used by both Inline and Fullscreen widgets)
class YoutubePlayerUI extends StatelessWidget {
  final YoutubePlayerController controller;
  final ValueNotifier<double> sliderValue;
  final bool isFullScreen;
  final VoidCallback onFullscreenToggle;

  const YoutubePlayerUI({
    super.key,
    required this.controller,
    required this.sliderValue,
    required this.isFullScreen,
    required this.onFullscreenToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        YoutubePlayer(
          controller: controller,
          gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
          aspectRatio: 16 / 9,
        ),
        // Helper to ensure custom controls work on top of webview
        Positioned.fill(
          child: PointerInterceptor(
            intercepting: true,
            child: Container(color: Colors.transparent),
          ),
        ),
        // Controls Layer - FIXED: Using Positioned to stick to bottom
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: YoutubeValueBuilder(
            controller: controller,
            builder: (context, value) {
              return Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.black87, Colors.transparent],
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        value.playerState == PlayerState.playing ? Icons.pause : Icons.play_arrow,
                        color: Colors.white,
                      ),
                      onPressed: () {
                        value.playerState == PlayerState.playing ? controller.pauseVideo() : controller.playVideo();
                      },
                    ),
                    Expanded(
                      child: ValueListenableBuilder(
                        valueListenable: sliderValue,
                        builder: (context, v, child) {
                          return Slider(
                            value: v,
                            min: 0,
                            max: value.metaData.duration.inSeconds.toDouble() > 0 ? value.metaData.duration.inSeconds.toDouble() : 1.0,
                            activeColor: Colors.red,
                            inactiveColor: Colors.white24,
                            onChanged: (val) {
                              controller.seekTo(seconds: val, allowSeekAhead: true);
                            },
                          );
                        },
                      ),
                    ),
                    Text(
                      value.metaData.duration.toHHMMSS(),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white, fontSize: 12),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Icon(
                        isFullScreen ? Remix.ri_collapse_diagonal_line : Remix.ri_expand_diagonal_line,
                        size: 20,
                        color: Colors.white,
                      ),
                      onPressed: onFullscreenToggle,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
