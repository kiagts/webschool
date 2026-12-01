import 'package:dotted_border/dotted_border.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';

class ImageFieldWidget extends StatelessWidget {
  final Function() onTap;
  final String imageUrl;
  final double? width;
  final double? height;
  final double? borderRadius;
  final Color? borderColor;
  final double? borderWidth;
  final XFile? fileImage;
  const ImageFieldWidget({super.key, required this.onTap, required this.imageUrl, this.width, this.height, this.fileImage, this.borderRadius, this.borderColor, this.borderWidth});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: DottedBorder(
          options: RoundedRectDottedBorderOptions(dashPattern: const [8], strokeWidth: 1, color: primary, radius: Radius.circular(borderRadius ?? 45), padding: const EdgeInsets.all(3)),
          child: Stack(
            children: [
              Container(
                width: width ?? 90,
                height: height ?? 90,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(borderRadius ?? 45),
                  border: Border.all(color: borderColor ?? primary, width: borderWidth ?? 1),
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                ),
                child: Icon(EvaIcons.camera, color: primary),
              ),
              if (fileImage != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(borderRadius ?? 45),
                  child: SizedBox(
                    width: width ?? 90,
                    height: height ?? 90,
                    child: FutureBuilder(
                      future: fileImage!.readAsBytes(),
                      builder: (context, snapshot) {
                        if (snapshot.hasData && snapshot.data != null) {
                          return Image.memory(snapshot.data!, fit: BoxFit.cover);
                        }
                        return const SizedBox();
                      },
                    ),
                  ),
                ),
              if (fileImage == null && imageUrl != '')
                ImageWidget(
                  imageUrl: imageUrl,
                  borderRadius: borderRadius ?? 45,
                  width: width ?? 90,
                  height: height ?? 90,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
