import 'package:easy_separator/easy_separator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/public_question/public_question_model.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/constans/app_constants.dart';

import 'audio_player_widget.dart';
import 'html_text_widget.dart';
import 'loading_animation_widget.dart';
import 'youtube_video_player.dart';

class ViewPublicQuestionContent extends StatelessWidget {
  final PublicQuestionModel question;
  final double fontSize;
  const ViewPublicQuestionContent({super.key, required this.question, this.fontSize = 14});

  @override
  Widget build(BuildContext context) {
    return EasySeparatedColumn(
      mainAxisSize: MainAxisSize.min,
      separatorBuilder: (context, index) => const SizedBox(height: 20),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: (question.questionContent ?? []).map((q) {
        if (q['type'] == 'text') return HtmlTextWidget(text: q['data'] ?? '', fontSize: fontSize);
        if (q['type'] == 'image') {
          return ClipRRect(
            borderRadius: BorderRadius.circular(kBorderRadius),
            child: PhotoViewerImage(
              placeholder: (p0, p1) => LoadingAnimationWidget(),
              imageUrl: q['data'] ?? '',
              fit: BoxFit.cover,
            ),
          );
        }
        if (q['type'] == 'audio') return AudioPlayerWidget(url: q['data'] ?? '');
        if (q['type'] == 'youtube') return YoutubeVideoPlayerWidget(youtubeUrl: q['data'] ?? '');

        return const SizedBox();
      }).toList(),
    );
  }
}
