import 'package:flutter/material.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/youtube_video_player.dart';

import 'html_text_widget.dart';

class CustomContentWidget extends StatelessWidget {
  final double? fontSize;
  final Map data;
  final double? imageHeight;
  final double? videoHeight;
  const CustomContentWidget({
    super.key,
    required this.data,
    this.fontSize = 14,
    this.imageHeight,
    this.videoHeight,
  });

  @override
  Widget build(BuildContext context) {
    if (data['type'] == 'image') {
      return SizedBox(
        height: imageHeight,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(kBorderRadius),
          child: PhotoViewerImage(
            placeholder: (p0, p1) {
              return LoadingAnimationWidget();
            },

            imageUrl: data['content'] ?? '',
            fit: BoxFit.cover,
          ),
        ),
      );
    } else if (data['type'] == 'youtube') {
      return SizedBox(
        height: videoHeight,
        child: YoutubeVideoPlayerWidget(
          maxHeight: videoHeight,
          youtubeUrl: '${data['content'] ?? ''}',
        ),
      );
    } else if (data['type'] == 'text') {
      return HtmlTextWidget(text: '${data['content'] ?? ''}', fontSize: fontSize);
    }

    return SizedBox();
  }
}
