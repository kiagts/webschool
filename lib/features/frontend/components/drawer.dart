import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';

import '../text_style.dart';

class DrawerMenu extends StatefulWidget {
  final VoidCallback onToggleDrawer;
  final String? activeUrl;

  const DrawerMenu({super.key, required this.onToggleDrawer, this.activeUrl});

  @override
  State<DrawerMenu> createState() => _DrawerMenuState();
}

class _DrawerMenuState extends State<DrawerMenu> {
  onClickDrawer(String url) {
    context.go(url);
    widget.onToggleDrawer();
  }

  final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

  @override
  Widget build(BuildContext context) {
    return Drawer(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide.none),
      width: 270,
      child: SafeArea(
        child: ListView(
          // Important: Remove any padding from the ListView.
          padding: EdgeInsets.zero,
          children: <Widget>[
            Obx(
              () => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                child: SizedBox(
                  height: 60,
                  child: Row(children: [ImageWidget(imageUrl: schoolSettingController.schoolSetting.value?.textLogo ?? '')]),
                ),
              ),
            ),
            SizedBox(height: 20),
            ...menuUrl(widget.activeUrl ?? '').map((e) {
              if (e.subMenu.isEmpty) {
                return ListTile(
                  onTap: () => onClickDrawer(e.url ?? AppUrl.home),
                  title: Text(e.title, style: body(color: e.isActive ? kPrimaryColor : textColor, fontSize: 15)),
                );
              }
              return ExpansionTile(
                title: Text(e.title, style: body(color: e.isActive ? kPrimaryColor : textColor, fontSize: 15)),
                shape: Border(),
                children: e.subMenu.map((sub) {
                  return ListTile(
                    onTap: () => onClickDrawer(sub.url ?? AppUrl.home),
                    title: Text(sub.title, style: body(color: sub.isActive ? kPrimaryColor : textColor, fontSize: 15)),
                  );
                }).toList(),
              );
            }),
          ],
        ),
      ),
    );
  }
}
