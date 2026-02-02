import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'sidebar_header.dart';

// --- DATA MODEL ---
class _NavItemData {
  final IconData activeIcon;
  final IconData icon;
  final String label;
  final String route;
  final int? totalNotif;

  _NavItemData({
    required this.activeIcon,
    required this.icon,
    required this.label,
    required this.route,
    this.totalNotif,
  });
}

// --- SIDEBAR WIDGET ---
class Sidebar extends StatelessWidget {
  final String currentLocation;
  final bool insideDrawer;

  Sidebar({super.key, required this.currentLocation, this.insideDrawer = false});

  final SidebarController c = Get.put(SidebarController());
  final Rxn<UserModel> user = Get.find<UserController>().userData;

  // Standard Navigation Items
  final List<_NavItemData> navItems = [
    _NavItemData(
      activeIcon: EvaIcons.grid,
      icon: EvaIcons.gridOutline,
      label: "dashboard",
      route: AppUrl.dashboard,
    ),
    // Re-added 'events' as in your original file if needed, or 'schedule'
    // _NavItemData(
    //   activeIcon: EvaIcons.calendar,
    //   icon: EvaIcons.calendarOutline,
    //   label: "events",
    //   route: AppUrl.event,
    // ),
    _NavItemData(
      activeIcon: EvaIcons.inbox,
      icon: EvaIcons.inboxOutline,
      label: "classroom",
      route: AppUrl.classroom,
    ),
    _NavItemData(
      activeIcon: EvaIcons.bookOpen,
      icon: EvaIcons.bookOpenOutline,
      label: "community",
      route: AppUrl.community,
    ),
    _NavItemData(
      activeIcon: EvaIcons.messageSquare,
      icon: EvaIcons.messageSquareOutline,
      label: "forum",
      route: AppUrl.forum,
    ),
    // --- NEW ITEM ADDED HERE ---
    _NavItemData(
      activeIcon: EvaIcons.fileText,
      icon: EvaIcons.fileTextOutline,
      label: "online_exam",
      route: AppUrl.onlineExamEvent,
    ),
    // ---------------------------
    _NavItemData(
      activeIcon: EvaIcons.creditCard,
      icon: EvaIcons.creditCardOutline,
      label: "billing_payment",
      route: AppUrl.billing,
    ),
    _NavItemData(
      activeIcon: EvaIcons.questionMarkCircle,
      icon: EvaIcons.questionMarkCircleOutline,
      label: "support",
      route: AppUrl.support,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    // Sync active state on build
    c.syncWithRoute(currentLocation);

    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: insideDrawer ? null : Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
        borderRadius: BorderRadius.circular(kBorderRadius),
        boxShadow: insideDrawer
            ? []
            : [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.05),
                  blurRadius: 20,
                  offset: const Offset(5, 0),
                ),
              ],
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Header Area
            Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: const SidebarHeader(),
            ),

            // Divider with gradient fade
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.grey.withOpacity(0.05), Colors.grey.withOpacity(0.2), Colors.grey.withOpacity(0.05)],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Scrollable Menu
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Obx(() {
                  final role = user.value?.role;
                  final isAdmin = role == 'admin';
                  final isTeacher = role == 'teacher';
                  // final isStudent = role == 'student';

                  // --- COUNT LOGIC (Learning Center) ---
                  int notifCount = 0;
                  if (Get.isRegistered<LearningCenterController>()) {
                    final lc = Get.find<LearningCenterController>();
                    notifCount = lc.unreadMessages.values.fold(0, (sum, count) => sum + count);
                  }

                  // Create a local list to modify notification counts without mutating final
                  List<_NavItemData> displayItems = List.from(navItems);

                  // --- FILTER LOGIC ---

                  // 1. Remove 'community' if role is NOT admin, teacher, OR student
                  if (role != 'admin' && role != 'teacher' && role != 'student') {
                    displayItems.removeWhere((item) => item.label == 'community');
                  }

                  // 2. Remove 'billing' if role IS teacher
                  if (isTeacher) {
                    displayItems.removeWhere((item) => item.label == 'billing_payment');
                  }

                  // Update 'community' item with notifications if it still exists in the list
                  final commIndex = displayItems.indexWhere((item) => item.label == 'community');
                  if (commIndex != -1 && notifCount > 0) {
                    displayItems[commIndex] = _NavItemData(
                      activeIcon: displayItems[commIndex].activeIcon,
                      icon: displayItems[commIndex].icon,
                      label: displayItems[commIndex].label,
                      route: displayItems[commIndex].route,
                      totalNotif: notifCount,
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Main Menu Label
                      _buildSectionLabel("MAIN MENU"),

                      // Main Nav Items
                      ...displayItems.asMap().entries.map((entry) {
                        return _buildAnimatedNavItem(
                          context: context,
                          item: entry.value,
                          isSelected: currentLocation.startsWith(entry.value.route),
                          onTap: () {
                            c.selectMenu(entry.key);
                            _navigate(context, entry.value.route);
                          },
                        );
                      }).toList(),

                      // Admin / Management Section
                      if (isAdmin || isTeacher) ...[
                        const SizedBox(height: 24),
                        _buildSectionLabel("MANAGEMENT"),

                        _buildAdminDropdown(context, isAdmin, isTeacher),
                      ],

                      const SizedBox(height: 40),
                    ],
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigate(BuildContext context, String route) {
    if (insideDrawer) {
      final GlobalController globalController = Get.find<GlobalController>();
      globalController.toggleDrawer();
    }
    context.go(route);
  }

  Widget _buildSectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, bottom: 8, top: 8),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.grey.shade400,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  // --- Animated Nav Item ---
  Widget _buildAnimatedNavItem({
    required BuildContext context,
    required _NavItemData item,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          hoverColor: const Color(0xFF6A82FB).withOpacity(0.05),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF6A82FB) : Colors.transparent, // Primary Color
              borderRadius: BorderRadius.circular(12),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: const Color(0xFF6A82FB).withOpacity(0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : [],
            ),
            child: Row(
              children: [
                Icon(
                  isSelected ? item.activeIcon : item.icon,
                  color: isSelected ? Colors.white : Colors.grey.shade500,
                  size: 20,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    AppHelper.translate(item.label).toTitleCase(),
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.grey.shade700,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                ),
                if ((item.totalNotif ?? 0) > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.white.withOpacity(0.2) : Theme.of(context).colorScheme.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      (item.totalNotif! > 99) ? '99+' : item.totalNotif.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- Admin Dropdown ---
  Widget _buildAdminDropdown(BuildContext context, bool isAdmin, bool isTeacher) {
    // Check if any admin route is active to expand automatically
    final adminRoutes = [
      AppUrl.learningManagement,
      AppUrl.onlineExamManagement,
      AppUrl.academyManagement,
      AppUrl.contentManagement,
      AppUrl.financeManagement,
      AppUrl.frontedSetting,
      AppUrl.setting,
    ];

    if (adminRoutes.any((r) => currentLocation.startsWith(r))) {
      c.isAdminExpanded.value = true;
    }

    return Column(
      children: [
        // Header
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: c.toggleAdmin,
            borderRadius: BorderRadius.circular(12),
            child: Obx(
              () => Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.isAdminExpanded.value ? const Color(0xFF6A82FB).withOpacity(0.3) : Colors.transparent),
                  color: c.isAdminExpanded.value ? const Color(0xFF6A82FB).withOpacity(0.05) : Colors.transparent,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: c.isAdminExpanded.value ? const Color(0xFF6A82FB) : Colors.grey.shade200,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        EvaIcons.shieldOutline,
                        size: 14,
                        color: c.isAdminExpanded.value ? Colors.white : Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        AppHelper.translate("management").toTitleCase(),
                        style: TextStyle(
                          color: c.isAdminExpanded.value ? const Color(0xFF6A82FB) : Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Icon(
                      c.isAdminExpanded.value ? EvaIcons.chevronUp : EvaIcons.chevronDown,
                      color: Colors.grey.shade500,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Children (Animated Size)
        Obx(
          () => AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: c.isAdminExpanded.value
                ? Container(
                    margin: const EdgeInsets.only(top: 8, left: 12), // Indent children
                    padding: const EdgeInsets.only(left: 12),
                    decoration: BoxDecoration(
                      border: Border(left: BorderSide(color: Colors.grey.shade200, width: 2)),
                    ),
                    child: Column(
                      children: [
                        // Items for Both or Teachers
                        _buildSubMenuItem(context, "learning_management", EvaIcons.archiveOutline, AppUrl.learningManagement),

                        // Items for Admin Only
                        if (isAdmin) ...[
                          _buildSubMenuItem(context, "online_exam_management", EvaIcons.monitorOutline, AppUrl.onlineExamManagement),
                          _buildSubMenuItem(context, "academy_management", EvaIcons.briefcaseOutline, AppUrl.academyManagement),
                          _buildSubMenuItem(context, "content_management", EvaIcons.layersOutline, AppUrl.contentManagement),
                          _buildSubMenuItem(context, "finance_management", EvaIcons.creditCardOutline, AppUrl.financeManagement),
                          _buildSubMenuItem(context, "fronted_management", EvaIcons.browserOutline, AppUrl.frontedSetting),
                          _buildSubMenuItem(context, "school_setting", EvaIcons.settingsOutline, AppUrl.setting),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  Widget _buildSubMenuItem(BuildContext context, String label, IconData icon, String route) {
    bool isSelected = currentLocation.startsWith(route);

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _navigate(context, route),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF6A82FB).withOpacity(0.1) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: isSelected ? const Color(0xFF6A82FB) : Colors.grey.shade500),
                const SizedBox(width: 12),
                Text(
                  AppHelper.translate(label).toTitleCase(),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? const Color(0xFF6A82FB) : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- CONTROLLER ---
class SidebarController extends GetxController {
  var selectedIndex = 0.obs;
  var isAdminExpanded = false.obs;

  @override
  void onInit() {
    super.onInit();
    syncWithRoute(Get.currentRoute);
  }

  void selectMenu(int index) {
    selectedIndex.value = index;
  }

  void toggleAdmin() {
    isAdminExpanded.value = !isAdminExpanded.value;
  }

  void syncWithRoute(String location) {
    if (location.startsWith(AppUrl.dashboard)) {
      selectedIndex.value = 0;
    } else if (location.startsWith(AppUrl.event)) {
      selectedIndex.value = 1;
    } else if (location.startsWith(AppUrl.classroom)) {
      selectedIndex.value = 2;
    } else if (location.startsWith(AppUrl.community)) {
      selectedIndex.value = 3;
    } else if (location.startsWith(AppUrl.forum)) {
      selectedIndex.value = 4;
    } else if (location.startsWith(AppUrl.onlineExamEvent)) {
      // --- UPDATE INDEX LOGIC HERE ---
      // This index should correspond to the visual order in the sidebar
      selectedIndex.value = 5;
    } else if (location.startsWith(AppUrl.billing)) {
      selectedIndex.value = 6;
    } else if (location.startsWith(AppUrl.support)) {
      selectedIndex.value = 7;
    } else if (location.startsWith(AppUrl.onlineExamManagement)) {
      // Management items usually don't rely on selectedIndex for main menu highlighting,
      // but if you have a specific index for them, set it here.
      selectedIndex.value = 8;
    } else if (location.startsWith(AppUrl.academyManagement)) {
      selectedIndex.value = 9;
    } else if (location.startsWith(AppUrl.setting)) {
      selectedIndex.value = 10;
    }
  }
}
