import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:photo_viewer/photo_viewer.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

import 'html_text_widget.dart';
import 'image_widget.dart';

class CustomContentWidget extends StatelessWidget {
  final double? fontSize;
  final Map data;
  final double? imageHeight;
  const CustomContentWidget({super.key, required this.data, this.fontSize, this.imageHeight});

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
    }
    return HtmlTextWidget(text: '${data['content'] ?? ''}', fontSize: fontSize);
  }
}
