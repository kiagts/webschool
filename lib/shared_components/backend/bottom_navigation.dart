import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_nav_bar/google_nav_bar.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:badges/badges.dart' as badges;

class BottomNavigation extends StatelessWidget {
  final String currentLocation;

  const BottomNavigation({super.key, required this.currentLocation});

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();

    final navItems = [
      _NavItemData(
        icon: EvaIcons.grid,
        label: AppHelper.translate('dashboard').toTitleCase(),
        route: AppUrl.dashboard,
      ),
      _NavItemData(
        icon: EvaIcons.inbox,
        label: AppHelper.translate('classroom').toTitleCase(),
        route: AppUrl.classroom,
      ),
      _NavItemData(
        icon: EvaIcons.bookOpen,
        label: AppHelper.translate('community').toTitleCase(),
        route: AppUrl.community,
      ),
      _NavItemData(
        icon: EvaIcons.messageSquare,
        label: AppHelper.translate('forum').toTitleCase(),
        route: AppUrl.forum,
      ),
    ];

    // cari index aktif dari currentLocation
    final selectedIndex = navItems.indexWhere(
      (item) => currentLocation.startsWith(item.route),
    );

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.all(Radius.circular(100)),
          boxShadow: [
            BoxShadow(
              spreadRadius: -10,
              blurRadius: 60,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(.1),
              offset: const Offset(0, 25),
            ),
          ],
        ),
        child: Obx(
          () {
            final LearningCenterController learningCenterController = Get.find<LearningCenterController>();
            int totalNotif = learningCenterController.unreadMessages.values.fold(0, (sum, count) => sum + count);
            String notifLabel = totalNotif > 99 ? '99+' : totalNotif.toString();

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3.0, vertical: 5),
              child: GNav(
                selectedIndex: selectedIndex == -1 ? 0 : selectedIndex,
                gap: 5,
                onTabChange: (index) {
                  context.go(navItems[index].route);
                },

                tabs: navItems.map((item) {
                  int index = navItems.indexOf(item);

                  return GButton(
                    gap: 5,
                    iconActiveColor: Theme.of(context).primaryColor,
                    iconColor: themeController.isDark.value ? Colors.white70 : Colors.black,
                    textColor: Theme.of(context).primaryColor,
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(.2),
                    iconSize: 22,
                    leading: index != (selectedIndex == -1 ? 0 : selectedIndex) && index == 2 && totalNotif > 0
                        ? badges.Badge(
                            position: badges.BadgePosition.topEnd(top: -15, end: -18),
                            badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: Theme.of(context).colorScheme.error),
                            badgeContent: Text(
                              notifLabel,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                            child: Icon(item.icon, size: 22),
                          )
                        : null,
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                    icon: item.icon,
                    text: item.label,
                    textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, color: selectedIndex == index ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                  );
                }).toList(),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NavItemData {
  final IconData icon;
  final String label;
  final String route;

  _NavItemData({
    required this.icon,
    required this.label,
    required this.route,
  });
}
