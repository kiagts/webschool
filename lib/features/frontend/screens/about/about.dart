import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/models/fronted/feature_block_model.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../components/feature_component.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> with SingleTickerProviderStateMixin {
  final ValueNotifier<bool> _aboutBlockVisible = ValueNotifier<bool>(false);

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnimation = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double headerHeight = isDesktop ? 380 : 300;

    return Obx(() {
      final aboutSettings = schoolSettingController.aboutPageSettings.value;

      // --- DEFINING PLACEHOLDER DATA ---
      String headerImage = 'assets/images/raster/bg-2.jpg';

      // Default Feature Blocks (Mission, Vision, Values)
      List<FeatureBlockModel> aboutBlocks = [
        FeatureBlockModel(
          id: 'placeholder_1',
          blocks: [
            BlockItem(id: 'p1', title: 'Our Mission', description: 'To provide a safe, inclusive, and challenging learning environment.', image: ''),
            BlockItem(id: 'p2', title: 'Our Vision', description: 'To be a global leader in educational innovation and student success.', image: ''),
            BlockItem(id: 'p3', title: 'Our Values', description: 'Integrity, Respect, Excellence, and Community.', image: ''),
          ],
        ),
      ];

      // --- OVERRIDE WITH REAL DATA IF AVAILABLE ---
      if (aboutSettings != null) {
        if (aboutSettings['header_image'] != null && aboutSettings['header_image'].toString().isNotEmpty) {
          headerImage = aboutSettings['header_image'];
        }

        if (aboutSettings['sections'] != null) {
          final sections = aboutSettings['sections'] as List<dynamic>;
          // If API returns sections, use them. If list is empty, it stays empty (or you could force fallback if desired)
          if (sections.isNotEmpty) {
            aboutBlocks = sections.map((section) => FeatureBlockModel.fromMap(section as Map<String, dynamic>)).toList();
          }
        }
      }

      final bool isAsset = headerImage.startsWith('assets/');

      return FadeTransition(
        opacity: _fadeAnimation,
        child: Stack(
          children: [
            // --- HEADER (Image Background) ---
            Container(
              height: headerHeight,
              width: double.infinity,
              decoration: BoxDecoration(
                color: kPrimaryColor,
                image: DecorationImage(
                  image: isAsset ? AssetImage(headerImage) as ImageProvider : NetworkImage(headerImage),
                  fit: BoxFit.cover,
                ),
              ),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      kPrimaryColor.withOpacity(0.9),
                      kPrimaryColor.withOpacity(0.7),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Label
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Colors.white.withOpacity(0.2)),
                        ),
                        child: Text(
                          AppHelper.translate('about_us').toUpperCase(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: kSecondaryColor,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      // School Name / Title
                      Text(
                        schoolSettingController.schoolSetting.value?.name ?? "Our Story",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: isDesktop ? 48 : 36,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -1.0,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Tagline (Static or Dynamic)
                      Text(
                        AppHelper.translate("excellence_in_education"),
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.white.withOpacity(0.8),
                        ),
                      ),
                      const SizedBox(height: 60),
                    ],
                  ),
                ),
              ),
            ),

            // --- MAIN CONTENT (White Card) ---
            SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(height: headerHeight - 80),

                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? desktopContentPadding : kSpacing,
                    ),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        vertical: isDesktop ? 40 : 20,
                        horizontal: isDesktop ? 40 : 20,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 40,
                            offset: const Offset(0, 15),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 2. Feature Blocks (Uses Placeholder if null)
                          VisibilityDetector(
                            key: const Key('about_block'),
                            onVisibilityChanged: (visibilityInfo) {
                              if (visibilityInfo.visibleFraction > 0.1 && !_aboutBlockVisible.value) {
                                _aboutBlockVisible.value = true;
                              }
                            },
                            child: ValueListenableBuilder(
                              valueListenable: _aboutBlockVisible,
                              builder: (context, visible, child) {
                                return FeatureComponent(
                                  isVisible: visible,
                                  featureBlocks: aboutBlocks,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
