import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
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

    final backgroundColor = isDark ? Theme.of(context).cardColor : Colors.white;
    final shadowColor = isDark ? Colors.black.withOpacity(0.2) : Colors.black.withOpacity(0.04);

    // Warna aktif diambil dari tema utama, warna inaktif menggunakan abu-abu
    final activeColor = Theme.of(context).primaryColor;
    final inactiveColor = isDark ? Colors.grey.shade500 : Colors.grey.shade400;

    // 1. Get User Role
    String? role;
    if (Get.isRegistered<UserController>()) {
      role = Get.find<UserController>().userData.value?.role;
    }

    // 2. Define All Navigation Items Data (Warna individual dihapus)
    final List<Map<String, dynamic>> allNavItems = [
      {
        'label': 'dashboard',
        'route': AppUrl.dashboard,
        'activeIcon': Remix.home_5_line,
        'icon': Remix.home_5_line,
      },
      {
        'label': 'classroom',
        'route': AppUrl.classroom,
        'activeIcon': Remix.inbox_2_line,
        'icon': Remix.inbox_2_line,
      },
      {
        'label': 'community',
        'route': AppUrl.community,
        'activeIcon': Remix.group_line,
        'icon': Remix.group_line,
      },
      {
        'label': 'forum',
        'route': AppUrl.forum,
        'activeIcon': Remix.stack_overflow_line,
        'icon': Remix.stack_overflow_line,
      },
    ];

    // 3. Filter Items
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
        border: Border(top: BorderSide(color: shadowColor)),
        // boxShadow: [
        //   BoxShadow(
        //     color: shadowColor,
        //     blurRadius: 5,
        //     offset: const Offset(0, -2),
        //   ),
        // ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4), // Padding disesuaikan agar tidak terlalu padat
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: displayItems.asMap().entries.map((entry) {
              final int index = entry.key;
              final Map<String, dynamic> item = entry.value;
              final bool isSelected = index == selectedIndex;

              final Color currentColor = isSelected ? activeColor : inactiveColor;
              const double iconSize = 20.0; // Ukuran ikon statis untuk kondisi aktif & inaktif

              Widget iconWidget;

              if (item['label'] == 'community') {
                iconWidget = _buildBadgeIcon(
                  context,
                  isSelected ? item['activeIcon'] : item['icon'],
                  currentColor,
                  iconSize,
                );
              } else {
                iconWidget = Icon(
                  isSelected ? item['activeIcon'] : item['icon'],
                  color: currentColor,
                  size: iconSize,
                );
              }

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (!isSelected) {
                      context.go(item['route']);
                    }
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      iconWidget,
                      const SizedBox(height: 4), // Spacing tambahan antara ikon dan label
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        style: TextStyle(
                          fontWeight: FontWeight.w400,
                          fontSize: 10,
                          color: currentColor,
                        ),
                        child: Text(AppHelper.translate(item['label']).toTitleCase()),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  /// Builds the icon with an optional notification badge
  Widget _buildBadgeIcon(BuildContext context, IconData icon, Color color, double size) {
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
        position: badges.BadgePosition.topEnd(top: -6, end: -6),
        badgeAnimation: const badges.BadgeAnimation.scale(
          animationDuration: Duration(milliseconds: 200),
          curve: Curves.fastOutSlowIn,
        ),
        badgeStyle: badges.BadgeStyle(
          badgeColor: const Color(0xFFFF5E62),
          padding: const EdgeInsets.all(3.5),
          elevation: 0,
          borderSide: BorderSide(color: Theme.of(context).cardColor, width: 1.5),
        ),
        badgeContent: Text(
          totalNotif > 99 ? '99+' : totalNotif.toString(),
          style: const TextStyle(color: Colors.white, fontSize: 7, fontWeight: FontWeight.w900),
        ),
        child: iconWidget,
      );
    });
  }
}
