import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/language/language.dart';
import 'package:skulhub/config/language/language_bottomsheet.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/notification_controller.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/notification_screen.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/notification_helper.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

class DesktopAppBar extends StatefulWidget {
  const DesktopAppBar({super.key});

  @override
  State<DesktopAppBar> createState() => _DesktopAppBarState();
}

class _DesktopAppBarState extends State<DesktopAppBar> {
  final globalController = Get.find<GlobalController>();
  final userController = Get.find<UserController>();
  final notificationController = Get.find<NotificationController>();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kBorderRadius),
        color: Theme.of(context).cardColor,
        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          const Spacer(),
          Obx(() {
            final themeController = Get.find<ThemeController>();
            return IconButton(
              onPressed: () => themeController.swapTheme(context),
              icon: Icon(themeController.isDark.value ? EvaIcons.moon : EvaIcons.sun),
            );
          }),

          MenuAnchor(
            style: MenuStyle(
              padding: WidgetStateProperty.all(EdgeInsets.zero),
              shape: WidgetStateProperty.all(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
              ),
            ),
            menuChildren: [
              SizedBox(
                width: 300,
                child: Obx(() {
                  final notifications = notificationController.notifications;
                  final userId = userController.userData.value?.id;
                  final latestNotifications = notifications.take(4).toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(kSpacing),
                        width: double.infinity,
                        color: Theme.of(context).primaryColor,
                        child: Row(
                          spacing: 4,
                          children: [
                            Icon(
                              EvaIcons.bellOutline,
                              color: Colors.white,
                            ),
                            Text(
                              AppHelper.translate('notifications').toTitleCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                fontSize: 17,
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (latestNotifications.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: kSpacing, right: kSpacing, bottom: kSpacing),
                          child: Text(
                            'No notifications',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        )
                      else
                        ...latestNotifications.map(
                          (notification) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ListTile(
                                contentPadding: EdgeInsets.symmetric(horizontal: kSpacing),
                                title: Text(
                                  notification.title,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: 13,
                                    fontWeight: notification.readByIds.contains(userId) ? FontWeight.normal : FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  notification.message,
                                  style: Theme.of(context).textTheme.bodySmall,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () {
                                  if (!notification.readByIds.contains(userId)) {
                                    notificationController.markAsRead(notification.id);
                                  }
                                  NotificationHelper.navigateTo(context, notification);
                                },
                                tileColor: notification.readByIds.contains(userId) ? Colors.transparent : Theme.of(context).primaryColor.withOpacity(0.2),
                              ),
                              if ((latestNotifications.indexOf(notification) + 1) < latestNotifications.length) Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), height: 1),
                            ],
                          ),
                        ),
                      Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), height: 1),
                      MenuItemButton(
                        onPressed: () {
                          AppRoutes.pushGlobalScreen(child: const NotificationsScreen());
                        },
                        child: Center(
                          child: Text(
                            AppHelper.translate('show_all').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Theme.of(context).primaryColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ],
            builder: (context, controller, child) {
              return Obx(() {
                final unreadCount = notificationController.unreadCount.value;
                return Badge(
                  isLabelVisible: unreadCount > 0,
                  label: Text(
                    unreadCount.toString(),
                    style: const TextStyle(color: Colors.white),
                  ),
                  backgroundColor: Theme.of(context).colorScheme.error,
                  offset: const Offset(3, 4),
                  child: IconButton(
                    onPressed: () => controller.isOpen ? controller.close() : controller.open(),
                    icon: const Icon(EvaIcons.bell),
                  ),
                );
              });
            },
          ),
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
                  width: 240,
                  child: Obx(() {
                    final user = userController.userData.value;
                    return Row(
                      children: [
                        ImageWidget(
                          width: 40,
                          height: 40,
                          borderRadius: 40,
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
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 13),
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
                Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
                MenuItemButton(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    builder: (context) => const LanguageBottomSheet(),
                  ),
                  child: Row(
                    children: [
                      SizedBox(width: 40, child: Text(Language.languageList().firstWhere((element) => Locale(element.languageCode) == context.locale).flag, style: const TextStyle(fontSize: 18))),

                      Text(Language.languageList().firstWhere((element) => Locale(element.languageCode) == context.locale).name, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
                    ],
                  ),
                ),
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
                    children: [
                      SizedBox(
                        width: 40,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Icon(EvaIcons.logOut, size: 18),
                        ),
                      ),
                      Text(AppHelper.translate('log_out').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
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
                    child: ImageWidget(
                      width: 40,
                      height: 40,
                      borderRadius: 40,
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
      ),
    );
  }
}
