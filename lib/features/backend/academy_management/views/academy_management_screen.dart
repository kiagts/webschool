import 'package:contentsize_tabbarview/contentsize_tabbarview.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

// Placeholder screens for the new menu items
// Replace these with actual screen implementations when available
class UserListScreen extends StatelessWidget {
  const UserListScreen({super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text(AppHelper.translate('user').toTitleCase()));
}

class DepartmentListScreen extends StatelessWidget {
  const DepartmentListScreen({super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text(AppHelper.translate('department').toTitleCase()));
}

class ClassroomListScreen extends StatelessWidget {
  const ClassroomListScreen({super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text(AppHelper.translate('classroom').toTitleCase()));
}

class SubjectListScreen extends StatelessWidget {
  const SubjectListScreen({super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text(AppHelper.translate('subject').toTitleCase()));
}

class TeachingAssignmentListScreen extends StatelessWidget {
  const TeachingAssignmentListScreen({super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text(AppHelper.translate('teaching_assignment').toTitleCase()));
}

class StudentAdmissionListScreen extends StatelessWidget {
  const StudentAdmissionListScreen({super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text(AppHelper.translate('student_admission').toTitleCase()));
}

class GraduationListScreen extends StatelessWidget {
  const GraduationListScreen({super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text(AppHelper.translate('graduation').toTitleCase()));
}

class ScheduleListScreen extends StatelessWidget {
  const ScheduleListScreen({super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text(AppHelper.translate('schedule').toTitleCase()));
}

class CommunityListScreen extends StatelessWidget {
  const CommunityListScreen({super.key});
  @override
  Widget build(BuildContext context) => Center(child: Text(AppHelper.translate('community').toTitleCase()));
}

class AcademyManagementScreen extends StatefulWidget {
  const AcademyManagementScreen({super.key});

  @override
  State<AcademyManagementScreen> createState() => _AcademyManagementScreenState();
}

class _AcademyManagementScreenState extends State<AcademyManagementScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  ScrollController? _scrollController;
  final List<String> _tabKeys = [
    'user',
    'department',
    'classroom',
    'subject',
    'teaching_assignment',
    'student_admission',
    'graduation',
    'schedule',
    'community',
  ];
  final RxInt _activeTabIndex = 0.obs; // GetX reactive variable for active tab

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
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            controller: _scrollController,
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: kSpacing / 2, vertical: kSpacing / 2),
              decoration: BoxDecoration(
                color: Theme.of(context).canvasColor,
                borderRadius: BorderRadius.circular(kBorderRadius),
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                physics: NeverScrollableScrollPhysics(),
                tabAlignment: TabAlignment.start,
                labelColor: Colors.white,
                splashBorderRadius: BorderRadius.circular(kBorderRadius),
                indicatorSize: TabBarIndicatorSize.tab,
                unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                indicator: BoxDecoration(
                  borderRadius: BorderRadius.circular(kBorderRadius),
                  color: Theme.of(context).colorScheme.primary,
                ),
                dividerColor: Colors.transparent,
                labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                unselectedLabelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                padding: EdgeInsets.zero,
                tabs: _tabKeys.asMap().entries.map((entry) {
                  final key = entry.value;
                  return Tab(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          {
                            'user': EvaIcons.personOutline,
                            'department': EvaIcons.briefcaseOutline,
                            'classroom': EvaIcons.homeOutline,
                            'subject': EvaIcons.bookOpenOutline,
                            'teaching_assignment': EvaIcons.editOutline,
                            'student_admission': EvaIcons.personAddOutline,
                            'graduation': EvaIcons.awardOutline,
                            'schedule': EvaIcons.clockOutline,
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
        ),
        SliverToBoxAdapter(
          child: ContentSizeTabBarView(
            physics: NeverScrollableScrollPhysics(),
            controller: _tabController,
            children: [
              UserListScreen(),
              DepartmentListScreen(),
              ClassroomListScreen(),
              SubjectListScreen(),
              TeachingAssignmentListScreen(),
              StudentAdmissionListScreen(),
              GraduationListScreen(),
              ScheduleListScreen(),
              CommunityListScreen(),
            ],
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
                  Container(
                    width: 230,
                    padding: EdgeInsets.all(kSpacing),
                    child: Obx(
                      () => Column(
                        children: _tabKeys.asMap().entries.map((entry) {
                          final index = entry.key;
                          final key = entry.value;
                          final label = AppHelper.translate(key).toTitleCase();
                          final icon = {
                            'user': EvaIcons.personOutline,
                            'department': EvaIcons.briefcaseOutline,
                            'classroom': EvaIcons.homeOutline,
                            'subject': EvaIcons.bookOpenOutline,
                            'teaching_assignment': EvaIcons.editOutline,
                            'student_admission': EvaIcons.personAddOutline,
                            'graduation': EvaIcons.awardOutline,
                            'schedule': EvaIcons.clockOutline,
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
                  VerticalDivider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
                  Expanded(
                    child: TabBarView(
                      physics: NeverScrollableScrollPhysics(),
                      controller: _tabController,
                      children: [
                        UserListScreen(),
                        DepartmentListScreen(),
                        ClassroomListScreen(),
                        SubjectListScreen(),
                        TeachingAssignmentListScreen(),
                        StudentAdmissionListScreen(),
                        GraduationListScreen(),
                        ScheduleListScreen(),
                        CommunityListScreen(),
                      ],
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
