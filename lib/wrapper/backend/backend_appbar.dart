// backend_appbar.dart
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/language/language.dart';
import 'package:skulhub/config/language/language_bottomsheet.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/notification_controller.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/notification_screen.dart';
import 'package:skulhub/features/backend/user/views/user_profile_screen.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/notification_helper.dart';

class BackendAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? currentLocation;

  const BackendAppBar({super.key, this.currentLocation});

  @override
  Size get preferredSize => const Size.fromHeight(56);

  Widget _buildMinimalIconButton(
    BuildContext context, {
    required Widget icon,
    required VoidCallback onTap,
    Widget? badge,
  }) {
    final btn = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: icon,
      ),
    );

    if (badge != null) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          btn,
          Positioned(right: 2, top: 2, child: badge),
        ],
      );
    }
    return btn;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final globalController = Get.find<GlobalController>();
    final userController = Get.find<UserController>();
    final NotificationController? notificationController = Get.isRegistered<NotificationController>() ? Get.find<NotificationController>() : null;
    final institutionSetting = Get.find<InstitutionSettingController>();
    final themeController = Get.find<ThemeController>();
    final primaryColor = theme.primaryColor;
    final borderColor = isDark ? Colors.white.withOpacity(0.06) : theme.dividerColor.withOpacity(0.07);

    return AppBar(
      backgroundColor: theme.cardColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: isDesktop ? 20 : 0,
      leadingWidth: isDesktop ? 0 : 56,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: borderColor),
      ),
      leading: !isDesktop
          ? Padding(
              padding: const EdgeInsets.only(left: 12.0),
              child: Center(
                child: _buildMinimalIconButton(
                  context,
                  icon: Icon(
                    Remix.menu_2_line,
                    size: 20,
                    color: theme.colorScheme.onSurface,
                  ),
                  onTap: globalController.toggleDrawer,
                ),
              ),
            )
          : null,
      title: Obx(() {
        final bool isPublic = userController.isPublic;
        final logoUrl = institutionSetting.schoolSetting.value?.logo;
        return Row(
          children: [
            if (isDesktop) const SizedBox(width: 4),
            if (!isDesktop) const SizedBox(width: 6),
            if (isPublic) ...[
              Icon(Remix.global_line, color: primaryColor, size: 20),
              const SizedBox(width: 8),
              Text(
                'SkulHub',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ] else
              (logoUrl != null && logoUrl.isNotEmpty) ? ImageWidget(imageUrl: logoUrl, height: 34) : Icon(Remix.building_4_line, color: primaryColor, size: 20),
          ],
        );
      }),
      actions: [
        // 1. Minimal Theme Switcher
        Obx(() {
          final bool darkActive = themeController.isDark.value;
          return _buildMinimalIconButton(
            context,
            onTap: () => themeController.swapTheme(context),
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
              child: Icon(
                darkActive ? Remix.moon_line : Remix.sun_line,
                key: ValueKey<bool>(darkActive),
                size: 19,
                color: theme.colorScheme.onSurface,
              ),
            ),
          );
        }),
        const SizedBox(width: 4),

        // 2. Minimal Notification Bell (Khusus user sekolah yang punya NotificationController)
        if (!userController.isPublic && notificationController != null) ...[
          MenuAnchor(
            alignmentOffset: const Offset(-260, 8),
            style: MenuStyle(
              padding: WidgetStateProperty.all(EdgeInsets.zero),
              backgroundColor: WidgetStateProperty.all(theme.cardColor),
              surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
              elevation: WidgetStateProperty.all(10),
              side: WidgetStateProperty.all(BorderSide(color: borderColor)),
              shape: WidgetStateProperty.all(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
            menuChildren: [
              _buildNotificationMenu(context, notificationController, userController),
            ],
            builder: (context, controller, child) {
              return Obx(() {
                final unreadCount = notificationController.unreadCount.value;
                Widget? badge;
                if (unreadCount > 0) {
                  badge = Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.error,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.cardColor, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      unreadCount > 99 ? '99+' : "$unreadCount",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.w600,
                        height: 1,
                      ),
                    ),
                  );
                }
                return _buildMinimalIconButton(
                  context,
                  badge: badge,
                  icon: Icon(
                    Remix.notification_3_line,
                    size: 19,
                    color: theme.colorScheme.onSurface,
                  ),
                  onTap: () => controller.isOpen ? controller.close() : controller.open(),
                );
              });
            },
          ),
          const SizedBox(width: 8),
        ] else
          const SizedBox(width: 4),

        // 3. Minimal Profile Avatar Trigger
        Padding(
          padding: const EdgeInsets.only(right: 16.0),
          child: MenuAnchor(
            alignmentOffset: const Offset(-175, 8),
            style: MenuStyle(
              padding: WidgetStateProperty.all(EdgeInsets.zero),
              backgroundColor: WidgetStateProperty.all(theme.cardColor),
              surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
              elevation: WidgetStateProperty.all(10),
              side: WidgetStateProperty.all(BorderSide(color: borderColor)),
              shape: WidgetStateProperty.all(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
            menuChildren: [_buildProfileMenu(context, userController)],
            builder: (context, controller, child) {
              return Obx(() {
                final user = userController.userData.value;
                return InkWell(
                  onTap: () => controller.isOpen ? controller.close() : controller.open(),
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: borderColor, width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ImageWidget(
                          width: 26,
                          height: 26,
                          borderRadius: 13,
                          imageUrl: user?.image,
                          bgColor: AppHelper.getBgImageColor(user?.id),
                          initial: AppHelper.getInitials(user?.name),
                          initialFontSize: 9.5,
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Remix.arrow_down_s_line,
                          size: 15,
                          color: theme.hintColor,
                        ),
                      ],
                    ),
                  ),
                );
              });
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationMenu(
    BuildContext context,
    NotificationController nc,
    UserController uc,
  ) {
    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;

    return SizedBox(
      width: 320,
      child: Obx(() {
        final notifications = nc.notifications;
        final userId = uc.userData.value?.id;
        final latestNotifications = notifications.take(5).toList();
        final unreadCount = nc.unreadCount.value;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppHelper.translate('notifications').toTitleCase(),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  if (unreadCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        "$unreadCount",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: primaryColor,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (latestNotifications.isEmpty)
              Padding(
                padding: const EdgeInsets.all(36.0),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Remix.notification_off_line, size: 32, color: theme.disabledColor),
                      const SizedBox(height: 8),
                      Text(
                        AppHelper.translate("no_notifications"),
                        style: TextStyle(color: theme.disabledColor, fontSize: 12),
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
                    if (!isRead) nc.markAsRead(notification.id);
                    NotificationHelper.navigateTo(context, notification);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                    decoration: BoxDecoration(
                      color: isRead ? Colors.transparent : primaryColor.withOpacity(0.04),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: isRead ? theme.disabledColor.withOpacity(0.1) : primaryColor.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Remix.notification_3_line,
                            size: 15,
                            color: isRead ? theme.disabledColor : primaryColor,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                notification.title,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isRead ? FontWeight.w400 : FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                notification.message,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.hintColor,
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
            if (latestNotifications.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(10.0),
                child: InkWell(
                  onTap: () => AppRoutes.pushGlobalScreen(child: const NotificationsScreen()),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      AppHelper.translate('show_all').toTitleCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: primaryColor,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _buildProfileMenu(BuildContext context, UserController uc) {
    final theme = Theme.of(context);
    final currentLang = Language.languageList().firstWhere(
      (element) => Locale(element.languageCode) == context.locale,
      orElse: () => Language.languageList().first,
    );

    return SizedBox(
      width: 224,
      child: Obx(() {
        final user = uc.userData.value;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  ImageWidget(
                    width: 34,
                    height: 34,
                    borderRadius: 17,
                    imageUrl: user?.image,
                    initial: AppHelper.getInitials(user?.name),
                    bgColor: AppHelper.getBgImageColor(user?.id),
                    initialFontSize: 11,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? "Guest",
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          user?.email ?? "-",
                          style: TextStyle(fontSize: 10.5, color: theme.hintColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: theme.dividerColor.withOpacity(0.08)),
            const SizedBox(height: 4),
            _buildHoverTile(
              context,
              icon: Remix.user_line,
              title: AppHelper.translate("my_profile").toTitleCase(),
              color: theme.colorScheme.onSurface,
              onTap: () => AppRoutes.pushGlobalScreen(
                child: UserProfileScreen(userId: user?.id ?? 'xxx'),
              ),
            ),
            _buildHoverTile(
              context,
              iconWidget: Text(
                currentLang.flag,
                style: const TextStyle(fontSize: 15),
              ),
              title: currentLang.name,
              color: theme.colorScheme.onSurface,
              onTap: () => showModalBottomSheet(
                context: context,
                useRootNavigator: true,
                builder: (context) => const LanguageBottomSheet(),
              ),
            ),
            _buildHoverTile(
              context,
              icon: Remix.logout_box_r_line,
              title: AppHelper.translate("logout").toTitleCase(),
              color: theme.colorScheme.error,
              onTap: () => uc.logOut(),
            ),
            const SizedBox(height: 6),
          ],
        );
      }),
    );
  }

  Widget _buildHoverTile(
    BuildContext context, {
    IconData? icon,
    Widget? iconWidget,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        hoverColor: color.withOpacity(0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8.5),
          child: Row(
            children: [
              if (iconWidget != null) iconWidget else if (icon != null) Icon(icon, size: 17, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
