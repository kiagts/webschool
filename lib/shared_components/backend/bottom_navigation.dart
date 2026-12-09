// bottom_navigation.dart
import 'package:badges/badges.dart' as badges;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class BottomNavigation extends StatelessWidget {
  final String currentLocation;

  const BottomNavigation({super.key, required this.currentLocation});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final Color backgroundColor = isDark ? theme.cardColor : Colors.white;
    final Color borderColor = isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05);
    final Color activeColor = theme.primaryColor;
    final Color inactiveColor = isDark ? Colors.grey.shade500 : Colors.grey.shade400;

    String? role;
    bool isPublic = false;
    if (Get.isRegistered<UserController>()) {
      final userCtrl = Get.find<UserController>();
      role = userCtrl.userData.value?.role;
      isPublic = userCtrl.isPublic;
    }

    final List<Map<String, dynamic>> allNavItems = [
      {
        'label': 'dashboard',
        'route': AppUrl.dashboard,
        'activeIcon': Remix.home_5_fill,
        'icon': Remix.home_5_line,
      },
      {
        'label': 'classroom',
        'route': AppUrl.classroom,
        'activeIcon': Remix.inbox_2_fill,
        'icon': Remix.inbox_2_line,
      },
      {
        'label': 'explore', // 🌟 TEPAT DI TENGAH
        'route': AppUrl.explore,
        'activeIcon': Remix.global_fill,
        'icon': Remix.global_line,
      },
      {
        'label': 'community',
        'route': AppUrl.community,
        'activeIcon': Remix.bubble_chart_fill,
        'icon': Remix.bubble_chart_line,
      },
      {
        'label': 'forum',
        'route': AppUrl.forum,
        'activeIcon': Remix.stack_overflow_fill,
        'icon': Remix.stack_overflow_line,
      },
    ];

    final displayItems = allNavItems.where((item) {
      if (isPublic) {
        return item['label'] == 'dashboard' || item['label'] == 'explore' || item['label'] == 'forum';
      }
      if (item['label'] == 'community' && (role == 'parent' || role == 'staff')) {
        return false;
      }
      if (item['label'] == 'classroom' && role == 'staff') {
        return false;
      }
      return true;
    }).toList();

    int selectedIndex = displayItems.indexWhere(
      (item) => currentLocation.startsWith(item['route'] as String),
    );
    if (selectedIndex == -1) selectedIndex = 0;

    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(top: BorderSide(color: borderColor, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: displayItems.asMap().entries.map((entry) {
              final int index = entry.key;
              final Map<String, dynamic> item = entry.value;
              final bool isSelected = index == selectedIndex;
              final Color currentColor = isSelected ? activeColor : inactiveColor;
              const double iconSize = 20.0;

              Widget iconWidget = AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: child,
                ),
                child: Icon(
                  isSelected ? (item['activeIcon'] as IconData) : (item['icon'] as IconData),
                  key: ValueKey<bool>(isSelected),
                  color: currentColor,
                  size: iconSize,
                ),
              );

              if (item['label'] == 'community') {
                iconWidget = _buildBadgeIcon(context, iconWidget);
              }

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (!isSelected) {
                      HapticFeedback.selectionClick();
                      context.go(item['route'] as String);
                    }
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      iconWidget,
                      const SizedBox(height: 4),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        style: TextStyle(
                          fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                          fontSize: 11,
                          color: currentColor,
                        ),
                        child: Text(
                          AppHelper.translate(item['label'] as String).toTitleCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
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

  Widget _buildBadgeIcon(BuildContext context, Widget iconWidget) {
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
          curve: Curves.easeOut,
        ),
        badgeStyle: badges.BadgeStyle(
          badgeColor: const Color(0xFFFF5E62),
          padding: const EdgeInsets.all(3.5),
          elevation: 0,
          borderSide: BorderSide(color: Theme.of(context).cardColor, width: 1.5),
        ),
        badgeContent: Text(
          totalNotif > 99 ? '99+' : totalNotif.toString(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 7,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: iconWidget,
      );
    });
  }
}
