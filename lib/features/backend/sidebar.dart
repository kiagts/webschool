import 'dart:developer';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/shared_components/project_card.dart';
import 'package:skulhub/shared_components/upgrade_premium_card.dart';

class Sidebar extends StatefulWidget {
  const Sidebar({super.key});

  @override
  _SidebarState createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      color: Theme.of(context).cardColor,
      height: double.infinity,
      child: SingleChildScrollView(
        controller: ScrollController(),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: ProjectCard(
                data: ProjectCardData(
                  percent: .3,
                  projectImage: const AssetImage(ImageRasterPath.logo1),
                  projectName: "Marketplace Mobile",
                  releaseTime: DateTime.now(),
                ),
              ),
            ),
            const Divider(thickness: 1, color: Colors.white24),
            _buildNavItems(context),
            const Divider(thickness: 1, color: Colors.white24),
            const SizedBox(height: kSpacing * 2),
            UpgradePremiumCard(
              backgroundColor: Theme.of(context).canvasColor.withOpacity(.4),
              onPressed: () {},
            ),
            const SizedBox(height: kSpacing),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItems(BuildContext context) {
    final navItems = [
      _NavItemData(activeIcon: EvaIcons.grid, icon: EvaIcons.gridOutline, label: "Dashboard"),
      _NavItemData(activeIcon: EvaIcons.calendar, icon: EvaIcons.calendarOutline, label: "Events"),
      _NavItemData(activeIcon: EvaIcons.book, icon: EvaIcons.bookOutline, label: "Study Program"),
      _NavItemData(activeIcon: EvaIcons.people, icon: EvaIcons.peopleOutline, label: "Community"),
      _NavItemData(activeIcon: EvaIcons.messageSquare, icon: EvaIcons.messageSquareOutline, label: "Forum", totalNotif: 20),
    ];

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: navItems.length,
      itemBuilder: (context, index) {
        final item = navItems[index];
        return _NavButton(
          icon: item.icon,
          activeIcon: item.activeIcon,
          label: item.label,
          totalNotif: item.totalNotif,
          isSelected: _selectedIndex == index,
          onTap: () {
            setState(() {
              _selectedIndex = index;
            });
            log("index : $index | label : ${item.label}");
          },
        );
      },
    );
  }
}

class _NavItemData {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int? totalNotif;

  _NavItemData({
    required this.icon,
    required this.activeIcon,
    required this.label,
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

class _NavButtonState extends State<_NavButton> with SingleTickerProviderStateMixin {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? Colors.grey[800]! : Colors.white;
    final primaryColor = Theme.of(context).colorScheme.primary.withOpacity(0.1);
    final textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing / 2, vertical: 4),
      child: InkWell(
        onTap: widget.onTap,
        onHover: (hovered) {
          setState(() {
            _isHovered = hovered;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: _isHovered || widget.isSelected ? primaryColor : baseColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: AnimatedScale(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeInOut,
            scale: _isHovered || widget.isSelected ? 1.02 : 1.0,
            child: Row(
              children: [
                Icon(
                  _isHovered || widget.isSelected ? widget.activeIcon : widget.icon,
                  size: 24,
                  color: _isHovered || widget.isSelected ? Theme.of(context).colorScheme.primary : textColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 16,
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
                      widget.totalNotif.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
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
}
