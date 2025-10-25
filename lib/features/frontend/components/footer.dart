import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/language/language.dart';
import 'package:skulhub/config/language/language_bottomsheet.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/features/frontend/text_style.dart';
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

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: kPrimaryColor)),
        color: kPrimaryColor,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Image.asset("assets/images/raster/logo.png", height: 70),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '© 2025 Technological Oasis Institution',
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                ),
                Text(
                  'All Rights Reserved Pedagogical Oasis Platform',
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
                Text(
                  'Smart University · Digital Sovereignty',
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
              ],
            ),
          ),
          Icon(Remix.facebook_fill, color: Colors.white, size: 24),
          Icon(Remix.instagram_fill, color: Colors.white, size: 24),
          Icon(Remix.whatsapp_fill, color: Colors.white, size: 24),
        ],
      ),
    );
  }
}

class MobileFooter extends StatelessWidget {
  const MobileFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

    return Container(
      margin: const EdgeInsets.only(top: 30),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: kPrimaryColor)),
        color: kPrimaryColor,
      ),
      child: Column(
        children: [
          Text(
            '© 2025 Technological Oasis Institution',
            style: const TextStyle(fontSize: 12, color: Colors.white),
            textAlign: TextAlign.center,
          ),
          Text(
            'All Rights Reserved Pedagogical Oasis Platform',
            style: const TextStyle(fontSize: 12, color: Colors.white),
            textAlign: TextAlign.center,
          ),
          Text(
            'Smart University · Digital Sovereignty',
            style: const TextStyle(fontSize: 12, color: Colors.white),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Remix.facebook_fill, color: Colors.white, size: 24),
              Icon(Remix.instagram_fill, color: Colors.white, size: 24),
              Icon(Remix.whatsapp_fill, color: Colors.white, size: 24),
            ],
          ),
        ],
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

      icon: Icon(Remix.emphasis_cn, color: Colors.white),
      label: Text(Language.languageList().firstWhere((element) => Locale(element.languageCode) == context.locale).name, style: bodyMedium(color: Colors.white)),
    );
  }
}
