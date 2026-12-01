import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../constants.dart';
import '../text_style.dart';

class Header extends StatefulWidget {
  final VoidCallback onToggleDrawer;
  final String? activeUrl;

  const Header({super.key, required this.onToggleDrawer, this.activeUrl});

  @override
  State<Header> createState() => _HeaderState();
}

class _HeaderState extends State<Header> {
  Rxn<UserModel> user = Get.find<UserController>().userData;
  final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: kPrimaryColor.withOpacity(0.05), // Subtle colorful shadow
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? desktopContentPadding : kSpacing,
        vertical: 12, // Increased height for modern look
      ),
      // child: Obx(
      //   () => Row(
      //     crossAxisAlignment: CrossAxisAlignment.center,
      //     children: <Widget>[
      //       // --- 1. Logo Section ---
      //       _buildLogo(),
      //
      //       const Spacer(),
      //
      //       // --- 2. Desktop Navigation (Colorful Pills) ---
      //       if (isDesktop) ...[
      //         _buildModernNavMenu(),
      //         const SizedBox(width: 32),
      //       ],
      //
      //       // --- 3. Gradient Action Button ---
      //       _buildGradientActionButton(),
      //
      //       // --- 4. Mobile Menu Trigger ---
      //       if (!isDesktop) ...[
      //         const SizedBox(width: 16),
      //         IconButton(
      //           icon: const Icon(Icons.short_text_rounded, size: 34),
      //           color: kPrimaryColor,
      //           onPressed: widget.onToggleDrawer,
      //         ),
      //       ],
      //     ],
      //   ),
      // ),
    );
  }

  Widget _buildLogo() {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => context.go(AppUrl.dashboard),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 45, maxWidth: 160),
        child: Align(
          alignment: Alignment.centerLeft,
          child: schoolSettingController.schoolSetting.value?.textLogo != null
              ? ImageWidget(
                  imageUrl: schoolSettingController.schoolSetting.value!.textLogo!,
                )
              : Text(
                  AppHelper.translate("skulhub_brand"),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: kPrimaryColor,
                    letterSpacing: -0.5,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildModernNavMenu() {
    final menus = menuUrl(widget.activeUrl ?? '');

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: menus.map((menuItem) {
        final bool isActive = menuItem.isActive;
        final bool hasSubMenu = menuItem.subMenu.isNotEmpty;

        // Base Style for Text
        final textStyle = TextStyle(
          fontSize: 13,
          fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
          color: isActive ? Colors.white : kTextColor.withOpacity(0.7),
        );

        if (hasSubMenu) {
          // Dropdown for Submenus
          return Theme(
            data: Theme.of(context).copyWith(
              popupMenuTheme: PopupMenuThemeData(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                color: Colors.white,
                elevation: 10,
                surfaceTintColor: Colors.white,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: PopupMenuButton<String>(
                offset: const Offset(0, 50),
                tooltip: menuItem.title,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                itemBuilder: (context) => menuItem.subMenu.map((sub) {
                  return PopupMenuItem<String>(
                    value: sub.url,
                    height: 40,
                    child: Row(
                      children: [
                        Icon(Icons.circle, size: 8, color: sub.isActive ? kPrimaryColor : Colors.grey.shade300),
                        const SizedBox(width: 12),
                        Text(
                          sub.title,
                          style: TextStyle(
                            fontSize: 13,
                            color: sub.isActive ? kPrimaryColor : kTextColor,
                            fontWeight: sub.isActive ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onSelected: (url) {
                  if (url != null) context.go(url);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: isActive ? kPrimaryColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    children: [
                      Text(menuItem.title, style: textStyle),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: isActive ? Colors.white : kTextColor.withOpacity(0.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        } else {
          // Standard Link (Pill Shape)
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              onTap: menuItem.url == null ? null : () => context.go(menuItem.url!),
              borderRadius: BorderRadius.circular(30),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                decoration: BoxDecoration(
                  color: isActive ? kPrimaryColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(30),
                  // Optional: Add very subtle border for inactive items
                  border: isActive ? null : Border.all(color: Colors.transparent),
                ),
                child: Text(
                  menuItem.title,
                  style: textStyle,
                ),
              ),
            ),
          );
        }
      }).toList(),
    );
  }

  Widget _buildGradientActionButton() {
    return DynamicButton(
      onTap: () => context.go(AppUrl.dashboard),
      builder: (isHovered) {
        // Define gradient colors
        final List<Color> gradientColors = isHovered
            ? [const Color(0xFF0D5E9E), const Color(0xFF063c6b)] // Darker on hover
            : [const Color(0xFF2196F3), kPrimaryColor]; // Bright Blue to Navy

        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(30), // Full rounded pill
            boxShadow: [
              BoxShadow(
                color: kPrimaryColor.withOpacity(isHovered ? 0.6 : 0.3),
                blurRadius: isHovered ? 15 : 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppHelper.translate(user.value == null ? 'login' : 'dashboard').toTitleCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 16),
            ],
          ),
        );
      },
    );
  }
}
