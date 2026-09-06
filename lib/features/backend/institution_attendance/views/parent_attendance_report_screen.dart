// parent_attendance_report_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';

import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/parent_attendance_report_controller.dart';

class ParentAttendanceReportScreen extends StatefulWidget {
  const ParentAttendanceReportScreen({super.key});

  @override
  State<ParentAttendanceReportScreen> createState() => _ParentAttendanceReportScreenState();
}

class _ParentAttendanceReportScreenState extends State<ParentAttendanceReportScreen> {
  late final ParentAttendanceReportController controller;

  // Modern Soft Color Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _infoSoft = const Color(0xFF8B5CF6);
  final Color _borderColor = const Color(0xFFE8EEF5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(ParentAttendanceReportController(context: context));
  }

  @override
  void dispose() {
    Get.delete<ParentAttendanceReportController>();
    super.dispose();
  }

  Future<void> _showDateRangePicker() async {
    final initial =
        controller.selectedDateRange.value ??
        drp.DateRange(
          DateTime.now().subtract(const Duration(days: 30)),
          DateTime.now(),
        );

    final picked = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        maxDate: DateTime.now(),
        initialDateRange: initial,
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );

    if (picked != null) controller.updateDateRange(picked);
  }

  String _formatDateRange({bool short = false}) {
    final range = controller.selectedDateRange.value;
    if (range == null) return "Select Date";
    final fmt = short ? DateFormat('d MMM') : DateFormat('dd MMM yyyy');
    return "${fmt.format(range.start)} - ${fmt.format(range.end)}";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.transparent, // Menyatu dengan BackendWrapper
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
                // === HEADER SECTION ===
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 16, isMobile ? 16 : 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
                        const SizedBox(height: 20),

                        // Child Selector for Parents with multiple children
                        _buildChildSelector(),

                        _buildPercentageCard(),
                        const SizedBox(height: 16),
                        _buildGlobalStatsGrid(isMobile),
                        const SizedBox(height: 24),
                        Text(
                          AppHelper.translate("attendance_history"),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),

                // === HISTORY LIST SECTION ===
                _buildHistoryList(isMobile),

                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // HEADERS (COMPACT)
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
                AppHelper.translate("child_attendance"),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 2),
              Text('Monitor your child\'s attendance records and percentage', style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        _buildFilterChip(
          hint: _formatDateRange(),
          icon: Remix.calendar_line,
          isActive: true,
          onTap: _showDateRangePicker,
          hideChevron: true,
        ),
      ],
    );
  }

  Widget _buildMobileHeader() {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("child_attendance"),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 2),
              Text(AppHelper.translate("monitor_attendance_records"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        SizedBox(width: 10),
        _buildFilterChip(
          hint: _formatDateRange(short: true),
          icon: Remix.calendar_line,
          isActive: true,
          onTap: _showDateRangePicker,
          hideChevron: true,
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
              constraints: const BoxConstraints(maxWidth: 150),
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
  // COMPACT CHILD SELECTOR
  // ==========================================
  Widget _buildChildSelector() {
    final theme = Theme.of(context);

    return Obx(() {
      if (controller.isLoading.value || controller.linkedStudents.isEmpty) return const SizedBox.shrink();

      if (controller.linkedStudents.length == 1) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            children: [
              Icon(Remix.user_smile_line, size: 14, color: theme.disabledColor),
              const SizedBox(width: 6),
              Text(
                controller.selectedStudent.value?.name ?? '',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: theme.colorScheme.onSurface),
              ),
            ],
          ),
        );
      }

      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: controller.linkedStudents.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              return Obx(
                () {
                  final student = controller.linkedStudents[index];
                  final isSelected = controller.selectedStudent.value?.id == student.id;
                  return InkWell(
                    onTap: () => controller.changeSelectedStudent(student),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected ? _primarySoft.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: isSelected ? _primarySoft.withOpacity(0.3) : _borderColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ImageWidget(
                            imageUrl: student.studentImage,
                            height: 16,
                            width: 16,
                            borderRadius: 16,
                            initialFontSize: 10,
                            initial: AppHelper.getInitials(student.name),
                            bgColor: AppHelper.getBgImageColor(student.id),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            student.name ?? 'Unknown',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                              color: isSelected ? _primarySoft : theme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      );
    });
  }

  // ==========================================
  // PERCENTAGE & STATS GRID
  // ==========================================
  Widget _buildPercentageCard() {
    final theme = Theme.of(context);

    return Obx(() {
      final percent = controller.attendancePercentage;
      Color c = percent >= 80 ? _successSoft : (percent >= 50 ? _warningSoft : _dangerSoft);
      String statusText = percent >= 80 ? "Excellent" : (percent >= 50 ? "Needs Attention" : "Critical");

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                  child: Icon(Remix.pie_chart_2_line, size: 18, color: c),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("attendance_rate"),
                      style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${percent.toStringAsFixed(1)}%",
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
                    ),
                  ],
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
              child: Text(
                statusText,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: c),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildGlobalStatsGrid(bool isMobile) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double spacing = 10.0;
        final int crossAxisCount = isMobile ? 3 : 6;
        final width = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;

        return Obx(
          () => Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              _buildStatBox(width, "Present", controller.totalPresent.value, _successSoft, Remix.check_line),
              _buildStatBox(width, "Early", controller.totalEarly.value, _primarySoft, Remix.timer_flash_line),
              _buildStatBox(width, "Late", controller.totalLate.value, _warningSoft, Remix.time_line),
              _buildStatBox(width, "Permit", controller.totalPermission.value, _infoSoft, Remix.file_paper_2_line),
              _buildStatBox(width, "Sick", controller.totalSick.value, Colors.amber, Remix.stethoscope_line),
              _buildStatBox(width, "Absent", controller.totalAbsent.value, _dangerSoft, Remix.close_line),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatBox(double width, String label, int value, Color color, IconData icon) {
    final theme = Theme.of(context);
    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value.toString(),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
              ),
              Icon(icon, size: 13, color: color.withOpacity(0.4)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface.withOpacity(0.5)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ==========================================
  // HISTORY LIST
  // ==========================================
  Widget _buildHistoryList(bool isMobile) {
    final theme = Theme.of(context);

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
      sliver: Obx(() {
        if (controller.isLoading.value || controller.isFetchingAttendance.value) {
          return const SliverToBoxAdapter(
            child: Center(
              child: Padding(padding: EdgeInsets.all(40.0), child: LoadingAnimationWidget()),
            ),
          );
        }

        if (controller.linkedStudents.isEmpty) {
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: _primarySoft.withOpacity(0.05), shape: BoxShape.circle),
                      child: Icon(Remix.parent_line, size: 40, color: _primarySoft.withOpacity(0.5)),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppHelper.translate("no_student_data_linked"),
                      style: TextStyle(color: theme.disabledColor, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (controller.historyList.isEmpty) {
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: _primarySoft.withOpacity(0.05), shape: BoxShape.circle),
                      child: Icon(Remix.folder_history_line, size: 40, color: _primarySoft.withOpacity(0.5)),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "No attendance records found.",
                      style: TextStyle(color: theme.disabledColor, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              return _buildHistoryRow(controller.historyList[index]);
            },
            childCount: controller.historyList.length,
          ),
        );
      }),
    );
  }

  Widget _buildHistoryRow(dynamic detail) {
    final theme = Theme.of(context);

    Color statusColor = _dangerSoft;
    String statusText = "Alpa";

    if (detail.finalStatus == 'present') {
      statusColor = _successSoft;
      statusText = "Hadir";
    } else if (detail.finalStatus == 'late') {
      statusColor = _warningSoft;
      statusText = "Telat";
    } else if (detail.finalStatus == 'early') {
      statusColor = _primarySoft;
      statusText = "Cepat";
    } else if (detail.finalStatus == 'permission') {
      statusColor = _infoSoft;
      statusText = "Izin";
    } else if (detail.finalStatus == 'sick') {
      statusColor = Colors.amber;
      statusText = "Sakit";
    }

    final dateStr = DateFormat('dd MMM yyyy').format(detail.date);
    final inStr = detail.inTime != null ? DateFormat('HH:mm').format(detail.inTime!) : '--:--';
    final outStr = detail.outTime != null ? DateFormat('HH:mm').format(detail.outTime!) : '--:--';
    final isEvent = detail.type == 'event';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: isEvent ? _infoSoft.withOpacity(0.1) : _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(isEvent ? Remix.calendar_event_line : Remix.calendar_check_line, size: 16, color: isEvent ? _infoSoft : _primarySoft),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  detail.title,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  AppHelper.translate("attendance_in_out_format", args: [dateStr.toString(), inStr.toString(), outStr.toString()]),
                  style: TextStyle(fontSize: 11, color: theme.disabledColor),
                ),

                if (detail.notes != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: theme.dividerColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Remix.information_line, size: 12, color: theme.disabledColor),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              detail.notes!,
                              style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: theme.disabledColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
            child: Text(
              statusText,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: statusColor),
            ),
          ),
        ],
      ),
    );
  }
}
