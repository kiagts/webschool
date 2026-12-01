import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';

class ImagePickerSheet extends StatelessWidget {
  final Function()? cameraTap;
  final Function()? galleryTap;
  const ImagePickerSheet({super.key, this.cameraTap, this.galleryTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            IconButton(onPressed: cameraTap, icon: const Icon(EvaIcons.cameraOutline)),
            IconButton(onPressed: galleryTap, icon: const Icon(EvaIcons.imageOutline)),
          ],
        ),
      ),
    );
  }
}
