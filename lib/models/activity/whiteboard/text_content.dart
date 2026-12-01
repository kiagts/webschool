// text_content.dart
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:skulhub/package/drawing_board/paint_contents.dart';
import 'package:skulhub/package/drawing_board/paint_extension.dart';

class TextContent extends PaintContent {
  TextContent({
    this.text = '',
    this.position = Offset.zero,
    this.color = Colors.black,
    this.fontSize = 16.0,
  });

  TextContent.data({
    required this.text,
    required this.position,
    required this.color,
    required this.fontSize,
    required Paint paint,
  }) : super.paint(paint);

  factory TextContent.fromJson(Map<String, dynamic> json) {
    return TextContent.data(
      text: json['text'] as String? ?? '',
      position: jsonToOffset(json['position'] as Map<String, dynamic>),
      color: Color(json['color'] as int? ?? Colors.black.value),
      fontSize: json['fontSize'] as double? ?? 16.0,
      paint: jsonToPaint(json['paint'] as Map<String, dynamic>),
    );
  }

  String text;
  Offset position;
  Color color;
  double fontSize;

  @override
  String get contentType => 'TextContent';

  @override
  void startDraw(Offset startPoint) => position = startPoint;

  @override
  void drawing(Offset nowPoint) {}

  @override
  void draw(Canvas canvas, Size size, bool deeper) {
    if (text.isEmpty) return;
    final textStyle = ui.TextStyle(
      color: color,
      fontSize: fontSize,
    );
    final paragraphStyle = ui.ParagraphStyle(textDirection: TextDirection.ltr);
    final paragraphBuilder = ui.ParagraphBuilder(paragraphStyle)
      ..pushStyle(textStyle)
      ..addText(text);
    final paragraph = paragraphBuilder.build();
    paragraph.layout(const ui.ParagraphConstraints(width: 300));
    canvas.drawParagraph(paragraph, position);
  }

  @override
  TextContent copy() => TextContent(
    text: text,
    position: position,
    color: color,
    fontSize: fontSize,
  );

  @override
  Map<String, dynamic> toContentJson() {
    return <String, dynamic>{
      'text': text,
      'position': position.toJson(),
      'color': color.value,
      'fontSize': fontSize,
      'paint': paint.toJson(),
    };
  }
}
