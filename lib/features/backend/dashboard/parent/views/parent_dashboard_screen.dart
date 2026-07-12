// parent_dashboard_screen.dart

import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../announcement_tile_component.dart';
import '../controllers/parent_dashboard_controller.dart';

class ParentDashboardScreen extends StatefulWidget {
  const ParentDashboardScreen({super.key});

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  final controller = Get.put(ParentDashboardController());

  // Fixed list of all 4 available menus for Parents
  final List<QuickMenuItem> _parentMenus = [
    QuickMenuItem(id: 'classroom', translationKey: 'classroom', icon: EvaIcons.inboxOutline, color: const Color(0xFF6A82FB), route: AppUrl.classroom),
    QuickMenuItem(id: 'forum', translationKey: 'forum', icon: EvaIcons.messageSquareOutline, color: const Color(0xFFFF9966), route: AppUrl.forum),
    QuickMenuItem(id: 'billing_payment', translationKey: 'billing_payment', icon: EvaIcons.creditCardOutline, color: const Color(0xFFFC5C7D), route: AppUrl.billing),
    QuickMenuItem(id: 'support', translationKey: 'support', icon: EvaIcons.questionMarkCircleOutline, color: const Color(0xFF2ebf91), route: AppUrl.support),
  ];

  @override
  void dispose() {
    Get.delete<ParentDashboardController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).canvasColor : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _mobileBuilder(),
        tabletBuilder: (context, constraints) => _tabletBuilder(),
        desktopBuilder: (context, constraints) => _desktopBuilder(),
      ),
    );
  }

  Widget _mobileBuilder() {
    return StickyHeader(
      child: CustomScrollView(
        slivers: [
          //const MobileSliverAppbar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: Obx(() {
                if (controller.isLoadingChildren.value) {
                  return const SizedBox(height: 350, child: Center(child: LoadingAnimationWidget()));
                }
                if (controller.myChildren.isEmpty) {
                  return SizedBox(height: 350, child: Center(child: Text(AppHelper.translate('no_students_linked'))));
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildChildSelector(),
                    const SizedBox(height: kSpacing),
                    if (controller.isLoadingDashboard.value)
                      const SizedBox(height: 300, child: Center(child: LoadingAnimationWidget()))
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSummaryGrid(crossAxisCount: 2),
                          const SizedBox(height: 30),
                          AnnouncementTilePage(),
                          const SizedBox(height: kSpacing),
                          _buildQuickMenuGrid(context),
                          const SizedBox(height: kSpacing),
                          SizedBox(height: 230, child: _buildActiveActivitiesSection()),
                          const SizedBox(height: kSpacing),

                          _buildTimelineSection(),
                          const SizedBox(height: kSpacing),
                          AspectRatio(aspectRatio: 1.3, child: _buildPerformanceSection()),
                          const SizedBox(height: kSpacing),
                          _buildAttendanceSection(),
                          const SizedBox(height: kSpacing),
                          _buildCalendarSection(),
                        ],
                      ),
                    const SafeArea(top: false, child: SizedBox.shrink()),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabletBuilder() {
    return Column(
      children: [
        //const MobileAppbar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Obx(() {
              if (controller.isLoadingChildren.value) {
                return const SizedBox(height: 350, child: Center(child: LoadingAnimationWidget()));
              }
              if (controller.myChildren.isEmpty) {
                return SizedBox(height: 350, child: Center(child: Text(AppHelper.translate('no_students_linked'))));
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildChildSelector(),
                  const SizedBox(height: kSpacing * 2),
                  _buildSummaryGrid(crossAxisCount: 4),
                  const SizedBox(height: 30),
                  AnnouncementTilePage(),
                  const SizedBox(height: kSpacing * 2),
                  _buildQuickMenuGrid(context),
                  const SizedBox(height: kSpacing * 2),
                  SizedBox(height: 250, child: _buildActiveActivitiesSection()),
                  const SizedBox(height: kSpacing),

                  SizedBox(
                    height: 400,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 2, child: _buildAttendanceSection()),
                        const SizedBox(width: kSpacing * 2),
                        Expanded(flex: 1, child: _buildPerformanceSection()),
                      ],
                    ),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 4,
                        child: SizedBox(height: 530, child: SingleChildScrollView(child: _buildTimelineSection())),
                      ),
                      const SizedBox(width: kSpacing * 2),
                      Expanded(flex: 3, child: _buildCalendarSection()),
                    ],
                  ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _desktopBuilder() {
    return Column(
      children: [
        //const DesktopAppBar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Obx(() {
              if (controller.isLoadingChildren.value) {
                return const SizedBox(height: 350, child: Center(child: LoadingAnimationWidget()));
              }
              if (controller.myChildren.isEmpty) {
                return SizedBox(height: 350, child: Center(child: Text(AppHelper.translate('no_students_linked'))));
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildChildSelector(),
                  const SizedBox(height: kSpacing * 2),
                  _buildSummaryGrid(crossAxisCount: 4),
                  const SizedBox(height: 40),
                  AnnouncementTilePage(),
                  const SizedBox(height: kSpacing * 2),
                  _buildQuickMenuGrid(context),
                  const SizedBox(height: kSpacing * 2),
                  SizedBox(height: 250, child: _buildActiveActivitiesSection()),
                  const SizedBox(height: kSpacing),

                  SizedBox(
                    height: 400,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 2, child: _buildAttendanceSection()),
                        const SizedBox(width: kSpacing * 2),
                        Expanded(flex: 1, child: _buildPerformanceSection()),
                      ],
                    ),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 4,
                        child: SizedBox(height: 530, child: SingleChildScrollView(child: _buildTimelineSection())),
                      ),
                      const SizedBox(width: kSpacing * 2),
                      Expanded(flex: 3, child: _buildCalendarSection()),
                    ],
                  ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }

  // --- Quick Menu Components ---

  Widget _buildQuickMenuGrid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        bool isMobile = ResponsiveBuilder.isMobile(context);

        int crossAxisCount = 4;
        double gridSpacing = isMobile ? 8.0 : 12.0;
        double totalSpacing = gridSpacing * (crossAxisCount - 1);
        double itemWidth = (constraints.maxWidth - totalSpacing) / crossAxisCount;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('quick_menu').toTitleCase(),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: isMobile ? 10 : 15),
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

  Widget _buildMenuCard({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    double? width,
  }) {
    bool isMobile = ResponsiveBuilder.isMobile(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          padding: EdgeInsets.symmetric(vertical: isMobile ? 12 : 16, horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: color,
                size: isMobile ? 26 : 32,
              ),
              SizedBox(height: isMobile ? 8 : 12),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: isMobile ? 10 : 12,
                  height: 1.2,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'present':
        return EvaIcons.checkmarkCircle2;
      case 'absent':
        return EvaIcons.closeCircle;
      case 'sick':
        return EvaIcons.thermometerOutline;
      case 'permission':
        return EvaIcons.fileTextOutline;
      default:
        return EvaIcons.questionMarkCircleOutline;
    }
  }

  // --- 1. ACTIVITY DETAILS MODAL ---
  void _showActivityDetails(StudentActivityInsight activity) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(activity.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        content: FutureBuilder<ActivityDetailResult>(
          future: controller.getActivityScore(activity),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()));
            }

            final data = snapshot.data ?? ActivityDetailResult(statusText: "error", statusColor: Colors.grey);

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("${AppHelper.translate('subject')}: ${activity.subjectName}", style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.grey.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("${AppHelper.translate('status')}:", style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(
                        AppHelper.translate(data.statusText.toLowerCase()).toUpperCase(),
                        style: TextStyle(color: data.statusColor, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),

                if (data.scoreText != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.grey.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("${AppHelper.translate('score')}:", style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text(data.scoreText!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ],
                    ),
                  ),
                ],

                if (data.feedback != null && data.feedback!.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text(
                    "${AppHelper.translate('teacher_feedback')}:",
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.withOpacity(0.1)),
                    ),
                    child: Text(
                      data.feedback!,
                      style: TextStyle(color: Colors.grey.shade800, fontStyle: FontStyle.italic, fontSize: 13),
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
            onPressed: () {
              Navigator.pop(context);
              context.push('${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}');
            },
            child: Text(AppHelper.translate('open_full_activity')),
          ),
        ],
      ),
    );
  }

  // --- 2. ATTENDANCE DETAILS MODAL (PILLS) ---
  void _showAttendanceDetails(DailyAttendanceEvent event, DateTime date) {
    final List<String> slots = event.slotInfo.split(',');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(EvaIcons.calendarOutline, size: 20, color: Colors.grey.shade600),
            const SizedBox(width: 8),
            Text(DateFormat('EEE, dd MMM yyyy').format(date), style: const TextStyle(fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              event.subjectName,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
            ),
            const SizedBox(height: 16),

            if (slots.isNotEmpty) ...[
              Row(
                children: [
                  Icon(EvaIcons.gridOutline, size: 16, color: Colors.grey.shade500),
                  const SizedBox(width: 8),
                  Text("${AppHelper.translate('slots')}:", style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: slots.map((slot) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.grey.withOpacity(0.2)),
                    ),
                    child: Text(
                      slot.trim(),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.grey.shade800),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],

            _buildDetailRow(EvaIcons.infoOutline, AppHelper.translate('status'), AppHelper.translate(event.status.toLowerCase()).toUpperCase(), color: event.color),

            if (event.classNote != null && event.classNote!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text("${AppHelper.translate('class_note')}:", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 4),
              Text(
                event.classNote!,
                style: TextStyle(color: Colors.grey.shade700, fontStyle: FontStyle.italic),
              ),
            ],

            if (event.studentNote != null && event.studentNote!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text("${AppHelper.translate('student_note')}:", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 4),
              Text(event.studentNote!, style: TextStyle(color: Colors.grey.shade700)),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(AppHelper.translate('close'))),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value, {Color? color}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade500),
        const SizedBox(width: 8),
        Text("$label: ", style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
        Expanded(
          child: Text(
            value,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color ?? Colors.black87),
          ),
        ),
      ],
    );
  }

  // --- 3. ATTENDANCE SECTION (LIST WITH PILLS) ---
  Widget _buildAttendanceSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      height: 400,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate('attendance_log'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Container(
                decoration: BoxDecoration(color: Colors.grey.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(EvaIcons.chevronLeft, size: 20),
                      onPressed: () => controller.changeAttendanceWeek(-1),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                    Obx(() {
                      final start = controller.selectedWeekStart.value;
                      final end = start.add(const Duration(days: 6));
                      final text = "${DateFormat('MMM d').format(start)} - ${DateFormat('MMM d').format(end)}";
                      return Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold));
                    }),
                    IconButton(
                      icon: const Icon(EvaIcons.chevronRight, size: 20),
                      onPressed: () => controller.changeAttendanceWeek(1),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Obx(() {
              if (controller.isLoadingAttendanceLog.value) {
                return const Center(child: LoadingAnimationWidget());
              }

              if (controller.weeklyAttendanceEvents.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(EvaIcons.fileTextOutline, size: 40, color: Colors.grey.shade300),
                      const SizedBox(height: 8),
                      Text(AppHelper.translate('no_records_this_week'), style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                );
              }

              final sortedDates = controller.weeklyAttendanceEvents.keys.toList()..sort((a, b) => a.compareTo(b));

              return ListView.builder(
                itemCount: sortedDates.length,
                itemBuilder: (context, index) {
                  final date = sortedDates[index];
                  final events = controller.weeklyAttendanceEvents[date]!;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 50,
                          child: Column(
                            children: [
                              Text(DateFormat('d').format(date), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              Text(
                                DateFormat('EEE', 'en_US').format(date).toUpperCase(),
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: Theme.of(context).primaryColor.withOpacity(0.2),
                                shape: BoxShape.circle,
                                border: Border.all(color: Theme.of(context).primaryColor, width: 2),
                              ),
                            ),
                            Container(width: 2, height: events.length * 62.0, color: Colors.grey.withOpacity(0.2)),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: events.map((event) {
                              final slots = event.slotInfo.split(',');

                              return InkWell(
                                onTap: () => _showAttendanceDetails(event, date),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).cardColor.withOpacity(0.5),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: event.color.withOpacity(0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(_getStatusIcon(event.status), color: event.color, size: 16),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(event.subjectName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                            const SizedBox(height: 4),
                                            Wrap(
                                              spacing: 4,
                                              runSpacing: 4,
                                              children: slots.map((slot) {
                                                return Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.grey.withOpacity(0.08),
                                                    borderRadius: BorderRadius.circular(4),
                                                    border: Border.all(color: Colors.grey.withOpacity(0.15)),
                                                  ),
                                                  child: Text(
                                                    slot.trim(),
                                                    style: TextStyle(fontSize: 9, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                                                  ),
                                                );
                                              }).toList(),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(color: event.color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                                        child: Text(
                                          AppHelper.translate(event.status.toLowerCase()).toUpperCase(),
                                          style: TextStyle(color: event.color, fontSize: 10, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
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

  // --- 4. PERFORMANCE SCORECARD ---
  Widget _buildPerformanceSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate('performance_overview'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Icon(EvaIcons.barChart2Outline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Obx(() {
              final metrics = controller.performanceMetrics;

              final attendance = metrics['Attendance'] ?? 0.0;
              final quiz = metrics['Quiz'] ?? 0.0;
              final task = metrics['Task'] ?? 0.0;

              final double overallScore = (attendance + quiz + task) / 3;

              return Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 100,
                          width: 100,
                          child: Stack(
                            children: [
                              Center(
                                child: SizedBox(
                                  height: 100,
                                  width: 100,
                                  child: CircularProgressIndicator(
                                    value: 1,
                                    strokeWidth: 10,
                                    color: Colors.grey.withOpacity(0.1),
                                  ),
                                ),
                              ),
                              Center(
                                child: SizedBox(
                                  height: 100,
                                  width: 100,
                                  child: CircularProgressIndicator(
                                    value: overallScore / 100,
                                    strokeWidth: 10,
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
                                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _getScoreColor(overallScore)),
                                    ),
                                    Text(AppHelper.translate('avg'), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _getScoreColor(overallScore).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            AppHelper.translate(_getScoreLabelKey(overallScore)),
                            style: TextStyle(color: _getScoreColor(overallScore), fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildMetricRow(AppHelper.translate('attendance'), attendance, EvaIcons.personOutline, Colors.blue.withOpacity(0.7)),
                        const SizedBox(height: 12),
                        _buildMetricRow(AppHelper.translate('quizzes'), quiz, EvaIcons.questionMarkCircleOutline, Colors.orange.withOpacity(0.7)),
                        const SizedBox(height: 12),
                        _buildMetricRow(AppHelper.translate('tasks'), task, EvaIcons.edit2Outline, Colors.purple.withOpacity(0.7)),
                      ],
                    ),
                  ),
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
            Icon(icon, size: 14, color: Colors.grey.shade600),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
            ),
            Text(
              "${value.toStringAsFixed(1)}%",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: value / 100,
          backgroundColor: color.withOpacity(0.1),
          color: color,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
      ],
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 85) return const Color(0xFF2ebf91).withOpacity(0.8);
    if (score >= 70) return Colors.blue.withOpacity(0.8);
    if (score >= 50) return Colors.orange.withOpacity(0.8);
    return const Color(0xFFFF5E62).withOpacity(0.8);
  }

  String _getScoreLabelKey(double score) {
    if (score >= 90) return "excellent";
    if (score >= 80) return "very_good";
    if (score >= 70) return "good";
    if (score >= 50) return "average";
    return "at_risk";
  }

  Widget _buildChildSelector() {
    return Obx(() {
      final selectedChild = controller.selectedChild.value;

      if (selectedChild == null) return const SizedBox.shrink();

      return InkWell(
        onTap: () => _showStudentSwitchModal(context),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor.withOpacity(0.5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1),
          ),
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2), width: 2),
                ),
                child: CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.grey.shade100,
                  backgroundImage: selectedChild.image != null && selectedChild.image!.isNotEmpty ? NetworkImage(selectedChild.image!) : null,
                  child: (selectedChild.image == null || selectedChild.image!.isEmpty) ? Icon(EvaIcons.person, color: Colors.grey.shade400) : null,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('viewing_dashboard_for'),
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      selectedChild.name ?? AppHelper.translate('unknown_student'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Text(
                      AppHelper.translate('switch'),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                    ),
                    const SizedBox(width: 4),
                    Icon(EvaIcons.swapOutline, size: 16, color: Theme.of(context).primaryColor),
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
                    color: Colors.grey.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                AppHelper.translate('select_student'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
                      contentPadding: const EdgeInsets.symmetric(vertical: 2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onTap: () {
                        controller.selectChild(child);
                        Navigator.pop(context);
                      },
                      leading: CircleAvatar(
                        radius: 24,
                        backgroundColor: isSelected ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.grey.shade100,
                        backgroundImage: child.image != null && child.image!.isNotEmpty ? NetworkImage(child.image!) : null,
                        child: (child.image == null || child.image!.isEmpty) ? Icon(EvaIcons.person, color: isSelected ? Theme.of(context).primaryColor : Colors.grey.shade400) : null,
                      ),
                      title: Text(
                        child.name ?? AppHelper.translate('no_name'),
                        style: TextStyle(
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected ? Theme.of(context).primaryColor : null,
                        ),
                      ),
                      subtitle: Text(
                        "${AppHelper.translate('student_id')}: ${child.regId ?? 'N/A'}",
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                      trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).primaryColor) : null,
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

  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final childName = controller.selectedChild.value?.name?.split(' ')[0] ?? 'Child';
      final stats = [
        _StatData(
          "$childName - ${AppHelper.translate('classes')}",
          controller.totalClassesSelectedDay.value.toString(),
          EvaIcons.bellOutline,
          const Color(0xFFD6DFFF), // Soft blue background
          const Color(0xFF6A82FB), // Primary App Color
        ),
        _StatData(
          AppHelper.translate('left_today'),
          controller.pendingClassesSelectedDay.value.toString(),
          EvaIcons.clockOutline,
          const Color(0xFFC7F0E6), // Soft teal background
          const Color(0xFF1CB59C), // Deep Teal accent
        ),
        _StatData(
          AppHelper.translate('pending_tasks'),
          controller.pendingTasks.value.toString(),
          EvaIcons.edit2Outline,
          const Color(0xFFFFD6E0), // Soft coral/pink background
          const Color(0xFFF05A7E), // Deep Coral/Pink accent
        ),
        _StatData(
          AppHelper.translate('pending_quizzes'),
          controller.pendingQuizzes.value.toString(),
          EvaIcons.questionMarkCircleOutline,
          const Color(0xFFFFE8B3), // Soft golden-yellow background
          const Color(0xFFF59E0B), // Deep Amber/Gold accent
        ),
      ];

      return LayoutBuilder(
        builder: (context, constraints) {
          double width = (constraints.maxWidth - (kSpacing * (crossAxisCount - 1))) / crossAxisCount;
          double itemWidth = (width > 120) ? width : constraints.maxWidth;

          return Wrap(
            spacing: kSpacing,
            runSpacing: kSpacing,
            children: stats.map((stat) => _buildStatCard(stat, itemWidth)).toList(),
          );
        },
      );
    });
  }

  Widget _buildStatCard(_StatData stat, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: stat.backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: stat.accentColor.withOpacity(0.4),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(stat.icon, color: stat.accentColor, size: 22),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: stat.accentColor.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                child: Text(
                  AppHelper.translate('active'),
                  style: TextStyle(color: stat.accentColor, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            stat.value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: stat.accentColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            stat.title,
            style: TextStyle(
              color: stat.accentColor.withOpacity(0.8),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineSection() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final dateString = DateFormat('EEE, dd MMM yyyy').format(controller.selectedDate.value);
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(AppHelper.translate('daily_schedule'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                TextButton.icon(
                  icon: const Icon(EvaIcons.calendarOutline, size: 16),
                  label: Text(dateString, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  onPressed: () => _pickDate(context),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 20),
          Obx(() {
            if ((controller.isLoadingDashboard.value && controller.scheduleSlots.isEmpty) || controller.updatingDate.value) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: LoadingAnimationWidget()),
              );
            }
            if (controller.scheduleSlots.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(AppHelper.translate('no_classes_scheduled'), style: TextStyle(color: Colors.grey.shade500)),
                ),
              );
            }

            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.scheduleSlots.length,
              padding: EdgeInsets.zero,
              itemBuilder: (context, index) {
                final slot = controller.scheduleSlots[index];
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 70,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(slot.timeRange.startTime.format(context), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            Text(slot.timeRange.endTime.format(context), style: TextStyle(color: Colors.grey.shade600, fontSize: 10)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Theme.of(context).cardColor, width: 2),
                            ),
                          ),
                          if (index != controller.scheduleSlots.length - 1) Expanded(child: Container(width: 2, color: Colors.grey.withOpacity(0.2))),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 20),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(slot.subjectName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                  _buildAttendanceBadge(slot.attendanceStatus),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(EvaIcons.homeOutline, size: 14, color: Colors.grey.shade600),
                                  const SizedBox(width: 4),
                                  Text(slot.classroomName, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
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
        ],
      ),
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

  Widget _buildAttendanceBadge(String? status) {
    if (status == null || status.isEmpty) return const SizedBox.shrink();
    Color color = Colors.grey;
    if (status == 'present') color = Colors.green;
    if (status == 'absent') color = Colors.red;
    if (status == 'sick') color = Colors.orange;
    if (status == 'permission') color = Colors.blue;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
      child: Text(
        AppHelper.translate(status.toLowerCase()).toUpperCase(),
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildActiveActivitiesSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate('due_work'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Icon(EvaIcons.listOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Obx(() {
              if (controller.activeActivities.isEmpty) {
                return Center(
                  child: Text(AppHelper.translate('no_due_tasks'), style: TextStyle(color: Colors.grey.shade500)),
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: controller.activeActivities.length,
                separatorBuilder: (c, i) => const SizedBox(width: kSpacing),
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
    final LinearGradient typeGradient = isQuiz ? const LinearGradient(colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)]) : const LinearGradient(colors: [Color(0xFF00B4DB), Color(0xFF0083B0)]);
    final Color typeColor = isQuiz ? const Color(0xFF4A00E0) : const Color(0xFF0083B0);
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;
    Color statusColor = Colors.grey.shade600;
    String statusText = '${AppHelper.translate('due')} ${DateFormat('MMM dd').format(activity.dueDate)}';

    if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = const Color(0xFFFC5C7D);
      statusText = '${AppHelper.translate('due_today')}, ${DateFormat.Hm().format(activity.dueDate)}';
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = const Color(0xFFFF9966);
    }
    double cardWidth = 300;

    return InkWell(
      onTap: () => _showActivityDetails(activity),
      child: Container(
        width: cardWidth,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: typeGradient,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [BoxShadow(color: typeColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
                      ),
                      child: Icon(typeIcon, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate(Activity.activityTypeString(activity.type) ?? 'activity').toUpperCase(),
                            style: TextStyle(color: typeColor, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            statusText,
                            style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  activity.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Row(
                  children: [
                    Icon(EvaIcons.bookOpenOutline, size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Obx(
                        () => Text(
                          activity.subjectName.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Obx(() {
                  final isLoadingStatus = !activity.isStatusLoaded;
                  final status = activity.submissionStatus.value;
                  Color statusBadgeColor = Colors.grey.shade100;
                  Color statusTextColor = Colors.grey;
                  String statusLabel = AppHelper.translate('checking');
                  IconData statusIcon = EvaIcons.loaderOutline;

                  if (!isLoadingStatus) {
                    if (status == StudentSubmissionStatus.submitted) {
                      statusBadgeColor = const Color(0xFFE8F5E9).withOpacity(0.6);
                      statusTextColor = const Color(0xFF2E7D32);
                      statusLabel = AppHelper.translate('submitted');
                      statusIcon = EvaIcons.checkmarkCircle2;
                    } else if (status == StudentSubmissionStatus.pending) {
                      statusBadgeColor = const Color(0xFFFFF3E0).withOpacity(0.6);
                      statusTextColor = const Color(0xFFEF6C00);
                      statusLabel = AppHelper.translate('pending');
                      statusIcon = EvaIcons.alertTriangleOutline;
                    }
                  }
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: statusBadgeColor, borderRadius: BorderRadius.circular(20)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isLoadingStatus) const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)) else Icon(statusIcon, size: 14, color: statusTextColor),
                        const SizedBox(width: 6),
                        Text(
                          statusLabel.toUpperCase(),
                          style: TextStyle(color: statusTextColor, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
            if (activity.status == ActivityDueStatus.dueToday)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.red),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate('calendar'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Icon(EvaIcons.calendarOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          const CalendarComponent(),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor.withOpacity(0.5),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1),
    );
  }
}

class _StatData {
  final String title;
  final String value;
  final IconData icon;
  final Color backgroundColor;
  final Color accentColor;

  _StatData(this.title, this.value, this.icon, this.backgroundColor, this.accentColor);
}

class QuickMenuItem {
  final String id;
  final String translationKey;
  final IconData icon;
  final Color color;
  final String route;

  QuickMenuItem({
    required this.id,
    required this.translationKey,
    required this.icon,
    required this.color,
    required this.route,
  });
}
