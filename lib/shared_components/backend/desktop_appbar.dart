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

          // --- MODIFIED NOTIFICATION MENU ---
          MenuAnchor(
            alignmentOffset: const Offset(-120, 10),
            style: MenuStyle(
              padding: WidgetStateProperty.all(EdgeInsets.zero),
              backgroundColor: WidgetStateProperty.all(Theme.of(context).cardColor),
              elevation: WidgetStateProperty.all(5),
              shape: WidgetStateProperty.all(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
            menuChildren: [
              SizedBox(
                width: 360,
                child: Obx(() {
                  final notifications = notificationController.notifications;
                  final userId = userController.userData.value?.id;
                  final latestNotifications = notifications.take(5).toList();
                  final unreadCount = notificationController.unreadCount.value;

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Modern Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppHelper.translate('notifications').toTitleCase(),
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (unreadCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  "$unreadCount New",
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context).primaryColor,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),

                      // Notification List
                      if (latestNotifications.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(40.0),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(EvaIcons.bellOffOutline, size: 40, color: Theme.of(context).disabledColor),
                                const SizedBox(height: 10),
                                Text(
                                  'No notifications',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).disabledColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...latestNotifications.map((notification) {
                          final isRead = notification.readByIds.contains(userId);
                          return InkWell(
                            onTap: () {
                              if (!isRead) notificationController.markAsRead(notification.id);
                              NotificationHelper.navigateTo(context, notification);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                              decoration: BoxDecoration(
                                color: isRead ? Colors.transparent : Theme.of(context).primaryColor.withOpacity(0.03),
                                border: Border(
                                  left: isRead ? BorderSide.none : BorderSide(color: Theme.of(context).primaryColor, width: 3),
                                  bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5), width: 0.5),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Icon Bubble
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: isRead ? Theme.of(context).dividerColor.withOpacity(0.1) : Theme.of(context).primaryColor.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      EvaIcons.bellOutline,
                                      size: 18,
                                      color: isRead ? Theme.of(context).disabledColor : Theme.of(context).primaryColor,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  // Text Content
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          notification.title,
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            fontSize: 14,
                                            fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          notification.message,
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                            color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.8),
                                            height: 1.3,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),

                      // Footer Button
                      if (latestNotifications.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: TextButton(
                            onPressed: () {
                              AppRoutes.pushGlobalScreen(child: const NotificationsScreen());
                            },
                            style: TextButton.styleFrom(
                              minimumSize: const Size(double.infinity, 45),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text(
                              AppHelper.translate('show_all').toTitleCase(),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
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
                    style: const TextStyle(color: Colors.white, fontSize: 10),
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

          // --- END MODIFICATION ---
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
