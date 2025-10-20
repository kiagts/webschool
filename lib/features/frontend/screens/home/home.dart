import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../components/footer.dart';
import '../../constants.dart';
import 'components/jumbotron.dart';
import 'components/top_feature.dart';
import 'components/why_us.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ValueNotifier<bool> _featuresVisible = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _partnersVisible = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _whyUsVisible = ValueNotifier<bool>(false);

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

    return Obx(
      () => schoolSettingController.homePageSettings.value == null
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Center(
                    child: Column(
                      children: [
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxContentSize),
                            child: Jumbotron(
                              bannerTitle: schoolSettingController.homePageSettings.value?['banner_title'] ?? 'Media Sekolah',
                              bannerSubtitle: schoolSettingController.homePageSettings.value?['banner_subtitle'] ?? 'Digitalize Your School',
                              bannerSubtitle2: schoolSettingController.homePageSettings.value?['banner_subtitle2'] ?? 'for Modernization',
                              bannerImageUrl: schoolSettingController.homePageSettings.value?['banner_image'] ?? '',
                            ),
                          ),
                        ),
                        //const SizedBox(height: 80),
                        // VisibilityDetector(
                        //   key: const Key('features'),
                        //   onVisibilityChanged: (visibilityInfo) {
                        //     if (visibilityInfo.visibleFraction > 0.2 && !_featuresVisible.value) {
                        //       _featuresVisible.value = true;
                        //     }
                        //   },
                        //   child: Padding(
                        //     padding: const EdgeInsets.symmetric(horizontal: 15),
                        //     child: ConstrainedBox(
                        //       constraints: BoxConstraints(maxWidth: maxContentSize),
                        //       child: ValueListenableBuilder(
                        //         valueListenable: _featuresVisible,
                        //         builder: (context, visible, child) {
                        //           return visible ? const TopFeature() : Container(height: 200);
                        //         },
                        //       ),
                        //     ),
                        //   ),
                        // ),
                        const SizedBox(height: 40),
                        VisibilityDetector(
                          key: const Key('why_us'),
                          onVisibilityChanged: (visibilityInfo) {
                            if (visibilityInfo.visibleFraction > 0.2 && !_whyUsVisible.value) {
                              _whyUsVisible.value = true;
                            }
                          },
                          child: ValueListenableBuilder(
                            valueListenable: _whyUsVisible,
                            builder: (context, visible, child) {
                              final featureBlocks = List<Map<String, dynamic>>.from(
                                schoolSettingController.homePageSettings.value?['feature_blocks'] ??
                                    [
                                      {'id': '1', 'title': 'Hardware . Software . We Care', 'description': 'Default description 1', 'order': 0, 'image': ''},
                                      {'id': '2', 'title': 'Interactive', 'description': 'Default description 2', 'order': 1, 'image': ''},
                                      {'id': '3', 'title': 'AI Powered', 'description': 'Default description 3', 'order': 2, 'image': ''},
                                    ],
                              ).take(3).toList(); // Limit to 3
                              return WhyUs(
                                isVisible: visible,
                                featureBlocks: featureBlocks,
                                key: Key(visible.toString()),
                              );
                            },
                          ),
                        ),
                        // const SizedBox(height: 40),
                        // VisibilityDetector(
                        //   key: const Key('partners'),
                        //   onVisibilityChanged: (visibilityInfo) {
                        //     if (visibilityInfo.visibleFraction > 0.2 && !_partnersVisible.value) {
                        //       _partnersVisible.value = true;
                        //     }
                        //   },
                        //   child: Padding(
                        //     padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? 15 : 0),
                        //     child: ConstrainedBox(
                        //       constraints: BoxConstraints(maxWidth: maxContentSize),
                        //       child: ValueListenableBuilder(
                        //         valueListenable: _partnersVisible,
                        //         builder: (context, visible, child) {
                        //           return visible ? const Partners() : Container(height: 300);
                        //         },
                        //       ),
                        //     ),
                        //   ),
                        // ),
                        const SizedBox(height: 50),
                        const Footer(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
