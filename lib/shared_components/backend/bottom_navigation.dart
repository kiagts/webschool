import 'package:flashy_tab_bar2/flashy_tab_bar2.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart'; // Reverted to EvaIcons
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:badges/badges.dart' as badges;

class BottomNavigation extends StatelessWidget {
  final String currentLocation;

  const BottomNavigation({super.key, required this.currentLocation});

  @override
  Widget build(BuildContext context) {
    int selectedIndex = _getSelectedIndex(currentLocation);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Theme-based Colors
    final backgroundColor = isDark ? Theme.of(context).cardColor : Colors.white;
    final shadowColor = isDark ? Colors.black.withOpacity(0.3) : const Color(0xFF6A82FB).withOpacity(0.08);
    final inactiveColor = isDark ? Colors.grey.shade500 : Colors.grey.shade400;

    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 30,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: FlashyTabBar(
          selectedIndex: selectedIndex == -1 ? 0 : selectedIndex,
          showElevation: false,
          onItemSelected: (index) => _onItemTapped(context, index),
          backgroundColor: backgroundColor,
          iconSize: 24, // Keeps icons neat
          animationDuration: const Duration(milliseconds: 500),
          animationCurve: Curves.easeOutQuint,

          items: [
            // 1. DASHBOARD
            FlashyTabBarItem(
              icon: Icon(selectedIndex == 0 ? EvaIcons.grid : EvaIcons.gridOutline),
              title: Text(
                AppHelper.translate('dashboard').toTitleCase(),
                style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Urbanist'),
              ),
              activeColor: const Color(0xFF6A82FB), // Royal Blue
              inactiveColor: inactiveColor,
            ),

            // 2. CLASSROOM
            FlashyTabBarItem(
              icon: Icon(selectedIndex == 1 ? EvaIcons.bookOpen : EvaIcons.bookOpenOutline),
              title: Text(
                AppHelper.translate('classroom').toTitleCase(),
                style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Urbanist'),
              ),
              activeColor: const Color(0xFF00B4DB), // Cyan
              inactiveColor: inactiveColor,
            ),

            // 3. COMMUNITY (With Badge)
            FlashyTabBarItem(
              icon: _buildBadgeIcon(
                context,
                selectedIndex == 2 ? EvaIcons.people : EvaIcons.peopleOutline,
              ),
              title: Text(
                AppHelper.translate('community').toTitleCase(),
                style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Urbanist'),
              ),
              activeColor: const Color(0xFF11998e), // Teal
              inactiveColor: inactiveColor,
            ),

            // 4. FORUM
            FlashyTabBarItem(
              icon: Icon(selectedIndex == 3 ? EvaIcons.messageSquare : EvaIcons.messageSquareOutline),
              title: Text(
                AppHelper.translate('forum').toTitleCase(),
                style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Urbanist'),
              ),
              activeColor: const Color(0xFFFC5C7D), // Pink
              inactiveColor: inactiveColor,
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the icon with an optional notification badge
  Widget _buildBadgeIcon(BuildContext context, IconData icon) {
    // Basic Icon
    final iconWidget = Icon(icon);

    if (!Get.isRegistered<LearningCenterController>()) {
      return iconWidget;
    }

    final controller = Get.find<LearningCenterController>();

    return Obx(() {
      final int totalNotif = controller.unreadMessages.values.fold(0, (sum, count) => sum + count);

      if (totalNotif == 0) {
        return iconWidget;
      }

      return badges.Badge(
        position: badges.BadgePosition.topEnd(top: -10, end: -8),
        badgeAnimation: const badges.BadgeAnimation.scale(
          animationDuration: Duration(milliseconds: 200),
          curve: Curves.fastOutSlowIn,
        ),
        badgeStyle: badges.BadgeStyle(
          badgeColor: const Color(0xFFFF5E62),
          padding: const EdgeInsets.all(5),
          elevation: 0,
          borderSide: BorderSide(color: Theme.of(context).cardColor, width: 2),
        ),
        badgeContent: Text(
          totalNotif > 99 ? '99+' : totalNotif.toString(),
          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
        ),
        child: iconWidget,
      );
    });
  }

  int _getSelectedIndex(String location) {
    if (location.startsWith(AppUrl.dashboard)) return 0;
    if (location.startsWith(AppUrl.classroom)) return 1;
    if (location.startsWith(AppUrl.community)) return 2;
    if (location.startsWith(AppUrl.forum)) return 3;
    return 0;
  }

  void _onItemTapped(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go(AppUrl.dashboard);
        break;
      case 1:
        context.go(AppUrl.classroom);
        break;
      case 2:
        context.go(AppUrl.community);
        break;
      case 3:
        context.go(AppUrl.forum);
        break;
    }
  }
}
