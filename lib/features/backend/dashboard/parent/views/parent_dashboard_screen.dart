// parent_dashboard_screen.dart

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../announcement_tile_component.dart';
import '../../polling_tile_component.dart';
import '../controllers/parent_dashboard_controller.dart';

class ParentDashboardScreen extends StatefulWidget {
  const ParentDashboardScreen({super.key});

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  final controller = Get.put(ParentDashboardController());

  final List<QuickMenuItem> _parentMenus = [
    QuickMenuItem(id: 'classroom', translationKey: 'classroom', icon: EvaIcons.inboxOutline, color: const Color(0xFF6C91F2), route: AppUrl.classroom),
    QuickMenuItem(id: 'forum', translationKey: 'forum', icon: EvaIcons.messageSquareOutline, color: const Color(0xFFFF7E84), route: AppUrl.forum),
    QuickMenuItem(id: 'billing_payment', translationKey: 'billing_payment', icon: EvaIcons.creditCardOutline, color: const Color(0xFF51C790), route: AppUrl.billing),
    QuickMenuItem(id: 'support', translationKey: 'support', icon: EvaIcons.questionMarkCircleOutline, color: const Color(0xFF38B2AC), route: AppUrl.support),
  ];

  @override
  void dispose() {
    Get.delete<ParentDashboardController>();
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
          child: ResponsiveBuilder(
            mobileBuilder: (context, constraints) => _mobileBuilder(),
            tabletBuilder: (context, constraints) => _tabletBuilder(),
            desktopBuilder: (context, constraints) => _desktopBuilder(),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("parent_dashboard"),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.5, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 4),
        Text(
          AppHelper.translate("monitor_children_progress"),
          style: TextStyle(fontSize: 12, color: theme.disabledColor, height: 1.4),
        ),
      ],
    );
  }

  // --- LAYOUT BUILDERS ---

  Widget _mobileBuilder() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Obx(() {
        if (controller.isLoadingChildren.value) {
          return const SizedBox(height: 350, child: Center(child: LoadingAnimationWidget()));
        }
        if (controller.myChildren.isEmpty) {
          return SizedBox(
            height: 350,
            child: Center(
              child: Text(AppHelper.translate('no_students_linked'), style: TextStyle(color: Theme.of(context).disabledColor)),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildFuturisticChildSelector(),
            const SizedBox(height: 24),
            if (controller.isLoadingDashboard.value)
              const SizedBox(height: 300, child: Center(child: LoadingAnimationWidget()))
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSummaryGrid(crossAxisCount: 2),
                  const SizedBox(height: 24),
                  AnnouncementTilePage(),
                  const SizedBox(height: 12),
                  const PollingTileComponent(),
                  const SizedBox(height: 24),
                  _buildQuickMenuGrid(context),
                  const SizedBox(height: 24),
                  _buildActiveActivitiesSection(),
                  const SizedBox(height: 16),
                  _buildTimelineSection(),
                  const SizedBox(height: 16),
                  _buildPerformanceSection(),
                  const SizedBox(height: 16),
                  _buildMonthlyInstitutionAttendanceSection(),
                  const SizedBox(height: 16),
                  _buildCalendarSection(),
                ],
              ),
            const SafeArea(top: false, child: SizedBox.shrink()),
          ],
        );
      }),
    );
  }

  Widget _tabletBuilder() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Obx(() {
        if (controller.isLoadingChildren.value) return const SizedBox(height: 350, child: Center(child: LoadingAnimationWidget()));
        if (controller.myChildren.isEmpty)
          return SizedBox(
            height: 350,
            child: Center(
              child: Text(AppHelper.translate('no_students_linked'), style: TextStyle(color: Theme.of(context).disabledColor)),
            ),
          );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (controller.isLoadingDashboard.value)
              const SizedBox(height: 300, child: Center(child: LoadingAnimationWidget()))
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSummaryGrid(crossAxisCount: 4),
                  const SizedBox(height: 24),
                  AnnouncementTilePage(),
                  const SizedBox(height: 12),
                  const PollingTileComponent(),
                  const SizedBox(height: 24),
                  _buildQuickMenuGrid(context),
                  const SizedBox(height: 20),
                  _buildActiveActivitiesSection(),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: _buildMonthlyInstitutionAttendanceSection()),
                      const SizedBox(width: 16),
                      Expanded(flex: 4, child: _buildPerformanceSection()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 4, child: _buildTimelineSection()),
                      const SizedBox(width: 16),
                      Expanded(flex: 3, child: _buildCalendarSection()),
                    ],
                  ),
                ],
              ),
          ],
        );
      }),
    );
  }

  Widget _desktopBuilder() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Obx(() {
        if (controller.isLoadingChildren.value) return const SizedBox(height: 350, child: Center(child: LoadingAnimationWidget()));
        if (controller.myChildren.isEmpty)
          return SizedBox(
            height: 350,
            child: Center(
              child: Text(AppHelper.translate('no_students_linked'), style: TextStyle(color: Theme.of(context).disabledColor)),
            ),
          );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildSectionTitle(context),
                Expanded(
                  child: Align(alignment: Alignment.centerRight, child: _buildFuturisticChildSelector()),
                ),
              ],
            ),
            const SizedBox(height: 32),
            if (controller.isLoadingDashboard.value)
              const SizedBox(height: 300, child: Center(child: LoadingAnimationWidget()))
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSummaryGrid(crossAxisCount: 4),
                  const SizedBox(height: 24),
                  AnnouncementTilePage(),
                  const SizedBox(height: 12),
                  const PollingTileComponent(),
                  const SizedBox(height: 24),
                  _buildQuickMenuGrid(context),
                  const SizedBox(height: 24),
                  _buildActiveActivitiesSection(),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: _buildMonthlyInstitutionAttendanceSection()),
                      const SizedBox(width: 16),
                      Expanded(flex: 4, child: _buildPerformanceSection()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 4, child: _buildTimelineSection()),
                      const SizedBox(width: 16),
                      Expanded(flex: 3, child: _buildCalendarSection()),
                    ],
                  ),
                ],
              ),
          ],
        );
      }),
    );
  }

  // --- CHILD SELECTOR (FUTURISTIC & COMPACT) ---
  Widget _buildFuturisticChildSelector() {
    return Obx(() {
      final selectedChild = controller.selectedChild.value;
      if (selectedChild == null) return const SizedBox.shrink();

      final theme = Theme.of(context);
      final isMobile = ResponsiveBuilder.isMobile(context);

      return InkWell(
        onTap: () => _showStudentSwitchModal(context),
        borderRadius: BorderRadius.circular(50),
        child: Container(
          width: isMobile ? double.infinity : 320,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(50),
            border: Border.all(color: const Color(0xFF6C91F2).withOpacity(0.3), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF6C91F2).withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: const Color(0xFF6C91F2).withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.scaffoldBackgroundColor,
                  backgroundImage: selectedChild.image != null && selectedChild.image!.isNotEmpty ? NetworkImage(selectedChild.image!) : null,
                  child: (selectedChild.image == null || selectedChild.image!.isEmpty) ? Icon(EvaIcons.person, size: 20, color: theme.disabledColor) : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppHelper.translate('viewing_dashboard_for').toUpperCase(),
                      style: const TextStyle(fontSize: 8, color: Color(0xFF6C91F2), fontWeight: FontWeight.w800, letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selectedChild.name ?? AppHelper.translate('unknown_student'),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF6C91F2), Color(0xFF5B8DEF)]),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [BoxShadow(color: const Color(0xFF6C91F2).withOpacity(0.3), blurRadius: 6, offset: const Offset(0, 2))],
                ),
                child: Row(
                  children: [
                    Text(
                      AppHelper.translate('switch'),
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                    const SizedBox(width: 4),
                    const Icon(EvaIcons.swapOutline, size: 14, color: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  void _showStudentSwitchModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                AppHelper.translate('select_student'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: controller.myChildren.length,
                  itemBuilder: (context, index) {
                    final child = controller.myChildren[index];
                    final isSelected = child.id == controller.selectedChild.value?.id;

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onTap: () {
                        controller.selectChild(child);
                        Navigator.pop(context);
                      },
                      leading: CircleAvatar(
                        radius: 20,
                        backgroundColor: isSelected ? const Color(0xFF6C91F2).withOpacity(0.1) : Theme.of(context).scaffoldBackgroundColor,
                        backgroundImage: child.image != null && child.image!.isNotEmpty ? NetworkImage(child.image!) : null,
                        child: (child.image == null || child.image!.isEmpty) ? Icon(EvaIcons.person, color: isSelected ? const Color(0xFF6C91F2) : Theme.of(context).disabledColor) : null,
                      ),
                      title: Text(
                        child.name ?? AppHelper.translate('no_name'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected ? const Color(0xFF6C91F2) : Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        "${AppHelper.translate('student_id')}: ${child.regId ?? 'N/A'}",
                        style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
                      ),
                      trailing: isSelected ? const Icon(EvaIcons.checkmarkCircle2, color: Color(0xFF6C91F2)) : null,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- QUICK MENU COMPONENTS ---

  Widget _buildQuickMenuGrid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        bool isMobile = ResponsiveBuilder.isMobile(context);

        int crossAxisCount = isMobile ? 2 : 4;
        double gridSpacing = 12.0;
        double totalSpacing = gridSpacing * (crossAxisCount - 1);
        double itemWidth = (constraints.maxWidth - totalSpacing) / crossAxisCount;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('quick_menu').toTitleCase(),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: gridSpacing,
              runSpacing: gridSpacing,
              children: _parentMenus
                  .map(
                    (item) => _buildMenuCard(
                      title: AppHelper.translate(item.translationKey).toTitleCase(),
                      icon: item.icon,
                      color: item.color,
                      width: itemWidth,
                      onTap: () => context.go(item.route),
                    ),
                  )
                  .toList(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMenuCard({required String title, required IconData icon, required Color color, required VoidCallback onTap, double? width}) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.15), width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [BoxShadow(color: color.withOpacity(0.2), blurRadius: 4, offset: const Offset(0, 2))],
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11, color: theme.colorScheme.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- STATS GRIDS ---
  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final childName = controller.selectedChild.value?.name?.split(' ')[0] ?? AppHelper.translate('child_label');
      final stats = [
        _StatData("$childName - ${AppHelper.translate('classes')}", controller.totalClassesSelectedDay.value.toString(), EvaIcons.bellOutline, const Color(0xFF6C91F2)),
        _StatData(AppHelper.translate('left_today'), controller.pendingClassesSelectedDay.value.toString(), EvaIcons.clockOutline, const Color(0xFF51C790)),
        _StatData(AppHelper.translate('pending_tasks'), controller.pendingTasks.value.toString(), EvaIcons.edit2Outline, const Color(0xFFFF7E84)),
        _StatData(AppHelper.translate('pending_quizzes'), controller.pendingQuizzes.value.toString(), EvaIcons.questionMarkCircleOutline, const Color(0xFFA17AF2)),
      ];

      return LayoutBuilder(
        builder: (context, constraints) {
          double totalSpacing = ResponsiveBuilder.isMobile(context) ? 10 : 16 * (crossAxisCount - 1);
          double width = (constraints.maxWidth - totalSpacing) / crossAxisCount;

          return Wrap(
            spacing: ResponsiveBuilder.isMobile(context) ? 10 : 16,
            runSpacing: ResponsiveBuilder.isMobile(context) ? 10 : 16,
            children: stats.map((stat) {
              return Container(
                width: width,
                padding: EdgeInsets.all(ResponsiveBuilder.isMobile(context) ? 10 : 16),
                decoration: _cardDecoration(context),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: ResponsiveBuilder.isMobile(context) ? 36 : 42,
                      height: ResponsiveBuilder.isMobile(context) ? 36 : 42,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: stat.color.withOpacity(0.12)),
                      child: Icon(stat.icon, color: stat.color, size: 18),
                    ),
                    SizedBox(width: ResponsiveBuilder.isMobile(context) ? 10 : 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            stat.title,
                            style: TextStyle(color: Theme.of(context).disabledColor, fontSize: ResponsiveBuilder.isMobile(context) ? 9 : 11, fontWeight: FontWeight.w400),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            stat.value,
                            style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.w600),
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
    });
  }

  // --- SECTIONS ---

  Widget _buildActiveActivitiesSection() {
    return Container(
      height: 250,
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('due_work'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              Icon(EvaIcons.listOutline, color: Theme.of(context).primaryColor, size: 16),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Obx(() {
              if (controller.activeActivities.isEmpty) {
                return Center(
                  child: Text(AppHelper.translate('no_due_tasks'), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: controller.activeActivities.length,
                separatorBuilder: (c, i) => const SizedBox(width: 16),
                itemBuilder: (context, index) {
                  return _buildActivityInsightCard(controller.activeActivities[index]);
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityInsightCard(StudentActivityInsight activity) {
    final isQuiz = activity.type == ActivityType.quiz;
    final Color typeColor = isQuiz ? const Color(0xFFA17AF2) : const Color(0xFF6C91F2);
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    Color statusColor = Theme.of(context).disabledColor;
    String statusText = '${AppHelper.translate('due')} ${DateFormat('MMM dd').format(activity.dueDate)}';

    if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = const Color(0xFFFF7E84);
      statusText = '${AppHelper.translate('due_today')}, ${DateFormat.Hm().format(activity.dueDate)}';
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = const Color(0xFFF9AC53);
    }

    double cardWidth = ResponsiveBuilder.isDesktop(context) ? 280 : 250;

    return InkWell(
      onTap: () => _showActivityDetails(activity),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: cardWidth,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04), width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: typeColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(typeIcon, color: typeColor, size: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate(Activity.activityTypeString(activity.type) ?? 'activity').toUpperCase(),
                        style: TextStyle(color: typeColor, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        statusText,
                        style: TextStyle(color: statusColor, fontWeight: FontWeight.w500, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                if (activity.status == ActivityDueStatus.dueToday)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFF7E84)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              activity.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(EvaIcons.bookOpenOutline, size: 12, color: Theme.of(context).disabledColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Obx(
                    () => Text(
                      activity.subjectName.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Obx(() {
              final isLoadingStatus = !activity.isStatusLoaded;
              final status = activity.submissionStatus.value;
              Color statusBadgeColor = Theme.of(context).dividerColor.withOpacity(0.05);
              Color statusTextColor = Theme.of(context).disabledColor;
              String statusLabel = AppHelper.translate('checking');
              IconData statusIcon = EvaIcons.loaderOutline;

              if (!isLoadingStatus) {
                if (status == StudentSubmissionStatus.submitted) {
                  statusBadgeColor = const Color(0xFF51C790).withOpacity(0.1);
                  statusTextColor = const Color(0xFF51C790);
                  statusLabel = AppHelper.translate('submitted');
                  statusIcon = EvaIcons.checkmarkCircle2;
                } else if (status == StudentSubmissionStatus.pending) {
                  statusBadgeColor = const Color(0xFFF9AC53).withOpacity(0.1);
                  statusTextColor = const Color(0xFFF9AC53);
                  statusLabel = AppHelper.translate('pending');
                  statusIcon = EvaIcons.alertTriangleOutline;
                }
              }
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: statusBadgeColor, borderRadius: BorderRadius.circular(6)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoadingStatus) const SizedBox(width: 10, height: 10, child: LoadingAnimationWidget()) else Icon(statusIcon, size: 10, color: statusTextColor),
                    const SizedBox(width: 6),
                    Text(
                      statusLabel.toUpperCase(),
                      style: TextStyle(color: statusTextColor, fontSize: 9, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // --- TIMELINE (SCHEDULE) ---
  Widget _buildTimelineSection() {
    return Container(
      height: 480,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final dateString = DateFormat('EEE, dd MMM yyyy').format(controller.selectedDate.value);
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppHelper.translate('daily_schedule'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
                ),
                InkWell(
                  onTap: () => _pickDate(context),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                    child: Row(
                      children: [
                        Icon(EvaIcons.calendarOutline, size: 12, color: Theme.of(context).primaryColor),
                        const SizedBox(width: 4),
                        Text(
                          dateString,
                          style: TextStyle(fontSize: 10, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 20),
          Expanded(
            child: Obx(() {
              if ((controller.isLoadingDashboard.value && controller.scheduleSlots.isEmpty) || controller.updatingDate.value) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.scheduleSlots.isEmpty) {
                return Center(
                  child: Text(AppHelper.translate('no_classes_scheduled'), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11)),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.only(top: 5, bottom: 20),
                itemCount: controller.scheduleSlots.length,
                itemBuilder: (context, index) {
                  final slot = controller.scheduleSlots[index];
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 60,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                slot.timeRange.startTime.format(context),
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: Theme.of(context).colorScheme.onSurface),
                              ),
                              Text(slot.timeRange.endTime.format(context), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 9)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          children: [
                            Container(
                              margin: const EdgeInsets.only(top: 2),
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                shape: BoxShape.circle,
                                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.2), width: 2),
                              ),
                            ),
                            if (index != controller.scheduleSlots.length - 1)
                              Expanded(
                                child: Container(width: 1, color: Theme.of(context).dividerColor.withOpacity(0.1), margin: const EdgeInsets.symmetric(vertical: 4)),
                              ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 20),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04), width: 1),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        slot.subjectName,
                                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                                      ),
                                    ),
                                    _buildAttendanceBadge(slot.attendanceStatus),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(EvaIcons.homeOutline, size: 12, color: Theme.of(context).disabledColor),
                                    const SizedBox(width: 4),
                                    Text(slot.classroomName, style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceBadge(String? status) {
    if (status == null || status.isEmpty) return const SizedBox.shrink();
    Color color = Theme.of(context).disabledColor;

    // Gunakan string dinamis jika memungkinkan, jika tidak andalkan map manual
    String translateKey = status.toLowerCase();

    if (status == 'present') {
      color = const Color(0xFF51C790);
      translateKey = 'present';
    }
    if (status == 'absent') {
      color = const Color(0xFFFF7E84);
      translateKey = 'absent';
    }
    if (status == 'sick') {
      color = const Color(0xFFF9AC53);
      translateKey = 'sick';
    }
    if (status == 'permission') {
      color = const Color(0xFF6C91F2);
      translateKey = 'permission';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(
        AppHelper.translate(translateKey).toUpperCase(),
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w600),
      ),
    );
  }

  // --- PERFORMANCE SECTION ---
  Widget _buildPerformanceSection() {
    return Container(
      height: 480,
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('performance_overview'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              Icon(EvaIcons.barChart2Outline, color: Theme.of(context).primaryColor, size: 16),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Obx(() {
              final metrics = controller.performanceMetrics;

              final attendance = metrics['Attendance'] ?? 0.0;
              final quiz = metrics['Quiz'] ?? 0.0;
              final task = metrics['Task'] ?? 0.0;
              final double overallScore = (attendance + quiz + task) / 3;

              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 120,
                    width: 120,
                    child: Stack(
                      children: [
                        Center(child: SizedBox(height: 120, width: 120, child: LoadingAnimationWidget())),
                        Center(
                          child: SizedBox(
                            height: 120,
                            width: 120,
                            child: CircularProgressIndicator(
                              value: overallScore / 100,
                              strokeWidth: 8,
                              strokeCap: StrokeCap.round,
                              color: _getScoreColor(overallScore),
                            ),
                          ),
                        ),
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                overallScore.toStringAsFixed(0),
                                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: _getScoreColor(overallScore)),
                              ),
                              Text(AppHelper.translate('avg'), style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getScoreColor(overallScore).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      AppHelper.translate(_getScoreLabelKey(overallScore)),
                      style: TextStyle(color: _getScoreColor(overallScore), fontWeight: FontWeight.w600, fontSize: 10),
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildMetricRow(AppHelper.translate('attendance'), attendance, EvaIcons.personOutline, const Color(0xFF6C91F2)),
                  const SizedBox(height: 16),
                  _buildMetricRow(AppHelper.translate('quizzes'), quiz, EvaIcons.questionMarkCircleOutline, const Color(0xFFF9AC53)),
                  const SizedBox(height: 16),
                  _buildMetricRow(AppHelper.translate('tasks'), task, EvaIcons.edit2Outline, const Color(0xFFA17AF2)),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricRow(String label, double value, IconData icon, Color color) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: Theme.of(context).disabledColor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
            ),
            Text(
              "${value.toStringAsFixed(1)}%",
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: value / 100,
          backgroundColor: color.withOpacity(0.1),
          color: color,
          minHeight: 4,
          borderRadius: BorderRadius.circular(2),
        ),
      ],
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 85) return const Color(0xFF51C790);
    if (score >= 70) return const Color(0xFF6C91F2);
    if (score >= 50) return const Color(0xFFF9AC53);
    return const Color(0xFFFF7E84);
  }

  String _getScoreLabelKey(double score) {
    if (score >= 90) return "excellent";
    if (score >= 80) return "very_good";
    if (score >= 70) return "good";
    if (score >= 50) return "average";
    return "at_risk";
  }

  // --- MONTHLY INSTITUTION ATTENDANCE SECTION ---
  Widget _buildMonthlyInstitutionAttendanceSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      height: ResponsiveBuilder.isDesktop(context) ? 480 : 280,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("institution_attendance"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              Obx(() {
                final month = controller.selectedInstitutionAttendanceMonth.value;
                final label = DateFormat('MMMM yyyy').format(month);
                final softAccent = const Color(0xFF6C91F2);
                return InkWell(
                  onTap: () => _pickMonth(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: softAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                    child: Row(
                      children: [
                        Icon(EvaIcons.calendarOutline, size: 12, color: softAccent),
                        const SizedBox(width: 4),
                        Text(
                          label,
                          style: TextStyle(fontSize: 10, color: softAccent, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: Obx(() {
              if (controller.isLoadingInstitutionAttendance.value) {
                return const Center(child: LoadingAnimationWidget());
              }

              final data = controller.monthlyInstitutionAttendanceTrend;
              final selectedMonth = controller.selectedInstitutionAttendanceMonth.value;
              final daysInMonth = DateTime(selectedMonth.year, selectedMonth.month + 1, 0).day;

              List<BarChartGroupData> barGroups = [];
              // Karena hanya 1 siswa, max value harian adalah 1 (Hanya hadir, sakit, dll)

              for (int i = 1; i <= daysInMonth; i++) {
                final dayData = data[i] ?? {};
                final present = dayData['present'] ?? 0.0;
                final lateCount = dayData['late'] ?? 0.0;
                final absent = dayData['absent'] ?? 0.0;
                final sick = dayData['sick'] ?? 0.0;
                final permit = dayData['permission'] ?? 0.0;

                final total = present + lateCount + absent + sick + permit;
                double currentY = 0;
                List<BarChartRodStackItem> stackItems = [];

                if (present > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + present, const Color(0xFF51C790)));
                  currentY += present;
                }
                if (lateCount > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + lateCount, const Color(0xFFF9AC53)));
                  currentY += lateCount;
                }
                if (absent > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + absent, const Color(0xFFFF7E84)));
                  currentY += absent;
                }
                if (sick > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + sick, const Color(0xFFE2A45C)));
                  currentY += sick;
                }
                if (permit > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + permit, const Color(0xFF6C91F2)));
                  currentY += permit;
                }

                barGroups.add(
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: total,
                        width: ResponsiveBuilder.isDesktop(context) ? 10 : 6,
                        borderRadius: BorderRadius.circular(2),
                        rodStackItems: stackItems,
                        color: Colors.transparent,
                      ),
                    ],
                  ),
                );
              }

              return BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: 1.2, // Mengunci maxY khusus chart persiswa (1 anak)
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (group) => Theme.of(context).colorScheme.onSurface,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final day = group.x.toInt();
                        final dayData = data[day] ?? {};
                        final dateStr = DateFormat('dd MMM yyyy').format(DateTime(selectedMonth.year, selectedMonth.month, day));

                        String statusStr = AppHelper.translate('no_data');
                        if ((dayData['present'] ?? 0) > 0)
                          statusStr = AppHelper.translate('present');
                        else if ((dayData['late'] ?? 0) > 0)
                          statusStr = AppHelper.translate('late_status');
                        else if ((dayData['absent'] ?? 0) > 0)
                          statusStr = AppHelper.translate('absent');
                        else if ((dayData['sick'] ?? 0) > 0)
                          statusStr = AppHelper.translate('sick_status');
                        else if ((dayData['permission'] ?? 0) > 0)
                          statusStr = AppHelper.translate('permission_status');

                        return BarTooltipItem(
                          '$dateStr\n${AppHelper.translate('status_label_normal')} $statusStr',
                          TextStyle(color: Theme.of(context).colorScheme.surface, fontWeight: FontWeight.w400, fontSize: 10, height: 1.4),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, meta) {
                          int day = value.toInt();
                          if (day == 1 || day == daysInMonth || day % 5 == 0) {
                            return SideTitleWidget(
                              meta: meta,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 6.0),
                                child: Text(
                                  day.toString(),
                                  style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w400),
                                ),
                              ),
                            );
                          }
                          return const SizedBox();
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, m) => SideTitleWidget(
                          meta: m,
                          child: Text(v.toInt().toString(), style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor)),
                        ),
                      ),
                    ),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(color: Theme.of(context).dividerColor.withOpacity(0.08), strokeWidth: 0.5, dashArray: [4, 4]),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: barGroups,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // --- CALENDAR SECTION ---
  Widget _buildCalendarSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('calendar'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              Icon(EvaIcons.calendarOutline, color: Theme.of(context).primaryColor, size: 16),
            ],
          ),
          const SizedBox(height: 16),
          const CalendarComponent(),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    final theme = Theme.of(context);
    return BoxDecoration(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: theme.dividerColor.withOpacity(0.1), width: 1.0),
      boxShadow: [BoxShadow(color: theme.shadowColor.withOpacity(0.015), blurRadius: 12, offset: const Offset(0, 4))],
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) controller.updateSelectedDate(picked);
  }

  Future<void> _pickMonth(BuildContext context) async {
    final DateTime? picked = await showDialog<DateTime>(
      context: context,
      builder: (context) => _MonthYearPickerDialog(initialDate: controller.selectedInstitutionAttendanceMonth.value),
    );
    if (picked != null) controller.updateInstitutionAttendanceMonth(picked);
  }

  // --- MODALS ---
  void _showActivityDetails(StudentActivityInsight activity) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(activity.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: FutureBuilder<ActivityDetailResult>(
          future: controller.getActivityScore(activity),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(height: 80, child: Center(child: LoadingAnimationWidget()));
            }

            final data = snapshot.data ?? ActivityDetailResult(statusText: AppHelper.translate("error_label"), statusColor: Colors.grey);

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("${AppHelper.translate('subject')}: ${activity.subjectName}", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("${AppHelper.translate('status')}:", style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                      Text(
                        AppHelper.translate(data.statusText.toLowerCase()).toUpperCase(),
                        style: TextStyle(color: data.statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ],
                  ),
                ),

                if (data.scoreText != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("${AppHelper.translate('score')}:", style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                        Text(data.scoreText!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      ],
                    ),
                  ),
                ],

                if (data.feedback != null && data.feedback!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    "${AppHelper.translate('teacher_feedback')}:",
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6C91F2).withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF6C91F2).withOpacity(0.1)),
                    ),
                    child: Text(
                      data.feedback!,
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontStyle: FontStyle.italic, fontSize: 12),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(AppHelper.translate('close'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6C91F2), elevation: 0),
            onPressed: () {
              Navigator.pop(context);
              context.push('${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}');
            },
            child: Text(AppHelper.translate('open_full_activity'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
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

class QuickMenuItem {
  final String id;
  final String translationKey;
  final IconData icon;
  final Color color;
  final String route;
  QuickMenuItem({required this.id, required this.translationKey, required this.icon, required this.color, required this.route});
}

// --- CUSTOM MONTH PICKER DIALOG UNTUK PARENT ---
class _MonthYearPickerDialog extends StatefulWidget {
  final DateTime initialDate;
  const _MonthYearPickerDialog({required this.initialDate});

  @override
  State<_MonthYearPickerDialog> createState() => _MonthYearPickerDialogState();
}

class _MonthYearPickerDialogState extends State<_MonthYearPickerDialog> {
  late int _selectedYear;

  @override
  void initState() {
    super.initState();
    _selectedYear = widget.initialDate.year;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: theme.cardColor,
      child: Container(
        width: 300,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: Icon(EvaIcons.arrowLeft, color: theme.colorScheme.onSurface),
                  onPressed: () => setState(() => _selectedYear--),
                ),
                Text(
                  _selectedYear.toString(),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
                ),
                IconButton(
                  icon: Icon(EvaIcons.arrowRight, color: theme.colorScheme.onSurface),
                  onPressed: () => setState(() => _selectedYear++),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 2,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: 12,
              itemBuilder: (context, index) {
                final isSelected = widget.initialDate.year == _selectedYear && widget.initialDate.month == index + 1;
                final softAccent = const Color(0xFF6C91F2);

                return InkWell(
                  onTap: () => Navigator.pop(context, DateTime(_selectedYear, index + 1, 1)),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected ? softAccent : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: isSelected ? softAccent : theme.dividerColor.withOpacity(0.1)),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      months[index],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                        color: isSelected ? Colors.white : theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
