import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/text_style.dart';
import 'package:skulhub/models/fronted/feature_block_model.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../components/footer.dart';
import '../../constants.dart';
import 'components/jumbotron.dart';
import 'components/feature_component.dart';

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
          ? SizedBox(
              height: 300,
              child: const Center(child: CircularProgressIndicator()),
            )
          : Column(
              children: [
                const SizedBox(height: 20),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  ),
                  child: Jumbotron(
                    bannerTitle: schoolSettingController.homePageSettings.value?['banner_title'] ?? 'Media Sekolah',
                    bannerSubtitle: schoolSettingController.homePageSettings.value?['banner_subtitle'] ?? 'Digitalize Your School',
                    bannerSubtitle2: schoolSettingController.homePageSettings.value?['banner_subtitle2'] ?? 'for Modernization',
                    bannerImageUrl: schoolSettingController.homePageSettings.value?['banner_image'] ?? '',
                  ),
                ),
                const SizedBox(height: 60),
                Container(
                  color: kPrimaryColor,
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                    vertical: kSpacing,
                  ),
                  child: StaggeredGrid.count(
                    crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 3 : 1,
                    mainAxisSpacing: kSpacing * 2,
                    crossAxisSpacing: kSpacing * 2,
                    children: [
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 1,
                        child: Column(
                          children: [
                            Text('+103', style: bodyBold(fontSize: 38, color: kSecondaryColor)),
                            Text(AppHelper.translate('active_teachers').toTitleCase(), style: body(fontSize: 14, color: kSecondaryColor)),
                          ],
                        ),
                      ),
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 1,
                        child: Column(
                          children: [
                            Text('+1803', style: bodyBold(fontSize: 38, color: kSecondaryColor)),
                            Text(AppHelper.translate('enrolled_students').toTitleCase(), style: body(fontSize: 14, color: kSecondaryColor)),
                          ],
                        ),
                      ),
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 1,
                        child: Column(
                          children: [
                            Text('+45', style: bodyBold(fontSize: 38, color: kSecondaryColor)),
                            Text(AppHelper.translate('interactive_classrooms').toTitleCase(), style: body(fontSize: 14, color: kSecondaryColor)),
                          ],
                        ),
                      ),
                    ],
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
                const SizedBox(height: 60),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  ),
                  child: VisibilityDetector(
                    key: const Key('why_us'),
                    onVisibilityChanged: (visibilityInfo) {
                      if (visibilityInfo.visibleFraction > 0.2 && !_whyUsVisible.value) {
                        _whyUsVisible.value = true;
                      }
                    },
                    child: ValueListenableBuilder(
                      valueListenable: _whyUsVisible,
                      builder: (context, visible, child) {
                        final sections = schoolSettingController.homePageSettings.value?['sections'] as List<dynamic>?;
                        final featureBlocks = sections != null
                            ? sections.map((section) => FeatureBlockModel.fromMap(section as Map<String, dynamic>)).toList()
                            : [
                                FeatureBlockModel(
                                  id: '1',

                                  blocks: [
                                    BlockItem(id: '1', title: 'Hardware . Software . We Care', description: 'Default description 1', image: ''),
                                    BlockItem(id: '2', title: 'Interactive', description: 'Default description 2', image: ''),
                                    BlockItem(id: '3', title: 'AI Powered', description: 'Default description 3', image: ''),
                                  ],
                                ),
                              ];

                        return FeatureComponent(
                          isVisible: visible,
                          featureBlocks: featureBlocks,
                          key: Key(visible.toString()),
                        );
                      },
                    ),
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
    );
  }
}
