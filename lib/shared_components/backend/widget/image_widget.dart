import 'package:flutter/material.dart';
import 'package:skulhub/shared_components/backend/widget/image_network_widget.dart';

class ImageWidget extends StatelessWidget {
  final double? width;
  final double? height;
  final String imageUrl;
  final double? borderWidth;
  final double? borderRadius;
  final Color? bgColor;

  const ImageWidget({super.key, this.width, this.height, required this.imageUrl, this.borderWidth, this.borderRadius, this.bgColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: bgColor ?? Colors.grey.shade300,
        border: borderWidth == null ? null : Border.all(color: Theme.of(context).colorScheme.primary, width: borderWidth!),
        borderRadius: BorderRadius.circular(borderRadius ?? 0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius ?? 0),
        child: imageUrl == '' ? null : ImageNetworkWidget(imageUrl: imageUrl),
      ),
    );
  }
}
