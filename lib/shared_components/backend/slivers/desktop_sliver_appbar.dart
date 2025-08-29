import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

class DesktopSliverAppBar extends SliverAppBar {
  const DesktopSliverAppBar({super.key});

  @override
  State<DesktopSliverAppBar> createState() => _DesktopSliverAppBarState();
}

class _DesktopSliverAppBarState extends State<DesktopSliverAppBar> {
  final globalController = Get.find<GlobalController>();
  final userController = Get.find<UserController>();

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      floating: true,
      pinned: true,
      snap: false,
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      toolbarHeight: 64,
      flexibleSpace: ClipRRect(
        borderRadius: BorderRadius.circular(kBorderRadius),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kBorderRadius),
            color: Theme.of(context).cardColor,
            border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
          ),
          child: FlexibleSpaceBar(
            titlePadding: EdgeInsets.zero,
            title: Row(
              children: [
                const Spacer(),
                Obx(() {
                  final themeController = Get.find<ThemeController>();
                  return IconButton(
                    onPressed: themeController.swapTheme,
                    icon: Icon(themeController.isDark.value ? EvaIcons.moon : EvaIcons.sun),
                  );
                }),
                IconButton(onPressed: () {}, icon: const Icon(EvaIcons.bell)),
                Padding(
                  padding: const EdgeInsets.all(10.0),
                  child: MenuAnchor(
                    style: MenuStyle(
                      shape: WidgetStateProperty.all(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                    menuChildren: [
                      Container(
                        padding: const EdgeInsets.all(8.0),
                        width: 200,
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
                      Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
                      MenuItemButton(
                        onPressed: () {
                          AppDialog.show(
                            context: AppRoutes.rootNavigatorKey.currentContext!,
                            title: "Confirm Logout",
                            content: "Are you sure you want to logout?",
                            cancelText: "Cancel",
                            confirmText: "Logout",
                            onConfirm: () => userController.logOut(),
                          );
                        },
                        child: Row(
                          children: const [
                            Icon(EvaIcons.logOut, size: 18),
                            SizedBox(width: 8),
                            Text("Logout"),
                          ],
                        ),
                      ),
                    ],
                    builder: (context, controller, child) {
                      return Obx(() {
                        final user = userController.userData.value;
                        return InkWell(
                          splashColor: Colors.transparent,
                          hoverColor: Colors.transparent,
                          onTap: () => controller.isOpen ? controller.close() : controller.open(),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundImage: user?.image != null ? NetworkImage(user!.image!) : const AssetImage(ImageRasterPath.avatar1) as ImageProvider,
                          ),
                        );
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
