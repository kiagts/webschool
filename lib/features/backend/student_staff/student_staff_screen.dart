import 'package:contentsize_tabbarview/contentsize_tabbarview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:universal_platform/universal_platform.dart';

// Screens
import 'package:skulhub/features/backend/user/views/user_management_screen.dart';
import 'package:skulhub/features/backend/teaching_assignment/views/teaching_assignment_management_screen.dart';
import 'package:skulhub/features/backend/student_admission/views/student_admission_management_screen.dart';
import 'package:skulhub/features/backend/graduation/views/graduation_management_screen.dart';

class StudentStaffScreen extends StatefulWidget {
  const StudentStaffScreen({super.key});

  @override
  State<StudentStaffScreen> createState() => _StudentStaffScreenState();
}

class _StudentStaffScreenState extends State<StudentStaffScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final List<String> _tabKeys = ['user', 'teaching_assignment', 'student_admission', 'graduation'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabKeys.length, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildMobile(),
        desktopBuilder: (context, constraints) => _buildDesktop(),
      ),
    );
  }

  Widget _buildMobile() {
    return CustomScrollView(
      slivers: [
        MobileSliverAppbar(),
        SliverStickyHeader.builder(
          builder: (context, state) => _buildTabHeader(state),
          sliver: SliverToBoxAdapter(
            child: ContentSizeTabBarView(
              controller: _tabController,
              children: _getViews(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDesktop() {
    return Column(
      children: [
        DesktopAppBar(),
        Expanded(
          child: Container(
            margin: EdgeInsets.all(kSpacing),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: Column(
              children: [
                _buildDesktopTabBar(),
                Expanded(
                  child: TabBarView(controller: _tabController, children: _getViews()),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabHeader(SliverStickyHeaderState state) {
    return Container(
      padding: EdgeInsets.only(top: (state.isPinned && UniversalPlatform.isMobile) ? kToolbarHeight / 2 : 0),
      color: state.isPinned ? Theme.of(context).canvasColor : Theme.of(context).cardColor,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          margin: EdgeInsets.all(kSpacing),
          padding: EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Theme.of(context).canvasColor,
            borderRadius: BorderRadius.circular(kBorderRadius * 2),
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorSize: TabBarIndicatorSize.tab,
            labelColor: Colors.white,
            unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            indicator: BoxDecoration(
              borderRadius: BorderRadius.circular(kBorderRadius * 2),
              color: Theme.of(context).colorScheme.primary,
            ),
            dividerColor: Colors.transparent,
            tabs: _tabKeys.map((key) => Tab(text: AppHelper.translate(key).toTitleCase())).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopTabBar() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1))),
      ),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelColor: Theme.of(context).colorScheme.primary,
        indicatorColor: Theme.of(context).colorScheme.primary,
        tabs: _tabKeys.map((key) => Tab(text: AppHelper.translate(key).toTitleCase())).toList(),
      ),
    );
  }

  List<Widget> _getViews() {
    return [
      UserManagementScreen(),
      TeachingAssignmentManagementScreen(),
      StudentAdmissionManagementScreen(),
      GraduationManagementScreen(),
    ];
  }
}
