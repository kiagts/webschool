import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

class MobileSliverAppbar extends SliverAppBar {
  const MobileSliverAppbar({super.key});

  @override
  State<MobileSliverAppbar> createState() => _MobileSliverAppbarState();
}

class _MobileSliverAppbarState extends State<MobileSliverAppbar> {
  final globalController = Get.find<GlobalController>();
  final userController = Get.find<UserController>();

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      backgroundColor: Theme.of(context).canvasColor,
      scrolledUnderElevation: 0,
      leading: IconButton(
        onPressed: globalController.toggleDrawer,
        icon: const Icon(EvaIcons.menu),
      ),
      actions: [
        Obx(() {
          final themeController = Get.find<ThemeController>();
          return IconButton(
            onPressed: themeController.swapTheme,
            icon: Icon(themeController.isDark.value ? EvaIcons.moon : EvaIcons.sun),
          );
        }),
        IconButton(onPressed: () {}, icon: const Icon(EvaIcons.bell)),

        /// 🔹 Profile popup
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: PopupMenuButton<int>(
            tooltip: "Profile menu",
            offset: const Offset(0, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            itemBuilder: (context) => [
              /// Header user info
              PopupMenuItem<int>(
                enabled: false,
                child: Obx(() {
                  final user = userController.userData.value;
                  return Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundImage: user?.image != null ? NetworkImage(user!.image!) : const AssetImage(ImageRasterPath.avatar1) as ImageProvider,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? "Guest",
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(user?.email ?? "-", style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ),

              const PopupMenuDivider(),

              /// Logout button
              PopupMenuItem<int>(
                value: 1,
                child: Row(
                  children: const [
                    Icon(EvaIcons.logOut, size: 18),
                    SizedBox(width: 8),
                    Text("Logout"),
                  ],
                ),
              ),
            ],
            onSelected: (value) {
              if (value == 1) {
                /// 🔹 Show confirmation dialog
                AppDialog.show(
                  context: AppRoutes.rootNavigatorKey.currentContext!,
                  title: "Confirm Logout",
                  content: "Are you sure you want to logout?",
                  cancelText: "Cancel",
                  confirmText: "Logout",
                  onConfirm: () => userController.logOut(),
                );
              }
            },
            child: Obx(() {
              final user = userController.userData.value;
              return CircleAvatar(
                backgroundImage: user?.image != null ? NetworkImage(user!.image!) : const AssetImage(ImageRasterPath.avatar1) as ImageProvider,
              );
            }),
          ),
        ),
      ],
    );
  }
}
