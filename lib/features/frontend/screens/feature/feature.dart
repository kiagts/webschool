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

class FeatureScreen extends StatefulWidget {
  const FeatureScreen({super.key});

  @override
  State<FeatureScreen> createState() => _FeatureScreenState();
}

class _FeatureScreenState extends State<FeatureScreen> with SingleTickerProviderStateMixin {
  final ValueNotifier<bool> _featureBlockVisible = ValueNotifier<bool>(false);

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
    final double headerHeight = isDesktop ? 380 : 320;

    return Obx(() {
      final featureSettings = schoolSettingController.featurePageSettings.value;

      // --- 1. DEFAULT PLACEHOLDER DATA (Used if settings are null) ---
      String headerImage = 'assets/images/raster/bg-3.jpg';
      String mainTitle = "Our Features";
      String mainSubtitle = "Innovation · Excellence · Growth";

      // Default Feature Blocks (Mock Data)
      List<FeatureBlockModel> featureBlocks = [
        FeatureBlockModel(
          id: 'placeholder_1',
          blocks: [
            BlockItem(id: '1', title: 'Interactive Learning', description: AppHelper.translate("engaging_digital_content_adapts"), image: ''),
            BlockItem(id: '2', title: 'Performance Tracking', description: 'Real-time analytics to help teachers and parents track progress.', image: ''),
            BlockItem(id: '3', title: 'Secure Environment', description: AppHelper.translate("safe_monitored_digital_space"), image: ''),
            BlockItem(id: '4', title: AppHelper.translate("global_connectivity"), description: AppHelper.translate("connecting_students_worldwide"), image: ''),
          ],
        ),
      ];

      // --- 2. OVERRIDE WITH REAL DATA (If Available) ---
      if (featureSettings != null) {
        if (featureSettings['header_image'] != null && featureSettings['header_image'].toString().isNotEmpty) {
          headerImage = featureSettings['header_image'];
        }

        if (featureSettings['main_feature_title'] != null && featureSettings['main_feature_title'].toString().isNotEmpty) {
          mainTitle = featureSettings['main_feature_title'];
        }

        if (featureSettings['main_feature_subtitle'] != null && featureSettings['main_feature_subtitle'].toString().isNotEmpty) {
          mainSubtitle = featureSettings['main_feature_subtitle'];
        }

        if (featureSettings['sections'] != null) {
          final sections = featureSettings['sections'] as List<dynamic>;
          if (sections.isNotEmpty) {
            featureBlocks = sections.map((section) => FeatureBlockModel.fromMap(section as Map<String, dynamic>)).toList();
          }
        }
      }

      final bool isAsset = headerImage.startsWith('assets/');

      return FadeTransition(
        opacity: _fadeAnimation,
        child: Stack(
          children: [
            // --- HEADER SECTION (Image + Gradient) ---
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
                      // Badge / Label
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Colors.white.withOpacity(0.2)),
                        ),
                        child: Text(
                          AppHelper.translate("features_caps"),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: kSecondaryColor,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      // Title
                      Text(
                        mainTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: isDesktop ? 48 : 32,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.5,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Subtitle
                      Text(
                        mainSubtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.white.withOpacity(0.9),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 60),
                    ],
                  ),
                ),
              ),
            ),

            // --- MAIN CONTENT (Floating Card) ---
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
                        vertical: isDesktop ? 30 : 20,
                        horizontal: isDesktop ? 30 : 20,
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
                        children: [
                          // 2. Feature Blocks (Real or Placeholder)
                          VisibilityDetector(
                            key: const Key('feature_block'),
                            onVisibilityChanged: (visibilityInfo) {
                              if (visibilityInfo.visibleFraction > 0.1 && !_featureBlockVisible.value) {
                                _featureBlockVisible.value = true;
                              }
                            },
                            child: ValueListenableBuilder(
                              valueListenable: _featureBlockVisible,
                              builder: (context, visible, child) {
                                return FeatureComponent(
                                  isVisible: visible,
                                  featureBlocks: featureBlocks,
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
