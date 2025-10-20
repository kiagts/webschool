import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/package/pluto_menu_bar/pluto_menu_bar.dart';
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
    return Obx(
      () => Row(
        children: <Widget>[
          SizedBox(width: 15),
          _buildTextLogo(),
          Spacer(),
          if (ResponsiveBuilder.isDesktop(context))
            PlutoMenuBar(
              mode: PlutoMenuBarMode.hover,
              itemStyle: PlutoMenuItemStyle(textStyle: bodySemiBold(color: kTextColor, fontSize: 15)),
              menus: menuUrl(widget.activeUrl ?? '').map((e) {
                return PlutoMenuItem(
                  textStyle: bodySemiBold(color: e.isActive ? kPrimaryColor : kTextColor, fontSize: 15),
                  iconColor: e.isActive ? kPrimaryColor : kTextColor,
                  onTap: e.url == null ? null : () => context.go(e.url!),
                  title: e.title,
                  children: e.subMenu.map((sub) {
                    return PlutoMenuItem(
                      textStyle: bodySemiBold(color: sub.isActive ? kPrimaryColor : kTextColor, fontSize: 15),
                      onTap: sub.url == null ? null : () => context.go(sub.url!),
                      title: sub.title,
                    );
                  }).toList(),
                );
              }).toList(),
            ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: DynamicButton(
              onTap: () => context.go(AppUrl.dashboard),
              builder: (isHovered) => Text(AppHelper.translate(user.value == null ? 'login' : 'dashboard').toTitleCase(), style: body(color: Colors.white)),
            ),
          ),
          if (!ResponsiveBuilder.isDesktop(context)) IconButton(icon: Icon(Icons.menu), onPressed: widget.onToggleDrawer),
        ],
      ),
    );
  }

  Widget _buildTextLogo() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(kBorderRadius),
        onTap: () => context.go(AppUrl.dashboard),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 50, maxWidth: 120),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(child: ImageWidget(imageUrl: schoolSettingController.schoolSetting.value?.textLogo ?? '')),
          ),
        ),
      ),
    );
  }
}
