import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/controller/global_controller.dart';

class MobileSliverAppbar extends SliverAppBar {
  const MobileSliverAppbar({super.key});

  @override
  State<MobileSliverAppbar> createState() => _MobileSliverAppbarState();
}

class _MobileSliverAppbarState extends State<MobileSliverAppbar> {
  GlobalController globalController = Get.find<GlobalController>();

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      backgroundColor: Theme.of(context).canvasColor,
      scrolledUnderElevation: 0,
      leading: IconButton(onPressed: globalController.toggleDrawer, icon: Icon(EvaIcons.menu)),
      // floating: true,
      // snap: true,
      actions: [
        Obx(() {
          final themeController = Get.find<ThemeController>();
          return IconButton(onPressed: themeController.swapTheme, icon: Icon(themeController.isDark.value ? EvaIcons.moon : EvaIcons.sun));
        }),
        IconButton(onPressed: () {}, icon: Icon(EvaIcons.bell)),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: CircleAvatar(backgroundImage: AssetImage(ImageRasterPath.avatar1)),
        ),
      ],
    );
  }
}
