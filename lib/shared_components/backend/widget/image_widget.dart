import 'package:material_ui/material_ui.dart';
import 'package:skulhub/shared_components/backend/widget/image_network_widget.dart';

class ImageWidget extends StatelessWidget {
  final double? width;
  final double? height;
  final String? imageUrl;
  final double? borderWidth;
  final double? borderRadius;
  final String? initial;
  final double? initialFontSize;
  final Color? bgColor;

  const ImageWidget({
    super.key,
    this.width,
    this.height,
    required this.imageUrl,
    this.borderWidth,
    this.borderRadius,
    this.bgColor,
    this.initial,
    this.initialFontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: bgColor,
        border: borderWidth == null ? null : Border.all(color: Theme.of(context).colorScheme.primary, width: borderWidth!),
        borderRadius: BorderRadius.circular(borderRadius ?? 0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius ?? 0),
        child: (imageUrl ?? '') == ''
            ? Center(
                child: Text(
                  initial ?? 'IMG',
                  style: TextStyle(color: Colors.white, fontSize: initialFontSize ?? 13, fontWeight: FontWeight.w600),
                ),
              )
            : ImageNetworkWidget(imageUrl: imageUrl!),
      ),
    );
  }
}
