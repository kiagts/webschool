import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../../components/footer.dart';
import '../../constants.dart';
import '../../text_style.dart';
import '../../widget/animated_dotted_line.dart';
import '../../widget/parallax_card.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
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
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              slivers: [
                SliverAppBar(
                  toolbarHeight: 0,
                  expandedHeight: ResponsiveBuilder.isMobile(context) ? 200 : 500,
                  surfaceTintColor: Colors.white,
                  automaticallyImplyLeading: false,
                  flexibleSpace: FlexibleSpaceBar(
                    background: ImageWidget(
                      imageUrl: schoolSettingController.aboutPageSettings.value?['header_image'] ?? '',
                    ),
                    collapseMode: CollapseMode.parallax,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 15),
                    child: RevealDottedLine(
                      dashLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
                      dashGapLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
                      lineThickness: ResponsiveBuilder.isMobile(context) ? 3 : 5,
                      dashColor: kPrimaryColor,
                      duration: Duration(seconds: 3),
                      direction: Axis.horizontal,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: ResponsiveBuilder.isDesktop(context) ? MediaQuery.of(context).size.width * 0.5 : MediaQuery.of(context).size.width),
                        child: SizedBox(
                          width: double.infinity,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                schoolSettingController.aboutPageSettings.value?['main_about_title'] ?? 'About',
                                style: bodyBlack(fontSize: 50, color: kPrimaryColor, height: 1),
                              ),
                              Text(
                                schoolSettingController.aboutPageSettings.value?['main_about_subtitle'] ?? 'Hardware . Software . We Care',
                                style: bodySemiBold(fontSize: 22, color: kSecondaryColor),
                              ),
                              SizedBox(height: 40),
                              Text(
                                schoolSettingController.aboutPageSettings.value?['main_about_description'] ?? '',
                                style: body(fontSize: 16),
                                textAlign: TextAlign.justify,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 15, bottom: 15),
                    child: RevealDottedLine(
                      dashLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
                      dashGapLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
                      lineThickness: ResponsiveBuilder.isMobile(context) ? 3 : 5,
                      dashColor: kPrimaryColor,
                      duration: Duration(seconds: 3),
                      direction: Axis.horizontal,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: StaggeredGrid.count(
                    crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                    children: [
                      for (int i = 0; i < (schoolSettingController.aboutPageSettings.value?['about_items'] ?? []).length; i++) ...[
                        // Changed from vision_mission
                        // Odd index: Image first, Text second
                        if (i % 2 == 1) ...[
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: SizedBox(
                              height: !ResponsiveBuilder.isDesktop(context) ? 250 : 500,
                              child: ImageWidget(
                                imageUrl: schoolSettingController.aboutPageSettings.value?['about_items'][i]['image'] ?? '',
                              ),
                            ),
                          ),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: Container(
                              height: !ResponsiveBuilder.isDesktop(context) ? null : 500,
                              padding: EdgeInsets.symmetric(vertical: !ResponsiveBuilder.isDesktop(context) ? 20 : 60, horizontal: !ResponsiveBuilder.isDesktop(context) ? 20 : 120),
                              color: Color(schoolSettingController.aboutPageSettings.value?['about_items'][i]['color'] ?? Colors.blue.value),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    schoolSettingController.aboutPageSettings.value?['about_items'][i]['title'] ?? '',
                                    style: bodyBlack(fontSize: ResponsiveBuilder.isDesktop(context) ? 48 : 24, color: Colors.white, height: 0.8),
                                  ),
                                  Text(
                                    schoolSettingController.aboutPageSettings.value?['about_items'][i]['subtitle'] ?? '',
                                    style: bodyBlack(fontSize: ResponsiveBuilder.isDesktop(context) ? 28 : 16, color: Colors.white),
                                  ),
                                  SizedBox(height: 20),
                                  Text(
                                    schoolSettingController.aboutPageSettings.value?['about_items'][i]['description'] ?? '',
                                    style: body(fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14, color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ]
                        // Even index: Text first, Image second
                        else ...[
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: Container(
                              height: !ResponsiveBuilder.isDesktop(context) ? null : 500,
                              padding: EdgeInsets.symmetric(vertical: !ResponsiveBuilder.isDesktop(context) ? 20 : 60, horizontal: !ResponsiveBuilder.isDesktop(context) ? 20 : 120),
                              color: Color(schoolSettingController.aboutPageSettings.value?['about_items'][i]['color'] ?? Colors.blue.value),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    schoolSettingController.aboutPageSettings.value?['about_items'][i]['title'] ?? '',
                                    style: bodyBlack(fontSize: ResponsiveBuilder.isDesktop(context) ? 48 : 24, color: Colors.white, height: 0.8),
                                    textAlign: TextAlign.end,
                                  ),
                                  Text(
                                    schoolSettingController.aboutPageSettings.value?['about_items'][i]['subtitle'] ?? '',
                                    style: bodyBlack(fontSize: ResponsiveBuilder.isDesktop(context) ? 28 : 16, color: Colors.white),
                                    textAlign: TextAlign.end,
                                  ),
                                  SizedBox(height: 20),
                                  Text(
                                    schoolSettingController.aboutPageSettings.value?['about_items'][i]['description'] ?? '',
                                    style: body(fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14, color: Colors.white),
                                    textAlign: TextAlign.end,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: SizedBox(
                              height: !ResponsiveBuilder.isDesktop(context) ? 250 : 500,
                              child: ImageWidget(
                                imageUrl: schoolSettingController.aboutPageSettings.value?['about_items'][i]['image'] ?? '',
                              ),
                            ),
                          ),
                        ],
                      ],
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 2,
                        child: SizedBox(
                          height: !ResponsiveBuilder.isDesktop(context) ? 150 : 350,
                          child: Stack(
                            clipBehavior: Clip.hardEdge,
                            children: [
                              ParallaxItem(
                                height: 800,
                                imageUrl: schoolSettingController.aboutPageSettings.value?['team_experience_image'] ?? 'assets/images/bg3.jpg',
                                isAsset: (schoolSettingController.aboutPageSettings.value?['team_experience_image'] ?? '').isEmpty,
                              ),
                              Container(
                                alignment: Alignment.center,
                                height: double.infinity,
                                width: double.infinity,
                                color: Colors.blueGrey.withOpacity(0.8),
                                padding: EdgeInsets.all(20),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.5),
                                  child: Text(
                                    schoolSettingController.aboutPageSettings.value?['team_experience_text'] ?? '',
                                    style: body(fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 14, color: Colors.white, height: 2),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 15, bottom: 15),
                    child: RevealDottedLine(
                      dashLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
                      dashGapLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
                      lineThickness: ResponsiveBuilder.isMobile(context) ? 3 : 5,
                      dashColor: kPrimaryColor,
                      duration: Duration(seconds: 3),
                      direction: Axis.horizontal,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 50),
                    child: const Footer(),
                  ),
                ),
              ],
            ),
    );
  }
}
