import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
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

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

    return Obx(() {
      final InstitutionSettingModel? setting = schoolSettingController.schoolSetting.value;

      return Container(
        color: kPrimaryColor,
        width: double.infinity,
        padding: const EdgeInsets.only(
          top: 60,
          bottom: 20,
        ),
        child: Column(
          children: [
            // --- Top Section: 4 Columns ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: desktopContentPadding),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. BRAND IDENTITY (Logo & Desc)
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (setting?.logo != null && setting!.logo!.isNotEmpty)
                          ImageWidget(
                            imageUrl: setting.logo!,
                            height: 50,
                          )
                        else
                          Text(
                            AppHelper.translate("skulhub_brand"),
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        const SizedBox(height: 16),
                        Text(
                          setting?.name ?? 'School Name',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppHelper.translate("empowering_education_digital_sovereignty"),
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 60),

                  // 2. QUICK LINKS
                  Expanded(
                    flex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("quick_links"),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 20),
                        _FooterLink(title: "Home", onTap: () => context.go(AppUrl.home)),
                        _FooterLink(title: "Features", onTap: () => context.go(AppUrl.feature)),
                        _FooterLink(title: AppHelper.translate("about_us"), onTap: () => context.go(AppUrl.about)),
                        _FooterLink(title: "Contact", onTap: () => context.go(AppUrl.contact)),
                      ],
                    ),
                  ),

                  // 3. CONTACT INFO
                  Expanded(
                    flex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("contact_us"),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 20),
                        if (setting?.phone != null) _ContactRow(icon: Remix.phone_fill, text: setting!.phone!),
                        const SizedBox(height: 12),
                        if (setting?.email != null) _ContactRow(icon: Remix.mail_fill, text: setting!.email!),
                      ],
                    ),
                  ),

                  // 4. SOCIAL MEDIA
                  Expanded(
                    flex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("follow_us"),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 12,
                          children: [
                            if ((setting?.facebookUrl ?? '') != '') _SocialIcon(url: setting!.facebookUrl!, icon: Remix.facebook_fill),
                            if ((setting?.instagramUrl ?? '') != '') _SocialIcon(url: setting!.instagramUrl!, icon: Remix.instagram_fill),
                            if ((setting?.whatsappUrl ?? '') != '') _SocialIcon(url: setting!.whatsappUrl!, icon: Remix.whatsapp_fill),
                            if ((setting?.youtubeUrl ?? '') != '') _SocialIcon(url: setting!.youtubeUrl!, icon: Remix.youtube_fill),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 50),

            // --- Divider ---
            const Divider(color: Colors.white12, thickness: 1),
            const SizedBox(height: 20),

            // --- Bottom Section: Copyright ---
            Text(
              '© ${DateTime.now().year} ${setting?.name ?? 'SkulHub'}. All Rights Reserved.',
              style: const TextStyle(fontSize: 13, color: Colors.white54),
            ),
          ],
        ),
      );
    });
  }
}

class MobileFooter extends StatelessWidget {
  const MobileFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

    return Obx(() {
      final InstitutionSettingModel? setting = schoolSettingController.schoolSetting.value;

      return Container(
        color: kPrimaryColor,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, // Left aligned for modern look
          children: [
            // Brand
            if (setting?.logo != null && setting!.logo!.isNotEmpty)
              ImageWidget(imageUrl: setting.logo!, height: 40)
            else
              Text(
                AppHelper.translate("skulhub_brand"),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
              ),

            const SizedBox(height: 12),
            Text(
              setting?.name ?? 'School Name',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              AppHelper.translate("smart_school_digital_sovereignty"),
              style: TextStyle(fontSize: 13, color: Colors.white70),
            ),

            const SizedBox(height: 32),
            const Divider(color: Colors.white12),
            const SizedBox(height: 32),

            // Contact
            Text(
              AppHelper.translate("contact_label"),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 16),
            if (setting?.phone != null) _ContactRow(icon: Remix.phone_fill, text: setting!.phone!),
            const SizedBox(height: 12),
            if (setting?.email != null) _ContactRow(icon: Remix.mail_fill, text: setting!.email!),

            const SizedBox(height: 32),

            // Socials
            Text(
              AppHelper.translate("follow_us"),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              children: [
                if ((setting?.facebookUrl ?? '') != '') _SocialIcon(url: setting!.facebookUrl!, icon: Remix.facebook_fill),
                if ((setting?.instagramUrl ?? '') != '') _SocialIcon(url: setting!.instagramUrl!, icon: Remix.instagram_fill),
                if ((setting?.whatsappUrl ?? '') != '') _SocialIcon(url: setting!.whatsappUrl!, icon: Remix.whatsapp_fill),
                if ((setting?.youtubeUrl ?? '') != '') _SocialIcon(url: setting!.youtubeUrl!, icon: Remix.youtube_fill),
              ],
            ),

            const SizedBox(height: 40),
            Center(
              child: Text(
                '© ${DateTime.now().year} ${setting?.name}. All Rights Reserved.',
                style: const TextStyle(fontSize: 12, color: Colors.white38),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
    });
  }
}

// --- Helper Widgets for Clean Code ---

class _FooterLink extends StatelessWidget {
  final String title;
  final VoidCallback onTap;

  const _FooterLink({required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        overlayColor: MaterialStateProperty.all(Colors.transparent),
        child: Text(
          title,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _ContactRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.white70, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class _SocialIcon extends StatelessWidget {
  final String url;
  final IconData icon;

  const _SocialIcon({required this.url, required this.icon});

  Future<void> _launchURL() async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.platformDefault)) {
      debugPrint('Could not launch $url');
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _launchURL,
      borderRadius: BorderRadius.circular(50),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}
