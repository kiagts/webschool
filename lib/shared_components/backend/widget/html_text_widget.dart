import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:skulhub/utils/helpers/quill_helper.dart';

import 'loading_animation_widget.dart';

class HtmlTextWidget extends StatelessWidget {
  final String text;
  final double? fontSize;
  const HtmlTextWidget({super.key, required this.text, this.fontSize});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: HtmlWidget(
        QuillHelper.deltaStringToHTML(text),
        onErrorBuilder: (context, element, error) => Text('$element error: $error'),
        onLoadingBuilder: (context, element, loadingProgress) => const LoadingAnimationWidget(),
        renderMode: RenderMode.column,
        textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize ?? 13),
      ),
    );
  }
}
