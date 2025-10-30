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
                  children: [
                    Text(
                      '© 2025 ${setting?.name ?? ''}',
                      style: TextStyle(fontSize: 13, color: Colors.white),
                      textAlign: TextAlign.center,
                    ),
                    const Text(
                      'All Rights Media Sekolah Platform',
                      style: TextStyle(fontSize: 12, color: Colors.white),
                      textAlign: TextAlign.center,
                    ),
                    const Text(
                      'Smart School · Digital Sovereignty',
                      style: TextStyle(fontSize: 12, color: Colors.white),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),

              /// ✅ Changed to IconButton
              if ((setting?.facebookUrl ?? '') != '')
                IconButton(
                  onPressed: () => launchLink(setting!.facebookUrl!),
                  icon: const Icon(Remix.facebook_fill, color: Colors.white, size: 24),
                ),
              if ((setting?.instagramUrl ?? '') != '')
                IconButton(
                  onPressed: () => launchLink(setting!.instagramUrl!),
                  icon: const Icon(Remix.instagram_fill, color: Colors.white, size: 24),
                ),
              if ((setting?.whatsappUrl ?? '') != '')
                IconButton(
                  onPressed: () => launchLink(setting!.whatsappUrl!),
                  icon: const Icon(Remix.whatsapp_fill, color: Colors.white, size: 24),
                ),
              if ((setting?.youtubeUrl ?? '') != '')
                IconButton(
                  onPressed: () => launchLink(setting!.youtubeUrl!),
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
              Text(
                '© 2025 ${setting?.name ?? ''}',
                style: TextStyle(fontSize: 12, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const Text(
                'All Rights Media Sekolah Platform',
                style: TextStyle(fontSize: 12, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const Text(
                'Smart School · Digital Sovereignty',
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
                      onPressed: () => launchLink(setting!.facebookUrl!),
                      icon: const Icon(Remix.facebook_fill, color: Colors.white, size: 24),
                    ),
                  if ((setting?.instagramUrl ?? '') != '')
                    IconButton(
                      onPressed: () => launchLink(setting!.instagramUrl!),
                      icon: const Icon(Remix.instagram_fill, color: Colors.white, size: 24),
                    ),
                  if ((setting?.whatsappUrl ?? '') != '')
                    IconButton(
                      onPressed: () => launchLink(setting!.whatsappUrl!),
                      icon: const Icon(Remix.whatsapp_fill, color: Colors.white, size: 24),
                    ),
                  if ((setting?.youtubeUrl ?? '') != '')
                    IconButton(
                      onPressed: () => launchLink(setting!.youtubeUrl!),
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
