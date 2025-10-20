import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/language/language.dart';
import 'package:skulhub/config/language/language_bottomsheet.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

class Footer extends StatelessWidget {
  const Footer({super.key});

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder.isDesktop(context) ? const DesktopFooter() : const MobileFooter();
  }
}

class DesktopFooter extends StatelessWidget {
  const DesktopFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

    return Obx(
      () => Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: kTextColor)),
          color: kTextColor,
        ),
        child: Stack(
          children: [
            Align(
              alignment: Alignment.center,
              child: Text(
                '${DateTime.now().year} © ${schoolSettingController.schoolSetting.value?.name ?? 'School Name'}. All Rights Reserved',
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: LanguageButton(),
            ),
          ],
        ),
      ),
    );
  }
}

class MobileFooter extends StatelessWidget {
  const MobileFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

    return Obx(
      () => Container(
        margin: const EdgeInsets.only(top: 30),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: kTextColor)),
          color: kTextColor,
        ),
        child: Column(
          children: [
            Text(
              '© 2025 ${schoolSettingController.schoolSetting.value?.name ?? 'MediaSekolah'}. All Rights Reserved',
              style: const TextStyle(fontSize: 12, color: Colors.white),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            LanguageButton(),
          ],
        ),
      ),
    );
  }
}

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => showModalBottomSheet(
        context: context,
        builder: (context) => const LanguageBottomSheet(),
      ),
      icon: Icon(Remix.emphasis_cn),
      label: Text(Language.languageList().firstWhere((element) => Locale(element.languageCode) == context.locale).name),
    );
  }
}
