// subject_attendance_student_report_screen.dart
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/models/user/user_model.dart';

import 'package:skulhub/shared_components/backend/widget/classroom_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/subject_attendance_student_report_controller.dart';

class SubjectAttendanceStudentReportScreen extends StatefulWidget {
  const SubjectAttendanceStudentReportScreen({super.key});

  @override
  State<SubjectAttendanceStudentReportScreen> createState() => _SubjectAttendanceStudentReportScreenState();
}

class _SubjectAttendanceStudentReportScreenState extends State<SubjectAttendanceStudentReportScreen> {
  late final SubjectAttendanceStudentReportController controller;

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
    controller = Get.put(SubjectAttendanceStudentReportController());
  }

  @override
  void dispose() {
    Get.delete<SubjectAttendanceStudentReportController>();
    super.dispose();
  }

  // Helper Warna Berdasarkan Persentase
  Color _getPercentColor(double percent) {
    if (percent >= 80) return _successSoft;
    if (percent >= 50) return _warningSoft;
    return _dangerSoft;
  }

  // ==========================================
  // FILTERS & SELECTION MANAGEMENT
  // ==========================================
  Future<void> _pickDateRange(BuildContext context) async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now());
    drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initial,
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );

    if (pickDateRange != null) {
      // Fungsi ini di controller sudah otomatis memanggil generateReport()
      controller.setDateRange(pickDateRange);
    }
  }

  void _openClassroomSelection() {
    ClassroomSelectBottomSheet.show(
      context,
      classrooms: controller.classrooms,
      selectedClassroom: controller.selectedClassroom.value,
      onClassroomSelected: (classroom) => controller.onClassroomChanged(classroom),
    );
  }

  void _openSubjectSelection() {
    if (controller.selectedClassroom.value == null) {
      _showSelectClassFirstInfo();
      return;
    }
    SubjectSelectBottomSheet.show(
      context,
      subjects: controller.subjects,
      selectedSubject: controller.selectedSubject.value,
      onSubjectSelected: (subject) => controller.onSubjectChanged(subject),
    );
  }

  void _showSelectClassFirstInfo() {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        constraints: BoxConstraints(maxWidth: 500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: theme.cardColor,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: _infoSoft.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(Remix.information_line, color: _infoSoft, size: 24),
              ),
              const SizedBox(height: 16),
              Text(AppHelper.translate('select_a_classroom_first').toSentenceCase(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(
                AppHelper.translate('subject_list_depends_on_selected_classroom').toSentenceCase(),
                style: TextStyle(fontSize: 11, color: theme.disabledColor),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        AppHelper.translate('close').toSentenceCase(),
                        style: TextStyle(color: theme.disabledColor, fontWeight: FontWeight.w500, fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openClassroomSelection();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primarySoft,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: Text(
                        AppHelper.translate('select_class').toSentenceCase(),
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getDateRangeText() {
    final range = controller.selectedDateRange.value;
    if (range == null) return AppHelper.translate('date_range').toSentenceCase();
    return "${DateFormat('dd MMM').format(range.start)} - ${DateFormat('dd MMM yyyy').format(range.end)}";
  }

  void _showDetailDialog(dynamic info, String studentName) {
    final theme = Theme.of(context);
    final colors = _getSoftColors(info.status);
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: theme.cardColor,
        child: Container(
          width: 380,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: colors['bg'], shape: BoxShape.circle),
                child: Icon(Remix.calendar_check_line, color: colors['text'], size: 24),
              ),
              const SizedBox(height: 14),
              Text(AppHelper.translate('attendance_details').toSentenceCase(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              Text(DateFormat('EEEE, dd MMM yyyy').format(info.dateTime ?? DateTime.now()), style: TextStyle(fontSize: 11, color: theme.disabledColor)),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  children: [
                    _buildModalRow(Remix.user_smile_line, AppHelper.translate('student').toSentenceCase(), studentName),
                    const SizedBox(height: 10),
                    _buildModalRow(Remix.book_open_line, AppHelper.translate('subject').toSentenceCase(), "${info.subjectName} (${info.subjectCode})"),
                    const SizedBox(height: 10),
                    _buildModalRow(Remix.time_line, AppHelper.translate('session_slot').toSentenceCase(), info.slot),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(Remix.flag_line, size: 13, color: theme.disabledColor),
                        const SizedBox(width: 8),
                        Text(AppHelper.translate('status').toSentenceCase(), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: colors['bg'], borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            info.rawStatus.toString().toSentenceCase(),
                            style: TextStyle(color: colors['text'], fontWeight: FontWeight.w600, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (info.note != null && info.note!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.withOpacity(0.2)),
                  ),
                  child: Text(AppHelper.translate("info_note", args: [info.note.toString()]), style: const TextStyle(fontSize: 11)),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    AppHelper.translate('close').toSentenceCase(),
                    style: TextStyle(color: theme.disabledColor, fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModalRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 13, color: Theme.of(context).disabledColor),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // BUILDER UTAMA (WRAPPER MODERN)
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
            child: ResponsiveBuilder(
              mobileBuilder: (context, constraints) => _buildMobileView(theme),
              tabletBuilder: (context, constraints) => _buildMobileView(theme),
              desktopBuilder: (context, constraints) => _buildDesktopView(theme, constraints),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // HEADERS & TOOLBARS (COMPACT)
  // ==========================================
  Widget _buildDesktopHeader(ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("student_attendance_report"),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 2),
              Text(AppHelper.translate("detailed_student_matrix_view_across"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Row(
          children: [
            Obx(
              () => _buildFilterChip(
                hint: controller.selectedClassroom.value?.name ?? AppHelper.translate('class').toSentenceCase(),
                icon: Remix.building_2_line,
                isActive: controller.selectedClassroom.value != null,
                onTap: _openClassroomSelection,
              ),
            ),
            const SizedBox(width: 8),
            Obx(
              () => _buildFilterChip(
                hint: controller.selectedSubject.value?.name ?? AppHelper.translate('subject').toSentenceCase(),
                icon: Remix.book_3_line,
                isActive: controller.selectedSubject.value != null,
                onTap: _openSubjectSelection,
                onClear: () => controller.onSubjectChanged(null),
              ),
            ),
            const SizedBox(width: 8),
            Obx(
              () => _buildFilterChip(
                hint: _getDateRangeText(),
                icon: Remix.calendar_line,
                isActive: true,
                onTap: () => _pickDateRange(context),
                hideChevron: true,
              ),
            ),
            const SizedBox(width: 8),

            // TOMBOL EXPORT EXCEL (Diperbarui)
            Obx(() {
              if (controller.selectedClassroom.value == null || controller.isLoading.value || controller.students.isEmpty) return const SizedBox.shrink();
              return InkWell(
                onTap: () => controller.exportToExcel(context),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: _successSoft, // Warna Solid
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [BoxShadow(color: _successSoft.withOpacity(0.3), blurRadius: 6, offset: const Offset(0, 2))],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      controller.isExporting.value ? const SizedBox(width: 14, height: 14, child: LoadingAnimationWidget()) : const Icon(Remix.file_excel_2_fill, size: 14, color: Colors.white),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate("export_label"),
                        style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.3),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileHeader(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("student_attendance"),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 2),
        Text(AppHelper.translate("detailed_student_matrix_view"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              Obx(
                () => _buildFilterChip(
                  hint: controller.selectedClassroom.value?.name ?? AppHelper.translate('class').toSentenceCase(),
                  icon: Remix.building_2_line,
                  isActive: controller.selectedClassroom.value != null,
                  onTap: _openClassroomSelection,
                ),
              ),
              const SizedBox(width: 8),
              Obx(
                () => _buildFilterChip(
                  hint: controller.selectedSubject.value?.name ?? AppHelper.translate('subject').toSentenceCase(),
                  icon: Remix.book_3_line,
                  isActive: controller.selectedSubject.value != null,
                  onTap: _openSubjectSelection,
                  onClear: () => controller.onSubjectChanged(null),
                ),
              ),
              const SizedBox(width: 8),
              Obx(
                () => _buildFilterChip(
                  hint: _getDateRangeText(),
                  icon: Remix.calendar_line,
                  isActive: true,
                  onTap: () => _pickDateRange(context),
                  hideChevron: true,
                ),
              ),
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
      if (controller.isLoading.value || controller.isFetchingData.value || controller.students.isEmpty) return const SizedBox.shrink();

      int present = 0, absent = 0, sick = 0, permit = 0;
      for (var student in controller.students) {
        final stats = controller.getStudentStats(student.id ?? '');
        present += stats.present;
        absent += stats.absent;
        sick += stats.sick;
        permit += stats.permission;
      }
      int totalRecords = present + absent + sick + permit;
      double percentage = totalRecords > 0 ? (present / totalRecords) * 100 : 0;

      final donutChartWidget = _buildDonutChartCard(present, absent, sick, permit, percentage, isMobile);

      final statsGrid = StaggeredGrid.count(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: [
          _buildModernStatCard("Records", totalRecords.toString(), Remix.database_2_fill, _primarySoft, isMobile),
          _buildModernStatCard("Students", controller.students.length.toString(), Remix.user_smile_fill, _primarySoft, isMobile),
          _buildModernStatCard("Present", present.toString(), Remix.check_line, _successSoft, isMobile),
          _buildModernStatCard("Permit", permit.toString(), Remix.file_paper_2_fill, _infoSoft, isMobile),
          _buildModernStatCard("Sick", sick.toString(), Remix.capsule_fill, _warningSoft, isMobile),
          _buildModernStatCard("Absent", absent.toString(), Remix.close_line, _dangerSoft, isMobile),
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

  Widget _buildModernStatCard(String label, String value, IconData icon, Color color, bool isMobile) {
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
  // DESKTOP LAYOUT (Modern Grid Data)
  // ==========================================
  Widget _buildDesktopView(ThemeData theme, BoxConstraints constraints) {
    return Column(
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(24, 16, 24, 0), child: _buildDesktopHeader(theme)),
        Padding(padding: const EdgeInsets.fromLTRB(24, 20, 24, 12), child: _buildStatisticsSection(false)),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: _buildModernDataGrid(constraints, theme),
          ),
        ),
      ],
    );
  }

  Widget _buildModernDataGrid(BoxConstraints constraints, ThemeData theme) {
    return Obx(() {
      // FIX 1: Memunculkan indikator loading yang mendengarkan perubahan tanggal
      if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
      if (controller.isFetchingData.value) return const Center(child: LoadingAnimationWidget());
      if (controller.selectedClassroom.value == null) return _buildEmptyState(AppHelper.translate('please_select_a_class_first').toSentenceCase(), Remix.building_2_line);
      if (controller.students.isEmpty) return _buildEmptyState(AppHelper.translate('no_students_found').toSentenceCase(), Remix.user_unfollow_line);

      double minNeededWidth = 532 + (controller.dateHeaders.length * 70);
      double targetWidth = math.max(constraints.maxWidth, minNeededWidth);

      return Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: targetWidth,
              child: Column(
                children: [
                  // HEADER ROW
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                      border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.08))),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 40,
                          child: Center(
                            child: Text(
                              '#',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 180,
                          child: Text(
                            AppHelper.translate('student_name').toUpperCase(),
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor, letterSpacing: 0.8),
                          ),
                        ),
                        SizedBox(
                          width: 60,
                          child: Center(
                            child: Text(
                              '%',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 40,
                          child: Center(child: Icon(Remix.check_line, size: 14, color: _successSoft)),
                        ),
                        SizedBox(
                          width: 40,
                          child: Center(child: Icon(Remix.close_line, size: 14, color: _dangerSoft)),
                        ),
                        SizedBox(
                          width: 40,
                          child: Center(child: Icon(Remix.file_paper_2_line, size: 14, color: _infoSoft)),
                        ),
                        SizedBox(
                          width: 40,
                          child: Center(child: Icon(Remix.capsule_line, size: 14, color: Colors.amber)),
                        ),
                        SizedBox(
                          width: 80,
                          child: Center(
                            child: Text(
                              AppHelper.translate("trend_label"),
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor, letterSpacing: 0.8),
                            ),
                          ),
                        ),
                        ...controller.dateHeaders.map((date) {
                          return SizedBox(
                            width: 70,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    DateFormat('dd').format(date),
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: _primarySoft),
                                  ),
                                  Text(DateFormat('MMM').format(date), style: TextStyle(fontSize: 8, color: theme.disabledColor)),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ],
                    ),
                  ),

                  // BODY ROWS
                  Expanded(
                    child: ListView.separated(
                      padding: EdgeInsets.zero, // FIX 4: Menghilangkan space kosong/gap antara list dengan Header
                      physics: const BouncingScrollPhysics(),
                      itemCount: controller.students.length,
                      separatorBuilder: (_, __) => Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
                      itemBuilder: (context, index) {
                        final student = controller.students[index];
                        final stats = controller.getStudentStats(student.id ?? '');
                        final trendData = _getStudentTrendData(student.id ?? '');

                        // FIX 2: Sinkronisasi warna tren dengan persentase
                        final trendColor = _getPercentColor(stats.percent);

                        return Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 40,
                                child: Center(
                                  child: Text(
                                    '${index + 1}',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: theme.disabledColor),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 180,
                                child: Row(
                                  children: [
                                    ImageWidget(imageUrl: student.image, initialFontSize: 9, bgColor: AppHelper.getBgImageColor(student.id ?? ''), initial: AppHelper.getInitials(student.name), height: 26, width: 26, borderRadius: 20),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        student.name ?? '',
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 60,
                                child: Center(
                                  child: _PercentageBadge(percent: stats.percent, color: trendColor),
                                ),
                              ),
                              _buildStatCell(stats.present.toString(), _successSoft, isZero: stats.present == 0),
                              _buildStatCell(stats.absent.toString(), _dangerSoft, isZero: stats.absent == 0),
                              _buildStatCell(stats.permission.toString(), _infoSoft, isZero: stats.permission == 0),
                              _buildStatCell(stats.sick.toString(), Colors.amber, isZero: stats.sick == 0),
                              Container(
                                width: 80,
                                height: 24,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: CustomPaint(
                                  painter: _TrendLinePainter(dataPoints: trendData, color: trendColor), // Apply Warna Sinkron
                                ),
                              ),
                              ...controller.dateHeaders.map((date) {
                                final dateKey = controller.getDateKey(date);
                                final items = controller.studentAttendanceMap[student.id]?[dateKey] ?? [];

                                return SizedBox(
                                  width: 70,
                                  child: Center(
                                    child: items.isEmpty
                                        ? Container(
                                            width: 4,
                                            height: 4,
                                            decoration: BoxDecoration(color: theme.disabledColor.withOpacity(0.2), shape: BoxShape.circle),
                                          )
                                        : Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: items.map((info) {
                                              final colors = _getSoftColors(info.status);
                                              return InkWell(
                                                onTap: () => _showDetailDialog(info, student.name ?? 'Student'),
                                                child: Container(
                                                  margin: const EdgeInsets.symmetric(vertical: 2),
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: colors['bg'],
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    info.status,
                                                    style: TextStyle(fontWeight: FontWeight.w700, color: colors['text'], fontSize: 9),
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                  ),
                                );
                              }).toList(),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildStatCell(String value, Color color, {bool isZero = false}) {
    return SizedBox(
      width: 40,
      child: Center(
        child: Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isZero ? Theme.of(context).disabledColor.withOpacity(0.4) : color,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // MOBILE VIEW
  // ==========================================
  Widget _buildMobileView(ThemeData theme) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildMobileHeader(theme),
                const SizedBox(height: 20),
                _buildStatisticsSection(true),
              ],
            ),
          ),
        ),
        _buildMobileStudentList(),
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }

  Widget _buildMobileStudentList() {
    return Obx(() {
      if (controller.isLoading.value)
        return const SliverToBoxAdapter(
          child: Center(
            child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
          ),
        );
      if (controller.isFetchingData.value)
        return const SliverToBoxAdapter(
          child: Center(
            child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
          ),
        );
      if (controller.students.isEmpty) return SliverToBoxAdapter(child: _buildEmptyState(AppHelper.translate('no_data').toSentenceCase(), Remix.inbox_line));

      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.separated(
          itemCount: controller.students.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final student = controller.students[index];
            final stats = controller.getStudentStats(student.id ?? '');
            final trend = _getStudentTrendData(student.id ?? '');
            final trendColor = _getPercentColor(stats.percent);

            return InkWell(
              onTap: () => _openStudentAttendanceDetailSheet(student),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        ImageWidget(imageUrl: student.image, bgColor: AppHelper.getBgImageColor(student.id ?? ''), initial: AppHelper.getInitials(student.name), height: 34, width: 34, borderRadius: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                student.name ?? '-',
                                style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text(
                                    AppHelper.translate("trend_label"),
                                    style: TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                                  ),
                                  const SizedBox(width: 6),
                                  SizedBox(
                                    width: 44,
                                    height: 12,
                                    child: CustomPaint(
                                      painter: _TrendLinePainter(dataPoints: trend, color: trendColor),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        _PercentageBadge(percent: stats.percent, color: trendColor),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _buildSmallBadge("P", stats.present, _successSoft),
                        _buildSmallBadge("Pe", stats.permission, _infoSoft),
                        _buildSmallBadge("S", stats.sick, Colors.amber),
                        _buildSmallBadge("A", stats.absent, _dangerSoft),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    });
  }

  Widget _buildSmallBadge(String label, int value, Color color) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
            child: Text(
              label,
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: color),
            ),
          ),
          const SizedBox(width: 4),
          Text(value.toString(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String msg, IconData icon) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: _primarySoft.withOpacity(0.05), shape: BoxShape.circle),
          child: Icon(icon, size: 36, color: _primarySoft.withOpacity(0.5)),
        ),
        const SizedBox(height: 12),
        Text(
          msg,
          style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    ),
  );

  // ==========================================
  // MOBILE STUDENT DETAIL BOTTOM SHEET
  // ==========================================
  void _openStudentAttendanceDetailSheet(UserModel student) {
    final studentId = student.id ?? '';
    final studentName = student.name ?? AppHelper.translate('student').toSentenceCase();
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useRootNavigator: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          builder: (context, scrollCtrl) {
            return Container(
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.3), borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        ImageWidget(imageUrl: student.image, bgColor: AppHelper.getBgImageColor(student.id ?? ''), initial: AppHelper.getInitials(student.name), height: 38, width: 34, borderRadius: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                studentName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                              Text(AppHelper.translate('tap_a_slot_to_see_details').toSentenceCase(), style: TextStyle(fontSize: 10, color: theme.disabledColor)),
                            ],
                          ),
                        ),
                        Obx(() {
                          final stats = controller.getStudentStats(studentId);
                          return _PercentageBadge(percent: stats.percent, color: _getPercentColor(stats.percent));
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Obx(() {
                      final dateGroups = controller.dateHeaders.map((d) {
                        final key = controller.getDateKey(d);
                        final items = controller.studentAttendanceMap[studentId]?[key] ?? <dynamic>[];
                        return MapEntry(d, items);
                      }).toList();

                      return ListView.separated(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: dateGroups.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final date = dateGroups[idx].key;
                          final items = dateGroups[idx].value;

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Remix.calendar_event_line, size: 13, color: theme.disabledColor),
                                    const SizedBox(width: 6),
                                    Text(DateFormat('EEEE, dd MMM yyyy').format(date), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11)),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (items.isEmpty)
                                  Text(AppHelper.translate('no_record').toSentenceCase(), style: TextStyle(color: theme.disabledColor, fontSize: 11))
                                else
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: items.map((info) {
                                      final colors = _getSoftColors(info.status);
                                      return InkWell(
                                        onTap: () => _showDetailDialog(info, studentName),
                                        borderRadius: BorderRadius.circular(6),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: colors['bg'],
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: colors['text']!.withOpacity(0.15)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                info.status,
                                                style: TextStyle(fontWeight: FontWeight.w700, color: colors['text'], fontSize: 10),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(info.subjectCode, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w400)),
                                              const SizedBox(width: 4),
                                              Text(info.slot, style: TextStyle(fontSize: 9, color: theme.disabledColor)),
                                            ],
                                          ),
                                        ),
                                      );
                                    }).toList(),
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
          },
        );
      },
    );
  }

  // ==========================================
  // TREND LOGIC UTILS
  // ==========================================
  List<double> _getStudentTrendData(String studentId) {
    if (controller.dateHeaders.isEmpty) return [0.0];
    List<double> trendPoints = [];
    int totalCheckedSessions = 0;
    int cumulativePresent = 0;

    final chronologicalDates = controller.dateHeaders.reversed.toList();
    for (var date in chronologicalDates) {
      final dateKey = controller.getDateKey(date);
      final items = controller.studentAttendanceMap[studentId]?[dateKey] ?? [];

      for (var item in items) {
        totalCheckedSessions++;
        if (item.status == 'P') cumulativePresent++;
      }
      if (totalCheckedSessions > 0) {
        trendPoints.add(cumulativePresent / totalCheckedSessions);
      }
    }
    return trendPoints.isNotEmpty ? trendPoints : [0.0];
  }
}

// ==========================================
// MICRO BADGES & PAINTERS
// ==========================================
class _PercentageBadge extends StatelessWidget {
  final double percent;
  final Color color;
  const _PercentageBadge({required this.percent, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(
        "${percent.toStringAsFixed(0)}%",
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

Map<String, Color> _getSoftColors(String status) {
  switch (status) {
    case 'P':
      return {'bg': const Color(0xFF23C16B).withOpacity(0.08), 'text': const Color(0xFF23C16B)};
    case 'A':
      return {'bg': const Color(0xFFE56A63).withOpacity(0.08), 'text': const Color(0xFFE56A63)};
    case 'S':
      return {'bg': Colors.amber.withOpacity(0.08), 'text': Colors.amber.shade700};
    case 'Pe':
      return {'bg': const Color(0xFF8B5CF6).withOpacity(0.08), 'text': const Color(0xFF8B5CF6)};
    default:
      return {'bg': Colors.grey.withOpacity(0.08), 'text': Colors.grey};
  }
}

class _DonutChartPainter extends CustomPainter {
  final int present, absent, sick, permit;
  final Color colorPresent, colorAbsent, colorSick, colorPermit;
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
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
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
