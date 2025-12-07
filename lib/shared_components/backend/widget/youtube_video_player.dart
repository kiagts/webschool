import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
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
  final isFullscreen = RxBool(false);
  StreamSubscription? sliderController;
  Stream<int> sliderStream = Stream.periodic(const Duration(seconds: 1), (int count) => count);

  @override
  void initState() {
    super.initState();

    videoController = YoutubePlayerController(
      params: const YoutubePlayerParams(
        playsInline: true,
        showControls: false,
        strictRelatedVideos: true,
        mute: false,
        enableCaption: false,
        showFullscreenButton: true,
        loop: false,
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
    sliderController?.cancel();
    videoController.close();
    super.dispose();
  }

  void _toggleFullscreen() {
    //isFullscreen.value = !isFullscreen.value;
    videoController.toggleFullScreen();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.bottomLeft,
      children: [
        YoutubePlayer(
          controller: videoController,
          gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
          aspectRatio: 16 / 9,
        ),
        Positioned.fill(
          child: PointerInterceptor(
            intercepting: true,
            child: Container(color: Colors.transparent),
          ),
        ),
        YoutubeValueBuilder(
          controller: videoController,
          builder: (context, value) {
            return Row(
              children: [
                IconButton(
                  icon: Icon(
                    value.playerState == PlayerState.playing ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                  ),
                  onPressed: () {
                    value.playerState == PlayerState.playing ? videoController.pauseVideo() : videoController.playVideo();
                  },
                ),
                Expanded(
                  child: ValueListenableBuilder(
                    valueListenable: currentSliderValue,
                    builder: (context, v, child) {
                      return Slider(
                        value: v,
                        min: 0,
                        max: value.metaData.duration.inSeconds.toDouble(),
                        activeColor: Colors.red,
                        inactiveColor: Colors.white10,
                        onChanged: (value) {
                          videoController.seekTo(seconds: value, allowSeekAhead: true);
                        },
                      );
                    },
                  ),
                ),
                Text(
                  value.metaData.duration.toHHMMSS(),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontSize: 12),
                ),
                // IconButton(
                //   icon: Icon(
                //     isFullscreen.value ? Remix.ri_collapse_diagonal_line : Remix.ri_expand_diagonal_line,
                //     size: 20,
                //     color: Colors.white,
                //   ),
                //   onPressed: _toggleFullscreen,
                // ),
              ],
            );
          },
        ),
      ],
    );
  }
}
