import 'package:animate_do/animate_do.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart'; // 🔹 Import
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_floating_menu_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/subject_attendance_student_view_controller.dart';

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
  final ScrollController _localController = ScrollController();
  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);
  bool _isUpdatingFab = false;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      SubjectAttendanceStudentViewController(provider: this, classroom: widget.classroom, user: widget.user),
      tag: widget.classroom.id,
    );

    _fabController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _localController.addListener(() {
      if (_isUpdatingFab) return;
      _isUpdatingFab = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final offset = _localController.offset;
        if (offset <= 250 && !isFabVisible.value) {
          isFabVisible.value = true;
        } else if (offset > 250 && isFabVisible.value) {
          isFabVisible.value = false;
        }
        _isUpdatingFab = false;
      });
    });

    _fabController.forward();
  }

  @override
  void dispose() {
    _localController.dispose();
    _fabController.dispose();
    Get.delete<SubjectAttendanceStudentViewController>(tag: widget.classroom.id);
    super.dispose();
  }

  // ... [Keep Filter Dialog Methods: _showSubjectFilterDialog, _showDateRangeFilterDialog, _buildMenuItem] ...

  void _showSubjectFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(
            AppHelper.translate('filter_by_subject').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          contentPadding: const EdgeInsets.all(16),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 400),
            child: SubjectFilterDialog(controller: controller),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(AppHelper.translate('close')),
            ),
          ],
        );
      },
    );
  }

  void _showDateRangeFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(
            AppHelper.translate('filter_by_date_range').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          contentPadding: const EdgeInsets.all(16),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 400),
            child: DateRangeFilterDialog(controller: controller),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(AppHelper.translate('close')),
            ),
          ],
        );
      },
    );
  }

  FloatingMenuItem _buildMenuItem({required IconData icon, required String label, required VoidCallback onTap, Color? iconColor}) {
    return FloatingMenuItem(
      icon: Icon(icon, color: iconColor),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w400, fontSize: 13)),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('subject_attendance').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          Obx(
            () => Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark ? Colors.white.withOpacity(0.1) : Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
              ),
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
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: CustomFloatingMenuButton(
        animationController: _fabController,
        isVisible: isFabVisible,
        mainIcon: Remix.filter_3_line,
        animationDuration: const Duration(milliseconds: 300),
        items: [
          _buildMenuItem(
            icon: Remix.refresh_line,
            label: AppHelper.translate('refresh'),
            onTap: () => controller.refreshData(),
          ),
          _buildMenuItem(
            icon: Remix.book_mark_line,
            label: AppHelper.translate('filter_by_subject'),
            iconColor: controller.selectedSubject.value != null ? AppTheme.light.primaryColor : null,
            onTap: _showSubjectFilterDialog,
          ),
          _buildMenuItem(
            icon: Remix.calendar_check_line,
            label: AppHelper.translate('filter_by_date_range'),
            iconColor: controller.startDate.value != null ? AppTheme.light.primaryColor : null,
            onTap: _showDateRangeFilterDialog,
          ),
        ],
      ),
      body: SingleChildScrollView(
        controller: _localController,
        padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildBeautifulOverviewCard(),
            const SizedBox(height: 24),
            _buildFilterInfo(),
            const SizedBox(height: 16),
            // 🔹 Content Switcher
            Obx(() => controller.isCalendarView.value ? _buildAlignedCalendarGrid() : _buildListView()),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Widget _buildViewToggleBtn(IconData icon, bool isActive, VoidCallback onTap) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isActive ? (isDark ? const Color(0xFF6A82FB) : Colors.white) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isActive && !isDark ? [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4)] : [],
        ),
        child: Icon(icon, size: 18, color: isActive ? (isDark ? Colors.white : Colors.black) : Colors.grey),
      ),
    );
  }

  // --- 1. Beautiful Overview Card ---
  Widget _buildBeautifulOverviewCard() {
    return Obx(() {
      final summary = controller.getAttendanceSummary(studentId: widget.user.id ?? '');

      final presentColor = attStatusHex('present');
      final absentColor = attStatusHex('absent');
      final sickColor = attStatusHex('sick');
      final permColor = attStatusHex('permission');

      final total = summary['total']?.toDouble() ?? 0;

      List<PieChartSectionData> sections = [];
      if (total > 0) {
        if ((summary['present'] ?? 0) > 0) sections.add(_buildPieSection(summary['present']!, presentColor, total));
        if ((summary['absent'] ?? 0) > 0) sections.add(_buildPieSection(summary['absent']!, absentColor, total));
        if ((summary['sick'] ?? 0) > 0) sections.add(_buildPieSection(summary['sick']!, sickColor, total));
        if ((summary['permission'] ?? 0) > 0) sections.add(_buildPieSection(summary['permission']!, permColor, total));
      } else {
        sections.add(PieChartSectionData(value: 1, color: Colors.white.withOpacity(0.2), radius: 20, showTitle: false));
      }

      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Container(
          decoration: const BoxDecoration(
            gradient: AppTheme.primaryGradient,
          ),
          child: Stack(
            children: [
              Positioned(
                top: -30,
                right: -30,
                child: Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), shape: BoxShape.circle),
                ),
              ),
              Positioned(
                bottom: -50,
                left: -20,
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), shape: BoxShape.circle),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (userController.userData.value?.role != 'student') ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Colors.white.withOpacity(0.3)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.child_care, color: Colors.white, size: 16),
                                      const SizedBox(width: 8),
                                      Text(
                                        widget.user.name ?? 'Student',
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                              Text(
                                AppHelper.translate('attendance_overview').toTitleCase(),
                                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                              ),

                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
                                child: Text(
                                  AppHelper.dateFormat(timestamp: Timestamp.now(), format: 'MMMM yyyy').toUpperCase(),
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: 80,
                          width: 80,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              PieChart(
                                PieChartData(sections: sections, centerSpaceRadius: 25, sectionsSpace: 2, borderData: FlBorderData(show: true)),
                              ),
                              const Icon(Remix.pie_chart_2_fill, color: Colors.white, size: 18),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withOpacity(0.2)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildModernStat('Present', '${summary['present']}', presentColor),
                          _buildModernStat('Absent', '${summary['absent']}', absentColor),
                          _buildModernStat('Sick', '${summary['sick']}', sickColor),
                          _buildModernStat('Permit', '${summary['permission']}', permColor),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  PieChartSectionData _buildPieSection(int value, Color color, double total) {
    return PieChartSectionData(
      color: color,
      value: value.toDouble(),
      title: '',
      radius: 12,
      badgeWidget: Text(
        '${((value / total) * 100).toStringAsFixed(0)}%',
        style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.white),
      ),
      badgePositionPercentageOffset: 1.5,
    );
  }

  Widget _buildModernStat(String label, String value, Color dotColor) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1),
              ),
            ),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 11)),
          ],
        ),
      ],
    );
  }

  // --- 2. Aligned Grid (Force Row Heights) ---
  Widget _buildAlignedCalendarGrid() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // Navigation
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: isDark ? Border.all(color: Colors.white10) : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(onPressed: () => controller.changeMonth(-1), icon: const Icon(Icons.chevron_left)),
              Obx(
                () => Text(
                  AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.focusedMonth.value), format: 'MMMM yyyy'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(onPressed: () => controller.changeMonth(1), icon: const Icon(Icons.chevron_right)),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Headers
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: ['S', 'M', 'T', 'W', 'T', 'F', 'S']
              .map(
                (day) => Expanded(
                  child: Center(
                    child: Text(
                      day,
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[500]),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),

        // 🔹 ALIGNED GRID LOGIC
        Obx(() {
          final focused = controller.focusedMonth.value;
          final daysInMonth = controller.getDaysInMonth(focused.year, focused.month);
          final firstDayOfMonth = DateTime(focused.year, focused.month, 1);
          final weekdayOffset = firstDayOfMonth.weekday % 7; // 0=Sun
          final totalCells = daysInMonth + weekdayOffset;

          // 1. Pre-calculate data for every cell
          // We need this to determine the MAX height for each row
          List<List<SubjectAttendanceModel>> cellData = List.generate(totalCells, (index) {
            if (index < weekdayOffset) return [];
            final day = index - weekdayOffset + 1;
            final date = DateTime(focused.year, focused.month, day);
            return controller.getAttendanceForDate(date);
          });

          // 2. Pre-calculate Row Heights
          // A row corresponds to indices [0-6], [7-13], etc.
          Map<int, double> rowHeights = {};
          int totalRows = (totalCells / 7).ceil();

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
            // Height formula: Base (Date number) + (Items * ItemHeight) + Padding
            // Base = 30, Item = 18, Padding = 10
            rowHeights[r] = 30.0 + (maxItemsInRow * 20.0) + 10.0;
            if (rowHeights[r]! < 80) rowHeights[r] = 80; // Minimum height
          }

          return Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2C2F3F) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
            ),
            child: AlignedGridView.count(
              crossAxisCount: 7,
              mainAxisSpacing: 0,
              crossAxisSpacing: 0,
              itemCount: totalCells,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemBuilder: (context, index) {
                // Calculate which row this index belongs to
                int rowIndex = (index / 7).floor();
                double cellHeight = rowHeights[rowIndex] ?? 80.0;

                // Borders
                final bool isRightEdge = (index + 1) % 7 == 0;
                final bool isBottomRow = rowIndex == totalRows - 1;
                final BorderSide borderSide = BorderSide(color: isDark ? Colors.white10 : Colors.grey.shade100);

                if (index < weekdayOffset) {
                  // Empty Cell (Previous Month)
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

                return Container(
                  height: cellHeight, // 🔹 Force Height Match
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
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          margin: const EdgeInsets.only(left: 2, top: 2),
                          decoration: isToday ? BoxDecoration(color: AppTheme.light.primaryColor, shape: BoxShape.circle) : null,
                          child: Text(
                            '$day',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                              color: isToday ? Colors.white : (isDark ? Colors.grey[400] : Colors.grey[700]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),

                      // Content
                      ...attendanceList.map((att) {
                        final status = att.attendanceData?[widget.user.id]?['status'] ?? 'unknown';
                        final color = attStatusHex(status);
                        final subjectName = controller.listSubject.firstWhereOrNull((s) => s.id == att.subjectId)?.name ?? 'Sub';

                        return GestureDetector(
                          onTap: () => _showDetailDialog(att, att.attendanceData?[widget.user.id] ?? {}, null, status, color),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 2),
                            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(2),
                              border: Border.all(color: color.withOpacity(0.3), width: 0.5),
                            ),
                            child: Row(
                              children: [
                                Icon(_getStatusIcon(status), size: 8, color: color),
                                const SizedBox(width: 2),
                                Expanded(
                                  child: Text(
                                    subjectName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                );
              },
            ),
          );
        }),
      ],
    );
  }

  // ... [Keep existing _getStatusIcon, _buildFilterInfo, _buildListView, _buildAttendanceCard, _showDetailDialog, attStatusHex, FilterDialog Classes] ...

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'present':
        return Remix.checkbox_circle_line;
      case 'absent':
        return Remix.close_circle_line;
      case 'permission':
        return Remix.information_line;
      case 'sick':
        return Remix.pulse_line;
      default:
        return Remix.question_mark;
    }
  }

  Widget _buildFilterInfo() {
    return Obx(() {
      final subject = controller.selectedSubject.value?.name ?? AppHelper.translate('all_subjects');
      final dateRange = (controller.startDate.value != null && controller.endDate.value != null)
          ? '${AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.startDate.value!), format: 'dd MMM')} - '
                '${AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.endDate.value!), format: 'dd MMM')}'
          : AppHelper.translate('all_dates');
      return Text(
        '${AppHelper.translate('showing_attendance_for')}: $subject • $dateRange',
        style: TextStyle(fontSize: 13, color: Colors.grey[600], fontStyle: FontStyle.italic),
      );
    });
  }

  Widget _buildListView() {
    return Obx(() {
      if (controller.firstLoading.value) return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
      if (controller.listData.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Text(AppHelper.translate('no_attendance_records'), style: const TextStyle(color: Colors.grey)),
          ),
        );
      }

      return StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 3,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        children: controller.listData.map((attendance) {
          Map? studentAtt = attendance.attendanceData?[widget.user.id];
          SubjectModel? subject = controller.listSubject.firstWhereOrNull((s) => s.id == attendance.subjectId);
          if (studentAtt == null) return const SizedBox();
          return StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FadeInUp(
              duration: const Duration(milliseconds: 300),
              child: _buildAttendanceCard(attendance, studentAtt, subject, ResponsiveBuilder.isMobile(context)),
            ),
          );
        }).toList(),
      );
    });
  }

  Widget _buildAttendanceCard(SubjectAttendanceModel attendance, Map studentAtt, SubjectModel? subject, bool isMobile) {
    final status = studentAtt['status'] ?? 'not_set';
    final color = attStatusHex(status);
    final slots = attendance.slotNumbers?.map((n) => '$n').join(', ') ?? 'N/A';

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.grey.withOpacity(0.06), blurRadius: 15, offset: const Offset(0, 5)),
        ],
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showDetailDialog(attendance, studentAtt, subject, status, color),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 4,
                  height: 40,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(subject?.name ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text(
                        '${AppHelper.dateFormat(timestamp: attendance.dateTime, format: 'dd MMM')} • ${AppHelper.dateFormat(timestamp: attendance.dateTime, format: 'hh:mm a')}',
                        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                      ),
                      const SizedBox(height: 4),
                      Text('Slots: $slots', style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    AppHelper.translate(status).toUpperCase(),
                    style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDetailDialog(SubjectAttendanceModel attendance, Map studentAtt, SubjectModel? subject, String status, Color color) {
    final slots = attendance.slotNumbers?.map((n) => '$n').join(', ') ?? 'N/A';
    final subName = subject?.name ?? controller.listSubject.firstWhereOrNull((s) => s.id == attendance.subjectId)?.name ?? 'Unknown';

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: EdgeInsets.zero,
        title: Container(
          width: 400,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Row(
            children: [
              Icon(_getStatusIcon(status), color: color),
              const SizedBox(width: 10),
              Text(
                AppHelper.translate(status).toSentenceCase(),
                style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('Subject', subName),
            _buildDetailRow('Date', AppHelper.dateFormat(timestamp: attendance.dateTime, format: 'dd MMM yyyy')),
            _buildDetailRow('Time', AppHelper.dateFormat(timestamp: attendance.dateTime, format: 'hh:mm a')),
            _buildDetailRow('Slots', slots),
            if ((studentAtt['note'] ?? '') != '') _buildDetailRow('Note', studentAtt['note']),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppHelper.translate('close')),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[600], fontSize: 13),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }

  Color attStatusHex(String status) {
    switch (status) {
      case 'present':
        return const Color(0xff4CAF50);
      case 'absent':
        return const Color(0xffFF5252);
      case 'permission':
        return const Color(0xff607D8B);
      case 'sick':
        return const Color(0xff9E9E9E);
      default:
        return const Color(0xffE0E0E0);
    }
  }
}

class SubjectFilterDialog extends StatefulWidget {
  final SubjectAttendanceStudentViewController controller;

  const SubjectFilterDialog({super.key, required this.controller});

  @override
  _SubjectFilterDialogState createState() => _SubjectFilterDialogState();
}

class _SubjectFilterDialogState extends State<SubjectFilterDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<SubjectModel> _filteredSubjects = [];

  @override
  void initState() {
    super.initState();
    _filteredSubjects = widget.controller.listSubject.toList();
    _searchController.addListener(() {
      setState(() {
        _filteredSubjects = widget.controller.listSubject.where((subject) {
          final name = subject.name?.toLowerCase() ?? '';
          return name.contains(_searchController.text.toLowerCase());
        }).toList();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).cardColor,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchController,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate('search').toSentenceCase(),
              prefixIcon: Icon(Icons.search, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 300,
            child: ListView.separated(
              itemCount: _filteredSubjects.length + 1,
              separatorBuilder: (context, index) => Divider(height: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return ListTile(
                    title: Text(AppHelper.translate('all_subjects').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16)),
                    tileColor: widget.controller.selectedSubject.value == null ? Theme.of(context).colorScheme.primary.withOpacity(0.1) : null,
                    onTap: () {
                      widget.controller.selectedSubject.value = null;
                      widget.controller.refreshData();
                      Navigator.pop(context);
                    },
                  );
                }
                final subject = _filteredSubjects[index - 1];
                return ListTile(
                  title: Text(subject.name ?? AppHelper.translate('unknown'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16)),
                  tileColor: widget.controller.selectedSubject.value?.id == subject.id ? Theme.of(context).colorScheme.primary.withOpacity(0.1) : null,
                  onTap: () {
                    widget.controller.selectedSubject.value = subject;
                    widget.controller.refreshData();
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class DateRangeFilterDialog extends StatefulWidget {
  final SubjectAttendanceStudentViewController controller;

  const DateRangeFilterDialog({super.key, required this.controller});

  @override
  _DateRangeFilterDialogState createState() => _DateRangeFilterDialogState();
}

class _DateRangeFilterDialogState extends State<DateRangeFilterDialog> {
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _startDate = widget.controller.startDate.value;
    _endDate = widget.controller.endDate.value;
  }

  Future<void> _selectDateRange(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      initialDateRange: _startDate != null && _endDate != null ? DateTimeRange(start: _startDate!, end: _endDate!) : null,
      builder: (context, child) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400, maxHeight: 600), child: child),
        );
      },
    );
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate('select_date_range').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => _selectDateRange(context),
                  child: Text(
                    _startDate == null ? AppHelper.translate('select_start_date') : AppHelper.dateFormat(timestamp: Timestamp.fromDate(_startDate!), format: 'dd MMM yyyy'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  onPressed: () => _selectDateRange(context),
                  child: Text(
                    _endDate == null ? AppHelper.translate('select_end_date') : AppHelper.dateFormat(timestamp: Timestamp.fromDate(_endDate!), format: 'dd MMM yyyy'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () {
                  widget.controller.clearDateRange();
                  Navigator.pop(context);
                },
                child: Text(AppHelper.translate('clear'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14)),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  if (_startDate != null && _endDate != null) {
                    widget.controller.startDate.value = _startDate;
                    widget.controller.endDate.value = _endDate;
                    widget.controller.refreshData();
                    Navigator.pop(context);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                ),
                child: Text(AppHelper.translate('apply'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Colors.white)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
