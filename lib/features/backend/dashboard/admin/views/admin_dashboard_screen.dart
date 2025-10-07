import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:skulhub/features/backend/dashboard/admin/components/active_project_card.dart';
import 'package:skulhub/features/backend/dashboard/admin/components/task_overview.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/project_card.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import '../../../../../constans/app_constants.dart';
import '../../../../../constans/assets_path.dart';
import '../../../../../shared_components/backend/widget/list_profil_image.dart';
import '../../announcement_tile_component.dart';
import '../components/progress_card.dart';
import '../components/progress_report_card.dart';
import '../components/stats_tile_card.dart';
import '../components/team_member.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  List<ProjectCardData> getActiveProject() {
    return [
      ProjectCardData(
        percent: .3,
        projectImage: const AssetImage(ImageRasterPath.logo2),
        projectName: "Taxi Online",
        releaseTime: DateTime.now().add(const Duration(days: 130)),
      ),
      ProjectCardData(
        percent: .5,
        projectImage: const AssetImage(ImageRasterPath.logo3),
        projectName: "E-Movies Mobile",
        releaseTime: DateTime.now().add(const Duration(days: 140)),
      ),
      ProjectCardData(
        percent: .8,
        projectImage: const AssetImage(ImageRasterPath.logo4),
        projectName: "Video Converter App",
        releaseTime: DateTime.now().add(const Duration(days: 100)),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => mobileBuilder(),
        desktopBuilder: (context, constraints) => desktopBuilder(),
      ),
    );
  }

  Widget mobileBuilder() {
    return StickyHeader(
      child: CustomScrollView(
        slivers: [
          MobileSliverAppbar(),
          SliverToBoxAdapter(child: const SizedBox(height: kSpacing)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              child: StatsTileCard(),
            ),
          ),
          SliverToBoxAdapter(child: const SizedBox(height: kSpacing)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              child: AnnouncementTilePage(),
            ),
          ),
          SliverToBoxAdapter(child: const SizedBox(height: kSpacing)),
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: kSpacing),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(kBorderRadius),
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(kBorderRadius),
                child: CalendarComponent(),
              ),
            ),
          ),
          SliverToBoxAdapter(child: const SizedBox(height: kSpacing * 2)),
          // SliverToBoxAdapter(
          //   child: _buildActiveProject(data: getActiveProject(), crossAxisCount: 6, crossAxisCellCount: 6),
          // ),
          // SliverToBoxAdapter(child: SafeArea(top: false, child: SizedBox())),
        ],
      ),
    );
  }

  Widget desktopBuilder() {
    return Column(
      children: [
        DesktopAppBar(),
        SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              child: SingleChildScrollView(
                padding: EdgeInsets.all(kSpacing * 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: kSpacing * 2,
                  children: [
                    Flexible(
                      flex: 3,
                      child: Column(
                        spacing: kSpacing,
                        children: [StatsTileCard(), AnnouncementTilePage()],
                      ),
                      // child: StaggeredGrid.count(
                      //   crossAxisCount: 3,
                      //   children: [
                      //     StaggeredGridTile.fit(
                      //       crossAxisCellCount: 3,
                      //       child: _buildProgress(axis: Axis.horizontal),
                      //     ),
                      //     StaggeredGridTile.fit(
                      //       crossAxisCellCount: 1,
                      //       child: Container(),
                      //     ),
                      //     StaggeredGridTile.fit(
                      //       crossAxisCellCount: 3,
                      //       child: TaskOverview(axis: Axis.vertical, crossAxisCount: 4, crossAxisCellCount: 6, onSelected: (value) {}),
                      //     ),
                      //   ],
                      // ),
                    ),
                    Flexible(
                      flex: 2,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(kBorderRadius),
                          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(kBorderRadius),
                          child: CalendarComponent(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgress({Axis axis = Axis.horizontal}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing),
      child: (axis == Axis.horizontal)
          ? Row(
              children: [
                Flexible(
                  flex: 5,
                  child: ProgressCard(data: const ProgressCardData(totalUndone: 10, totalTaskInProress: 2), onPressedCheck: () {}),
                ),
                const SizedBox(width: kSpacing),
                const Flexible(
                  flex: 4,
                  child: ProgressReportCard(data: ProgressReportCardData(title: "1st Sprint", doneTask: 5, percent: .3, task: 3, undoneTask: 2)),
                ),
              ],
            )
          : Column(
              children: [
                ProgressCard(data: const ProgressCardData(totalUndone: 10, totalTaskInProress: 2), onPressedCheck: () {}),
                const SizedBox(height: kSpacing),
                const ProgressReportCard(data: ProgressReportCardData(title: "1st Sprint", doneTask: 5, percent: .3, task: 3, undoneTask: 2)),
              ],
            ),
    );
  }

  Widget _buildTeamMember({required List<ImageProvider> data}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TeamMember(totalMember: data.length, onPressedAdd: () {}),
          const SizedBox(height: kSpacing / 2),
          ListProfilImage(maxImages: 6, images: data),
        ],
      ),
    );
  }

  Widget _buildActiveProject({required List<ProjectCardData> data, int crossAxisCount = 6, int crossAxisCellCount = 2}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing),
      child: ActiveProjectCard(
        onPressedSeeAll: () {},
        child: SizedBox(),
        // child: StaggeredGridView.countBuilder(
        //   physics: const NeverScrollableScrollPhysics(),
        //   padding: EdgeInsets.zero,
        //   crossAxisCount: crossAxisCount,
        //   itemCount: data.length,
        //   addAutomaticKeepAlives: false,
        //   mainAxisSpacing: kSpacing,
        //   crossAxisSpacing: kSpacing,
        //   shrinkWrap: true,
        //   itemBuilder: (context, index) {
        //     return ProjectCard(data: data[index]);
        //   },
        //   staggeredTileBuilder: (int index) => StaggeredTile.fit(crossAxisCellCount),
        // ),
      ),
    );
  }
}
