import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/teacher_attendance_view_controller.dart';

class TeacherAttendanceViewScreen extends StatefulWidget {
  const TeacherAttendanceViewScreen({super.key});

  @override
  State<TeacherAttendanceViewScreen> createState() => _TeacherAttendanceViewScreenState();
}

class _TeacherAttendanceViewScreenState extends State<TeacherAttendanceViewScreen> {
  late final TeacherAttendanceViewController controller;

  // Modern Soft Color Palette (Compact)
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _infoSoft = const Color(0xFF8B5CF6);
  final Color _borderColor = const Color(0xFFE8EEF5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(TeacherAttendanceViewController());

    ever(controller.errorMessage, (String? msg) {
      if (msg != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    });
  }

  @override
  void dispose() {
    Get.delete<TeacherAttendanceViewController>();
    super.dispose();
  }

  Future<void> _selectMonth(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedMonth.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      helpText: AppHelper.translate('select_month').toSentenceCase(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            datePickerTheme: DatePickerThemeData(
              headerBackgroundColor: Theme.of(context).colorScheme.primary,
              headerForegroundColor: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      controller.selectMonth(DateTime(picked.year, picked.month, 1));
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'present':
        return _successSoft;
      case 'absent':
        return _dangerSoft;
      case 'sick':
        return _warningSoft;
      case 'permission':
        return _infoSoft;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 16, isMobile ? 16 : 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
                        const SizedBox(height: 20),
                        _buildStatisticsSection(isMobile),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Obx(() {
                    if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
                    if (controller.allRecords.isEmpty) return _buildEmptyState();

                    return controller.isCalendarView.value
                        ? Padding(
                            padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
                            child: _buildAlignedCalendarGrid(isMobile: isMobile),
                          )
                        : _buildListView(isMobile: isMobile);
                  }),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // HEADERS & TOOLBARS (COMPACT)
  // ==========================================
  Widget _buildDesktopHeader() {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('my_attendance').toTitleCase(),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 2),
              Text(AppHelper.translate('monitor_attendance_records').toSentenceCase(), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Row(
          children: [
            Obx(
              () => _buildFilterChip(
                hint: DateFormat('MMMM yyyy').format(controller.selectedMonth.value),
                icon: Remix.calendar_line,
                isActive: true,
                onTap: () => _selectMonth(context),
              ),
            ),
            const SizedBox(width: 8),
            Obx(
              () => _buildFilterChip(
                hint: controller.isCalendarView.value ? AppHelper.translate('calendar_view').toTitleCase() : AppHelper.translate('timeline_view').toTitleCase(),
                icon: controller.isCalendarView.value ? Remix.calendar_event_line : Remix.list_check,
                isActive: true,
                onTap: controller.toggleViewMode,
                hideChevron: true,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileHeader() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('my_attendance').toTitleCase(),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 2),
        Text(AppHelper.translate('monitor_attendance_records').toSentenceCase(), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              Obx(
                () => _buildFilterChip(
                  hint: DateFormat('MMMM yyyy').format(controller.selectedMonth.value),
                  icon: Remix.calendar_line,
                  isActive: true,
                  onTap: () => _selectMonth(context),
                ),
              ),
              const SizedBox(width: 8),
              Obx(
                () => _buildFilterChip(
                  hint: controller.isCalendarView.value ? AppHelper.translate('calendar_view').toTitleCase() : AppHelper.translate('timeline_view').toTitleCase(),
                  icon: controller.isCalendarView.value ? Remix.calendar_event_line : Remix.list_check,
                  isActive: true,
                  onTap: controller.toggleViewMode,
                  hideChevron: true,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip({required String hint, required IconData icon, required bool isActive, required VoidCallback onTap, bool hideChevron = false}) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isActive ? _primarySoft.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isActive ? _primarySoft.withOpacity(0.2) : theme.dividerColor.withOpacity(0.06)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: isActive ? _primarySoft : theme.disabledColor),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Text(
                hint,
                style: TextStyle(fontSize: 11, fontWeight: isActive ? FontWeight.w500 : FontWeight.w400, color: isActive ? _primarySoft : theme.colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!hideChevron) ...[
              const SizedBox(width: 4),
              Icon(Remix.arrow_down_s_line, size: 12, color: theme.disabledColor),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // STATISTICS & PIE CHART
  // ==========================================
  Widget _buildStatisticsSection(bool isMobile) {
    return Obx(() {
      if (controller.isLoading.value) return const SizedBox.shrink();

      final int present = controller.statPresent.value;
      final int absent = controller.statAbsent.value;
      final int sick = controller.statSick.value;
      final int permit = controller.statPermission.value;
      final int totalSessions = controller.statTotalClasses.value;

      final double presentPercentage = totalSessions > 0 ? (present / totalSessions) * 100 : 0;

      final donutChartWidget = _buildDonutChartCard(present, absent, sick, permit, presentPercentage, isMobile);

      final statsGrid = StaggeredGrid.count(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: [
          _buildModernStatCard(context, AppHelper.translate('total_classes').toSentenceCase(), totalSessions.toString(), Remix.presentation_fill, _primarySoft, isMobile),
          _buildModernStatCard(context, AppHelper.translate('present').toSentenceCase(), present.toString(), Remix.check_line, _successSoft, isMobile),
          _buildModernStatCard(context, AppHelper.translate('permission').toSentenceCase(), permit.toString(), Remix.file_paper_2_fill, _infoSoft, isMobile),
          _buildModernStatCard(context, AppHelper.translate('sick').toSentenceCase(), sick.toString(), Remix.capsule_fill, Colors.amber, isMobile),
          _buildModernStatCard(context, AppHelper.translate('absent').toSentenceCase(), absent.toString(), Remix.close_line, _dangerSoft, isMobile),
        ],
      );

      if (isMobile) {
        return Column(
          children: [
            donutChartWidget,
            const SizedBox(height: 16),
            statsGrid,
          ],
        );
      }

      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 3, child: donutChartWidget),
            const SizedBox(width: 16),
            Expanded(flex: 7, child: statsGrid),
          ],
        ),
      );
    });
  }

  Widget _buildModernStatCard(BuildContext context, String label, String value, IconData icon, Color color, bool isMobile) {
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.all(isMobile ? 10 : 14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, color: color, size: 14),
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: theme.disabledColor),
                ),
              ],
            )
          : Row(
              children: [
                Container(
                  height: 36,
                  width: 36,
                  decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, color: color, size: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        value,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: color),
                      ),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: theme.disabledColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildDonutChartCard(int present, int absent, int sick, int permit, double percentage, bool isMobile) {
    final theme = Theme.of(context);
    final double chartSize = isMobile ? 75 : 90;

    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: chartSize,
                height: chartSize,
                child: CustomPaint(
                  painter: _DonutChartPainter(
                    present: present,
                    absent: absent,
                    sick: sick,
                    permit: permit,
                    colorPresent: _successSoft,
                    colorAbsent: _dangerSoft,
                    colorSick: Colors.amber,
                    colorPermit: _infoSoft,
                    strokeWidth: isMobile ? 8.0 : 10.0,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "${percentage.toInt()}%",
                    style: TextStyle(fontSize: isMobile ? 13 : 16, fontWeight: FontWeight.w700, color: _successSoft),
                  ),
                  Text(
                    AppHelper.translate('present').toTitleCase(),
                    style: TextStyle(fontSize: isMobile ? 8 : 10, fontWeight: FontWeight.w600, color: theme.disabledColor),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(width: isMobile ? 24 : 32),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  AppHelper.translate("distribution_label"),
                  style: TextStyle(fontSize: isMobile ? 11 : 12, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface.withOpacity(0.8)),
                ),
                SizedBox(height: isMobile ? 8 : 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _buildChartLegend("P ($present)", _successSoft),
                    _buildChartLegend("Pe ($permit)", _infoSoft),
                    _buildChartLegend("S ($sick)", Colors.amber),
                    _buildChartLegend("A ($absent)", _dangerSoft),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartLegend(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
        ),
      ],
    );
  }

  // ==========================================
  // EMPTY STATE
  // ==========================================
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          children: [
            Icon(Remix.file_list_3_line, size: 40, color: Theme.of(context).disabledColor.withOpacity(0.3)),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate('no_attendance_records').toSentenceCase(),
              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // LIST VIEW (TIMELINE)
  // ==========================================
  Widget _buildListView({required bool isMobile}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: controller.groupedAttendance.map((dateEntry) {
          final dateStr = dateEntry.keys.first;
          final records = dateEntry[dateStr]!;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTimelineDateHeader(dateStr),
              ...records.asMap().entries.map((entry) {
                final recordIndex = entry.key;
                final record = entry.value;
                final isFirst = recordIndex == 0;
                final isLast = recordIndex == records.length - 1;

                return _CustomTimelineRow(
                  isFirst: isFirst,
                  isLast: isLast,
                  status: record.status,
                  isMobile: isMobile,
                  child: _buildAttendanceCard(record, isMobile: isMobile),
                  statusColor: _getStatusColor(record.status),
                );
              }),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTimelineDateHeader(String dateStr) {
    DateTime? parsedDate;
    try {
      parsedDate = DateTime.parse(dateStr);
    } catch (_) {}
    final isToday = DateFormat('yyyy-MM-dd').format(DateTime.now()) == dateStr;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0, top: 16.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isToday ? _primarySoft : Theme.of(context).dividerColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              isToday ? "Today" : DateFormat('dd MMM').format(parsedDate ?? DateTime.now()),
              style: TextStyle(color: isToday ? Colors.white : Theme.of(context).textTheme.bodySmall?.color, fontWeight: FontWeight.w500, fontSize: 10),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            DateFormat('EEEE, yyyy').format(parsedDate ?? DateTime.now()),
            style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceCard(AttendanceRecord record, {required bool isMobile}) {
    Color statusColor = _getStatusColor(record.status);
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12.0),
      padding: EdgeInsets.all(isMobile ? 12.0 : 16.0),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  record.subjectName,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: isMobile ? 13 : 14),
                ),
              ),
              if (record.slotInfo.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: _primarySoft.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                  child: Text(
                    record.slotInfo,
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: _primarySoft),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Remix.building_2_line, size: 12, color: theme.disabledColor),
                  const SizedBox(width: 4),
                  Text(record.classroomName, style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: statusColor.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                child: Text(
                  AppHelper.translate(record.status.toLowerCase()).toUpperCase(),
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: statusColor),
                ),
              ),
            ],
          ),
          if (record.note != null && record.note!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.dividerColor.withOpacity(0.05),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Remix.information_line, size: 14, color: theme.disabledColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      record.note!,
                      style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: theme.disabledColor),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // CALENDAR GRID VIEW
  // ==========================================
  Widget _buildAlignedCalendarGrid({required bool isMobile}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      children: [
        // Navigation Month for Calendar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => controller.changeMonth(-1),
                icon: const Icon(Remix.arrow_left_s_line, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              Obx(
                () => Text(
                  AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.selectedMonth.value), format: 'MMMM yyyy'),
                  style: TextStyle(fontSize: isMobile ? 14 : 16, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: () => controller.changeMonth(1),
                icon: const Icon(Remix.arrow_right_s_line, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Headers
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children:
              [
                    AppHelper.translate('sun_short').toSentenceCase(),
                    AppHelper.translate('mon_short').toSentenceCase(),
                    AppHelper.translate('tue_short').toSentenceCase(),
                    AppHelper.translate('wed_short').toSentenceCase(),
                    AppHelper.translate('thu_short').toSentenceCase(),
                    AppHelper.translate('fri_short').toSentenceCase(),
                    AppHelper.translate('sat_short').toSentenceCase(),
                  ]
                  .map(
                    (day) => Expanded(
                      child: Center(
                        child: Text(
                          day,
                          style: TextStyle(fontWeight: FontWeight.w600, color: theme.disabledColor, fontSize: isMobile ? 11 : 13),
                        ),
                      ),
                    ),
                  )
                  .toList(),
        ),
        const SizedBox(height: 8),

        // CALENDAR CELLS
        Obx(() {
          final focused = controller.selectedMonth.value;
          final daysInMonth = controller.getDaysInMonth(focused.year, focused.month);
          final firstDayOfMonth = DateTime(focused.year, focused.month, 1);
          final weekdayOffset = firstDayOfMonth.weekday % 7;
          final totalCells = daysInMonth + weekdayOffset;

          List<List<AttendanceRecord>> cellData = List.generate(totalCells, (index) {
            if (index < weekdayOffset) return [];
            final day = index - weekdayOffset + 1;
            final date = DateTime(focused.year, focused.month, day);
            return controller.getAttendanceForDate(date);
          });

          // Pre-calculate Row Heights
          Map<int, double> rowHeights = {};
          int totalRows = (totalCells / 7).ceil();

          double baseHeight = isMobile ? 70.0 : 90.0;
          double itemHeight = isMobile ? 36.0 : 44.0;
          double dateHeight = isMobile ? 24.0 : 30.0;

          for (int r = 0; r < totalRows; r++) {
            int maxItemsInRow = 0;
            for (int c = 0; c < 7; c++) {
              int index = r * 7 + c;
              if (index < totalCells) {
                if (cellData[index].length > maxItemsInRow) {
                  maxItemsInRow = cellData[index].length;
                }
              }
            }
            rowHeights[r] = dateHeight + (maxItemsInRow * itemHeight) + 6.0;
            if (rowHeights[r]! < baseHeight) rowHeights[r] = baseHeight;
          }

          return Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: AlignedGridView.count(
              crossAxisCount: 7,
              mainAxisSpacing: 0,
              crossAxisSpacing: 0,
              itemCount: totalCells,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) {
                int rowIndex = (index / 7).floor();
                double cellHeight = rowHeights[rowIndex] ?? baseHeight;

                final bool isRightEdge = (index + 1) % 7 == 0;
                final bool isBottomRow = rowIndex == totalRows - 1;
                final BorderSide borderSide = BorderSide(color: theme.dividerColor.withOpacity(0.06), width: 1);

                if (index < weekdayOffset) {
                  return Container(
                    height: cellHeight,
                    decoration: BoxDecoration(
                      border: Border(
                        right: isRightEdge ? BorderSide.none : borderSide,
                        bottom: isBottomRow ? BorderSide.none : borderSide,
                      ),
                    ),
                  );
                }

                final day = index - weekdayOffset + 1;
                final date = DateTime(focused.year, focused.month, day);
                final attendanceList = cellData[index];
                final isToday = DateUtils.isSameDay(date, DateTime.now());

                return GestureDetector(
                  onTap: () => controller.selectCalendarDay(date),
                  behavior: HitTestBehavior.translucent,
                  child: Container(
                    height: cellHeight,
                    decoration: BoxDecoration(
                      border: Border(
                        right: isRightEdge ? BorderSide.none : borderSide,
                        bottom: isBottomRow ? BorderSide.none : borderSide,
                      ),
                    ),
                    padding: const EdgeInsets.all(2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Date Number
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: isMobile ? 18 : 22,
                            height: isMobile ? 18 : 22,
                            alignment: Alignment.center,
                            margin: const EdgeInsets.only(left: 2, top: 2),
                            decoration: isToday ? BoxDecoration(color: _primarySoft, shape: BoxShape.circle) : null,
                            child: Text(
                              '$day',
                              style: TextStyle(
                                fontSize: isMobile ? 9 : 11,
                                fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
                                color: isToday ? Colors.white : theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: isMobile ? 2 : 4),

                        // Content Cells (Compact & Soft)
                        ...attendanceList.map((att) {
                          final color = _getStatusColor(att.status);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 2),
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: color.withOpacity(0.2), width: 0.5),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  att.subjectName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: color, fontSize: isMobile ? 8 : 9, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  att.classroomName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: color.withOpacity(0.8), fontSize: isMobile ? 7 : 8, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        }),
        const SizedBox(height: 16),

        // Selected Day Details
        Obx(() {
          final selectedRecords = controller.getRecordsForSelectedDay();
          final date = controller.calendarSelectedDay.value;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('EEEE, d MMMM yyyy').format(date),
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (selectedRecords.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
                  ),
                  child: Center(
                    child: Text(
                      AppHelper.translate('no_classes_for_this_day').toSentenceCase(),
                      style: TextStyle(color: theme.hintColor, fontSize: 12),
                    ),
                  ),
                )
              else
                ...selectedRecords.map((record) => _buildAttendanceCard(record, isMobile: isMobile)).toList(),
            ],
          );
        }),
      ],
    );
  }
}

// ==========================================
// CUSTOM TIMELINE WIDGET
// ==========================================
class _CustomTimelineRow extends StatelessWidget {
  final bool isFirst;
  final bool isLast;
  final String status;
  final Widget child;
  final bool isMobile;
  final Color statusColor;

  const _CustomTimelineRow({
    required this.isFirst,
    required this.isLast,
    required this.status,
    required this.child,
    required this.isMobile,
    required this.statusColor,
  });

  @override
  Widget build(BuildContext context) {
    final lineColor = Theme.of(context).dividerColor;
    final double width = isMobile ? 30 : 40;
    final double dotSize = isMobile ? 10 : 12;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: width,
            child: Column(
              children: [
                Expanded(child: isFirst ? const SizedBox() : Container(width: 2, color: lineColor.withOpacity(0.15))),
                Container(
                  margin: EdgeInsets.symmetric(vertical: isMobile ? 2 : 4),
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: statusColor, width: 2),
                  ),
                ),
                Expanded(child: isLast ? const SizedBox() : Container(width: 2, color: lineColor.withOpacity(0.15))),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

// ==========================================
// CUSTOM PAINTER UNTUK MODERN DONUT CHART
// ==========================================
class _DonutChartPainter extends CustomPainter {
  final int present;
  final int absent;
  final int sick;
  final int permit;

  final Color colorPresent;
  final Color colorAbsent;
  final Color colorSick;
  final Color colorPermit;

  final double strokeWidth;

  _DonutChartPainter({
    required this.present,
    required this.absent,
    required this.sick,
    required this.permit,
    required this.colorPresent,
    required this.colorAbsent,
    required this.colorSick,
    required this.colorPermit,
    this.strokeWidth = 8.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    double total = (present + absent + sick + permit).toDouble();
    Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    Rect rect = Rect.fromLTWH(0, 0, size.width, size.height);

    if (total == 0) {
      paint.color = Colors.grey.withOpacity(0.1);
      canvas.drawArc(rect, 0, 2 * math.pi, false, paint);
      return;
    }

    double startAngle = -math.pi / 2;
    const double gap = 0.08;

    void drawSegment(int value, Color color) {
      if (value > 0) {
        paint.color = color;
        double sweepAngle = (value / total) * (2 * math.pi) - (gap * 2);
        if (sweepAngle < 0.1) sweepAngle = 0.1;
        canvas.drawArc(rect, startAngle + gap, sweepAngle, false, paint);
        startAngle += sweepAngle + (gap * 2);
      }
    }

    drawSegment(present, colorPresent);
    drawSegment(permit, colorPermit);
    drawSegment(sick, colorSick);
    drawSegment(absent, colorAbsent);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
