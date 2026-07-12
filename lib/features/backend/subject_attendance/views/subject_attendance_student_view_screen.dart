import 'dart:math' as math;

import 'package:animate_do/animate_do.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import '../controllers/subject_attendance_student_view_controller.dart';

enum TimelineNodeType { parent, child }

class SubjectAttendanceStudentViewScreen extends StatefulWidget {
  final ClassroomModel classroom;
  final UserModel user;
  const SubjectAttendanceStudentViewScreen({super.key, required this.classroom, required this.user});

  @override
  State<SubjectAttendanceStudentViewScreen> createState() => _SubjectAttendanceStudentViewScreenState();
}

class _SubjectAttendanceStudentViewScreenState extends State<SubjectAttendanceStudentViewScreen> with TickerProviderStateMixin {
  late SubjectAttendanceStudentViewController controller;
  UserController userController = Get.find();

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  // Futuristic Soft Pastel Palette
  final Color _bgScaffold = const Color(0xFFF4F7FC);
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _accentGlow = const Color(0xFF5B8DEF).withOpacity(0.15);

  Color get _colorPresent => const Color(0xFF10B981); // Emerald Green
  Color get _colorAbsent => const Color(0xFFEF4444); // Rose Red
  Color get _colorPerm => const Color(0xFF3B82F6); // Blue
  Color get _colorSick => const Color(0xFFF59E0B); // Amber
  Color get _colorNa => _isDark ? const Color(0xFF4B5563) : const Color(0xFFD1D5DB);

  // Timeline Line Color - Solid Gray for Light/Dark mode (no opacity issues)
  Color get _timelineLineColor => _isDark ? const Color(0xFF374151) : const Color(0xFFD1D5DB);

  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => Theme.of(context).dividerColor.withOpacity(0.08);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      SubjectAttendanceStudentViewController(provider: this, classroom: widget.classroom, user: widget.user),
      tag: widget.classroom.id,
    );
  }

  @override
  void dispose() {
    Get.delete<SubjectAttendanceStudentViewController>(tag: widget.classroom.id);
    super.dispose();
  }

  Color attStatusHex(String status) {
    switch (status) {
      case 'present':
        return _colorPresent;
      case 'absent':
        return _colorAbsent;
      case 'permission':
        return _colorPerm;
      case 'sick':
        return _colorSick;
      default:
        return _colorNa;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'present':
        return Remix.check_line;
      case 'absent':
        return Remix.close_line;
      case 'permission':
        return Remix.information_line;
      case 'sick':
        return Remix.capsule_line;
      default:
        return Remix.subtract_line;
    }
  }

  Future<void> _pickDateRange(BuildContext context) async {
    drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppHelper.translate('close'), style: const TextStyle(fontWeight: FontWeight.w500)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(selectedDateRange),
              child: Text(AppHelper.translate('confirm'), style: const TextStyle(fontWeight: FontWeight.w500)),
            ),
          ],
        );
      },
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: (controller.startDate.value != null && controller.endDate.value != null) ? drp.DateRange(controller.startDate.value!, controller.endDate.value!) : drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now()),
        onDateRangeChanged: (drp.DateRange? newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
        theme: drp.CalendarTheme(
          selectedColor: _primarySoft,
          inRangeColor: _primarySoft.withOpacity(0.1),
          inRangeTextStyle: TextStyle(color: _primarySoft, fontWeight: FontWeight.w500),
          selectedTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
          todayTextStyle: TextStyle(fontWeight: FontWeight.w600, color: _primarySoft),
          disabledTextStyle: TextStyle(color: _textPrimary.withOpacity(0.3)),
          defaultTextStyle: TextStyle(color: _textPrimary, fontWeight: FontWeight.w500),
          radius: 12,
          tileSize: 40,
        ),
      ),
    );

    if (pickDateRange != null) {
      controller.startDate.value = pickDateRange.start;
      controller.endDate.value = pickDateRange.end;
      controller.refreshData();
    }
  }

  void _openSubjectPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          padding: const EdgeInsets.only(top: 16, bottom: 24, left: 24, right: 24),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: _borderColor, borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                AppHelper.translate('subject').toUpperCase(),
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textSecondary, letterSpacing: 1.0),
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                tileColor: controller.selectedSubject.value == null ? _primarySoft.withOpacity(0.08) : Colors.transparent,
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: _borderColor, borderRadius: BorderRadius.circular(10)),
                  child: Icon(Remix.book_3_line, size: 16, color: _textSecondary),
                ),
                title: Text(
                  AppHelper.translate('all_subjects').toTitleCase(),
                  style: TextStyle(fontWeight: controller.selectedSubject.value == null ? FontWeight.w600 : FontWeight.w500, fontSize: 13, color: controller.selectedSubject.value == null ? _primarySoft : _textPrimary),
                ),
                onTap: () {
                  controller.selectedSubject.value = null;
                  controller.refreshData();
                  Navigator.pop(context);
                },
              ),
              Expanded(
                child: Obx(
                  () => controller.listSubject.isEmpty
                      ? Center(
                          child: Text(AppHelper.translate('data_not_found'), style: TextStyle(color: _textSecondary, fontSize: 12)),
                        )
                      : ListView.separated(
                          padding: EdgeInsets.zero,
                          physics: const BouncingScrollPhysics(),
                          itemCount: controller.listSubject.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
                          itemBuilder: (context, index) {
                            final subject = controller.listSubject[index];
                            final isSelected = controller.selectedSubject.value?.id == subject.id;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              tileColor: isSelected ? _primarySoft.withOpacity(0.08) : Colors.transparent,
                              leading: ImageWidget(
                                borderRadius: 10,
                                width: 36,
                                height: 36,
                                imageUrl: subject.image,
                                initial: AppHelper.getInitials(subject.name),
                                bgColor: AppHelper.getBgImageColor(subject.id),
                                initialFontSize: 12,
                              ),
                              title: Text(
                                subject.name ?? '',
                                style: TextStyle(
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  fontSize: 13,
                                  color: isSelected ? _primarySoft : _textPrimary,
                                ),
                              ),
                              trailing: isSelected ? Icon(Remix.check_line, color: _primarySoft, size: 18) : null,
                              onTap: () {
                                controller.selectedSubject.value = subject;
                                controller.refreshData();
                                Navigator.pop(context);
                              },
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPillFilter({required IconData icon, required String text, required VoidCallback onTap, bool isPrimary = false}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isPrimary ? _primarySoft.withOpacity(0.1) : (_isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04)),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: isPrimary ? _primarySoft.withOpacity(0.3) : Colors.transparent, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: isPrimary ? _primarySoft : _textPrimary),
              const SizedBox(width: 8),
              Text(
                text,
                style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11, color: isPrimary ? _primarySoft : _textPrimary, letterSpacing: 0.3),
              ),
              if (!isPrimary) ...[
                const SizedBox(width: 6),
                Icon(Remix.arrow_down_s_line, size: 14, color: _textSecondary),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // --- STATISTIC & TREND SPARKLINE ---
  List<double> _getTrendData() {
    if (controller.listData.isEmpty) return [0.0];
    List<double> points = [];
    int totalSessions = 0, presentCount = 0;

    final sortedData = List<SubjectAttendanceModel>.from(controller.listData)..sort((a, b) => (a.dateTime ?? Timestamp.now()).compareTo(b.dateTime ?? Timestamp.now()));

    for (var attendance in sortedData) {
      totalSessions++;
      final status = attendance.attendanceData?[widget.user.id]?['status'] ?? '';
      if (status == 'present') presentCount++;
      points.add(presentCount / totalSessions);
    }
    return points;
  }

  Widget _buildTrendSparkline({double width = 80, double height = 24}) {
    final points = _getTrendData();
    double lastValue = points.isNotEmpty ? points.last : 0.0;
    Color trendColor = lastValue >= 0.75 ? _colorPresent : (lastValue >= 0.5 ? _colorSick : _colorAbsent);

    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: CustomPaint(
        painter: _TrendLinePainter(dataPoints: points, color: trendColor),
      ),
    );
  }

  Widget _buildStatisticsGrid(BuildContext context) {
    return Obx(() {
      final summary = controller.getAttendanceSummary(studentId: widget.user.id ?? '');
      int totalChecks = summary['total'] ?? 0;

      Widget buildCompactStatCard(String title, int count, Color color, IconData icon) {
        return Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: [
              Container(
                height: 32,
                width: 32,
                decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w500, fontSize: 10, color: _textSecondary),
                    ),
                    Text(
                      count.toString(),
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      Widget pieChartSection = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 70,
            width: 70,
            child: CustomPaint(
              painter: _SimplePieChartPainter(
                values: [(summary['present'] ?? 0).toDouble(), (summary['absent'] ?? 0).toDouble(), (summary['permission'] ?? 0).toDouble(), (summary['sick'] ?? 0).toDouble()],
                colors: [_colorPresent, _colorAbsent, _colorPerm, _colorSick],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendItem(AppHelper.translate('present'), summary['present'] ?? 0, totalChecks, _colorPresent),
              _buildLegendItem(AppHelper.translate('absent'), summary['absent'] ?? 0, totalChecks, _colorAbsent),
              _buildLegendItem(AppHelper.translate('sick'), summary['sick'] ?? 0, totalChecks, _colorSick),
              _buildLegendItem(AppHelper.translate('permission'), summary['permission'] ?? 0, totalChecks, _colorPerm),
            ],
          ),
        ],
      );

      bool isMobileOrTablet = !ResponsiveBuilder.isDesktop(context);

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Remix.pie_chart_2_fill, size: 16, color: _primarySoft),
                    const SizedBox(width: 8),
                    Text(
                      "STATISTICS & TREND",
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _textSecondary, letterSpacing: 0.8),
                    ),
                  ],
                ),
                _buildTrendSparkline(width: 60, height: 16),
              ],
            ),
            const SizedBox(height: 16),
            if (isMobileOrTablet) ...[
              pieChartSection,
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: buildCompactStatCard('Present', summary['present'] ?? 0, _colorPresent, Remix.check_line)),
                  const SizedBox(width: 12),
                  Expanded(child: buildCompactStatCard('Absent', summary['absent'] ?? 0, _colorAbsent, Remix.close_line)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: buildCompactStatCard('Sick', summary['sick'] ?? 0, _colorSick, Remix.capsule_line)),
                  const SizedBox(width: 12),
                  Expanded(child: buildCompactStatCard('Permit', summary['permission'] ?? 0, _colorPerm, Remix.information_line)),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  pieChartSection,
                  Container(height: 50, width: 1, color: _borderColor, margin: const EdgeInsets.symmetric(horizontal: 24)),
                  Expanded(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: buildCompactStatCard('Present', summary['present'] ?? 0, _colorPresent, Remix.check_line)),
                            const SizedBox(width: 12),
                            Expanded(child: buildCompactStatCard('Absent', summary['absent'] ?? 0, _colorAbsent, Remix.close_line)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(child: buildCompactStatCard('Sick', summary['sick'] ?? 0, _colorSick, Remix.capsule_line)),
                            const SizedBox(width: 12),
                            Expanded(child: buildCompactStatCard('Permit', summary['permission'] ?? 0, _colorPerm, Remix.information_line)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildLegendItem(String label, int value, int total, Color color) {
    double percentage = total > 0 ? (value / total * 100) : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 8),
          Text(
            "$label: $value",
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textPrimary),
          ),
          Text(
            " (${percentage.toStringAsFixed(1)}%)",
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSecondary),
          ),
        ],
      ),
    );
  }

  // --- 1. MODERN TIMELINE (THIN LINE, SOLID GREY) ---
  Widget _buildTimelineListView() {
    return Obx(() {
      if (controller.firstLoading.value) return const SizedBox(height: 200, child: Center(child: LoadingAnimationWidget()));
      if (controller.listData.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Text(AppHelper.translate('no_attendance_records'), style: TextStyle(color: _textSecondary, fontSize: 12)),
          ),
        );
      }

      Map<DateTime, List<SubjectAttendanceModel>> groupedData = {};
      for (var att in controller.listData) {
        if (att.dateTime == null) continue;
        DateTime date = DateUtils.dateOnly(att.dateTime!.toDate());
        if (!groupedData.containsKey(date)) {
          groupedData[date] = [];
        }
        groupedData[date]!.add(att);
      }

      var sortedDates = groupedData.keys.toList()..sort((a, b) => b.compareTo(a));

      return ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: sortedDates.length,
        itemBuilder: (context, index) {
          DateTime date = sortedDates[index];
          List<SubjectAttendanceModel> dayRecords = groupedData[date]!;
          dayRecords.sort((a, b) => (a.dateTime ?? Timestamp.now()).compareTo(b.dateTime ?? Timestamp.now()));

          bool isFirst = index == 0;
          bool isLast = index == sortedDates.length - 1;

          return _buildTimelineGroup(date, dayRecords, isFirst: isFirst, isLast: isLast);
        },
      );
    });
  }

  Widget _buildTimelineGroup(DateTime date, List<SubjectAttendanceModel> records, {required bool isFirst, required bool isLast}) {
    int total = records.length;
    int present = 0;
    for (var att in records) {
      final status = att.attendanceData?[widget.user.id]?['status'] ?? '';
      if (status == 'present') present++;
    }

    double percentage = total == 0 ? 0 : (present / total) * 100;
    int percentageInt = percentage.round();

    Color percentageColor;
    Color percentageBgColor;
    if (percentageInt >= 75) {
      percentageColor = const Color(0xFF10B981); // Green
      percentageBgColor = const Color(0xFFD1FAE5);
    } else if (percentageInt >= 50) {
      percentageColor = const Color(0xFFF59E0B); // Amber
      percentageBgColor = const Color(0xFFFEF3C7);
    } else {
      percentageColor = const Color(0xFFEF4444); // Red
      percentageBgColor = const Color(0xFFFEE2E2);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // --- 1. PARENT ROW ---
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 32,
                child: CustomPaint(
                  painter: _TimelineNodePainter(
                    type: TimelineNodeType.parent,
                    isFirstGroup: isFirst,
                    isLastGroup: isLast,
                    hasChildren: records.isNotEmpty,
                    nodeColor: _primarySoft,
                    lineColor: _timelineLineColor, // Use solid gray line
                    bgColor: _cardBg,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), // Matched child padding
                    decoration: BoxDecoration(
                      color: _cardBg, // Exact match with child
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _primarySoft.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            AppHelper.dateFormat(timestamp: Timestamp.fromDate(date), format: 'dd MMM').toUpperCase(),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _primarySoft, letterSpacing: 0.5),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            AppHelper.dateFormat(timestamp: Timestamp.fromDate(date), format: 'EEEE'),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textPrimary),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: percentageBgColor.withOpacity(_isDark ? 0.1 : 0.5),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: percentageColor.withOpacity(0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Remix.donut_chart_fill, size: 10, color: percentageColor),
                              const SizedBox(width: 4),
                              Text(
                                '$percentageInt%',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: percentageColor),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // --- 2. CHILDREN ROWS ---
        ...records.asMap().entries.map((entry) {
          int idx = entry.key;
          bool isLastChild = idx == records.length - 1;

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 32,
                  child: CustomPaint(
                    painter: _TimelineNodePainter(
                      type: TimelineNodeType.child,
                      isFirstGroup: isFirst,
                      isLastGroup: isLast,
                      isLastChild: isLastChild,
                      nodeColor: _primarySoft,
                      lineColor: _timelineLineColor, // Use solid gray line
                      bgColor: _cardBg,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: _buildTimelineCard(entry.value),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ],
    );
  }

  Widget _buildTimelineCard(SubjectAttendanceModel attendance) {
    return Obx(
      () {
        Map? studentAtt = attendance.attendanceData?[widget.user.id];
        SubjectModel? subject = controller.listSubject.firstWhereOrNull((s) => s.id == attendance.subjectId);

        final status = studentAtt?['status'] ?? 'not_set';
        final color = attStatusHex(status);
        final slots = attendance.slotNumbers?.map((n) => '$n').join(', ') ?? '-';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), // Matched parent padding
          decoration: BoxDecoration(
            color: _cardBg, // Exact match with parent
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _showSessionOptions(attendance, studentAtt ?? {}, subject, status, color),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject?.name ?? 'Unknown Subject',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textPrimary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Remix.time_line, size: 10, color: _textSecondary),
                            const SizedBox(width: 4),
                            Text('Slot $slots', style: TextStyle(fontSize: 10, color: _textSecondary)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(status == 'absent' ? Remix.close_line : _getStatusIcon(status), size: 10, color: color),
                        const SizedBox(width: 4),
                        Text(
                          AppHelper.translate(status).toUpperCase(),
                          style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 0.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // --- 2. ALIGNED CALENDAR GRID ---
  Widget _buildAlignedCalendarGrid() {
    return Obx(() {
      if (controller.firstLoading.value) return const SizedBox(height: 200, child: Center(child: LoadingAnimationWidget()));

      final focused = controller.focusedMonth.value;
      final daysInMonth = controller.getDaysInMonth(focused.year, focused.month);
      final firstDayOfMonth = DateTime(focused.year, focused.month, 1);
      final weekdayOffset = firstDayOfMonth.weekday % 7;
      final totalCells = daysInMonth + weekdayOffset;

      List<List<SubjectAttendanceModel>> cellData = List.generate(totalCells, (index) {
        if (index < weekdayOffset) return [];
        final day = index - weekdayOffset + 1;
        final date = DateTime(focused.year, focused.month, day);
        return controller.getAttendanceForDate(date);
      });

      return Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => controller.changeMonth(-1),
                  icon: Icon(Remix.arrow_left_s_line, color: _textPrimary, size: 20),
                ),
                Text(
                  AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.focusedMonth.value), format: 'MMMM yyyy').toUpperCase(),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textPrimary, letterSpacing: 1.0),
                ),
                IconButton(
                  onPressed: () => controller.changeMonth(1),
                  icon: Icon(Remix.arrow_right_s_line, color: _textPrimary, size: 20),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['S', 'M', 'T', 'W', 'T', 'F', 'S']
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: _textSecondary),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor),
            ),
            child: GridView.builder(
              padding: EdgeInsets.zero,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 0,
                crossAxisSpacing: 0,
                childAspectRatio: ResponsiveBuilder.isMobile(context) ? 0.6 : 0.8,
              ),
              itemCount: totalCells,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) {
                int rowIndex = (index / 7).floor();
                int totalRows = (totalCells / 7).ceil();
                final bool isRightEdge = (index + 1) % 7 == 0;
                final bool isBottomRow = rowIndex == totalRows - 1;
                final BorderSide border = BorderSide(color: _borderColor);

                if (index < weekdayOffset) {
                  return Container(
                    decoration: BoxDecoration(
                      border: Border(right: isRightEdge ? BorderSide.none : border, bottom: isBottomRow ? BorderSide.none : border),
                    ),
                  );
                }

                final day = index - weekdayOffset + 1;
                final date = DateTime(focused.year, focused.month, day);
                final attendanceList = cellData[index];
                final isToday = DateUtils.isSameDay(date, DateTime.now());

                return Container(
                  decoration: BoxDecoration(
                    border: Border(right: isRightEdge ? BorderSide.none : border, bottom: isBottomRow ? BorderSide.none : border),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: isToday ? BoxDecoration(color: _primarySoft, shape: BoxShape.circle) : null,
                          child: Text(
                            '$day',
                            style: TextStyle(fontSize: 10, fontWeight: isToday ? FontWeight.w600 : FontWeight.w500, color: isToday ? Colors.white : _textPrimary),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (attendanceList.isNotEmpty)
                        Expanded(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: attendanceList.map((att) {
                                final status = att.attendanceData?[widget.user.id]?['status'] ?? 'unknown';
                                final color = attStatusHex(status);
                                final subjectName = controller.listSubject.firstWhereOrNull((s) => s.id == att.subjectId)?.name ?? 'Sub';

                                return GestureDetector(
                                  onTap: () => _showSessionOptions(att, att.attendanceData?[widget.user.id] ?? {}, null, status, color),
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: color.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: color.withOpacity(0.2), width: 0.5),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(_getStatusIcon(status), size: 10, color: color),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            subjectName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w500),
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
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      );
    });
  }

  void _showSessionOptions(SubjectAttendanceModel attendance, Map studentAtt, SubjectModel? subject, String status, Color color) {
    final subName = subject?.name ?? controller.listSubject.firstWhereOrNull((s) => s.id == attendance.subjectId)?.name ?? 'Unknown';
    final slots = attendance.slotNumbers?.map((n) => '$n').join(', ') ?? '-';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: _borderColor, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(14)),
                  child: Icon(_getStatusIcon(status), color: color, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate(status).toUpperCase(),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subName,
                        style: TextStyle(fontSize: 12, color: _textSecondary, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              width: double.infinity,
              decoration: BoxDecoration(
                color: _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFFAFAFA),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoLabel('Date & Time'),
                  const SizedBox(height: 4),
                  Text(
                    '${AppHelper.dateFormat(timestamp: attendance.dateTime, format: 'dd MMM yyyy')} • ${AppHelper.dateFormat(timestamp: attendance.dateTime, format: 'hh:mm a')}',
                    style: TextStyle(fontSize: 12, color: _textPrimary, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 16),

                  _buildInfoLabel('Slots'),
                  const SizedBox(height: 4),
                  Text(
                    slots,
                    style: TextStyle(fontSize: 12, color: _textPrimary, fontWeight: FontWeight.w500),
                  ),

                  if ((studentAtt['note'] ?? '') != '') ...[
                    const SizedBox(height: 16),
                    _buildInfoLabel('Note'),
                    const SizedBox(height: 4),
                    Text(studentAtt['note'], style: TextStyle(fontSize: 12, color: _textPrimary)),
                  ],
                ],
              ),
            ),
            SizedBox(height: MediaQuery.of(context).padding.bottom + 10),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: _textSecondary, letterSpacing: 1.0),
    );
  }

  Widget _buildViewToggleBtn(IconData icon, bool isActive, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? _primarySoft.withOpacity(0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 16, color: isActive ? _primarySoft : _textSecondary),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final scaffoldBg = isDesktop ? (_isDark ? Theme.of(context).scaffoldBackgroundColor : _bgScaffold) : Theme.of(context).cardColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: _isDark ? Colors.white70 : Colors.black87),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Text(
          AppHelper.translate('subject_attendance').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _isDark ? Colors.white60 : Colors.black54, letterSpacing: 1.0),
        ),
        actions: [
          Obx(
            () => Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: _borderColor, borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  _buildViewToggleBtn(Remix.list_check_2, !controller.isCalendarView.value, () => controller.isCalendarView.value = false),
                  _buildViewToggleBtn(Remix.calendar_line, controller.isCalendarView.value, () => controller.isCalendarView.value = true),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: isDesktop ? const EdgeInsets.all(24) : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              Container(
                padding: isDesktop ? const EdgeInsets.all(24) : EdgeInsets.zero,
                decoration: BoxDecoration(
                  color: isDesktop ? Theme.of(context).cardColor : Colors.transparent,
                  borderRadius: isDesktop ? BorderRadius.circular(24) : BorderRadius.zero,
                  boxShadow: [
                    if (isDesktop && !_isDark) BoxShadow(color: _accentGlow, blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
                  ],
                  border: isDesktop ? Border.all(color: _isDark ? Colors.white.withOpacity(0.05) : Colors.white.withOpacity(0.5), width: 2) : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: Row(
                              children: [
                                _buildPillFilter(
                                  icon: Remix.book_3_line,
                                  text: controller.selectedSubject.value?.name ?? AppHelper.translate('all_subjects'),
                                  isPrimary: controller.selectedSubject.value != null,
                                  onTap: _openSubjectPicker,
                                ),
                                const SizedBox(width: 12),
                                Obx(() {
                                  final dateText = (controller.startDate.value != null && controller.endDate.value != null)
                                      ? "${AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.startDate.value!), format: 'd MMM')} - ${AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.endDate.value!), format: 'd MMM')}"
                                      : AppHelper.translate('all_dates');

                                  return _buildPillFilter(
                                    icon: Remix.calendar_event_line,
                                    text: dateText,
                                    isPrimary: controller.startDate.value != null,
                                    onTap: () => _pickDateRange(context),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          decoration: BoxDecoration(
                            color: _isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: Icon(Remix.refresh_line, size: 18, color: _textPrimary),
                            tooltip: AppHelper.translate('refresh'),
                            onPressed: () => controller.refreshData(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    _buildStatisticsGrid(context),
                    const SizedBox(height: 24),

                    Obx(() => controller.isCalendarView.value ? _buildAlignedCalendarGrid() : _buildTimelineListView()),
                    SizedBox(height: MediaQuery.of(context).padding.bottom),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- PAINTER UNTUK CUSTOM TIMELINE BRANCH (SOLID LINE & THIN) ---
class _TimelineNodePainter extends CustomPainter {
  final TimelineNodeType type;
  final bool isFirstGroup;
  final bool isLastGroup;
  final bool isLastChild;
  final bool hasChildren;
  final Color nodeColor;
  final Color lineColor;
  final Color bgColor;

  _TimelineNodePainter({
    required this.type,
    this.isFirstGroup = false,
    required this.isLastGroup,
    this.isLastChild = false,
    this.hasChildren = false,
    required this.nodeColor,
    required this.lineColor,
    required this.bgColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Garis solid (tanpa opacity) dan lebih tipis
    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = nodeColor
      ..style = PaintingStyle.fill;

    final double startX = size.width / 2;
    final double nodeY = size.height / 2;

    if (type == TimelineNodeType.parent) {
      // Jika BUKAN grup paling awal, tarik garis dari atas (supaya terhubung dengan grup sebelumnya)
      if (!isFirstGroup) {
        canvas.drawLine(Offset(startX, 0), Offset(startX, nodeY), strokePaint);
      }

      // Tarik garis ke bawah (selama bukan grup terakhir yang tidak punya anak)
      if (!isLastGroup || hasChildren) {
        canvas.drawLine(Offset(startX, nodeY), Offset(startX, size.height), strokePaint);
      }

      // Lingkaran parent
      final circlePaint = Paint()
        ..color = nodeColor
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;

      canvas.drawCircle(Offset(startX, nodeY), 6, Paint()..color = bgColor); // hapus garis di belakang
      canvas.drawCircle(Offset(startX, nodeY), 6, circlePaint);
      canvas.drawCircle(Offset(startX, nodeY), 2.5, fillPaint);
    } else {
      // Garis vertikal menembus lurus kecuali pada anak terakhir di grup paling akhir
      if (isLastGroup && isLastChild) {
        canvas.drawLine(Offset(startX, 0), Offset(startX, nodeY), strokePaint);
      } else {
        canvas.drawLine(Offset(startX, 0), Offset(startX, size.height), strokePaint);
      }

      // Tarik jalur Bezier melengkung
      // Dimulai agak jauh di atas tengah lalu berbelok melengkung ke kanan.
      final path = Path();
      path.moveTo(startX, nodeY - 12);
      path.quadraticBezierTo(startX, nodeY, size.width - 4, nodeY);
      canvas.drawPath(path, strokePaint);

      // Titik anak panah
      canvas.drawCircle(Offset(size.width - 4, nodeY), 2.0, fillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// --- PAINTER UNTUK PIE CHART ---
class _SimplePieChartPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;

  _SimplePieChartPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    double total = values.fold(0, (sum, item) => sum + item);
    if (total == 0) return;

    double startAngle = -math.pi / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width / 2, size.height / 2);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10;

    for (int i = 0; i < values.length; i++) {
      final sweepAngle = (values[i] / total) * 2 * math.pi;
      paint.color = colors[i];
      paint.strokeCap = StrokeCap.round;

      if (values[i] > 0) {
        canvas.drawArc(Rect.fromCircle(center: center, radius: radius - paint.strokeWidth / 2), startAngle, sweepAngle, false, paint);
      }
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// --- PAINTER UNTUK LINEAR PROGRESS (SPARKLINE) ---
class _TrendLinePainter extends CustomPainter {
  final List<double> dataPoints;
  final Color color;

  _TrendLinePainter({required this.dataPoints, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (dataPoints.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final dx = size.width / (dataPoints.length > 1 ? dataPoints.length - 1 : 1);

    for (int i = 0; i < dataPoints.length; i++) {
      final x = i * dx;
      final y = size.height - (dataPoints[i] * size.height);

      if (i == 0)
        path.moveTo(x, y);
      else
        path.lineTo(x, y);
    }

    canvas.drawPath(path, paint);

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withOpacity(0.3), color.withOpacity(0.0)]).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    canvas.drawPath(fillPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
