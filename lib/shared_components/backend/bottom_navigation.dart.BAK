import 'package:flashy_tab_bar2/flashy_tab_bar2.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart'; // Added User Controller
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:badges/badges.dart' as badges;

class BottomNavigation extends StatelessWidget {
  final String currentLocation;

  const BottomNavigation({super.key, required this.currentLocation});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Theme-based Colors
    final backgroundColor = isDark ? Theme.of(context).cardColor : Colors.white;
    final shadowColor = isDark ? Colors.black.withOpacity(0.3) : const Color(0xFF6A82FB).withOpacity(0.08);
    final inactiveColor = isDark ? Colors.grey.shade500 : Colors.grey.shade400;

    // 1. Get User Role
    String? role;
    if (Get.isRegistered<UserController>()) {
      role = Get.find<UserController>().userData.value?.role;
    }

    // 2. Define All Navigation Items Data
    final List<Map<String, dynamic>> allNavItems = [
      {
        'label': 'dashboard',
        'route': AppUrl.dashboard,
        'activeIcon': EvaIcons.grid,
        'icon': EvaIcons.gridOutline,
        'color': const Color(0xFF6A82FB), // Royal Blue
      },
      {
        'label': 'classroom',
        'route': AppUrl.classroom,
        'activeIcon': EvaIcons.bookOpen,
        'icon': EvaIcons.bookOpenOutline,
        'color': const Color(0xFF00B4DB), // Cyan
      },
      {
        'label': 'community',
        'route': AppUrl.community,
        'activeIcon': EvaIcons.people,
        'icon': EvaIcons.peopleOutline,
        'color': const Color(0xFF11998e), // Teal
      },
      {
        'label': 'forum',
        'route': AppUrl.forum,
        'activeIcon': EvaIcons.messageSquare,
        'icon': EvaIcons.messageSquareOutline,
        'color': const Color(0xFFFC5C7D), // Pink
      },
    ];

    // 3. Filter Items (Exclude Community for Parents)
    final displayItems = allNavItems.where((item) {
      if (item['label'] == 'community' && role == 'parent') {
        return false;
      }
      return true;
    }).toList();

    // 4. Calculate Selected Index based on filtered list
    int selectedIndex = displayItems.indexWhere((item) => currentLocation.startsWith(item['route']));
    if (selectedIndex == -1) selectedIndex = 0; // Default to first item (Dashboard)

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
      child: FlashyTabBar(
        selectedIndex: selectedIndex,
        showElevation: false,
        onItemSelected: (index) => context.go(displayItems[index]['route']),
        backgroundColor: backgroundColor,
        iconSize: 20,
        animationDuration: const Duration(milliseconds: 500),
        animationCurve: Curves.easeOutQuint,
        height: 55,
        // 5. Generate Tab Items dynamically
        items: displayItems.asMap().entries.map((entry) {
          final int index = entry.key;
          final Map<String, dynamic> item = entry.value;
          final bool isSelected = index == selectedIndex;

          Widget iconWidget;

          // Special handling for Community Badge
          if (item['label'] == 'community') {
            iconWidget = _buildBadgeIcon(
              context,
              isSelected ? item['activeIcon'] : item['icon'],
            );
          } else {
            iconWidget = Icon(isSelected ? item['activeIcon'] : item['icon']);
          }

          return FlashyTabBarItem(
            icon: iconWidget,
            title: Text(
              AppHelper.translate(item['label']).toTitleCase(),
              style: const TextStyle(fontWeight: FontWeight.w600, fontFamily: 'Urbanist', fontSize: 12),
            ),
            activeColor: item['color'],
            inactiveColor: inactiveColor,
          );
        }).toList(),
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
}
