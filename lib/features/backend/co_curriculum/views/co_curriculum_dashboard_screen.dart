import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/co_curriculum/views/co_curriculum_detail_screen.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/co_curriculum_dashboard_controller.dart';

class CoCurriculumDashboardScreen extends StatefulWidget {
  const CoCurriculumDashboardScreen({super.key});

  @override
  State<CoCurriculumDashboardScreen> createState() => _CoCurriculumDashboardScreenState();
}

class _CoCurriculumDashboardScreenState extends State<CoCurriculumDashboardScreen> {
  final controller = Get.put(CoCurriculumDashboardController());

  @override
  void dispose() {
    Get.delete<CoCurriculumDashboardController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: isDesktop ? Border.all(color: theme.dividerColor.withOpacity(0.04), width: 1.0) : null,
          boxShadow: !isDesktop ? [BoxShadow(color: theme.shadowColor.withOpacity(0.015), blurRadius: 15, offset: const Offset(0, -2))] : null,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: Obx(() {
            if (controller.isLoading.value) {
              return const Center(child: LoadingAnimationWidget());
            }

            return ResponsiveBuilder(
              mobileBuilder: (context, constraints) => _buildMobileLayout(),
              tabletBuilder: (context, constraints) => _buildTabletLayout(),
              desktopBuilder: (context, constraints) => _buildDesktopLayout(),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 20),
          _buildStatGrid(crossAxisCount: 2),
          const SizedBox(height: 24),
          _buildRoleSpecificContent(isDesktop: false),
        ],
      ),
    );
  }

  Widget _buildTabletLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 20),
          _buildStatGrid(crossAxisCount: controller.userRole.value == 'admin' ? 4 : 3),
          const SizedBox(height: 24),
          _buildRoleSpecificContent(isDesktop: false),
        ],
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 24),
          _buildStatGrid(crossAxisCount: controller.userRole.value == 'admin' ? 4 : 3),
          const SizedBox(height: 24),
          _buildRoleSpecificContent(isDesktop: true),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final theme = Theme.of(context);
    String title = AppHelper.translate("cocurriculum_overview");
    if (controller.userRole.value == 'teacher' || controller.userRole.value == 'staff') title = 'Teacher - Co-Curriculum';
    if (controller.userRole.value == 'student') title = 'Student - Co-Curriculum';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 4),
        Text(
          'Manage and track co-curricular activities, participation, and achievements',
          style: TextStyle(fontSize: 13, color: theme.disabledColor),
        ),
      ],
    );
  }

  Widget _buildStatGrid({required int crossAxisCount}) {
    List<_StatData> stats = [];

    if (controller.userRole.value == 'admin') {
      stats = [
        _StatData("Total Activities", controller.totalActivities.value.toString(), Remix.award_line, const Color(0xFF6C91F2)),
        _StatData("Total Participants", controller.totalParticipants.value.toString(), Remix.group_line, const Color(0xFF51C790)),
        _StatData(AppHelper.translate("active_activities"), controller.activeActivitiesCount.value.toString(), Remix.check_double_line, const Color(0xFFFF7E84)),
        _StatData("Total Achievements", controller.totalAchievements.value.toString(), Remix.trophy_line, const Color(0xFFA17AF2)),
      ];
    } else if (controller.userRole.value == 'teacher' || controller.userRole.value == 'staff') {
      stats = [
        _StatData("My Activities", controller.myActivitiesCount.value.toString(), Remix.award_line, const Color(0xFF6C91F2)),
        _StatData("My Participants", controller.myParticipantsCount.value.toString(), Remix.group_line, const Color(0xFF51C790)),
        _StatData(AppHelper.translate("attendance_rate"), "${controller.teacherAttendanceRate.value}%", Remix.calendar_check_line, const Color(0xFFF9AC53)),
      ];
    } else {
      stats = [
        _StatData("My Activities", controller.studentActivitiesCount.value.toString(), Remix.award_line, const Color(0xFF6C91F2)),
        _StatData("My Attendance", "${controller.studentAttendanceRate.value}%", Remix.calendar_check_line, const Color(0xFF51C790)),
        _StatData("PAJSK Score", controller.pajskScore.value.toString(), Remix.star_line, const Color(0xFFFF7E84)),
      ];
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        double spacing = ResponsiveBuilder.isMobile(context) ? 12 : 16;
        double width = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: stats.map((stat) {
            return Container(
              width: width,
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: stat.color.withOpacity(0.12)),
                    child: Icon(stat.icon, color: stat.color, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stat.title,
                          style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11, fontWeight: FontWeight.w500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          stat.value,
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildRoleSpecificContent({required bool isDesktop}) {
    if (controller.userRole.value == 'admin') return _buildAdminContent(isDesktop);
    if (controller.userRole.value == 'teacher' || controller.userRole.value == 'staff') return _buildTeacherContent(isDesktop);
    return _buildStudentContent(isDesktop);
  }

  Widget _buildAdminContent(bool isDesktop) {
    if (!isDesktop) {
      return Column(
        children: [
          _buildActiveActivitiesList(),
          const SizedBox(height: 16),
          _buildDonutChartCard("Participation by Category", controller.participationByCategory, controller.totalParticipants.value),
          const SizedBox(height: 16),
          _buildUpcomingEventsList(),
          const SizedBox(height: 16),
          _buildRecentAchievementsList(),
        ],
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 320,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 2, child: _buildActiveActivitiesList()),
              const SizedBox(width: 16),
              Expanded(flex: 1, child: _buildDonutChartCard("Participation by Category", controller.participationByCategory, controller.totalParticipants.value)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 320,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 1, child: _buildUpcomingEventsList()),
              const SizedBox(width: 16),
              Expanded(flex: 1, child: _buildRecentAchievementsList()),
              const SizedBox(width: 16),
              Expanded(flex: 1, child: _buildPajskSummaryCard()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTeacherContent(bool isDesktop) {
    if (!isDesktop) {
      return Column(
        children: [
          _buildActiveActivitiesList(title: "My Activities"),
          const SizedBox(height: 16),
          _buildScheduleList(),
          const SizedBox(height: 16),
          _buildAttendanceGaugeCard(),
          const SizedBox(height: 16),
          _buildRecentTasksList(),
        ],
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 320,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 2, child: _buildActiveActivitiesList(title: "My Activities")),
              const SizedBox(width: 16),
              Expanded(flex: 1, child: _buildScheduleList()),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 320,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 1, child: _buildAttendanceGaugeCard()),
              const SizedBox(width: 16),
              Expanded(flex: 1, child: _buildRecentTasksList()),
              const SizedBox(width: 16),
              Expanded(flex: 1, child: _buildUpcomingEventsList()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStudentContent(bool isDesktop) {
    if (!isDesktop) {
      return Column(
        children: [
          _buildActiveActivitiesList(title: "My Activities"),
          const SizedBox(height: 16),
          _buildAttendanceGaugeCard(title: "My Attendance", value: controller.studentAttendanceRate.value),
          const SizedBox(height: 16),
          _buildRecentAchievementsList(),
          const SizedBox(height: 16),
          _buildPajskSummaryCard(isStudent: true),
        ],
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 320,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 2, child: _buildActiveActivitiesList(title: "My Activities")),
              const SizedBox(width: 16),
              Expanded(flex: 1, child: _buildScheduleList(title: "Upcoming Activities")),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 320,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 1,
                child: _buildAttendanceGaugeCard(title: "My Attendance", value: controller.studentAttendanceRate.value),
              ),
              const SizedBox(width: 16),
              Expanded(flex: 1, child: _buildRecentAchievementsList()),
              const SizedBox(width: 16),
              Expanded(flex: 1, child: _buildPajskSummaryCard(isStudent: true)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActiveActivitiesList({String title = "active_activities"}) {
    final theme = Theme.of(context);
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Container(
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(title, actionText: "View All"),
          Obx(() {
            if (controller.activeActivitiesList.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24.0),
                child: Center(
                  child: Text(AppHelper.translate("no_activities_available"), style: TextStyle(color: theme.disabledColor)),
                ),
              );
            }

            // Build the List View
            Widget listView = ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: controller.activeActivitiesList.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = controller.activeActivitiesList[index];
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      AppRoutes.pushGlobalScreen(
                        child: CoCurriculumDetailScreen(coCurriculumId: item.id!),
                      );
                    },
                    borderRadius: BorderRadius.circular(12),
                    hoverColor: theme.dividerColor.withOpacity(0.04),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(color: const Color(0xFF6C91F2).withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                            child: const Icon(Remix.basketball_line, color: Color(0xFF6C91F2), size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: theme.colorScheme.onSurface),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  AppHelper.translate("category_participants_count", args: [item.category.toString(), item.participantsCount.toString()]),
                                  style: TextStyle(color: theme.disabledColor, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: item.isActive ? const Color(0xFF51C790).withOpacity(0.12) : theme.dividerColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              item.isActive ? 'ACTIVE' : 'INACTIVE',
                              style: TextStyle(color: item.isActive ? const Color(0xFF51C790) : theme.disabledColor, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );

            // Wrap in Expanded ONLY for Desktop where there's a strict height boundary (SizedBox)
            return isDesktop ? Expanded(child: listView) : listView;
          }),
        ],
      ),
    );
  }

  Widget _buildUpcomingEventsList() {
    final theme = Theme.of(context);
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Container(
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader("Upcoming Events", actionText: "Calendar"),
          Obx(() {
            if (controller.upcomingEvents.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24.0),
                child: Center(
                  child: Text(AppHelper.translate("no_upcoming_events"), style: TextStyle(color: theme.disabledColor)),
                ),
              );
            }

            Widget listView = ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: controller.upcomingEvents.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final item = controller.upcomingEvents[index];
                bool isEvent = item['type'] == 'Event';
                return Row(
                  children: [
                    Container(
                      width: 45,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
                      ),
                      child: Column(
                        children: [
                          Text(
                            item['date'].split(' ')[0],
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: theme.colorScheme.onSurface),
                          ),
                          Text(item['date'].split(' ')[1], style: TextStyle(color: theme.disabledColor, fontSize: 10)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item['title'],
                        style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: theme.colorScheme.onSurface),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isEvent ? const Color(0xFF6C91F2).withOpacity(0.12) : const Color(0xFFFF7E84).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        item['type'],
                        style: TextStyle(color: isEvent ? const Color(0xFF6C91F2) : const Color(0xFFFF7E84), fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                );
              },
            );

            return isDesktop ? Expanded(child: listView) : listView;
          }),
        ],
      ),
    );
  }

  Widget _buildRecentAchievementsList() {
    final theme = Theme.of(context);
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Container(
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader("Recent Achievements"),
          Obx(() {
            if (controller.recentAchievements.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24.0),
                child: Center(
                  child: Text(AppHelper.translate("no_achievements_yet"), style: TextStyle(color: theme.disabledColor)),
                ),
              );
            }

            Widget listView = ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: controller.recentAchievements.length,
              separatorBuilder: (_, __) => const Divider(height: 24, thickness: 0.5),
              itemBuilder: (context, index) {
                final item = controller.recentAchievements[index];
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: const Color(0xFFF9AC53).withOpacity(0.15), shape: BoxShape.circle),
                      child: const Icon(Remix.medal_line, color: Color(0xFFF9AC53), size: 16),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['title'],
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: theme.colorScheme.onSurface),
                          ),
                          const SizedBox(height: 2),
                          Text(item['subtitle'], style: TextStyle(color: theme.disabledColor, fontSize: 11)),
                        ],
                      ),
                    ),
                    Text(item['date'], style: TextStyle(color: theme.disabledColor, fontSize: 10)),
                  ],
                );
              },
            );

            return isDesktop ? Expanded(child: listView) : listView;
          }),
        ],
      ),
    );
  }

  Widget _buildScheduleList({String title = "Today's Schedule"}) {
    final theme = Theme.of(context);
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Container(
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(title),
          Obx(() {
            if (controller.scheduleData.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24.0),
                child: Center(
                  child: Text(AppHelper.translate("no_schedule_today"), style: TextStyle(color: theme.disabledColor)),
                ),
              );
            }

            Widget listView = ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: controller.scheduleData.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final item = controller.scheduleData[index];
                return Row(
                  children: [
                    Text(
                      item['time'],
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: theme.colorScheme.onSurface),
                    ),
                    const SizedBox(width: 16),
                    Container(width: 2, height: 30, color: const Color(0xFF6C91F2).withOpacity(0.5)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['title'],
                            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: theme.colorScheme.onSurface),
                          ),
                          Text(item['location'], style: TextStyle(color: theme.disabledColor, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );

            return isDesktop ? Expanded(child: listView) : listView;
          }),
        ],
      ),
    );
  }

  Widget _buildRecentTasksList() {
    final theme = Theme.of(context);
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Container(
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader("Recent Tasks", actionText: "View All"),
          Obx(() {
            if (controller.quickTasks.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24.0),
                child: Center(
                  child: Text(AppHelper.translate("no_recent_tasks"), style: TextStyle(color: theme.disabledColor)),
                ),
              );
            }

            Widget listView = ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: controller.quickTasks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = controller.quickTasks[index];
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Remix.checkbox_circle_line, color: Color(0xFF51C790), size: 18),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['title'],
                              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: theme.colorScheme.onSurface),
                            ),
                            const SizedBox(height: 2),
                            Text(item['subtitle'], style: TextStyle(color: theme.disabledColor, fontSize: 10)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );

            return isDesktop ? Expanded(child: listView) : listView;
          }),
        ],
      ),
    );
  }

  Widget _buildDonutChartCard(String title, List<Map<String, dynamic>> data, int total) {
    final theme = Theme.of(context);
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 24),
        Obx(() {
          if (data.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Text(AppHelper.translate("no_data"), style: TextStyle(color: theme.disabledColor)),
              ),
            );
          }
          return Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sectionsSpace: 4,
                    centerSpaceRadius: 50,
                    sections: data.map((e) {
                      return PieChartSectionData(color: Color(e['color']), value: e['value'], radius: 25, showTitle: false);
                    }).toList(),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      total.toString(),
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
                    ),
                    Text(AppHelper.translate("total"), style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                  ],
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 16),
        Obx(
          () => Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: data
                .map(
                  (e) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 8, color: Color(e['color'])),
                      const SizedBox(width: 4),
                      Text('${e['category']} (${e['count']})', style: TextStyle(fontSize: 10, color: theme.disabledColor)),
                    ],
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );

    return Container(
      decoration: _cardDecoration(),
      padding: const EdgeInsets.all(16),
      child: isDesktop ? content : SizedBox(height: 320, child: content),
    );
  }

  Widget _buildAttendanceGaugeCard({String title = "attendance_overview", double? value}) {
    final theme = Theme.of(context);
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    double displayValue = value ?? controller.teacherAttendanceRate.value;

    Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 24),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  startDegreeOffset: 270,
                  sectionsSpace: 0,
                  centerSpaceRadius: 50,
                  sections: [
                    PieChartSectionData(color: const Color(0xFF51C790), value: displayValue, radius: 15, showTitle: false),
                    PieChartSectionData(color: theme.dividerColor.withOpacity(0.08), value: 100 - displayValue, radius: 15, showTitle: false),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "$displayValue%",
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF51C790)),
                  ),
                  Text(AppHelper.translate("present"), style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    return Container(
      decoration: _cardDecoration(),
      padding: const EdgeInsets.all(16),
      child: isDesktop ? content : SizedBox(height: 260, child: content),
    );
  }

  Widget _buildPajskSummaryCard({bool isStudent = false}) {
    final theme = Theme.of(context);
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    double score = controller.pajskScore.value;

    Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isStudent ? "My PAJSK Overview" : "PAJSK Summary",
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 24),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  startDegreeOffset: 180,
                  sectionsSpace: 0,
                  centerSpaceRadius: 50,
                  sections: [
                    PieChartSectionData(color: const Color(0xFF6C91F2), value: 75, radius: 20, showTitle: false),
                    PieChartSectionData(color: theme.dividerColor.withOpacity(0.08), value: 25, radius: 20, showTitle: false),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    score.toStringAsFixed(2),
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF6C91F2)),
                  ),
                  Text(AppHelper.translate("avg_score"), style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: () {},
            child: const Text(
              "View PAJSK Calculator",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF6C91F2)),
            ),
          ),
        ),
      ],
    );

    return Container(
      decoration: _cardDecoration(),
      padding: const EdgeInsets.all(16),
      child: isDesktop ? content : SizedBox(height: 300, child: content),
    );
  }

  Widget _buildSectionHeader(String title, {String? actionText}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface),
          ),
          if (actionText != null)
            Text(
              actionText,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF6C91F2)),
            ),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    final theme = Theme.of(context);
    return BoxDecoration(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: theme.dividerColor.withOpacity(0.08), width: 1.0),
    );
  }
}

class _StatData {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  _StatData(this.title, this.value, this.icon, this.color);
}
