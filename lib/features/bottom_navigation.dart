import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_nav_bar/google_nav_bar.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controller/theme_controller.dart';

class BottomNavigation extends StatefulWidget {
  const BottomNavigation({super.key});

  @override
  State<BottomNavigation> createState() => _BottomNavigationState();
}

class _BottomNavigationState extends State<BottomNavigation> {
  int selectedIndex = 0;
  int badge = 1;
  final padding = EdgeInsets.symmetric(horizontal: 18, vertical: 12);
  double gap = 5;

  List<Color> colors = [Colors.purple, Colors.pink, Colors.amber[600]!, Colors.teal];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 10, vertical: 0),
        decoration: BoxDecoration(
          color: Theme.of(context).canvasColor,
          borderRadius: BorderRadius.all(Radius.circular(100)),
          boxShadow: [
            BoxShadow(
              spreadRadius: -10,
              blurRadius: 60,
              color: Colors.black.withOpacity(.4),
              offset: Offset(0, 25),
            ),
          ],
        ),
        child: Obx(
          () {
            final themeController = Get.find<ThemeController>();
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3.0, vertical: 5),
              child: GNav(
                tabs: [
                  GButton(
                    gap: gap,
                    iconActiveColor: Theme.of(context).primaryColor,
                    iconColor: themeController.isDark.value ? Colors.white70 : Colors.black,
                    textColor: Theme.of(context).primaryColor,
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(.2),
                    iconSize: 22,
                    padding: padding,
                    icon: EvaIcons.grid,
                    text: AppHelper.translate('dashboard').toTitleCase(),
                  ),
                  GButton(
                    gap: gap,
                    iconActiveColor: Theme.of(context).primaryColor,
                    iconColor: themeController.isDark.value ? Colors.white70 : Colors.black,
                    textColor: Theme.of(context).primaryColor,
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(.2),
                    iconSize: 22,
                    padding: padding,
                    icon: EvaIcons.inbox,
                    text: AppHelper.translate('classroom').toTitleCase(),
                  ),
                  GButton(
                    gap: gap,
                    iconActiveColor: Theme.of(context).primaryColor,
                    iconColor: themeController.isDark.value ? Colors.white70 : Colors.black,
                    textColor: Theme.of(context).primaryColor,
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(.2),
                    iconSize: 22,
                    padding: padding,
                    icon: EvaIcons.bookOpen,
                    text: AppHelper.translate('community').toTitleCase(),
                  ),
                  GButton(
                    gap: gap,

                    iconActiveColor: Theme.of(context).primaryColor,
                    iconColor: themeController.isDark.value ? Colors.white70 : Colors.black,
                    textColor: Theme.of(context).primaryColor,
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(.2),
                    iconSize: 22,
                    padding: padding,
                    icon: EvaIcons.messageSquare,
                    text: AppHelper.translate('forum').toTitleCase(),
                  ),
                ],
                selectedIndex: selectedIndex,
                onTabChange: (index) {
                  setState(() {
                    selectedIndex = index;
                  });
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
