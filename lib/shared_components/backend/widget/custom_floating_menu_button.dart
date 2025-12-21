import 'package:flutter/material.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

class FloatingMenuItem {
  final Widget icon;
  final Widget label;
  final VoidCallback onTap;

  FloatingMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

class CustomFloatingMenuButton extends StatelessWidget {
  final AnimationController animationController;
  final ValueNotifier<bool> isVisible;
  final List<FloatingMenuItem> items;
  final EdgeInsets? padding;
  final IconData mainIcon;
  final Color? backgroundColor;
  final Color? activeBackgroundColor;
  final Duration animationDuration;

  const CustomFloatingMenuButton({
    super.key,
    required this.animationController,
    required this.isVisible,
    required this.items,
    this.padding,
    this.mainIcon = Icons.add,
    this.backgroundColor,
    this.activeBackgroundColor,
    this.animationDuration = const Duration(milliseconds: 300),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: padding ?? EdgeInsets.only(bottom: ResponsiveBuilder.isMobile(context) ? kBottomNavigationBarHeight + 40 : 0),
      child: SlideTransition(
        position:
            Tween<Offset>(
              begin: const Offset(0, 6),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(
                parent: animationController,
                curve: Curves.easeInOut,
              ),
            ),
        child: ValueListenableBuilder<bool>(
          valueListenable: isVisible,
          builder: (context, visible, _) {
            if (visible) {
              animationController.forward();
            } else {
              animationController.reverse();
            }
            return SpeedDial(
              overlayOpacity: 0.8,
              activeIcon: mainIcon,
              icon: mainIcon,
              useRotationAnimation: true,
              elevation: 0,
              backgroundColor: backgroundColor ?? theme.colorScheme.primary,
              activeBackgroundColor: activeBackgroundColor ?? theme.colorScheme.onSurface,
              animationDuration: animationDuration,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(45)),
              buttonSize: const Size(45, 45),
              direction: SpeedDialDirection.up,
              spaceBetweenChildren: 10,
              iconTheme: const IconThemeData(size: 28),
              childrenButtonSize: const Size(45, 45),
              childPadding: EdgeInsets.zero,
              children: items.map((item) {
                return SpeedDialChild(
                  child: item.icon,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  labelWidget: item.label,
                  elevation: 0,
                  labelShadow: [],
                  backgroundColor: theme.colorScheme.surface,
                  onTap: item.onTap,
                );
              }).toList(),
            );
          },
        ),
      ),
    );
  }
}
