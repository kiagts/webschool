// backend_appbar.dart
import 'dart:ui';
import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/language/language.dart';
import 'package:skulhub/config/language/language_bottomsheet.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/notification_controller.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/notification_screen.dart';
import 'package:skulhub/features/backend/user/views/user_account_screen.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/notification_helper.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

class BackendAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BackendAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(56);

  // Ditambahkan parameter iconSize dan padding agar tombol drawer bisa diperbesar secara fleksibel
  Widget _buildSoftIconButton(
    BuildContext context, {
    required IconData icon,
    required VoidCallback onTap,
    Widget? badge,
    double iconSize = 18,
    EdgeInsetsGeometry padding = const EdgeInsets.all(8),
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Menggunakan warna onSurface untuk ikon agar lebih kontras dan tegas
    final iconColor = Theme.of(context).colorScheme.onSurface;

    final button = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isDark ? Colors.white10 : Colors.transparent, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, color: iconColor, size: iconSize), // Menggunakan iconColor & iconSize kustom
      ),
    );

    if (badge != null) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          button,
          Positioned(right: -2, top: -2, child: badge),
        ],
      );
    }
    return button;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final globalController = Get.find<GlobalController>();
    final userController = Get.find<UserController>();
    final notificationController = Get.find<NotificationController>();
    final institutionSetting = Get.find<InstitutionSettingController>();
    final primaryColor = Theme.of(context).primaryColor;

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: ResponsiveBuilder.isDesktop(context) ? 20 : 0,
      leadingWidth: ResponsiveBuilder.isDesktop(context) ? 0 : 60,

      // Tombol Menu Mobile diperbesar (iconSize: 22 dan padding disesuaikan)
      leading: !ResponsiveBuilder.isDesktop(context)
          ? Padding(
              padding: const EdgeInsets.only(left: 16.0, top: 6, bottom: 6),
              child: _buildSoftIconButton(
                context,
                icon: EvaIcons.menu,
                iconSize: 22, // Ukuran ikon diperbesar dari 18 ke 22
                padding: const EdgeInsets.all(6), // Padding diperkecil agar pas dengan tinggi AppBar 56
                onTap: globalController.toggleDrawer,
              ),
            )
          : null,

      title: Obx(() {
        final logoUrl = institutionSetting.schoolSetting.value?.logo;
        return Row(
          children: [
            if (ResponsiveBuilder.isDesktop(context)) const SizedBox(width: 4),
            if (!ResponsiveBuilder.isDesktop(context)) const SizedBox(width: 8),
            (logoUrl != null && logoUrl.isNotEmpty) ? ImageWidget(imageUrl: logoUrl, height: 40) : Icon(EvaIcons.briefcaseOutline, color: primaryColor, size: 18),
          ],
        );
      }),

      // Efek Glassmorphism dengan Bayangan Tegas berbasis onSurface
      flexibleSpace: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              // Menggunakan onSurface dinamis agar shadow terlihat natural di Dark & Light mode
              color: Theme.of(context).colorScheme.onSurface.withOpacity(isDark ? 0.12 : 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4), // Arah bayangan ke bawah
            ),
          ],
        ),
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              color: Theme.of(context).cardColor.withOpacity(0.75),
            ),
          ),
        ),
      ),

      actions: [
        // Theme Toggler menggunakan warna onSurface dari fungsi pembantu
        Obx(() {
          final themeController = Get.find<ThemeController>();
          return _buildSoftIconButton(
            context,
            icon: themeController.isDark.value ? EvaIcons.moon : EvaIcons.sun,
            onTap: () => themeController.swapTheme(context),
          );
        }),
        const SizedBox(width: 6),

        // Notification Anchor
        MenuAnchor(
          alignmentOffset: const Offset(-140, 10),
          style: MenuStyle(
            padding: WidgetStateProperty.all(EdgeInsets.zero),
            backgroundColor: WidgetStateProperty.all(Theme.of(context).cardColor),
            elevation: WidgetStateProperty.all(10),
            shape: WidgetStateProperty.all(RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          ),
          menuChildren: [_buildNotificationMenu(context, notificationController, userController)],
          builder: (context, controller, child) {
            return Obx(() {
              final unreadCount = notificationController.unreadCount.value;
              Widget? badge;
              if (unreadCount > 0) {
                badge = Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.error, shape: BoxShape.circle),
                  child: Text(
                    "$unreadCount",
                    style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                  ),
                );
              }
              return _buildSoftIconButton(
                context,
                icon: EvaIcons.bellOutline,
                badge: badge,
                onTap: () => controller.isOpen ? controller.close() : controller.open(),
              );
            });
          },
        ),
        const SizedBox(width: 10),

        // Profile Menu Anchor
        Padding(
          padding: const EdgeInsets.only(right: 16.0),
          child: MenuAnchor(
            alignmentOffset: const Offset(-160, 10),
            style: MenuStyle(
              padding: WidgetStateProperty.all(EdgeInsets.zero),
              backgroundColor: WidgetStateProperty.all(Theme.of(context).cardColor),
              elevation: WidgetStateProperty.all(10),
              shape: WidgetStateProperty.all(RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            ),
            menuChildren: [_buildProfileMenu(context, userController)],
            builder: (context, controller, child) {
              return Obx(() {
                final user = userController.userData.value;
                return InkWell(
                  onTap: () => controller.isOpen ? controller.close() : controller.open(),
                  borderRadius: BorderRadius.circular(30),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: isDark ? Colors.white10 : Colors.transparent, width: 1.5),
                      boxShadow: [BoxShadow(color: primaryColor.withOpacity(0.05), blurRadius: 6, offset: const Offset(0, 2))],
                    ),
                    child: Row(
                      children: [
                        ImageWidget(
                          width: 26,
                          height: 26,
                          borderRadius: 26,
                          imageUrl: user?.image,
                          initial: AppHelper.getInitials(user?.name),
                        ),
                        const SizedBox(width: 4),
                        Icon(EvaIcons.chevronDown, size: 16, color: Theme.of(context).disabledColor),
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

  // 2. Logika Notifikasi yang Direstorasi & Tanpa Divider
  Widget _buildNotificationMenu(BuildContext context, NotificationController nc, UserController uc) {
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
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppHelper.translate('notifications').toTitleCase(),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).primaryColor,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // List Notifications
            if (latestNotifications.isEmpty)
              Padding(
                padding: const EdgeInsets.all(40.0),
                child: Center(
                  child: Column(
                    children: [
                      Icon(EvaIcons.bellOffOutline, size: 36, color: Theme.of(context).disabledColor),
                      const SizedBox(height: 10),
                      Text(
                        'No notifications',
                        style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12),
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
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.04),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: isRead ? Colors.transparent : Theme.of(context).primaryColor.withOpacity(0.04),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isRead ? Theme.of(context).disabledColor.withOpacity(0.1) : Theme.of(context).primaryColor.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            EvaIcons.bellOutline,
                            size: 16,
                            color: isRead ? Theme.of(context).disabledColor : Theme.of(context).primaryColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                notification.title,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                notification.message,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.8),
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

            // Footer (Show All)
            if (latestNotifications.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: InkWell(
                  onTap: () => AppRoutes.pushGlobalScreen(child: const NotificationsScreen()),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      AppHelper.translate('show_all').toTitleCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).primaryColor,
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

  // 3. Profile Menu Tanpa Divider
  Widget _buildProfileMenu(BuildContext context, UserController uc) {
    final user = uc.userData.value;
    return SizedBox(
      width: 220,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                ImageWidget(width: 36, height: 36, borderRadius: 36, imageUrl: user?.image, initial: AppHelper.getInitials(user?.name)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.name ?? "Guest", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), maxLines: 1),
                      Text(user?.email ?? "-", style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor), maxLines: 1),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Mengganti Divider kasar dengan Spacing yang mulus
          const SizedBox(height: 4),

          // Menu: My Profile
          _buildHoverTile(
            context,
            icon: EvaIcons.personOutline,
            title: "My Profile",
            color: Theme.of(context).colorScheme.onSurface,
            onTap: () => AppRoutes.pushGlobalScreen(child: UserAccountScreen()),
          ),

          // Menu: Language Picker
          _buildHoverTile(
            context,
            iconWidget: Text(
              Language.languageList().firstWhere((element) => Locale(element.languageCode) == context.locale).flag,
              style: const TextStyle(fontSize: 16),
            ),
            title: Language.languageList().firstWhere((element) => Locale(element.languageCode) == context.locale).name,
            color: Theme.of(context).colorScheme.onSurface,
            onTap: () => showModalBottomSheet(
              context: context,
              useRootNavigator: true,
              builder: (context) => const LanguageBottomSheet(),
            ),
          ),

          // Menu: Logout
          _buildHoverTile(
            context,
            icon: EvaIcons.logOutOutline,
            title: "Logout",
            color: Theme.of(context).colorScheme.error,
            onTap: () => uc.logOut(),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // Custom widget diperbarui agar bisa menerima 'iconWidget' (untuk emoji bendera) atau 'icon' biasa
  Widget _buildHoverTile(BuildContext context, {IconData? icon, Widget? iconWidget, required String title, required Color color, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        hoverColor: color.withOpacity(0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              if (iconWidget != null) iconWidget else if (icon != null) Icon(icon, size: 18, color: color),

              const SizedBox(width: 12),
              Text(
                title,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
