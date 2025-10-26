import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/fronted/feature_block_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../constants.dart';
import '../../widget/animated_dotted_line.dart';
import '../../widget/parallax_card.dart';
import '../../components/feature_component.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  final ValueNotifier<bool> _aboutBlockVisible = ValueNotifier<bool>(false);
  final ValueNotifier<bool> visibility = ValueNotifier<bool>(false);

  void setVisibility() {
    Future.delayed(const Duration(milliseconds: 300)).then((_) {
      visibility.value = true;
    });
  }

  @override
  void initState() {
    super.initState();
    setVisibility();
  }

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

    return Obx(
      () => schoolSettingController.aboutPageSettings.value == null
          ? SizedBox(
              height: MediaQuery.of(context).size.height - 200,
              child: const LoadingAnimationWidget(),
            )
          : Column(
              children: [
                SizedBox(
                  height: ResponsiveBuilder.isDesktop(context) ? 400 : 200,
                  child: ParallaxItem(
                    height: ResponsiveBuilder.isDesktop(context) ? 800 : 400,
                    blurSigma: 0,
                    imageUrl: schoolSettingController.aboutPageSettings.value?['header_image'] ?? 'assets/images/raster/bg-3.jpg',
                    isAsset: (schoolSettingController.aboutPageSettings.value?['header_image'] ?? '').isEmpty,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                  child: RevealDottedLine(
                    dashLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
                    dashGapLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
                    lineThickness: ResponsiveBuilder.isMobile(context) ? 2 : 3,
                    dashColor: kPrimaryColor,
                    duration: Duration(seconds: 3),
                    direction: Axis.horizontal,
                  ),
                ),
                const SizedBox(height: 60),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  ),
                  child: VisibilityDetector(
                    key: const Key('about_block'),
                    onVisibilityChanged: (visibilityInfo) {
                      if (visibilityInfo.visibleFraction > 0 && !_aboutBlockVisible.value) {
                        _aboutBlockVisible.value = true;
                      }
                    },
                    child: ValueListenableBuilder(
                      valueListenable: _aboutBlockVisible,
                      builder: (context, visible, child) {
                        final sections = schoolSettingController.aboutPageSettings.value?['sections'] as List<dynamic>?;
                        final aboutBlocks = sections != null
                            ? sections.map((section) => FeatureBlockModel.fromMap(section as Map<String, dynamic>)).toList()
                            : [
                                FeatureBlockModel(
                                  id: '1',
                                  blocks: [
                                    BlockItem(id: '1', title: 'Our Mission', description: 'Default description 1', image: ''),
                                    BlockItem(id: '2', title: 'Our Vision', description: 'Default description 2', image: ''),
                                    BlockItem(id: '3', title: 'Our Values', description: 'Default description 3', image: ''),
                                  ],
                                ),
                              ];

                        return FeatureComponent(
                          isVisible: visible,
                          featureBlocks: aboutBlocks,
                          key: Key(visible.toString()),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
