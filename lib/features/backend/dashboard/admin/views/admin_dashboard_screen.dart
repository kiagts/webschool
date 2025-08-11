import 'package:flutter/material.dart';
import 'package:skulhub/features/backend/dashboard/admin/components/active_project_card.dart';
import 'package:skulhub/shared_components/backend/slivers/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/project_card.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helpers.dart';
import 'package:staggered_grid_view/flutter_staggered_grid_view.dart';
import '../../../../../constans/app_constants.dart';
import '../../../../../constans/assets_path.dart';
import '../../../../../shared_components/backend/task_card.dart';
import '../../../../../shared_components/backend/widget/list_profil_image.dart';
import '../components/overview_header.dart';
import '../components/progress_card.dart';
import '../components/progress_report_card.dart';
import '../components/team_member.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  List<TaskCardData> getAllTask() {
    return [
      const TaskCardData(
        title: "Landing page UI Design",
        dueDay: 2,
        totalComments: 50,
        type: TaskType.todo,
        totalContributors: 30,
        profilContributors: [AssetImage(ImageRasterPath.avatar1), AssetImage(ImageRasterPath.avatar2), AssetImage(ImageRasterPath.avatar3), AssetImage(ImageRasterPath.avatar4)],
      ),
      const TaskCardData(
        title: "Landing page UI Design",
        dueDay: -1,
        totalComments: 50,
        totalContributors: 34,
        type: TaskType.inProgress,
        profilContributors: [AssetImage(ImageRasterPath.avatar5), AssetImage(ImageRasterPath.avatar6), AssetImage(ImageRasterPath.avatar7), AssetImage(ImageRasterPath.avatar8)],
      ),
      const TaskCardData(
        title: "Landing page UI Design",
        dueDay: 1,
        totalComments: 50,
        totalContributors: 34,
        type: TaskType.done,
        profilContributors: [AssetImage(ImageRasterPath.avatar5), AssetImage(ImageRasterPath.avatar3), AssetImage(ImageRasterPath.avatar4), AssetImage(ImageRasterPath.avatar2)],
      ),
    ];
  }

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
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) {
          return CustomScrollView(
            slivers: [
              MobileSliverAppbar(),
              SliverToBoxAdapter(child: const SizedBox(height: kSpacing)),
              SliverToBoxAdapter(child: _buildProgress(axis: Axis.vertical)),
              // SliverToBoxAdapter(child: const SizedBox(height: kSpacing * 2)),
              // SliverToBoxAdapter(
              //   child: _buildTeamMember(data: [AssetImage(ImageRasterPath.avatar1), AssetImage(ImageRasterPath.avatar2), AssetImage(ImageRasterPath.avatar3), AssetImage(ImageRasterPath.avatar4), AssetImage(ImageRasterPath.avatar5), AssetImage(ImageRasterPath.avatar6)]),
              // ),
              SliverToBoxAdapter(child: const SizedBox(height: kSpacing * 2)),
              SliverToBoxAdapter(
                child: _buildTaskOverview(data: getAllTask(), headerAxis: Axis.vertical, crossAxisCount: 6, crossAxisCellCount: 6),
              ),
              SliverToBoxAdapter(child: const SizedBox(height: kSpacing * 2)),
              SliverToBoxAdapter(
                child: _buildActiveProject(data: getActiveProject(), crossAxisCount: 6, crossAxisCellCount: 6),
              ),
              SliverToBoxAdapter(child: SafeArea(top: false, child: SizedBox())),
            ],
          );
        },
        tabletBuilder: (context, constraints) {
          return SizedBox();
        },
        desktopBuilder: (context, constraints) {
          return SizedBox();
        },
      ),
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

  Widget _buildTaskOverview({required List<TaskCardData> data, int crossAxisCount = 6, int crossAxisCellCount = 2, Axis headerAxis = Axis.horizontal}) {
    return StaggeredGridView.countBuilder(
      crossAxisCount: crossAxisCount,
      itemCount: data.length + 1,
      addAutomaticKeepAlives: false,
      padding: const EdgeInsets.symmetric(horizontal: kSpacing),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        return (index == 0)
            ? Padding(
                padding: const EdgeInsets.only(bottom: kSpacing),
                child: OverviewHeader(axis: headerAxis, onSelected: (task) {}),
              )
            : TaskCard(data: data[index - 1], onPressedMore: () {}, onPressedTask: () {}, onPressedContributors: () {}, onPressedComments: () {});
      },
      staggeredTileBuilder: (int index) => StaggeredTile.fit((index == 0) ? crossAxisCount : crossAxisCellCount),
    );
  }

  Widget _buildActiveProject({required List<ProjectCardData> data, int crossAxisCount = 6, int crossAxisCellCount = 2}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing),
      child: ActiveProjectCard(
        onPressedSeeAll: () {},
        child: StaggeredGridView.countBuilder(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          crossAxisCount: crossAxisCount,
          itemCount: data.length,
          addAutomaticKeepAlives: false,
          mainAxisSpacing: kSpacing,
          crossAxisSpacing: kSpacing,
          shrinkWrap: true,
          itemBuilder: (context, index) {
            return ProjectCard(data: data[index]);
          },
          staggeredTileBuilder: (int index) => StaggeredTile.fit(crossAxisCellCount),
        ),
      ),
    );
  }
}
