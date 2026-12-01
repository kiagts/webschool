// subject_attendance_teacher_report_screen.dart
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:intl/intl.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_detail_screen.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/classroom_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/teacher_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/subject_attendance_teacher_report_controller.dart';

class SubjectAttendanceTeacherReportScreen extends StatefulWidget {
  const SubjectAttendanceTeacherReportScreen({super.key});

  @override
  State<SubjectAttendanceTeacherReportScreen> createState() => _SubjectAttendanceTeacherReportScreenState();
}

class _SubjectAttendanceTeacherReportScreenState extends State<SubjectAttendanceTeacherReportScreen> {
  SubjectAttendanceTeacherReportController get controller => Get.put(SubjectAttendanceTeacherReportController());
  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);

  // Modern Soft Color Palette (Compact)
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _infoSoft = const Color(0xFF8B5CF6);
  final Color _borderColor = const Color(0xFFE8EEF5);

  @override
  void dispose() {
    _isFabVisible.dispose();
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

    UserModel? selectedTeacher;
    final selectedId = controller.selectedTeacherFilter.value;
    if (selectedId != null) {
      selectedTeacher = controller.teacherList.firstWhereOrNull((t) => t.id == selectedId);
    }

    TeacherSelectBottomSheet.show(
      context,
      selectedTeacher: selectedTeacher,
      onTeacherSelected: (teacher) => controller.setTeacherFilter(teacher?.id),
    );
  }

  void _openClassroomFilterSheet(BuildContext context) {
    if (controller.classroomList.isEmpty) controller.fetchClassrooms();

    ClassroomModel? selectedClassroom;
    final selectedId = controller.selectedClassroomFilter.value;
    if (selectedId != null) {
      selectedClassroom = controller.classroomList.firstWhereOrNull((c) => c.id == selectedId);
    }

    ClassroomSelectBottomSheet.show(
      context,
      classrooms: controller.classroomList,
      selectedClassroom: selectedClassroom,
      onClassroomSelected: (classroom) => controller.setClassroomFilter(classroom?.id),
    );
  }

  String _getDateRangeText() {
    final range = controller.selectedDateRange.value;
    if (range == null) return "Select Date";
    return "${DateFormat('dd MMM').format(range.start)} - ${DateFormat('dd MMM yyyy').format(range.end)}";
  }

  // ==========================================
  // BUILDER UTAMA
  // ==========================================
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
            child: NotificationListener<UserScrollNotification>(
              onNotification: (notification) {
                if (notification.direction == ScrollDirection.reverse) {
                  if (_isFabVisible.value) _isFabVisible.value = false;
                } else if (notification.direction == ScrollDirection.forward) {
                  if (!_isFabVisible.value) _isFabVisible.value = true;
                }
                return false;
              },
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
                  _buildAttendanceTreeList(isMobile),
                  const SliverToBoxAdapter(child: SizedBox(height: 80)),
                ],
              ),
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
                AppHelper.translate("subject_attendance_report"),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 2),
              Text(AppHelper.translate("monitor_subject_attendance_distributions"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Row(
          children: [
            _buildFilterChip(hint: _getDateRangeText(), icon: Remix.calendar_line, isActive: true, onTap: () => _pickDateRange(context), hideChevron: true),
            const SizedBox(width: 8),
            Obx(
              () => _buildFilterChip(
                hint: controller.selectedClassroomFilter.value != null ? controller.getSelectedClassroomNameForFilter() : "Class",
                icon: Remix.building_2_line,
                isActive: controller.selectedClassroomFilter.value != null,
                onTap: () => _openClassroomFilterSheet(context),
                onClear: () => controller.setClassroomFilter(null),
              ),
            ),
            if (controller.isAdmin) ...[
              const SizedBox(width: 8),
              Obx(
                () => _buildFilterChip(
                  hint: controller.selectedTeacherFilter.value != null ? controller.getTeacherName(controller.selectedTeacherFilter.value) : "Teacher",
                  icon: Remix.user_search_line,
                  isActive: controller.selectedTeacherFilter.value != null,
                  onTap: () => _openTeacherFilterSheet(context),
                  onClear: () => controller.setTeacherFilter(null),
                ),
              ),
            ],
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
          AppHelper.translate("subject_attendance"),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 2),
        Text(AppHelper.translate("monitor_subject_records"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _buildFilterChip(hint: _getDateRangeText(), icon: Remix.calendar_line, isActive: true, onTap: () => _pickDateRange(context), hideChevron: true),
              const SizedBox(width: 8),
              Obx(
                () => _buildFilterChip(
                  hint: controller.selectedClassroomFilter.value != null ? controller.getSelectedClassroomNameForFilter() : "Class",
                  icon: Remix.building_2_line,
                  isActive: controller.selectedClassroomFilter.value != null,
                  onTap: () => _openClassroomFilterSheet(context),
                  onClear: () => controller.setClassroomFilter(null),
                ),
              ),
              if (controller.isAdmin) ...[
                const SizedBox(width: 8),
                Obx(
                  () => _buildFilterChip(
                    hint: controller.selectedTeacherFilter.value != null ? controller.getTeacherName(controller.selectedTeacherFilter.value) : "Teacher",
                    icon: Remix.user_search_line,
                    isActive: controller.selectedTeacherFilter.value != null,
                    onTap: () => _openTeacherFilterSheet(context),
                    onClear: () => controller.setTeacherFilter(null),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip({required String hint, required IconData icon, required bool isActive, required VoidCallback onTap, VoidCallback? onClear, bool hideChevron = false}) {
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
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(
                hint,
                style: TextStyle(fontSize: 11, fontWeight: isActive ? FontWeight.w500 : FontWeight.w400, color: isActive ? _primarySoft : theme.colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isActive && onClear != null) ...[
              const SizedBox(width: 6),
              InkWell(
                onTap: onClear,
                child: Icon(Remix.close_circle_fill, size: 12, color: _primarySoft),
              ),
            ] else if (!hideChevron) ...[
              const SizedBox(width: 4),
              Icon(Remix.arrow_down_s_line, size: 12, color: theme.disabledColor),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // STATISTICS & PIE CHART (3 COLUMNS STRETCHED)
  // ==========================================
  Widget _buildStatisticsSection(bool isMobile) {
    return Obx(() {
      if (controller.isLoading.value) return const SizedBox.shrink();

      final stats = controller.globalStats;
      final int present = stats['present'] ?? 0;
      final int absent = stats['absent'] ?? 0;
      final int sick = stats['sick'] ?? 0;
      final int permit = stats['permission'] ?? 0;
      final int totalSessions = stats['sessions'] ?? 0;

      final int totalStudents = present + absent + sick + permit;
      final double presentPercentage = totalStudents > 0 ? (present / totalStudents) * 100 : 0;

      final donutChartWidget = _buildDonutChartCard(present, absent, sick, permit, presentPercentage, isMobile);

      // Grid 3 Kolom untuk Statistik
      final statsGrid = StaggeredGrid.count(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: [
          _buildModernStatCard(context, "Sessions", totalSessions.toString(), Remix.presentation_fill, _primarySoft, isMobile),
          _buildModernStatCard(context, "Attendee", totalStudents.toString(), Remix.group_fill, _primarySoft, isMobile),
          _buildModernStatCard(context, "Present", present.toString(), Remix.check_line, _successSoft, isMobile),
          _buildModernStatCard(context, "Permit", permit.toString(), Remix.file_paper_2_fill, _infoSoft, isMobile),
          _buildModernStatCard(context, "Sick", sick.toString(), Remix.capsule_fill, Colors.amber, isMobile),
          _buildModernStatCard(context, "Absent", absent.toString(), Remix.close_line, _dangerSoft, isMobile),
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

      // KUNCI: IntrinsicHeight + CrossAxisAlignment.stretch agar tinggi sejajar persis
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

    // Perbesar ukuran chart di desktop karena ditarik (stretched)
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
                    strokeWidth: isMobile ? 8.0 : 10.0, // Ketebalan disesuaikan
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
                    AppHelper.translate("present_label_id"),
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
              mainAxisAlignment: MainAxisAlignment.center, // Otomatis ke tengah saat di-stretch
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
  // NODE TREE GROUPING (DATE -> CLASS -> GRID CARDS)
  // ==========================================
  Widget _buildAttendanceTreeList(bool isMobile) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const SliverToBoxAdapter(
          child: Center(
            child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
          ),
        );
      }
      if (controller.listAttendance.isEmpty) {
        return SliverToBoxAdapter(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(40.0),
              child: Column(
                children: [
                  Icon(Remix.file_list_3_line, size: 40, color: Theme.of(context).disabledColor.withOpacity(0.3)),
                  const SizedBox(height: 12),
                  Text(
                    AppHelper.translate("no_attendance_data_found"),
                    style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      final keys = controller.groupedDateKeys;

      return SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
        sliver: SliverList.builder(
          itemCount: keys.length,
          itemBuilder: (context, groupIndex) {
            final dateStr = keys[groupIndex];
            final records = controller.groupedAttendance[dateStr] ?? const [];

            // 1. Group records by Classroom
            final classGroups = <String, List<SubjectAttendanceModel>>{};
            for (var r in records) {
              final cid = r.classroomId ?? '';
              classGroups.putIfAbsent(cid, () => []).add(r);
            }

            // 2. Sort Classroom IDs by Classroom Name Ascending
            final sortedClassIds = classGroups.keys.toList()
              ..sort((a, b) {
                final nameA = controller.getClassroomName(a).toLowerCase();
                final nameB = controller.getClassroomName(b).toLowerCase();
                return nameA.compareTo(nameB);
              });

            List<Widget> children = [];

            // Header Tanggal
            children.add(_buildDateHeader(context, dateStr));

            // Iterasi per kelas sebagai Parent/Node
            for (int i = 0; i < sortedClassIds.length; i++) {
              final cid = sortedClassIds[i];
              final classRecords = classGroups[cid]!;
              final isLastClass = i == sortedClassIds.length - 1;

              // 3. Urutkan Card dalam kelas tersebut berdasarkan Slot
              classRecords.sort((a, b) {
                final slotA = controller.getSlotText(a);
                final slotB = controller.getSlotText(b);
                return slotA.compareTo(slotB);
              });

              children.add(
                _TimelineTree(
                  isLast: isLastClass,
                  header: _buildClassNodeHeader(context, cid),
                  body: _buildCardsGrid(context, classRecords, isMobile),
                ),
              );
            }

            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
          },
        ),
      );
    });
  }

  Widget _buildDateHeader(BuildContext context, String dateStr) {
    final parsedDate = DateTime.parse(dateStr);
    final isToday = DateFormat('yyyy-MM-dd').format(DateTime.now()) == dateStr;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0, top: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isToday ? _primarySoft : Theme.of(context).dividerColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              isToday ? "Today" : DateFormat('dd MMM').format(parsedDate),
              style: TextStyle(color: isToday ? Colors.white : Theme.of(context).textTheme.bodySmall?.color, fontWeight: FontWeight.w500, fontSize: 10),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            DateFormat('EEEE, yyyy').format(parsedDate),
            style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }

  Widget _buildClassNodeHeader(BuildContext context, String classroomId) {
    return Row(
      children: [
        Icon(Remix.building_2_line, size: 14, color: _primarySoft),
        const SizedBox(width: 6),
        Obx(
          () => Text(
            controller.getClassroomName(classroomId),
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _primarySoft),
          ),
        ),
      ],
    );
  }

  Widget _buildCardsGrid(BuildContext context, List<SubjectAttendanceModel> records, bool isMobile) {
    return isMobile
        ? StaggeredGrid.count(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: records.map((item) => _buildCompactAttendanceCard(context, item)).toList(),
          )
        : StaggeredGrid.extent(
            maxCrossAxisExtent: 220,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: records.map((item) => _buildCompactAttendanceCard(context, item)).toList(),
          );
  }

  Widget _buildCompactAttendanceCard(BuildContext context, SubjectAttendanceModel item) {
    final stats = controller.getItemStats(item);
    final slotText = controller.getSlotText(item);
    final theme = Theme.of(context);

    return InkWell(
      onTap: () => AppRoutes.pushGlobalScreen(child: SubjectAttendanceDetailScreen(attendanceRecord: item)),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.3),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min, // Hug content
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Obx(
                    () => Text(
                      controller.getSubjectName(item.subjectId),
                      style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (slotText.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    decoration: BoxDecoration(color: _primarySoft.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                    child: Text(
                      slotText,
                      style: TextStyle(fontSize: 8, fontWeight: FontWeight.w500, color: _primarySoft),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            if (controller.isAdmin)
              Obx(
                () => Row(
                  children: [
                    Icon(Remix.user_star_line, size: 10, color: theme.disabledColor),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        controller.getTeacherName(item.teacherId),
                        style: TextStyle(fontSize: 9, color: theme.disabledColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              child: Row(
                children: [
                  if (stats['present']! > 0) _buildSmallBadge("P", stats['present']!, _successSoft),
                  if (stats['permission']! > 0) _buildSmallBadge("Pe", stats['permission']!, _infoSoft),
                  if (stats['sick']! > 0) _buildSmallBadge("S", stats['sick']!, Colors.amber),
                  if (stats['absent']! > 0) _buildSmallBadge("A", stats['absent']!, _dangerSoft),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSmallBadge(String label, int count, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 8, fontWeight: FontWeight.w500, color: color),
          ),
          const SizedBox(width: 3),
          Text(
            count.toString(),
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// TREE NODE TIMELINE WIDGET (STACK + POSITIONED)
// ==========================================
class _TimelineTree extends StatelessWidget {
  final bool isLast;
  final Widget header;
  final Widget body;

  const _TimelineTree({required this.isLast, required this.header, required this.body});

  @override
  Widget build(BuildContext context) {
    final dividerColor = Theme.of(context).dividerColor.withOpacity(0.15);
    final primaryColor = const Color(0xFF5B8DEF);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 0,
          bottom: isLast ? null : 0,
          height: isLast ? 16 : null,
          left: 11,
          width: 2,
          child: Container(color: dividerColor),
        ),

        Positioned(
          top: 15,
          left: 11,
          width: 12,
          height: 2,
          child: Container(color: dividerColor),
        ),

        Positioned(
          top: 11,
          left: 7,
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              shape: BoxShape.circle,
              border: Border.all(color: primaryColor, width: 2),
            ),
          ),
        ),

        Padding(
          padding: EdgeInsets.only(left: 32, bottom: isLast ? 16 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              header,
              const SizedBox(height: 8),
              body,
            ],
          ),
        ),
      ],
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
