import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_nav_bar/google_nav_bar.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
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
    final shadowColor = isDark ? Colors.black.withOpacity(0.3) : Colors.black.withOpacity(0.1);
    final inactiveColor = isDark ? Colors.grey.shade500 : Colors.grey.shade600;

    // Define Icon Size Here for consistency
    const double myIconSize = 20.0;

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
        'activeIcon': EvaIcons.inbox,
        'icon': EvaIcons.inboxOutline,
        'color': const Color(0xFF00B4DB), // Cyan
      },
      {
        'label': 'community',
        'route': AppUrl.community,
        'activeIcon': EvaIcons.bookOpen,
        'icon': EvaIcons.bookOpenOutline,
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

    // 3. Filter Items (Exclude Community & Classroom for Staff, Exclude Community for Parents)
    final displayItems = allNavItems.where((item) {
      if (item['label'] == 'community' && (role == 'parent' || role == 'staff')) {
        return false;
      }
      if (item['label'] == 'classroom' && role == 'staff') {
        return false;
      }
      return true;
    }).toList();

    // 4. Calculate Selected Index
    int selectedIndex = displayItems.indexWhere((item) => currentLocation.startsWith(item['route']));
    if (selectedIndex == -1) selectedIndex = 0;

    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        boxShadow: [
          BoxShadow(
            blurRadius: 20,
            color: shadowColor,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          // Compact outer padding
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: GNav(
            rippleColor: Colors.grey[300]!,
            hoverColor: Colors.grey[100]!,
            gap: 6,
            activeColor: Colors.white,

            // REDUCED: Global icon size set to 20
            iconSize: myIconSize,
            mainAxisAlignment: MainAxisAlignment.spaceAround,

            // Compact pill padding
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),

            duration: const Duration(milliseconds: 400),
            tabBackgroundColor: Colors.grey[100]!,
            color: inactiveColor,

            selectedIndex: selectedIndex,
            onTabChange: (index) => context.go(displayItems[index]['route']),

            tabs: displayItems.asMap().entries.map((entry) {
              final int index = entry.key;
              final Map<String, dynamic> item = entry.value;
              final bool isSelected = index == selectedIndex;
              final Color itemColor = item['color'];

              // Logic to fix Black Icon:
              final Color currentIconColor = isSelected ? itemColor : inactiveColor;

              Widget? leadingWidget;

              // Pass the size and color to the badge helper
              if (item['label'] == 'community') {
                leadingWidget = _buildBadgeIcon(
                  context,
                  isSelected ? item['activeIcon'] : item['icon'],
                  currentIconColor,
                  myIconSize, // Passing the smaller size
                );
              }

              return GButton(
                icon: isSelected ? item['activeIcon'] : item['icon'],
                leading: leadingWidget,
                text: AppHelper.translate(item['label']).toTitleCase(),
                textStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Urbanist',
                  fontSize: 12,
                  color: itemColor,
                ),
                backgroundColor: itemColor.withOpacity(0.1),
                iconActiveColor: itemColor,
                textColor: itemColor,
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  /// Builds the icon with an optional notification badge
  Widget _buildBadgeIcon(BuildContext context, IconData icon, Color color, double size) {
    // Apply size and color here manually since GNav doesn't control the 'leading' widget
    final iconWidget = Icon(icon, color: color, size: size);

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
          padding: const EdgeInsets.all(4), // Slightly smaller padding for smaller icon
          elevation: 0,
          borderSide: BorderSide(color: Theme.of(context).cardColor, width: 2),
        ),
        badgeContent: Text(
          totalNotif > 99 ? '99+' : totalNotif.toString(),
          style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900),
        ),
        child: iconWidget,
      );
    });
  }
}
