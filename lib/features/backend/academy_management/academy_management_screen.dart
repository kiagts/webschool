import 'package:contentsize_tabbarview/contentsize_tabbarview.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_management_screen.dart';
import 'package:skulhub/features/backend/department/views/department_management_screen.dart';
import 'package:skulhub/features/backend/faculty/views/faculty_management_screen.dart';
import 'package:skulhub/features/backend/study_year/views/study_year_management_screen.dart';
import 'package:skulhub/features/backend/section/views/section_management_screen.dart';
import 'package:skulhub/features/backend/graduation/views/graduation_management_screen.dart';
import 'package:skulhub/features/backend/learning_center/views/learning_center_management_screen.dart';
import 'package:skulhub/features/backend/schedule/views/schedule_management_screen.dart';
import 'package:skulhub/features/backend/student_admission/views/student_admission_management_screen.dart';
import 'package:skulhub/features/backend/subject/views/subject_management_screen.dart';
import 'package:skulhub/features/backend/teaching_assignment/views/teaching_assignment_management_screen.dart';
import 'package:skulhub/features/backend/track_major/views/track_major_management_screen.dart';
import 'package:skulhub/features/backend/user/views/user_management_screen.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:universal_platform/universal_platform.dart';

class AcademyManagementScreen extends StatefulWidget {
  const AcademyManagementScreen({super.key});

  @override
  State<AcademyManagementScreen> createState() => _AcademyManagementScreenState();
}

class _AcademyManagementScreenState extends State<AcademyManagementScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ScrollController? _scrollController;
  final InstitutionSettingController _institutionController = Get.find<InstitutionSettingController>();
  final RxInt _activeTabIndex = 0.obs; // GetX reactive variable for active tab

  List<String> get _tabKeys {
    final isUniversity = _institutionController.schoolSetting.value?.type == 'university';
    final baseTabs = [
      'user',
      'faculty',
      'department',
      'major',
      'study_year',
      'section',
      'classroom',
      'subject',
      'teaching_assignment',
      'student_admission',
      'graduation',
      'timetable',
      'community',
    ];
    return isUniversity ? baseTabs : baseTabs.where((tab) => tab != 'faculty' && tab != 'department').toList();
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabKeys.length, vsync: this);
    _tabController.addListener(_handleTabChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateScrollController();
  }

  void _updateScrollController() {
    if (ResponsiveBuilder.isMobile(context)) {
      _scrollController ??= ScrollController();
    } else {
      _scrollController?.dispose();
      _scrollController = null;
    }
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) {
      _activeTabIndex.value = _tabController.index; // Update reactive variable
      if (_scrollController != null) {
        _scrollToSelectedTab(_tabController.index);
      }
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    _scrollController?.dispose();
    super.dispose();
  }

  void _scrollToSelectedTab(int index) {
    if (_scrollController == null) return;
    const itemWidth = 140.0;
    final screenWidth = MediaQuery.of(context).size.width;
    final scrollOffset = (index * itemWidth) - (screenWidth / 2) + (itemWidth / 2);
    _scrollController!.animateTo(
      scrollOffset.clamp(0.0, _scrollController!.position.maxScrollExtent),
      duration: Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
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
    return CustomScrollView(
      slivers: [
        MobileSliverAppbar(),
        SliverStickyHeader.builder(
          builder: (context, state) {
            return Container(
              padding: EdgeInsets.only(top: (state.isPinned && UniversalPlatform.isMobile) ? kToolbarHeight / 2 : 0),
              color: state.isPinned ? Theme.of(context).canvasColor : Theme.of(context).cardColor,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.zero,
                controller: _scrollController,
                child: Container(
                  margin: EdgeInsets.symmetric(horizontal: kSpacing / 2, vertical: kSpacing / 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).canvasColor,
                    borderRadius: BorderRadius.circular(kBorderRadius * 2),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    physics: NeverScrollableScrollPhysics(),
                    tabAlignment: TabAlignment.start,
                    labelColor: Colors.white,
                    splashBorderRadius: BorderRadius.circular(kBorderRadius * 2),
                    indicatorSize: TabBarIndicatorSize.tab,
                    unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    indicator: BoxDecoration(
                      borderRadius: BorderRadius.circular(kBorderRadius * 2),
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    dividerColor: Colors.transparent,
                    labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                    unselectedLabelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                    padding: EdgeInsets.all(5),
                    tabs: _tabKeys.asMap().entries.map((entry) {
                      final key = entry.value;
                      return Tab(
                        height: 40,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              {
                                'user': EvaIcons.personOutline,
                                'faculty': EvaIcons.starOutline,
                                'department': EvaIcons.briefcaseOutline,
                                'major': EvaIcons.cubeOutline,
                                'study_year': EvaIcons.calendarOutline,
                                'section': EvaIcons.gridOutline,
                                'classroom': EvaIcons.homeOutline,
                                'subject': EvaIcons.bookOpenOutline,
                                'teaching_assignment': EvaIcons.editOutline,
                                'student_admission': EvaIcons.personAddOutline,
                                'graduation': EvaIcons.awardOutline,
                                'timetable': EvaIcons.clockOutline,
                                'community': EvaIcons.peopleOutline,
                              }[key]!,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(AppHelper.translate(key).toTitleCase()),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            );
          },
          sliver: SliverToBoxAdapter(
            child: ContentSizeTabBarView(
              physics: NeverScrollableScrollPhysics(),
              controller: _tabController,
              children: _tabKeys.map((key) {
                return {
                  'user': UserManagementScreen(),
                  'faculty': FacultyManagementScreen(),
                  'department': DepartmentManagementScreen(),
                  'major': TrackMajorManagementScreen(),
                  'study_year': StudyYearManagementScreen(),
                  'section': SectionManagementScreen(),
                  'classroom': ClassroomManagementScreen(),
                  'subject': SubjectManagementScreen(),
                  'teaching_assignment': TeachingAssignmentManagementScreen(),
                  'student_admission': StudentAdmissionManagementScreen(),
                  'graduation': GraduationManagementScreen(),
                  'timetable': ScheduleManagementScreen(),
                  'community': LearningCenterManagementScreen(),
                }[key]!;
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      children: [
        DesktopAppBar(),
        SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 230,
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(kSpacing),
                      child: Obx(
                        () => Column(
                          children: _tabKeys.asMap().entries.map((entry) {
                            final index = entry.key;
                            final key = entry.value;
                            final label = AppHelper.translate(key).toTitleCase();
                            final icon = {
                              'user': EvaIcons.personOutline,
                              'faculty': EvaIcons.starOutline,
                              'department': EvaIcons.briefcaseOutline,
                              'major': EvaIcons.cubeOutline,
                              'study_year': EvaIcons.calendarOutline,
                              'section': EvaIcons.gridOutline,
                              'classroom': EvaIcons.homeOutline,
                              'subject': EvaIcons.bookOpenOutline,
                              'teaching_assignment': EvaIcons.editOutline,
                              'student_admission': EvaIcons.personAddOutline,
                              'graduation': EvaIcons.awardOutline,
                              'timetable': EvaIcons.clockOutline,
                              'community': EvaIcons.peopleOutline,
                            }[key]!;
                            final isSelected = _activeTabIndex.value == index;
                            return InkWell(
                              splashColor: Colors.transparent,
                              hoverColor: Colors.transparent,
                              onTap: () {
                                _tabController.animateTo(index); // Updates _activeTabIndex via listener
                              },
                              child: Container(
                                width: double.infinity,
                                margin: EdgeInsets.symmetric(vertical: 5),
                                padding: EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                                decoration: BoxDecoration(
                                  color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).canvasColor,
                                  borderRadius: BorderRadius.circular(kBorderRadius),
                                  border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      icon,
                                      size: 20,
                                      color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                    ),
                                    SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        label,
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                  VerticalDivider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
                  Expanded(
                    child: TabBarView(
                      physics: NeverScrollableScrollPhysics(),
                      controller: _tabController,
                      children: _tabKeys.map((key) {
                        return {
                          'user': UserManagementScreen(),
                          'faculty': FacultyManagementScreen(),
                          'department': DepartmentManagementScreen(),
                          'major': TrackMajorManagementScreen(),
                          'study_year': StudyYearManagementScreen(),
                          'section': SectionManagementScreen(),
                          'classroom': ClassroomManagementScreen(),
                          'subject': SubjectManagementScreen(),
                          'teaching_assignment': TeachingAssignmentManagementScreen(),
                          'student_admission': StudentAdmissionManagementScreen(),
                          'graduation': GraduationManagementScreen(),
                          'timetable': ScheduleManagementScreen(),
                          'community': LearningCenterManagementScreen(),
                        }[key]!;
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
