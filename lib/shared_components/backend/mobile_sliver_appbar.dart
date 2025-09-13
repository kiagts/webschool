import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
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
      backgroundColor: Theme.of(context).cardColor,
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

        /// 🔹 Profile menu using MenuAnchor
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: MenuAnchor(
            style: MenuStyle(
              shape: WidgetStateProperty.all(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            menuChildren: [
              /// Header user info
              Container(
                padding: const EdgeInsets.all(8.0),
                width: 200, // Set a fixed width to match PopupMenuButton's typical width
                child: Obx(() {
                  final user = userController.userData.value;
                  return Row(
                    children: [
                      ImageWidget(
                        width: 40,
                        height: 40,
                        borderRadius: 30,
                        imageUrl: user?.image,
                        initial: AppHelper.getInitials(user?.name),
                        bgColor: AppHelper.getBgImageColor(user?.id),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? "Guest",
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              user?.email ?? "-",
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ),
              Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)), // Replaces PopupMenuDivider
              /// Logout button
              MenuItemButton(
                onPressed: () {
                  /// 🔹 Show confirmation dialog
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
                  hoverColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () {
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      controller.open();
                    }
                  },
                  child: ImageWidget(
                    width: 40,
                    height: 40,
                    borderRadius: 30,
                    imageUrl: user?.image,
                    initial: AppHelper.getInitials(user?.name),
                    bgColor: AppHelper.getBgImageColor(user?.id),
                  ),
                );
              });
            },
          ),
        ),
      ],
    );
  }
}
