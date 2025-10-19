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
import 'package:skulhub/shared_components/upgrade_premium_card.dart';
import 'sidebar_header.dart';

class Sidebar extends StatelessWidget {
  final String currentLocation;
  final bool insideDrawer;

  Sidebar({super.key, required this.currentLocation, this.insideDrawer = false});

  final SidebarController c = Get.put(SidebarController());
  Rxn<UserModel> user = Get.find<UserController>().userData;

  // Moved navItems to class level for accessibility
  final List<_NavItemData> navItems = [
    _NavItemData(
      activeIcon: EvaIcons.grid,
      icon: EvaIcons.gridOutline,
      label: "Dashboard",
      route: AppUrl.dashboard,
    ),
    // _NavItemData(
    //   activeIcon: EvaIcons.calendar,
    //   icon: EvaIcons.calendarOutline,
    //   label: "Events",
    //   route: AppUrl.event,
    // ),
    _NavItemData(
      activeIcon: EvaIcons.inbox,
      icon: EvaIcons.inboxOutline,
      label: "Classroom",
      route: AppUrl.classroom,
    ),
    _NavItemData(
      activeIcon: EvaIcons.bookOpen,
      icon: EvaIcons.bookOpenOutline,
      label: "Community",
      route: AppUrl.community,
      // totalNotif will be set dynamically in _buildNavItems
    ),
    _NavItemData(
      activeIcon: EvaIcons.messageSquare,
      icon: EvaIcons.messageSquareOutline,
      label: "Forum",
      route: AppUrl.forum,
    ),
  ];

  List<_NavItemData> get adminItems => [
    _NavItemData(activeIcon: EvaIcons.archive, icon: EvaIcons.archiveOutline, label: "Learning Management", route: AppUrl.learningManagement),
    if (user.value?.role == 'admin') ...[
      _NavItemData(activeIcon: EvaIcons.briefcase, icon: EvaIcons.briefcaseOutline, label: "Academy Management", route: AppUrl.academyManagement),
      _NavItemData(activeIcon: EvaIcons.layers, icon: EvaIcons.layersOutline, label: "Content Management", route: AppUrl.contentManagement),
      _NavItemData(activeIcon: EvaIcons.browser, icon: EvaIcons.browserOutline, label: "Fronted Management", route: AppUrl.frontedSetting),
      _NavItemData(activeIcon: EvaIcons.settings, icon: EvaIcons.settingsOutline, label: "School Setting", route: AppUrl.setting),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: insideDrawer ? null : BorderRadius.circular(kBorderRadius),
        color: Theme.of(context).cardColor,
        border: insideDrawer ? null : Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
      ),
      height: double.infinity,
      child: SingleChildScrollView(
        padding: EdgeInsets.zero,
        child: Obx(
          () => Column(
            children: [
              Padding(padding: const EdgeInsets.all(kSpacing), child: SidebarHeader()),
              Divider(thickness: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              _buildNavItems(),
              if (user.value?.role == 'admin' || user.value?.role == 'teacher') ...[
                Divider(thickness: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                _buildAdminMenu(context),
              ],

              const SizedBox(height: kSpacing * 2),
              // UpgradePremiumCard(
              //   backgroundColor: Theme.of(context).canvasColor.withOpacity(.4),
              //   onPressed: () {},
              // ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItems() {
    // Access LearningCenterController safely
    final LearningCenterController learningCenterController = Get.find<LearningCenterController>();

    return ListView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: navItems.length,
      itemBuilder: (context, index) {
        final item = navItems[index];
        final isSelected = currentLocation.startsWith(item.route);

        if (item.label == "Community") {
          return Obx(
            () {
              final totalNotif = learningCenterController.unreadMessages.values.fold(0, (sum, count) => sum + count) > 0 ? learningCenterController.unreadMessages.values.fold(0, (sum, count) => sum + count) : null;
              return _NavButton(
                icon: item.icon,
                activeIcon: item.activeIcon,
                label: item.label,
                totalNotif: totalNotif,
                isSelected: isSelected,
                onTap: () {
                  context.go(item.route);
                  c.selectMenu(index);
                  final GlobalController globalController = Get.find<GlobalController>();
                  if (insideDrawer) globalController.toggleDrawer();
                },
              );
            },
          );
        }

        return _NavButton(
          icon: item.icon,
          activeIcon: item.activeIcon,
          label: item.label,
          isSelected: isSelected,
          onTap: () {
            context.go(item.route);
            c.selectMenu(index);
            final GlobalController globalController = Get.find<GlobalController>();
            if (insideDrawer) globalController.toggleDrawer();
          },
        );
      },
    );
  }

  Widget _buildAdminMenu(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (adminItems.map((e) => e.route).contains(currentLocation)) {
        c.isAdminExpanded.value = true;
      }
    });

    return Obx(
      () => Column(
        children: [
          ListTile(
            leading: Icon(
              size: 22,
              c.isAdminExpanded.value || adminItems.map((e) => e.route).contains(currentLocation) ? EvaIcons.cube : EvaIcons.cubeOutline,
              color: c.isAdminExpanded.value || adminItems.map((e) => e.route).contains(currentLocation) ? Theme.of(context).colorScheme.primary : null,
            ),
            title: Text(
              "Management",
              style: TextStyle(
                fontSize: 14,
                color: c.isAdminExpanded.value || adminItems.map((e) => e.route).contains(currentLocation) ? Theme.of(context).colorScheme.primary : null,
                fontWeight: FontWeight.w500,
              ),
            ),
            trailing: Icon(
              size: 20,
              color: c.isAdminExpanded.value || adminItems.map((e) => e.route).contains(currentLocation) ? Theme.of(context).colorScheme.primary : null,
              c.isAdminExpanded.value ? EvaIcons.arrowIosDownward : EvaIcons.arrowIosForward,
            ),
            onTap: () => c.toggleAdmin(),
          ),
          if (c.isAdminExpanded.value)
            ListView.builder(
              padding: EdgeInsets.fromLTRB(20, 0, 0, 0),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: adminItems.length,
              itemBuilder: (context, index) {
                final item = adminItems[index];
                // Offset index so admin menus don’t clash with navItems
                final realIndex = navItems.length + index;
                final isSelected = currentLocation.startsWith(item.route);
                return _NavButton(
                  icon: item.icon,
                  activeIcon: item.activeIcon,
                  label: item.label,
                  isSelected: isSelected,
                  onTap: () {
                    final GlobalController globalController = Get.find<GlobalController>();
                    context.go(item.route);
                    c.selectMenu(realIndex);
                    if (insideDrawer) globalController.toggleDrawer();
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

class _NavItemData {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String route;
  final int? totalNotif;

  _NavItemData({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.route,
    this.totalNotif,
  });
}

class _NavButton extends StatefulWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int? totalNotif;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavButton({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.totalNotif,
    required this.isSelected,
    required this.onTap,
  });

  @override
  _NavButtonState createState() => _NavButtonState();
}

class _NavButtonState extends State<_NavButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final baseColor = Colors.transparent;
    final primaryColor = Theme.of(context).colorScheme.primary.withOpacity(0.1);
    final textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing / 2, vertical: 2),
      child: InkWell(
        onTap: widget.onTap,
        onHover: (hovered) => setState(() => _isHovered = hovered),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: _isHovered || widget.isSelected ? primaryColor : baseColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                _isHovered || widget.isSelected ? widget.activeIcon : widget.icon,
                size: 22,
                color: _isHovered || widget.isSelected ? Theme.of(context).colorScheme.primary : textColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: _isHovered || widget.isSelected ? Theme.of(context).colorScheme.primary : textColor,
                  ),
                ),
              ),
              if (widget.totalNotif != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.error,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    widget.totalNotif! > 99 ? '99+' : widget.totalNotif.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class SidebarController extends GetxController {
  var selectedIndex = 0.obs;
  var isAdminExpanded = false.obs;

  @override
  void onInit() {
    super.onInit();
    // Sync with initial route
    syncWithRoute(Get.currentRoute);
  }

  void selectMenu(int index) {
    selectedIndex.value = index;
  }

  void toggleAdmin() {
    isAdminExpanded.value = !isAdminExpanded.value;
  }

  // Mapping route to sidebar index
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
    } else if (location.startsWith('/study-management')) {
      selectedIndex.value = 5;
    } else if (location.startsWith('/academy-management')) {
      selectedIndex.value = 6;
    } else if (location.startsWith('/setting')) {
      selectedIndex.value = 7;
    }
  }
}
