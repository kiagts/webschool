import 'package:contentsize_tabbarview/contentsize_tabbarview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:universal_platform/universal_platform.dart';

// Screens
import 'package:skulhub/features/backend/classroom/views/classroom_management_screen.dart';
import 'package:skulhub/features/backend/department/views/department_management_screen.dart';
import 'package:skulhub/features/backend/faculty/views/faculty_management_screen.dart';
import 'package:skulhub/features/backend/study_year/views/study_year_management_screen.dart';
import 'package:skulhub/features/backend/section/views/section_management_screen.dart';
import 'package:skulhub/features/backend/subject/views/subject_management_screen.dart';
import 'package:skulhub/features/backend/track_major/views/track_major_management_screen.dart';

class AcademicSetupScreen extends StatefulWidget {
  const AcademicSetupScreen({super.key});

  @override
  State<AcademicSetupScreen> createState() => _AcademicSetupScreenState();
}

class _AcademicSetupScreenState extends State<AcademicSetupScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final InstitutionSettingController _institutionController = Get.find<InstitutionSettingController>();

  List<String> get _tabKeys {
    final isUniversity = _institutionController.schoolSetting.value?.type == 'university';
    final baseTabs = ['major', 'study_year', 'section', 'classroom', 'subject'];
    return isUniversity ? ['faculty', 'department', ...baseTabs] : baseTabs;
  }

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
    return _tabKeys.map((key) {
      return {
        'faculty': FacultyManagementScreen(),
        'department': DepartmentManagementScreen(),
        'major': TrackMajorManagementScreen(),
        'study_year': StudyYearManagementScreen(),
        'section': SectionManagementScreen(),
        'classroom': ClassroomManagementScreen(),
        'subject': SubjectManagementScreen(),
      }[key]!;
    }).toList();
  }
}
