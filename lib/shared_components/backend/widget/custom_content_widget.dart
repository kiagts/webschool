import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:photo_viewer/photo_viewer.dart';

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
      return GestureDetector(onTap: () => PhotoViewerImage(imageUrl: data['content'] ?? ''));
    }
    return HtmlTextWidget(text: '${data['content'] ?? ''}', fontSize: fontSize);
  }
}
