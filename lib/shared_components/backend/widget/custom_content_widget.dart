import 'package:material_ui/material_ui.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/youtube_video_player.dart';

import 'html_text_widget.dart';

class CustomContentWidget extends StatelessWidget {
  final Map data;
  final double? fontSize;
  final double? imageHeight;
  final double? videoHeight;

  // --- New Parameters for Translation ---
  final bool isTranslatable;
  final String sourceLang;
  final String targetLang;

  const CustomContentWidget({
    super.key,
    required this.data,
    this.fontSize = 12,
    this.imageHeight,
    this.videoHeight,
    // Defaults matching HtmlTextWidget
    this.isTranslatable = false,
    this.sourceLang = 'en',
    this.targetLang = 'id',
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
              return const LoadingAnimationWidget();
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
      // Pass the translation parameters here
      return HtmlTextWidget(
        text: '${data['content'] ?? ''}',
        fontSize: fontSize,
        isTranslatable: isTranslatable,
        sourceLang: sourceLang,
        targetLang: targetLang,
      );
    }

    return const SizedBox();
  }
}
