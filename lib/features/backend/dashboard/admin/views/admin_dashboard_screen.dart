import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/project_card.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import '../../../../../constans/app_constants.dart';
import '../../../../../constans/assets_path.dart';
import '../../../../../shared_components/backend/widget/list_profil_image.dart';
import '../../announcement_tile_component.dart';
import '../components/stats_tile_card.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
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
          SliverToBoxAdapter(child: SafeArea(bottom: true, top: false, child: SizedBox())),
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
}
