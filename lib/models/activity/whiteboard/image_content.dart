// image_content.dart
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:skulhub/package/drawing_board/paint_contents.dart';
import 'package:skulhub/package/drawing_board/paint_extension.dart';

class ImageContent extends PaintContent {
  ImageContent(this.image, {this.imageUrl = ''});
  ImageContent.data({
    required this.startPoint,
    required this.size,
    required this.image,
    required this.imageUrl,
    required Paint paint,
  }) : super.paint(paint);

  factory ImageContent.fromJson(Map<String, dynamic> data) {
    return ImageContent.data(
      startPoint: jsonToOffset(data['startPoint'] as Map<String, dynamic>),
      size: jsonToOffset(data['size'] as Map<String, dynamic>),
      imageUrl: data['imageUrl'] as String? ?? '',
      image: null,
      paint: jsonToPaint(data['paint'] as Map<String, dynamic>),
    );
  }

  Offset startPoint = Offset.zero;
  Offset size = Offset.zero;
  final String imageUrl;
  final ui.Image? image;

  @override
  String get contentType => 'ImageContent';

  @override
  void startDraw(Offset startPoint) => this.startPoint = startPoint;

  @override
  void drawing(Offset nowPoint) {
    if (image == null) {
      size = nowPoint - startPoint;
      return;
    }

    final double aspectRatio = image!.width / image!.height;
    Offset newSize = nowPoint - startPoint;

    if (newSize.dx.abs() / newSize.dy.abs() > aspectRatio) {
      size = Offset(newSize.dx, newSize.dx / aspectRatio * (newSize.dy.sign));
    } else {
      size = Offset(newSize.dy * aspectRatio * (newSize.dx.sign), newSize.dy);
    }
  }

  @override
  void draw(Canvas canvas, Size canvasSize, bool deeper) {
    if (image == null) return;

    final Rect rect = Rect.fromPoints(startPoint, startPoint + size);
    final double aspectRatio = image!.width / image!.height;

    double destWidth = size.dx.abs();
    double destHeight = size.dy.abs();
    if (destWidth / destHeight > aspectRatio) {
      destWidth = destHeight * aspectRatio;
    } else {
      destHeight = destWidth / aspectRatio;
    }

    final Rect adjustedRect = Rect.fromLTWH(
      startPoint.dx,
      startPoint.dy,
      destWidth * size.dx.sign,
      destHeight * size.dy.sign,
    );

    paintImage(
      canvas: canvas,
      rect: adjustedRect,
      image: image!,
      fit: BoxFit.contain,
    );
  }

  @override
  ImageContent copy() => ImageContent(image, imageUrl: imageUrl);

  @override
  Map<String, dynamic> toContentJson() {
    return <String, dynamic>{
      'startPoint': startPoint.toJson(),
      'size': size.toJson(),
      'imageUrl': imageUrl,
      'paint': paint.toJson(),
    };
  }
}
