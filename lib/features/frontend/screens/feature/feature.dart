import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/fronted/feature_block_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../constants.dart';
import '../../text_style.dart';
import '../../widget/animated_dotted_line.dart';
import '../../widget/parallax_card.dart';
import '../../components/feature_component.dart';

class FeatureScreen extends StatefulWidget {
  const FeatureScreen({super.key});

  @override
  State<FeatureScreen> createState() => _FeatureScreenState();
}

class _FeatureScreenState extends State<FeatureScreen> {
  final ValueNotifier<bool> _featureBlockVisible = ValueNotifier<bool>(false);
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
      () => schoolSettingController.featurePageSettings.value == null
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
                    imageUrl: schoolSettingController.featurePageSettings.value?['header_image'] ?? 'assets/images/raster/bg-3.jpg',
                    isAsset: (schoolSettingController.featurePageSettings.value?['header_image'] ?? '').isEmpty,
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
                // Padding(
                //   padding: EdgeInsets.symmetric(
                //     horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                //     vertical: kSpacing,
                //   ),
                //
                //   child: Column(
                //     crossAxisAlignment: CrossAxisAlignment.start,
                //     mainAxisSize: MainAxisSize.min,
                //     children: [
                //       Text(
                //         schoolSettingController.featurePageSettings.value?['main_feature_title'] ?? 'Feature',
                //         style: bodyBlack(fontSize: ResponsiveBuilder.isDesktop(context) ? 54 : 32, color: kPrimaryColor, height: 1),
                //       ),
                //       Text(
                //         schoolSettingController.featurePageSettings.value?['main_feature_subtitle'] ?? 'Hardware . Software . We Care',
                //         style: bodySemiBold(fontSize: ResponsiveBuilder.isDesktop(context) ? 22 : 18, color: kSecondaryColor),
                //       ),
                //       Text(
                //         schoolSettingController.featurePageSettings.value?['main_feature_description'] ?? '',
                //         style: body(fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13),
                //         textAlign: TextAlign.justify,
                //       ),
                //     ],
                //   ),
                // ),
                const SizedBox(height: 60),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  ),
                  child: VisibilityDetector(
                    key: const Key('feature_block'),
                    onVisibilityChanged: (visibilityInfo) {
                      if (visibilityInfo.visibleFraction > 0 && !_featureBlockVisible.value) {
                        _featureBlockVisible.value = true;
                      }
                    },
                    child: ValueListenableBuilder(
                      valueListenable: _featureBlockVisible,
                      builder: (context, visible, child) {
                        final sections = schoolSettingController.featurePageSettings.value?['sections'] as List<dynamic>?;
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
              ],
            ),
      // : CustomScrollView(
      //     slivers: [
      //       SliverAppBar(
      //         toolbarHeight: 0,
      //         expandedHeight: ResponsiveBuilder.isMobile(context) ? 200 : 500,
      //         surfaceTintColor: Colors.white,
      //         automaticallyImplyLeading: false,
      //         flexibleSpace: FlexibleSpaceBar(
      //           background: ImageWidget(
      //             imageUrl: schoolSettingController.featurePageSettings.value?['header_image'] ?? '',
      //           ),
      //           collapseMode: CollapseMode.parallax,
      //         ),
      //       ),
      //       SliverToBoxAdapter(
      //         child: Padding(
      //           padding: const EdgeInsets.only(top: 15),
      //           child: RevealDottedLine(
      //             dashLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
      //             dashGapLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
      //             lineThickness: ResponsiveBuilder.isMobile(context) ? 3 : 5,
      //             dashColor: kPrimaryColor,
      //             duration: Duration(seconds: 3),
      //             direction: Axis.horizontal,
      //           ),
      //         ),
      //       ),
      //       SliverToBoxAdapter(
      //         child: Center(
      //           child: Padding(
      //             padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
      //             child: ConstrainedBox(
      //               constraints: BoxConstraints(maxWidth: ResponsiveBuilder.isDesktop(context) ? MediaQuery.of(context).size.width * 0.5 : MediaQuery.of(context).size.width),
      //               child: SizedBox(
      //                 width: double.infinity,
      //                 child: Column(
      //                   crossAxisAlignment: CrossAxisAlignment.start,
      //                   children: [
      //                     Text(
      //                       schoolSettingController.featurePageSettings.value?['main_feature_title'] ?? 'Feature',
      //                       style: bodyBlack(fontSize: 50, color: kPrimaryColor, height: 1),
      //                     ),
      //                     Text(
      //                       schoolSettingController.featurePageSettings.value?['main_feature_subtitle'] ?? 'Hardware . Software . We Care',
      //                       style: bodySemiBold(fontSize: 22, color: kSecondaryColor),
      //                     ),
      //                     SizedBox(height: 40),
      //                     Text(
      //                       schoolSettingController.featurePageSettings.value?['main_feature_description'] ?? '',
      //                       style: body(fontSize: 16),
      //                       textAlign: TextAlign.justify,
      //                     ),
      //                   ],
      //                 ),
      //               ),
      //             ),
      //           ),
      //         ),
      //       ),
      //       SliverToBoxAdapter(
      //         child: Padding(
      //           padding: const EdgeInsets.only(top: 15, bottom: 15),
      //           child: RevealDottedLine(
      //             dashLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
      //             dashGapLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
      //             lineThickness: ResponsiveBuilder.isMobile(context) ? 3 : 5,
      //             dashColor: kPrimaryColor,
      //             duration: Duration(seconds: 3),
      //             direction: Axis.horizontal,
      //           ),
      //         ),
      //       ),
      //       SliverToBoxAdapter(
      //         child: StaggeredGrid.count(
      //           crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
      //           children: [
      //             for (int i = 0; i < (schoolSettingController.featurePageSettings.value?['technology_beliefs'] ?? []).length; i++) ...[
      //               // Odd index: Image first, Text second
      //               if (i % 2 == 1) ...[
      //                 StaggeredGridTile.fit(
      //                   crossAxisCellCount: 1,
      //                   child: SizedBox(
      //                     height: !ResponsiveBuilder.isDesktop(context) ? 250 : 500,
      //                     child: ImageWidget(imageUrl: schoolSettingController.featurePageSettings.value?['technology_beliefs'][i]['image'] ?? ''),
      //                   ),
      //                 ),
      //                 StaggeredGridTile.fit(
      //                   crossAxisCellCount: 1,
      //                   child: Container(
      //                     height: !ResponsiveBuilder.isDesktop(context) ? null : 500,
      //                     padding: EdgeInsets.symmetric(vertical: !ResponsiveBuilder.isDesktop(context) ? 20 : 60, horizontal: !ResponsiveBuilder.isDesktop(context) ? 20 : 120),
      //                     color: Color(schoolSettingController.featurePageSettings.value?['technology_beliefs'][i]['color'] ?? Colors.blue.value),
      //                     child: Column(
      //                       crossAxisAlignment: CrossAxisAlignment.start,
      //                       children: [
      //                         Text(
      //                           schoolSettingController.featurePageSettings.value?['technology_beliefs'][i]['title'] ?? '',
      //                           style: bodyBlack(fontSize: ResponsiveBuilder.isDesktop(context) ? 48 : 24, color: Colors.white, height: 0.8),
      //                         ),
      //                         Text(
      //                           schoolSettingController.featurePageSettings.value?['technology_beliefs'][i]['subtitle'] ?? '',
      //                           style: bodyBlack(fontSize: ResponsiveBuilder.isDesktop(context) ? 28 : 16, color: Colors.white),
      //                         ),
      //                         SizedBox(height: 20),
      //                         Text(
      //                           schoolSettingController.featurePageSettings.value?['technology_beliefs'][i]['description'] ?? '',
      //                           style: body(fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14, color: Colors.white),
      //                         ),
      //                       ],
      //                     ),
      //                   ),
      //                 ),
      //               ]
      //               // Even index: Text first, Image second
      //               else ...[
      //                 StaggeredGridTile.fit(
      //                   crossAxisCellCount: 1,
      //                   child: Container(
      //                     height: !ResponsiveBuilder.isDesktop(context) ? null : 500,
      //                     padding: EdgeInsets.symmetric(vertical: !ResponsiveBuilder.isDesktop(context) ? 20 : 60, horizontal: !ResponsiveBuilder.isDesktop(context) ? 20 : 120),
      //                     color: Color(schoolSettingController.featurePageSettings.value?['technology_beliefs'][i]['color'] ?? Colors.blue.value),
      //                     child: Column(
      //                       crossAxisAlignment: CrossAxisAlignment.end,
      //                       children: [
      //                         Text(
      //                           schoolSettingController.featurePageSettings.value?['technology_beliefs'][i]['title'] ?? '',
      //                           style: bodyBlack(fontSize: ResponsiveBuilder.isDesktop(context) ? 48 : 24, color: Colors.white, height: 0.8),
      //                           textAlign: TextAlign.end,
      //                         ),
      //                         Text(
      //                           schoolSettingController.featurePageSettings.value?['technology_beliefs'][i]['subtitle'] ?? '',
      //                           style: bodyBlack(fontSize: ResponsiveBuilder.isDesktop(context) ? 28 : 16, color: Colors.white),
      //                           textAlign: TextAlign.end,
      //                         ),
      //                         SizedBox(height: 20),
      //                         Text(
      //                           schoolSettingController.featurePageSettings.value?['technology_beliefs'][i]['description'] ?? '',
      //                           style: body(fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14, color: Colors.white),
      //                           textAlign: TextAlign.end,
      //                         ),
      //                       ],
      //                     ),
      //                   ),
      //                 ),
      //                 StaggeredGridTile.fit(
      //                   crossAxisCellCount: 1,
      //                   child: SizedBox(
      //                     height: !ResponsiveBuilder.isDesktop(context) ? 250 : 500,
      //                     child: ImageWidget(imageUrl: schoolSettingController.featurePageSettings.value?['technology_beliefs'][i]['image'] ?? ''),
      //                   ),
      //                 ),
      //               ],
      //             ],
      //             StaggeredGridTile.fit(
      //               crossAxisCellCount: 2,
      //               child: SizedBox(
      //                 height: !ResponsiveBuilder.isDesktop(context) ? 150 : 350,
      //                 child: Stack(
      //                   clipBehavior: Clip.hardEdge,
      //                   children: [
      //                     ParallaxItem(
      //                       height: 800,
      //                       imageUrl: schoolSettingController.featurePageSettings.value?['team_experience_image'] ?? 'assets/images/bg3.jpg',
      //                       isAsset: (schoolSettingController.featurePageSettings.value?['team_experience_image'] ?? '').isEmpty,
      //                     ),
      //                     Container(
      //                       alignment: Alignment.center,
      //                       height: double.infinity,
      //                       width: double.infinity,
      //                       color: Colors.blueGrey.withOpacity(0.8),
      //                       padding: EdgeInsets.all(20),
      //                       child: ConstrainedBox(
      //                         constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.5),
      //                         child: Text(
      //                           schoolSettingController.featurePageSettings.value?['team_experience_text'] ?? '',
      //                           style: body(fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 14, color: Colors.white, height: 2),
      //                           textAlign: TextAlign.center,
      //                         ),
      //                       ),
      //                     ),
      //                   ],
      //                 ),
      //               ),
      //             ),
      //           ],
      //         ),
      //       ),
      //       SliverToBoxAdapter(
      //         child: Padding(
      //           padding: const EdgeInsets.only(top: 15, bottom: 15),
      //           child: RevealDottedLine(
      //             dashLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
      //             dashGapLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
      //             lineThickness: ResponsiveBuilder.isMobile(context) ? 3 : 5,
      //             dashColor: kPrimaryColor,
      //             duration: Duration(seconds: 3),
      //             direction: Axis.horizontal,
      //           ),
      //         ),
      //       ),
      //       SliverToBoxAdapter(
      //         child: Padding(
      //           padding: const EdgeInsets.only(top: 50),
      //           child: const Footer(),
      //         ),
      //       ),
      //     ],
      //   ),
    );
  }
}
