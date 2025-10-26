import 'package:animated_flip_counter/animated_flip_counter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/text_style.dart';
import 'package:skulhub/features/frontend/widget/parallax_card.dart';
import 'package:skulhub/models/fronted/feature_block_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../components/feature_component.dart';
import '../../constants.dart';
import 'components/jumbotron.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ValueNotifier<bool> _featureBlockVisible = ValueNotifier<bool>(false);
  final totalStudents = RxInt(0);
  final totalTeachers = RxInt(0);
  final totalClassrooms = RxInt(0);
  final dbRefs = Get.find<FirestoreReferences>();
  final institutionSettingController = Get.find<InstitutionSettingController>();

  Future<void> fetchTotalStudents() async {
    final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2024-2025';
    try {
      final snapshot = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).get();
      totalStudents.value = snapshot.docs.length;
    } catch (e) {
      debugPrint('Error fetching total students: $e');
      totalStudents.value = 0;
    }
  }

  Future<void> fetchTotalTeachers() async {
    try {
      final snapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'teacher').get();
      totalTeachers.value = snapshot.docs.length;
    } catch (e) {
      debugPrint('Error fetching total teachers: $e');
      totalTeachers.value = 0;
    }
  }

  Future<void> fetchTotalClassrooms() async {
    final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2024-2025';
    try {
      final snapshot = await dbRefs.classroomRef.where('running_year', isEqualTo: runningYear).get();
      totalClassrooms.value = snapshot.docs.length;
    } catch (e) {
      debugPrint('Error fetching total classrooms: $e');
      totalClassrooms.value = 0;
    }
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    fetchTotalClassrooms();
    fetchTotalStudents();
    fetchTotalTeachers();
  }

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

    return Obx(
      () => schoolSettingController.homePageSettings.value == null
          ? SizedBox(
              height: MediaQuery.of(context).size.height - 200,
              child: const LoadingAnimationWidget(),
            )
          : Column(
              children: [
                SizedBox(height: ResponsiveBuilder.isDesktop(context) ? 70 : 40),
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
                  height: 120,
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      ParallaxItem(
                        height: 400,
                        blurSigma: 5,
                        imageUrl: 'assets/images/raster/bg-4.jpg',
                        isAsset: true,
                      ),
                      Container(
                        color: kPrimaryColor.withOpacity(0.8),
                        height: 120,
                        alignment: Alignment.center,
                        padding: EdgeInsets.symmetric(
                          horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                          vertical: kSpacing,
                        ),
                        child: StaggeredGrid.count(
                          crossAxisCount: 3,
                          mainAxisSpacing: kSpacing * 2,
                          crossAxisSpacing: kSpacing * 2,
                          children: [
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: Column(
                                children: [
                                  Obx(
                                    () => AnimatedFlipCounter(
                                      duration: Duration(seconds: 3),
                                      value: totalTeachers.value,
                                      fractionDigits: 0, // decimal precision
                                      prefix: "+",
                                      textStyle: bodyBold(fontSize: ResponsiveBuilder.isDesktop(context) ? 38 : 22, color: kSecondaryColor),
                                    ),
                                  ),
                                  Text(
                                    AppHelper.translate('active_teachers').toTitleCase(),
                                    style: body(fontSize: 14, color: kSecondaryColor),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: Column(
                                children: [
                                  Obx(
                                    () => AnimatedFlipCounter(
                                      duration: Duration(seconds: 3),
                                      value: totalStudents.value,
                                      fractionDigits: 0, // decimal precision
                                      prefix: "+",
                                      textStyle: bodyBold(fontSize: ResponsiveBuilder.isDesktop(context) ? 38 : 22, color: kSecondaryColor),
                                    ),
                                  ),
                                  Text(
                                    AppHelper.translate('enrolled_students').toTitleCase(),
                                    style: body(fontSize: 14, color: kSecondaryColor),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: Column(
                                children: [
                                  Obx(
                                    () => AnimatedFlipCounter(
                                      duration: Duration(seconds: 3),
                                      value: totalClassrooms.value,
                                      fractionDigits: 0, // decimal precision
                                      prefix: "+",
                                      textStyle: bodyBold(fontSize: ResponsiveBuilder.isDesktop(context) ? 38 : 22, color: kSecondaryColor),
                                    ),
                                  ),
                                  Text(
                                    AppHelper.translate('active_classes').toTitleCase(),
                                    style: body(fontSize: 14, color: kSecondaryColor),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 60),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  ),
                  child: VisibilityDetector(
                    key: const Key('feature_block'),
                    onVisibilityChanged: (visibilityInfo) {
                      if (visibilityInfo.visibleFraction > 0.2 && !_featureBlockVisible.value) {
                        _featureBlockVisible.value = true;
                      }
                    },
                    child: ValueListenableBuilder(
                      valueListenable: _featureBlockVisible,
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
              ],
            ),
    );
  }
}
