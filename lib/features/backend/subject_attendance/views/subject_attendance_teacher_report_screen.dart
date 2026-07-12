import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:intl/intl.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_detail_screen.dart';

import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/subject_attendance_teacher_report_controller.dart';

class SubjectAttendanceTeacherReportScreen extends StatefulWidget {
  const SubjectAttendanceTeacherReportScreen({super.key});

  static const double kCardRadius = 20.0;
  static const Color kSoftShadowColor = Color(0x0F000000); // 6% Opacity Black
  static const BoxShadow kSoftShadow = BoxShadow(
    color: kSoftShadowColor,
    blurRadius: 12,
    offset: Offset(0, 6),
    spreadRadius: 0,
  );

  @override
  State<SubjectAttendanceTeacherReportScreen> createState() => _SubjectAttendanceTeacherReportScreenState();
}

class _SubjectAttendanceTeacherReportScreenState extends State<SubjectAttendanceTeacherReportScreen> {
  SubjectAttendanceTeacherReportController get controller => Get.put(SubjectAttendanceTeacherReportController());

  @override
  void dispose() {
    // Clean up controller
    Get.delete<SubjectAttendanceTeacherReportController>();
    super.dispose();
  }

  // === Actions ===
  Future<void> _pickDateRange(BuildContext context) async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now());

    drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initial,
        onDateRangeChanged: (drp.DateRange? newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );

    if (pickDateRange != null) {
      controller.setDateRange(pickDateRange);
    }
  }

  void _openTeacherFilterSheet(BuildContext context) {
    if (!controller.isAdmin) return;
    if (controller.teacherList.isEmpty) controller.fetchTeachers();
    controller.updateTeacherSearch('');

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _TeacherFilterBottomSheet(controller: controller),
    );
  }

  void _openClassroomFilterSheet(BuildContext context) {
    // Ensure fetch is called if empty (though it is called on init)
    if (controller.classroomList.isEmpty) controller.fetchClassrooms();
    controller.updateClassroomSearch('');

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _ClassroomFilterBottomSheet(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobileScaffold(context),
      desktopBuilder: (context, constraints) => _buildDesktopScaffold(context),
    );
  }

  // ===== Mobile Layout =====
  Widget _buildMobileScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          //const MobileAppbar(),
          const SizedBox(height: 12),
          _buildMobileHeaderBar(context),
          const SizedBox(height: 10),
          Expanded(child: _buildAttendanceList(context, isMobile: true)),
        ],
      ),
    );
  }

  Widget _buildMobileHeaderBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            children: [
              // Date Picker
              Expanded(
                flex: 3,
                child: Obx(
                  () => _SoftPillButton(
                    icon: Remix.calendar_event_line,
                    label: _getDateRangeText(),
                    onTap: () => _pickDateRange(context),
                    isActive: true,
                    activeColor: Theme.of(context).primaryColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Classroom Filter (New)
              Expanded(
                flex: 2,
                child: Obx(() {
                  final active = controller.selectedClassroomFilter.value != null;
                  return _SoftPillButton(
                    icon: active ? Remix.building_2_fill : Remix.building_2_line,
                    label: active ? controller.getSelectedClassroomNameForFilter() : AppHelper.translate('class').toSentenceCase(),
                    onTap: () => _openClassroomFilterSheet(context),
                    isActive: active,
                    activeColor: Colors.purple,
                  );
                }),
              ),

              // Teacher Filter (Admin Only)
              if (controller.isAdmin) ...[
                const SizedBox(width: 8),
                Obx(() {
                  final active = controller.selectedTeacherFilter.value != null;
                  return _SoftIconButton(
                    icon: active ? Remix.user_search_fill : Remix.user_search_line,
                    onTap: () => _openTeacherFilterSheet(context),
                    isActive: active,
                  );
                }),
              ],
            ],
          ),
          const SizedBox(height: 16),
          _buildMobileStatsStrip(context),
        ],
      ),
    );
  }

  // ===== Desktop Layout =====
  Widget _buildDesktopScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          //const DesktopAppBar(),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
                color: Theme.of(context).cardColor,
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // LEFT: List Items
                  Expanded(
                    child: _buildAttendanceList(context, isMobile: false),
                  ),
                  const SizedBox(width: 32),

                  // RIGHT: Stats & Filters
                  SizedBox(
                    width: 380,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _buildDesktopControlPanel(context),
                          const SizedBox(height: 32),
                          _buildDesktopStatsPanel(context),
                          const SizedBox(height: 32),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopControlPanel(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppHelper.translate('filter_data').toSentenceCase(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),

        // Date Filter
        Obx(
          () => _SoftPillButton(
            icon: Remix.calendar_check_line,
            label: _getDateRangeText(),
            onTap: () => _pickDateRange(context),
            isActive: true,
            activeColor: Theme.of(context).primaryColor,
            isFullWidth: true,
          ),
        ),

        // Classroom Filter (New)
        Padding(
          padding: const EdgeInsets.only(top: 16.0),
          child: Obx(() {
            final selectedId = controller.selectedClassroomFilter.value;
            final hasFilter = selectedId != null;
            return _SoftPillButton(
              icon: hasFilter ? Remix.building_fill : Remix.building_line,
              label: hasFilter ? "${AppHelper.translate('class').toSentenceCase()}: ${controller.getSelectedClassroomNameForFilter()}" : AppHelper.translate('filter_class').toSentenceCase(),
              onTap: () => _openClassroomFilterSheet(context),
              isActive: hasFilter,
              activeColor: Colors.purple,
              isFullWidth: true,
            );
          }),
        ),

        // Teacher Filter
        Obx(() {
          if (!controller.isAdmin) return const SizedBox.shrink();
          final selectedId = controller.selectedTeacherFilter.value;
          final hasFilter = selectedId != null;
          return Padding(
            padding: const EdgeInsets.only(top: 16.0),
            child: _SoftPillButton(
              icon: hasFilter ? Remix.user_settings_fill : Remix.user_search_line,
              label: hasFilter ? "${AppHelper.translate('teacher').toSentenceCase()}: ${controller.getTeacherName(selectedId)}" : AppHelper.translate('filter_teacher').toSentenceCase(),
              onTap: () => _openTeacherFilterSheet(context),
              isActive: hasFilter,
              activeColor: Colors.orange,
              isFullWidth: true,
            ),
          );
        }),
      ],
    );
  }

  Widget _buildDesktopStatsPanel(BuildContext context) {
    return Obx(() {
      final stats = controller.globalStats;
      return Column(
        children: [
          _StatCardLarge(
            title: AppHelper.translate('total_sessions').toSentenceCase(),
            value: stats['sessions'].toString(),
            icon: Remix.presentation_fill,
            color: Colors.indigo,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatCardSmall(title: AppHelper.translate('present').toSentenceCase(), value: stats['present'].toString(), color: Colors.teal),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _StatCardSmall(title: AppHelper.translate('absent').toSentenceCase(), value: stats['absent'].toString(), color: Colors.redAccent),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatCardSmall(title: AppHelper.translate('sick').toSentenceCase(), value: stats['sick'].toString(), color: Colors.orange),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _StatCardSmall(title: AppHelper.translate('permission').toSentenceCase(), value: stats['permission'].toString(), color: Colors.blue),
              ),
            ],
          ),
        ],
      );
    });
  }

  // ===== Shared List Components =====
  Widget _buildAttendanceList(BuildContext context, {required bool isMobile}) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }
      if (controller.listAttendance.isEmpty) {
        return _buildEmptyState(context);
      }

      final keys = controller.groupedDateKeys;

      return ListView.builder(
        padding: EdgeInsets.only(
          left: isMobile ? 20 : 32,
          right: isMobile ? 20 : 32,
          bottom: isMobile ? 100 : 32,
          top: 0,
        ),
        itemCount: keys.length,
        itemBuilder: (context, groupIndex) {
          final dateStr = keys[groupIndex];
          // Records are already sorted based on Role in the controller (Slot vs Classroom)
          final records = controller.groupedAttendance[dateStr] ?? const [];

          List<Widget> children = [];
          children.add(_buildDateHeader(context, dateStr));

          // LOGIC BRANCH: TEACHER vs ADMIN
          if (!controller.isAdmin) {
            // == TEACHER VIEW: Simple List (Ordered by Slot) ==
            for (int i = 0; i < records.length; i++) {
              children.add(
                _SoftTimelineRow(
                  isFirst: i == 0,
                  isLast: i == records.length - 1,
                  child: _buildAttendanceCard(context, records[i]),
                ),
              );
            }
          } else {
            // == ADMIN VIEW: Grouped by Classroom ==
            String? currentClassId;
            List<SubjectAttendanceModel> currentClassBatch = [];

            void flushBatch() {
              if (currentClassBatch.isEmpty) return;
              children.add(_buildClassroomHeader(context, currentClassBatch.first.classroomId));

              for (int i = 0; i < currentClassBatch.length; i++) {
                children.add(
                  _SoftTimelineRow(
                    isFirst: i == 0,
                    isLast: i == currentClassBatch.length - 1,
                    child: _buildAttendanceCard(context, currentClassBatch[i]),
                  ),
                );
              }
              currentClassBatch.clear();
            }

            for (var item in records) {
              if (item.classroomId != currentClassId) {
                flushBatch();
                currentClassId = item.classroomId;
              }
              currentClassBatch.add(item);
            }
            flushBatch();
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          );
        },
      );
    });
  }

  Widget _buildAttendanceCard(BuildContext context, SubjectAttendanceModel item) {
    final stats = controller.getItemStats(item);
    final slotText = controller.getSlotText(item);

    return InkWell(
      splashColor: Colors.transparent,
      hoverColor: Colors.transparent,
      onTap: () => AppRoutes.pushGlobalScreen(child: SubjectAttendanceDetailScreen(attendanceRecord: item)),
      child: Container(
        margin: const EdgeInsets.only(bottom: 24.0),
        padding: const EdgeInsets.all(20.0),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(SubjectAttendanceTeacherReportScreen.kCardRadius),
          boxShadow: [SubjectAttendanceTeacherReportScreen.kSoftShadow],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Obx(
                    () => Text(
                      controller.getSubjectName(item.subjectId),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                if (slotText.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      slotText,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Obx(
              () => Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  _IconText(icon: Remix.building_2_line, text: controller.getClassroomName(item.classroomId)),
                  if (controller.isAdmin) Obx(() => _IconText(icon: Remix.user_star_line, text: controller.getTeacherName(item.teacherId))),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Stats Row
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _MiniStat(label: AppHelper.translate('present').toSentenceCase(), count: stats['present']!, color: Colors.teal),
                  _MiniStat(label: AppHelper.translate('absent').toSentenceCase(), count: stats['absent']!, color: Colors.redAccent),
                  _MiniStat(label: AppHelper.translate('sick').toSentenceCase(), count: stats['sick']!, color: Colors.orange),
                  _MiniStat(label: AppHelper.translate('permission').toSentenceCase(), count: stats['permission']!, color: Colors.blue),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===== Helper Widgets =====
  Widget _buildDateHeader(BuildContext context, String dateStr) {
    final parsedDate = DateTime.parse(dateStr);
    final isToday = DateFormat('yyyy-MM-dd').format(DateTime.now()) == dateStr;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0, top: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              gradient: isToday ? LinearGradient(colors: [Theme.of(context).primaryColor, Theme.of(context).primaryColor.withOpacity(0.8)]) : null,
              color: isToday ? null : Theme.of(context).dividerColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text(
              isToday ? AppHelper.translate('today').toSentenceCase() : DateFormat('dd MMM').format(parsedDate),
              style: TextStyle(
                color: isToday ? Colors.white : Theme.of(context).textTheme.bodySmall?.color,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            DateFormat('EEEE, yyyy').format(parsedDate),
            style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildClassroomHeader(BuildContext context, String? classroomId) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0, bottom: 12.0, top: 8.0),
      child: Row(
        children: [
          Icon(Remix.git_commit_line, size: 16, color: Theme.of(context).primaryColor),
          const SizedBox(width: 8),
          Obx(
            () => Text(
              controller.getClassroomName(classroomId),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: Theme.of(context).primaryColor,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.1), thickness: 1)),
        ],
      ),
    );
  }

  Widget _buildMobileStatsStrip(BuildContext context) {
    return Obx(() {
      final stats = controller.globalStats;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _SoftStatChip(label: AppHelper.translate('session').toSentenceCase(), value: stats['sessions']!, color: Colors.indigo),
            _SoftStatChip(label: AppHelper.translate('present').toSentenceCase(), value: stats['present']!, color: Colors.teal),
            _SoftStatChip(label: AppHelper.translate('absent').toSentenceCase(), value: stats['absent']!, color: Colors.redAccent),
            _SoftStatChip(label: AppHelper.translate('sick').toSentenceCase(), value: stats['sick']!, color: Colors.orange),
            _SoftStatChip(label: AppHelper.translate('permission').toSentenceCase(), value: stats['permission']!, color: Colors.blue),
          ],
        ),
      );
    });
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Remix.file_list_3_line, size: 64, color: Theme.of(context).disabledColor.withOpacity(0.3)),
          const SizedBox(height: 16),
          Text(AppHelper.translate('no_data_found').toSentenceCase(), style: TextStyle(color: Theme.of(context).disabledColor)),
        ],
      ),
    );
  }

  String _getDateRangeText() {
    final range = controller.selectedDateRange.value;
    if (range == null) return AppHelper.translate('select_date').toSentenceCase();
    return "${DateFormat('dd MMM').format(range.start)} - ${DateFormat('dd MMM').format(range.end)}";
  }
}

// ===== Micro-Widgets =====

class _SoftTimelineRow extends StatelessWidget {
  final bool isFirst, isLast;
  final Widget child;
  const _SoftTimelineRow({required this.isFirst, required this.isLast, required this.child});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Expanded(child: isFirst ? const SizedBox() : _buildLine(context)),
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    shape: BoxShape.circle,
                    // Soft Glow effect
                    boxShadow: [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.3), blurRadius: 8, spreadRadius: 2)],
                    border: Border.all(color: Theme.of(context).primaryColor, width: 2),
                  ),
                ),
                Expanded(child: isLast ? const SizedBox() : _buildLine(context)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _buildLine(BuildContext context) => Container(width: 2, color: Theme.of(context).dividerColor.withOpacity(0.1));
}

class _SoftPillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;
  final Color activeColor;
  final bool isFullWidth;

  const _SoftPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
    this.activeColor = Colors.blue,
    this.isFullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isActive ? activeColor : Theme.of(context).iconTheme.color!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: isFullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isActive ? activeColor.withOpacity(0.08) : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          // Using shadow instead of border for soft look
          boxShadow: isActive ? [] : [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: isFullWidth ? MainAxisAlignment.start : MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                label,
                style: TextStyle(fontWeight: FontWeight.w600, color: color),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoftIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool isActive;

  const _SoftIconButton({required this.icon, required this.onTap, required this.isActive});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isActive ? Theme.of(context).primaryColor.withOpacity(0.1) : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isActive ? [] : [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: Icon(icon, color: isActive ? Theme.of(context).primaryColor : Theme.of(context).iconTheme.color, size: 20),
      ),
    );
  }
}

class _SoftStatChip extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _SoftStatChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: color.withOpacity(0.8), fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 8),
          Text(
            "$value",
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}

class _StatCardLarge extends StatelessWidget {
  final String title, value;
  final IconData icon;
  final Color color;
  const _StatCardLarge({required this.title, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color.withOpacity(0.1), color.withOpacity(0.03)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 16),
          Text(
            value,
            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: color, height: 1),
          ),
          Text(
            title,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color.withOpacity(0.7)),
          ),
        ],
      ),
    );
  }
}

class _StatCardSmall extends StatelessWidget {
  final String title, value;
  final Color color;
  const _StatCardSmall({required this.title, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color),
          ),
          Text(
            title,
            style: TextStyle(fontSize: 12, color: color.withOpacity(0.7), fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _MiniStat({required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          "$count",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Theme.of(context).textTheme.bodySmall?.color),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
          ],
        ),
      ],
    );
  }
}

class _IconText extends StatelessWidget {
  final IconData icon;
  final String text;
  const _IconText({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: Theme.of(context).hintColor.withOpacity(0.6)),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor)),
      ],
    );
  }
}

// ===== Bottom Sheets =====

// 1. Teacher Filter Sheet
class _TeacherFilterBottomSheet extends StatelessWidget {
  final SubjectAttendanceTeacherReportController controller;
  const _TeacherFilterBottomSheet({required this.controller});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            boxShadow: [SubjectAttendanceTeacherReportScreen.kSoftShadow],
          ),
          child: Column(
            children: [
              const SizedBox(height: 16),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Text(AppHelper.translate('select_teacher').toSentenceCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(Remix.close_circle_fill, size: 28, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: TextField(
                  onChanged: controller.updateTeacherSearch,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Remix.search_2_line),
                    hintText: "${AppHelper.translate('search_name').toSentenceCase()}...",
                    filled: true,
                    fillColor: Theme.of(context).cardColor,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  ),
                ),
              ),
              Expanded(
                child: Obx(() {
                  final filtered = controller.filteredTeacherList;
                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: filtered.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _SelectionTile(
                          title: AppHelper.translate('all_teachers').toSentenceCase(),
                          selected: controller.selectedTeacherFilter.value == null,
                          onTap: () {
                            controller.setTeacherFilter(null);
                            Navigator.pop(context);
                          },
                        );
                      }
                      final t = filtered[index - 1];
                      return _SelectionTile(
                        title: t.name ?? '-',
                        image: t.image,
                        selected: controller.selectedTeacherFilter.value == t.id,
                        onTap: () {
                          controller.setTeacherFilter(t.id);
                          Navigator.pop(context);
                        },
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }
}

// 2. Classroom Filter Sheet (BARU)
class _ClassroomFilterBottomSheet extends StatelessWidget {
  final SubjectAttendanceTeacherReportController controller;
  const _ClassroomFilterBottomSheet({required this.controller});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            boxShadow: [SubjectAttendanceTeacherReportScreen.kSoftShadow],
          ),
          child: Column(
            children: [
              const SizedBox(height: 16),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Text(AppHelper.translate('select_class').toSentenceCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(Remix.close_circle_fill, size: 28, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: TextField(
                  onChanged: controller.updateClassroomSearch,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Remix.search_2_line),
                    hintText: "${AppHelper.translate('search_class').toSentenceCase()}...",
                    filled: true,
                    fillColor: Theme.of(context).cardColor,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  ),
                ),
              ),
              Expanded(
                child: Obx(() {
                  final filtered = controller.filteredClassroomList;
                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: filtered.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _SelectionTile(
                          title: AppHelper.translate('all_classes').toSentenceCase(),
                          selected: controller.selectedClassroomFilter.value == null,
                          onTap: () {
                            controller.setClassroomFilter(null);
                            Navigator.pop(context);
                          },
                        );
                      }

                      final c = filtered[index - 1];
                      return _SelectionTile(
                        title: c.name ?? '-',
                        image: c.image,
                        selected: controller.selectedClassroomFilter.value == c.id,
                        onTap: () {
                          controller.setClassroomFilter(c.id);
                          Navigator.pop(context);
                        },
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }
}

// Widget Tile Reusable untuk Teacher & Classroom
class _SelectionTile extends StatelessWidget {
  final String title;
  final bool selected;
  final String? image;
  final VoidCallback onTap;
  const _SelectionTile({required this.title, required this.selected, required this.onTap, this.image});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? Theme.of(context).primaryColor.withOpacity(0.05) : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? Theme.of(context).primaryColor.withOpacity(0.5) : Colors.transparent, width: 1),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: selected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.1),
              child: (image ?? '') != ''
                  ? ImageWidget(
                      imageUrl: image,
                      height: 40,
                      width: 40,
                      borderRadius: 40,
                    )
                  : Text(
                      title.isNotEmpty ? title[0] : '?',
                      style: TextStyle(
                        color: selected ? Colors.white : Theme.of(context).textTheme.bodySmall?.color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: selected ? Theme.of(context).primaryColor : null),
              ),
            ),
            if (selected) Icon(Remix.check_line, color: Theme.of(context).primaryColor),
          ],
        ),
      ),
    );
  }
}
