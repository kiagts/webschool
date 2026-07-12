import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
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

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildScaffold(isMobile: true),
      desktopBuilder: (context, constraints) => _buildScaffold(isMobile: false),
    );
  }

  Widget _buildScaffold({required bool isMobile}) {
    return Scaffold(
      backgroundColor: isMobile ? Theme.of(context).cardColor : Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // isMobile ? const MobileAppbar() : const DesktopAppBar(),
          // if (!isMobile) const SizedBox(height: kSpacing),
          Expanded(
            child: isMobile
                ? _buildMobileContent()
                : Container(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
                      color: Theme.of(context).cardColor,
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      child: Column(
                        children: [
                          _buildDesktopHeader(),
                          Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor),
                          Expanded(child: _buildBodyContent(isMobile: false)),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildStatisticsRow(isMobile: false),
              const SizedBox(width: 16),
              _buildActionControls(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMobileContent() {
    return Column(
      children: [
        const SizedBox(height: 8),
        _buildStatisticsRow(isMobile: true),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [_buildActionControls(compact: true)]),
        ),
        Expanded(child: _buildBodyContent(isMobile: true)),
      ],
    );
  }

  Widget _buildBodyContent({required bool isMobile}) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.allRecords.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.event_busy, size: 40, color: Theme.of(context).disabledColor),
              const SizedBox(height: 12),
              Text(
                AppHelper.translate('no_attendance_records').toSentenceCase(),
                style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
              ),
            ],
          ),
        );
      }

      if (controller.isCalendarView.value) {
        return SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 8 : 16),
          child: _buildAlignedCalendarGrid(isMobile: isMobile),
        );
      } else {
        return _buildListView(isMobile: isMobile);
      }
    });
  }

  // --- ALIGNED CALENDAR GRID ---
  Widget _buildAlignedCalendarGrid({required bool isMobile}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // Navigation
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: isDark ? Border.all(color: Colors.white10) : Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => controller.changeMonth(-1),
                icon: const Icon(Icons.chevron_left, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              Obx(
                () => Text(
                  AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.selectedMonth.value), format: 'MMMM yyyy'),
                  style: TextStyle(fontSize: isMobile ? 16 : 18, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: () => controller.changeMonth(1),
                icon: const Icon(Icons.chevron_right, size: 20),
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
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[500], fontSize: isMobile ? 11 : 14),
                        ),
                      ),
                    ),
                  )
                  .toList(),
        ),
        const SizedBox(height: 8),

        // CALENDAR LOGIC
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

          // INCREASED HEIGHTS TO FIT 2 LINES (Subject + Class)
          double baseHeight = isMobile ? 70.0 : 90.0;
          double itemHeight = isMobile ? 36.0 : 44.0; // Taller for 2 lines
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
              color: isDark ? const Color(0xFF2C2F3F) : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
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
                final BorderSide borderSide = BorderSide(color: isDark ? Colors.white10 : Colors.grey.shade100, width: 0.5);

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
                    padding: const EdgeInsets.all(1),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Date Number
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: isMobile ? 18 : 20,
                            height: isMobile ? 18 : 20,
                            alignment: Alignment.center,
                            margin: const EdgeInsets.only(left: 1, top: 1),
                            decoration: isToday ? BoxDecoration(color: Theme.of(context).primaryColor, shape: BoxShape.circle) : null,
                            child: Text(
                              '$day',
                              style: TextStyle(
                                fontSize: isMobile ? 9 : 10,
                                fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                                color: isToday ? Colors.white : (isDark ? Colors.grey[400] : Colors.grey[700]),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: isMobile ? 2 : 4),

                        // Content Cells
                        ...attendanceList.map((att) {
                          final color = _getStatusColor(att.status);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 2),
                            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: color.withOpacity(0.3), width: 0.5),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // SUBJECT NAME
                                Text(
                                  att.subjectName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: color, fontSize: isMobile ? 8 : 9, fontWeight: FontWeight.bold),
                                ),
                                // CLASS NAME
                                Text(
                                  att.classroomName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: color.withOpacity(0.8), fontSize: isMobile ? 7 : 8, fontWeight: FontWeight.normal),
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

        // Selected Day Detail
        Obx(() {
          final selectedRecords = controller.getRecordsForSelectedDay();
          final date = controller.calendarSelectedDay.value;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('EEEE, d MMMM yyyy').format(date),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (selectedRecords.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                  ),
                  child: Center(
                    child: Text(
                      AppHelper.translate('no_classes_for_this_day').toSentenceCase(),
                      style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12),
                    ),
                  ),
                )
              else
                ...selectedRecords.map((record) => _buildAttendanceCard(record, isMobile: isMobile)).toList(),
            ],
          );
        }),

        if (isMobile) const SizedBox(height: 80),
      ],
    );
  }

  // --- ICONS & COLORS ---
  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'present':
        return Icons.check_circle_outline;
      case 'absent':
        return Icons.cancel_outlined;
      case 'sick':
        return Icons.medical_services_outlined;
      case 'permission':
        return Icons.assignment_ind_outlined;
      default:
        return Icons.help_outline;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'present':
        return Colors.green;
      case 'absent':
        return Colors.red;
      case 'sick':
        return Colors.orange;
      case 'permission':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  // --- LIST VIEW (Timeline) ---
  Widget _buildListView({required bool isMobile}) {
    return ListView.builder(
      padding: EdgeInsets.only(top: 8.0, left: isMobile ? 12 : 16, right: isMobile ? 12 : 16, bottom: isMobile ? 100 : 16),
      itemCount: controller.groupedAttendance.length,
      itemBuilder: (context, dateIndex) {
        final dateEntry = controller.groupedAttendance[dateIndex];
        final dateStr = dateEntry.keys.first;
        final records = dateEntry[dateStr]!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDateHeader(dateStr, isMobile),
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
              );
            }),
          ],
        );
      },
    );
  }

  Widget _buildDateHeader(String dateStr, bool isMobile) {
    DateTime? parsedDate;
    try {
      parsedDate = DateTime.parse(dateStr);
    } catch (_) {}
    final displayDate = parsedDate != null ? DateFormat('EEEE, d MMMM yyyy').format(parsedDate) : dateStr;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: isMobile ? 10.0 : 16.0),
      child: Row(
        children: [
          Icon(Icons.calendar_month, size: isMobile ? 16 : 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Text(
            displayDate,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: isMobile ? 13 : 15,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceCard(AttendanceRecord record, {required bool isMobile}) {
    Color statusColor = _getStatusColor(record.status);
    Color bgColor = statusColor.withOpacity(0.05);

    return Container(
      margin: EdgeInsets.only(bottom: isMobile ? 8.0 : 16.0),
      padding: EdgeInsets.all(isMobile ? 10.0 : 16.0),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(isMobile ? 8.0 : 12.0),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            spreadRadius: 0,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.subjectName,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: isMobile ? 13 : 14,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (record.slotInfo.isNotEmpty)
                      Text(
                        record.slotInfo,
                        style: TextStyle(
                          fontSize: isMobile ? 10 : 11,
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(6.0),
                  border: Border.all(color: statusColor.withOpacity(0.3)),
                ),
                child: Text(
                  AppHelper.translate(record.status.toLowerCase()).toUpperCase(),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: isMobile ? 9 : 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 6.0 : 8.0),
          Row(
            children: [
              Icon(Icons.meeting_room_outlined, size: isMobile ? 13 : 14, color: Theme.of(context).hintColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  record.classroomName,
                  style: TextStyle(
                    fontSize: isMobile ? 11 : 12,
                    color: Theme.of(context).hintColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (record.note != null && record.note!.isNotEmpty) ...[
            SizedBox(height: isMobile ? 8.0 : 12.0),
            Container(
              padding: EdgeInsets.all(isMobile ? 6 : 8),
              width: double.infinity,
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: isMobile ? 12 : 14, color: Theme.of(context).hintColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      record.note!,
                      style: TextStyle(
                        fontSize: isMobile ? 11 : 12,
                        fontStyle: FontStyle.italic,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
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

  Widget _buildStatisticsRow({required bool isMobile}) {
    return Obx(() {
      final stats = [
        _buildStatCard(AppHelper.translate('total_classes').toSentenceCase(), controller.statTotalClasses.value.toString(), Icons.class_outlined, Colors.blueGrey, isMobile),
        _buildStatCard(AppHelper.translate('present').toSentenceCase(), controller.statPresent.value.toString(), Icons.check_circle_outline, Colors.green, isMobile),
        _buildStatCard(AppHelper.translate('absent').toSentenceCase(), controller.statAbsent.value.toString(), Icons.cancel_outlined, Colors.red, isMobile),
        _buildStatCard(AppHelper.translate('sick').toSentenceCase(), controller.statSick.value.toString(), Icons.medical_services_outlined, Colors.orange, isMobile),
        _buildStatCard(AppHelper.translate('permission').toSentenceCase(), controller.statPermission.value.toString(), Icons.assignment_ind_outlined, Colors.blue, isMobile),
      ];

      if (isMobile) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: stats.map((e) => Padding(padding: const EdgeInsets.only(right: 8), child: e)).toList(),
          ),
        );
      } else {
        return Row(
          children: stats.map((e) => Padding(padding: const EdgeInsets.only(right: 12), child: e)).toList(),
        );
      }
    });
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color, bool isMobile) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 12, vertical: isMobile ? 6 : 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(isMobile ? 8 : 10),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.all(isMobile ? 4 : 6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: isMobile ? 12 : 16),
          ),
          SizedBox(width: isMobile ? 8 : 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: isMobile ? 13 : 16,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: isMobile ? 8 : 9,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).hintColor,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionControls({bool compact = false}) {
    return Obx(
      () => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: controller.toggleViewMode,
            icon: Icon(
              controller.isCalendarView.value ? Icons.view_list : Icons.calendar_month,
              color: Theme.of(context).colorScheme.primary,
              size: compact ? 20 : 24,
            ),
            padding: compact ? EdgeInsets.zero : const EdgeInsets.all(8),
            constraints: compact ? const BoxConstraints() : null,
            tooltip: controller.isCalendarView.value ? AppHelper.translate('timeline_view').toSentenceCase() : AppHelper.translate('calendar_view').toSentenceCase(),
          ),
          const SizedBox(width: 12),
          Container(
            height: compact ? 28 : 36,
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: TextButton.icon(
              onPressed: () => _selectMonth(context),
              style: TextButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
              ),
              icon: Icon(Icons.calendar_today, size: compact ? 12 : 14, color: Theme.of(context).colorScheme.primary),
              label: Text(
                DateFormat('MMMM yyyy').format(controller.selectedMonth.value),
                style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color, fontSize: compact ? 11 : 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomTimelineRow extends StatelessWidget {
  final bool isFirst;
  final bool isLast;
  final String status;
  final Widget child;
  final bool isMobile;

  const _CustomTimelineRow({
    required this.isFirst,
    required this.isLast,
    required this.status,
    required this.child,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    final lineColor = Theme.of(context).dividerColor;
    Color statusColor;

    switch (status.toLowerCase()) {
      case 'present':
        statusColor = Colors.green;
        break;
      case 'absent':
        statusColor = Colors.red;
        break;
      case 'sick':
        statusColor = Colors.orange;
        break;
      case 'permission':
        statusColor = Colors.blue;
        break;
      default:
        statusColor = Colors.grey;
    }

    final double width = isMobile ? 30 : 40;
    final double dotSize = isMobile ? 10 : 14;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: width,
            child: Column(
              children: [
                Expanded(
                  child: isFirst ? const SizedBox() : Container(width: 2, color: lineColor.withOpacity(0.3)),
                ),
                Container(
                  margin: EdgeInsets.symmetric(vertical: isMobile ? 2 : 4),
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: statusColor.withOpacity(0.4),
                        blurRadius: 4,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: isLast ? const SizedBox() : Container(width: 2, color: lineColor.withOpacity(0.3)),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
