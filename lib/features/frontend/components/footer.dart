import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:url_launcher/url_launcher.dart';

class Footer extends StatelessWidget {
  const Footer({super.key});

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder.isDesktop(context) ? const DesktopFooter() : const MobileFooter();
  }
}

class DesktopFooter extends StatelessWidget {
  const DesktopFooter({super.key});

  Future<void> launchLink(String url) async {
    final Uri uri = Uri.parse(url);

    if (!await launchUrl(
      uri,
      mode: LaunchMode.platformDefault, // ✅ works for Web & Mobile
    )) {
      throw 'Could not launch $url';
    }
  }

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();
    return Obx(
      () {
        InstitutionSettingModel? setting = schoolSettingController.schoolSetting.value;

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
                  children: const [
                    Text(
                      '© 2025 Technological Oasis Institution',
                      style: TextStyle(fontSize: 13, color: Colors.white),
                    ),
                    Text(
                      'All Rights Reserved Pedagogical Oasis Platform',
                      style: TextStyle(fontSize: 12, color: Colors.white),
                    ),
                    Text(
                      'Smart University · Digital Sovereignty',
                      style: TextStyle(fontSize: 12, color: Colors.white),
                    ),
                  ],
                ),
              ),

              /// ✅ Changed to IconButton
              if ((setting?.facebookUrl ?? '') != '')
                IconButton(
                  onPressed: () => launchLink("https://www.facebook.com/examplepage"),
                  icon: const Icon(Remix.facebook_fill, color: Colors.white, size: 24),
                ),
              if ((setting?.instagramUrl ?? '') != '')
                IconButton(
                  onPressed: () => launchLink("https://www.instagram.com/exampleprofile/"),
                  icon: const Icon(Remix.instagram_fill, color: Colors.white, size: 24),
                ),
              if ((setting?.whatsappUrl ?? '') != '')
                IconButton(
                  onPressed: () => launchLink("https://wa.me/6281234567890"),
                  icon: const Icon(Remix.whatsapp_fill, color: Colors.white, size: 24),
                ),
              if ((setting?.youtubeUrl ?? '') != '')
                IconButton(
                  onPressed: () => launchLink("https://www.youtube.com/@ExampleChannel"),
                  icon: const Icon(Remix.youtube_fill, color: Colors.white, size: 24),
                ),
            ],
          ),
        );
      },
    );
  }
}

class MobileFooter extends StatelessWidget {
  const MobileFooter({super.key});

  Future<void> launchLink(String url) async {
    final Uri uri = Uri.parse(url);

    if (!await launchUrl(
      uri,
      mode: LaunchMode.platformDefault, // ✅ works for Web & Mobile
    )) {
      throw 'Could not launch $url';
    }
  }

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();
    return Obx(
      () {
        InstitutionSettingModel? setting = schoolSettingController.schoolSetting.value;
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
              const Text(
                '© 2025 Technological Oasis Institution',
                style: TextStyle(fontSize: 12, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const Text(
                'All Rights Reserved Pedagogical Oasis Platform',
                style: TextStyle(fontSize: 12, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const Text(
                'Smart University · Digital Sovereignty',
                style: TextStyle(fontSize: 12, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  /// ✅ Synced with Desktop (filled style)
                  if ((setting?.facebookUrl ?? '') != '')
                    IconButton(
                      onPressed: () => launchLink("https://www.facebook.com/examplepage"),
                      icon: const Icon(Remix.facebook_fill, color: Colors.white, size: 24),
                    ),
                  if ((setting?.instagramUrl ?? '') != '')
                    IconButton(
                      onPressed: () => launchLink("https://www.instagram.com/exampleprofile/"),
                      icon: const Icon(Remix.instagram_fill, color: Colors.white, size: 24),
                    ),
                  if ((setting?.whatsappUrl ?? '') != '')
                    IconButton(
                      onPressed: () => launchLink("https://wa.me/6281234567890"),
                      icon: const Icon(Remix.whatsapp_fill, color: Colors.white, size: 24),
                    ),
                  if ((setting?.youtubeUrl ?? '') != '')
                    IconButton(
                      onPressed: () => launchLink("https://www.youtube.com/@ExampleChannel"),
                      icon: const Icon(Remix.youtube_fill, color: Colors.white, size: 24),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
