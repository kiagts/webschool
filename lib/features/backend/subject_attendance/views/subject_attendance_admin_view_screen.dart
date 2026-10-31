import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_detail_screen.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/subject_attendance_admin_view_controller.dart';

class SubjectAttendanceAdminViewScreen extends StatefulWidget {
  final ClassroomModel classroom;
  const SubjectAttendanceAdminViewScreen({super.key, required this.classroom});

  @override
  State<SubjectAttendanceAdminViewScreen> createState() => _SubjectAttendanceAdminViewScreenState();
}

class _SubjectAttendanceAdminViewScreenState extends State<SubjectAttendanceAdminViewScreen> with TickerProviderStateMixin {
  late SubjectAttendanceAdminViewController controller;
  Rxn<UserModel> get user => Get.find<UserController>().userData;
  final TextEditingController _searchController = TextEditingController();

  bool isExporting = false;
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  final Color _bgScaffold = const Color(0xFFF4F7FC);
  final Color _primarySoft = const Color(0xFF3B82F6);
  final Color _accentGlow = const Color(0xFF3B82F6).withOpacity(0.12);

  Color get _colorPresent => const Color(0xFF10B981);
  Color get _colorAbsent => const Color(0xFFF43F5E);
  Color get _colorPerm => const Color(0xFF6366F1);
  Color get _colorSick => const Color(0xFFF59E0B);
  Color get _colorNa => _isDark ? const Color(0xFF4B5563) : const Color(0xFFD1D5DB);

  Color get _bgPresent => _colorPresent.withOpacity(0.1);
  Color get _bgAbsent => _colorAbsent.withOpacity(0.1);
  Color get _bgPerm => _colorPerm.withOpacity(0.1);
  Color get _bgSick => _colorSick.withOpacity(0.1);

  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).hintColor;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => Theme.of(context).dividerColor.withOpacity(0.08);

  late ScrollController _scrollController;
  late AnimationController _fabAnimationController;
  late Animation<Offset> _fabAnimation;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      SubjectAttendanceAdminViewController(classroom: widget.classroom),
      tag: widget.classroom.id,
    );

    _scrollController = ScrollController();
    _fabAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _fabAnimation = Tween<Offset>(begin: const Offset(0, 2.0), end: Offset.zero).animate(
      CurvedAnimation(parent: _fabAnimationController, curve: Curves.easeOut),
    );
    _fabAnimationController.forward();

    _scrollController.addListener(() {
      if (_scrollController.position.userScrollDirection == ScrollDirection.reverse) {
        if (_fabAnimationController.isCompleted || _fabAnimationController.status == AnimationStatus.forward) {
          _fabAnimationController.reverse();
        }
      } else if (_scrollController.position.userScrollDirection == ScrollDirection.forward) {
        if (_fabAnimationController.isDismissed || _fabAnimationController.status == AnimationStatus.reverse) {
          _fabAnimationController.forward();
        }
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _fabAnimationController.dispose();
    if (Get.isRegistered<SubjectAttendanceAdminViewController>(tag: widget.classroom.id)) {
      Get.delete<SubjectAttendanceAdminViewController>(tag: widget.classroom.id);
    }
    super.dispose();
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            if (controller.selectedDateRange.value != null)
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop(null);
                  controller.selectedDateRange.value = null;
                  controller.getAttendance();
                },
                child: const Text('Reset Tanggal', style: TextStyle(color: Colors.redAccent)),
              ),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                AppHelper.translate('close'),
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(selectedDateRange),
              child: Text(
                AppHelper.translate('confirm'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now()),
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
      controller.selectedDateRange.value = pickDateRange;
      controller.getAttendance();
    }
  }

  void _openSubjectPicker() {
    SubjectSelectBottomSheet.show(
      context,
      subjects: controller.subjects,
      selectedSubject: controller.selectedSubject.value,
      onSubjectSelected: (subject) {
        controller.selectedSubject.value = subject;
        controller.getAttendance();
      },
    );
  }

  // ===========================================================================
  // RICH SESSION INSPECTOR SHEET (Shows Absent/Sick/Permission Students + Actions)
  // ===========================================================================
  void _showSessionOptions(SubjectAttendanceModel attendance, int index) {
    controller.index.value = index;
    controller.checkSelectedAttendanceSlot();

    final List<({UserModel student, String status, String note})> nonPresentInSession = [];
    int presentCount = 0;

    for (final student in controller.listStudent) {
      final raw = attendance.attendanceData?[student.id];
      final String st = raw is Map ? (raw['status'] ?? '').toString().toLowerCase() : (raw is String ? raw.toLowerCase() : '');
      final String nt = raw is Map ? (raw['note'] ?? raw['notes'] ?? '').toString() : '';

      if (st == 'present') {
        presentCount++;
      } else if (st == 'absent' || st == 'alpha' || st == 'sick' || st == 'permission') {
        nonPresentInSession.add((
          student: student,
          status: st == 'alpha' ? 'absent' : st,
          note: nt,
        ));
      }
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: _borderColor),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(Remix.calendar_event_line, color: _primarySoft, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.dateFormat(
                            timestamp: attendance.dateTime ?? Timestamp.now(),
                            format: 'EEEE, dd MMMM yyyy • HH:mm',
                          ),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: _textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Hadir: $presentCount/${controller.listStudent.length} siswa • Tidak Hadir/Izin: ${nonPresentInSession.length}',
                          style: TextStyle(fontSize: 11.5, color: _textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (attendance.title != null && attendance.title!.isNotEmpty) ...[
                      _buildInfoLabel(AppHelper.translate('title')),
                      const SizedBox(height: 3),
                      Text(
                        attendance.title!,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (attendance.note != null && attendance.note!.isNotEmpty) ...[
                      _buildInfoLabel(AppHelper.translate('note')),
                      const SizedBox(height: 3),
                      Text(
                        attendance.note!,
                        style: TextStyle(fontSize: 12, color: _textPrimary),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _buildInfoLabel(AppHelper.translate('slot')),
                    const SizedBox(height: 6),
                    _buildSlotPills(attendance),
                  ],
                ),
              ),
              if (nonPresentInSession.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Siswa Tidak Hadir / Izin (${nonPresentInSession.length})',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                ...nonPresentInSession.take(6).map((entry) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.45),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      children: [
                        ImageWidget(
                          width: 26,
                          height: 26,
                          borderRadius: 13,
                          imageUrl: entry.student.image,
                          initial: AppHelper.getInitials(entry.student.name),
                          bgColor: AppHelper.getBgImageColor(entry.student.id),
                          initialFontSize: 9,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.student.name ?? 'Siswa',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (entry.note.isNotEmpty)
                                Text(
                                  entry.note,
                                  style: TextStyle(fontSize: 10.5, color: _textSecondary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        _attStatusFullLabel(entry.status),
                      ],
                    ),
                  );
                }),
              ],
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(Remix.eye_line, color: _primarySoft, size: 18),
                ),
                title: Text(
                  'Lihat Detail Penuh Sesi',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: _textPrimary,
                  ),
                ),
                trailing: Icon(Remix.arrow_right_s_line, size: 18, color: _textSecondary),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  AppRoutes.pushGlobalScreen(
                    child: SubjectAttendanceDetailScreen(attendanceRecord: attendance),
                  );
                },
              ),
              if (controller.canEditSelectedAttendance.value)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.blueGrey.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Remix.edit_2_line, color: Colors.blueGrey, size: 18),
                  ),
                  title: Text(
                    AppHelper.translate('edit_attendance'),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: _textPrimary,
                    ),
                  ),
                  trailing: Icon(Remix.arrow_right_s_line, size: 18, color: _textSecondary),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    controller.getToEdit(context);
                  },
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: _colorAbsent.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(Remix.delete_bin_line, color: _colorAbsent, size: 18),
                ),
                title: Text(
                  AppHelper.translate('delete_attendance'),
                  style: TextStyle(
                    color: _colorAbsent,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Icon(Remix.arrow_right_s_line, size: 18, color: _textSecondary),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _confirmDelete(context, attendance.id!);
                },
              ),
              SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
            ],
          ),
        ),
      ),
    );
  }

  void viewAttDetails({required SubjectAttendanceModel attendance, required UserModel student}) {
    final raw = attendance.attendanceData?[student.id];
    final String status = raw is Map ? (raw['status'] ?? '').toString() : (raw is String ? raw : '');
    final String note = raw is Map ? (raw['note'] ?? raw['notes'] ?? '-').toString() : '-';

    AppModal.show(
      context: context,
      barrierDismissible: true,
      builder: (p0) {
        return Container(
          margin: const EdgeInsets.all(kSpacing),
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      student.name ?? 'Siswa',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _attStatusFullLabel(status),
                ],
              ),
              const SizedBox(height: 18),
              _detailRow(
                Remix.calendar_event_line,
                AppHelper.dateFormat(
                  timestamp: attendance.dateTime ?? Timestamp.now(),
                  format: 'EEEE, dd MMM yyyy • HH:mm',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Remix.time_line, size: 16, color: _textSecondary),
                  const SizedBox(width: 10),
                  Expanded(child: _buildSlotPills(attendance)),
                ],
              ),
              const SizedBox(height: 12),
              _detailRow(Remix.message_3_line, note.isEmpty ? '-' : note),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    final bool noSubjectSelected = controller.selectedSubject.value == null;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: noSubjectSelected ? _primarySoft.withOpacity(0.08) : Theme.of(context).scaffoldBackgroundColor,
                shape: BoxShape.circle,
                border: Border.all(color: _borderColor),
              ),
              child: Icon(
                noSubjectSelected ? Remix.book_3_line : Remix.inbox_archive_line,
                size: 32,
                color: noSubjectSelected ? _primarySoft : _textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              noSubjectSelected ? AppHelper.translate('subject') : 'Belum Ada Sesi Absensi Tercatat',
              style: TextStyle(color: _textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              noSubjectSelected ? AppHelper.translate('select_class_filter') : 'Tambahkan sesi absensi pertama untuk mata pelajaran ${controller.selectedSubject.value?.name ?? ""} di kelas ini.',
              style: TextStyle(color: _textSecondary, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            DynamicButton(
              onTap: noSubjectSelected ? _openSubjectPicker : () => controller.getToAdd(context),
              backgroundColor: _primarySoft,
              borderRadius: BorderRadius.circular(12),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
              builder: (_) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    noSubjectSelected ? Remix.search_line : Remix.add_line,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    noSubjectSelected ? AppHelper.translate('subject') : 'Buat Sesi Absensi Baru',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // INTERACTIVE ANALYTICS & GRAPHS (Compact Mobile + Rich Desktop)
  // ===========================================================================
  Widget _buildInteractiveAnalyticsSection(BuildContext context, {required bool isDesktop}) {
    return Obx(() {
      final _ = controller.listData.length;
      final stats = controller.getAggregatedStats();
      final int p = stats['present'] ?? 0;
      final int a = stats['absent'] ?? 0;
      final int s = stats['sick'] ?? 0;
      final int perm = stats['permission'] ?? 0;
      final int totalValid = p + a + s + perm;
      final double overallRate = totalValid > 0 ? (p / totalValid) * 100.0 : 0.0;
      final int mode = controller.selectedChartMode.value;

      return Container(
        padding: EdgeInsets.all(isDesktop ? 18 : 12),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Single-line compact header + Segmented Switcher
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isDesktop ? 'Analitik Kehadiran • ${controller.selectedSubject.value?.name ?? ""}' : 'Ringkasan Kehadiran (${overallRate.toStringAsFixed(0)}%)',
                        style: TextStyle(
                          fontSize: isDesktop ? 13.5 : 12.5,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${controller.listData.length} sesi tercatat • ${controller.listStudent.length} siswa',
                        style: TextStyle(fontSize: 10.5, color: _textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildChartTabButton(
                        label: 'Proporsi',
                        icon: Remix.pie_chart_2_line,
                        isSelected: mode == 0,
                        onTap: () => controller.selectedChartMode.value = 0,
                      ),
                      const SizedBox(width: 2),
                      _buildChartTabButton(
                        label: 'Tren Sesi',
                        icon: Remix.bar_chart_grouped_line,
                        isSelected: mode == 1,
                        onTap: () => controller.selectedChartMode.value = 1,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: isDesktop ? 14 : 10),

            // KPI Summary: 4-Column Inline Strip on Mobile, 4 Cards on Desktop
            if (!isDesktop)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildCompactMobileMetric(
                        'Hadir',
                        '$p',
                        totalValid > 0 ? '${((p / totalValid) * 100).round()}%' : '0%',
                        _colorPresent,
                      ),
                    ),
                    Container(width: 1, height: 26, color: _borderColor),
                    Expanded(
                      child: _buildCompactMobileMetric(
                        'Alpha',
                        '$a',
                        totalValid > 0 ? '${((a / totalValid) * 100).round()}%' : '0%',
                        _colorAbsent,
                      ),
                    ),
                    Container(width: 1, height: 26, color: _borderColor),
                    Expanded(
                      child: _buildCompactMobileMetric(
                        'Sakit',
                        '$s',
                        totalValid > 0 ? '${((s / totalValid) * 100).round()}%' : '0%',
                        _colorSick,
                      ),
                    ),
                    Container(width: 1, height: 26, color: _borderColor),
                    Expanded(
                      child: _buildCompactMobileMetric(
                        'Izin',
                        '$perm',
                        totalValid > 0 ? '${((perm / totalValid) * 100).round()}%' : '0%',
                        _colorPerm,
                      ),
                    ),
                  ],
                ),
              )
            else
              LayoutBuilder(
                builder: (context, kpiConstraints) {
                  final int cols = kpiConstraints.maxWidth >= 620 ? 4 : 2;
                  const double spacing = 10.0;
                  final double itemW = (kpiConstraints.maxWidth - (spacing * (cols - 1))) / cols;

                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      SizedBox(
                        width: itemW,
                        child: _buildKpiSummaryCard(
                          AppHelper.translate('present').toTitleCase(),
                          p,
                          totalValid,
                          _colorPresent,
                          Remix.checkbox_circle_line,
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _buildKpiSummaryCard(
                          AppHelper.translate('absent').toTitleCase(),
                          a,
                          totalValid,
                          _colorAbsent,
                          Remix.close_circle_line,
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _buildKpiSummaryCard(
                          AppHelper.translate('sick').toTitleCase(),
                          s,
                          totalValid,
                          _colorSick,
                          Remix.heart_pulse_line,
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _buildKpiSummaryCard(
                          AppHelper.translate('permission').toTitleCase(),
                          perm,
                          totalValid,
                          _colorPerm,
                          Remix.file_info_line,
                        ),
                      ),
                    ],
                  );
                },
              ),

            SizedBox(height: isDesktop ? 14 : 10),

            if (mode == 0) _buildInteractiveDonutView(p, a, s, perm, totalValid, overallRate, isDesktop: isDesktop) else _buildInteractiveSessionBarChart(isDesktop: isDesktop),
          ],
        ),
      );
    });
  }

  Widget _buildCompactMobileMetric(String label, String count, String subPct, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              count,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(width: 3),
            Text(
              subPct,
              style: TextStyle(fontSize: 9.5, color: _textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(fontSize: 9.5, color: _textSecondary, fontWeight: FontWeight.w500),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildChartTabButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11.5, color: isSelected ? _primarySoft : _textSecondary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? _primarySoft : _textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiSummaryCard(
    String title,
    int count,
    int total,
    Color color,
    IconData icon,
  ) {
    final double pct = total > 0 ? (count / total) * 100.0 : 0.0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '$count',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '(${pct.toStringAsFixed(0)}%)',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 10.5,
                          color: color,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w400,
                    fontSize: 10.5,
                    color: _textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveDonutView(
    int p,
    int a,
    int s,
    int perm,
    int totalValid,
    double overallRate, {
    required bool isDesktop,
  }) {
    final items = [
      (label: AppHelper.translate('present'), count: p, color: _colorPresent),
      (label: AppHelper.translate('absent'), count: a, color: _colorAbsent),
      (label: AppHelper.translate('sick'), count: s, color: _colorSick),
      (label: AppHelper.translate('permission'), count: perm, color: _colorPerm),
    ].where((e) => e.count > 0).toList();

    final double chartSize = isDesktop ? 96 : 68;
    final double centerRad = isDesktop ? 30 : 21;

    return Container(
      padding: EdgeInsets.all(isDesktop ? 14 : 10),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          SizedBox(
            height: chartSize,
            width: chartSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        if (!event.isInterestedForInteractions || response == null || response.touchedSection == null) {
                          controller.touchedPieIndex.value = -1;
                          return;
                        }
                        controller.touchedPieIndex.value = response.touchedSection!.touchedSectionIndex;
                      },
                    ),
                    borderData: FlBorderData(show: false),
                    sectionsSpace: 2,
                    centerSpaceRadius: centerRad,
                    sections: items.isEmpty
                        ? [
                            PieChartSectionData(
                              value: 1,
                              color: _colorNa,
                              radius: isDesktop ? 12 : 9,
                              showTitle: false,
                            ),
                          ]
                        : List.generate(items.length, (i) {
                            final isTouched = controller.touchedPieIndex.value == i;
                            return PieChartSectionData(
                              value: items[i].count.toDouble(),
                              color: items[i].color,
                              radius: isTouched ? (isDesktop ? 15 : 12) : (isDesktop ? 12 : 9),
                              showTitle: false,
                            );
                          }),
                  ),
                ),
                Text(
                  '${overallRate.toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: isDesktop ? 13.5 : 11.5,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: isDesktop ? 16 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLegendItem(AppHelper.translate('present'), p, totalValid, _colorPresent),
                const SizedBox(height: 3),
                _buildLegendItem(AppHelper.translate('absent'), a, totalValid, _colorAbsent),
                const SizedBox(height: 3),
                _buildLegendItem(AppHelper.translate('sick'), s, totalValid, _colorSick),
                const SizedBox(height: 3),
                _buildLegendItem(AppHelper.translate('permission'), perm, totalValid, _colorPerm),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveSessionBarChart({required bool isDesktop}) {
    final points = controller.sessionTrendPoints;
    if (points.isEmpty) return const SizedBox.shrink();

    final displayPoints = points.length > 14 ? points.sublist(points.length - 14) : points;
    final double maxStuds = math.max(1, controller.listStudent.length).toDouble();

    return Container(
      padding: EdgeInsets.fromLTRB(12, isDesktop ? 14 : 10, 12, 8),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.information_line, size: 12, color: _primarySoft),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Ketuk batang tanggal untuk melihat rincian siswa Alpha/Sakit/Izin',
                  style: TextStyle(fontSize: 10, color: _textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: isDesktop ? 145 : 110,
            child: BarChart(
              BarChartData(
                maxY: maxStuds,
                alignment: BarChartAlignment.spaceAround,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchCallback: (FlTouchEvent event, barTouchResponse) {
                    if (event is FlTapUpEvent && barTouchResponse != null && barTouchResponse.spot != null) {
                      final idx = barTouchResponse.spot!.touchedBarGroupIndex;
                      if (idx >= 0 && idx < displayPoints.length) {
                        final att = displayPoints[idx].attendance;
                        final realIdx = controller.listData.indexWhere((e) => e.id == att.id);
                        if (realIdx != -1) {
                          _showSessionOptions(att, realIdx);
                        }
                      }
                    }
                  },
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final pt = displayPoints[group.x];
                      return BarTooltipItem(
                        '${pt.dateLabel}\n',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                        children: [
                          TextSpan(
                            text: 'Hadir: ${pt.present} (${pt.presentRate.toStringAsFixed(0)}%)\nSakit: ${pt.sick} • Izin: ${pt.permission} • Alpha: ${pt.absent}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w400,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (val, meta) {
                        if (val == 0 || val == maxStuds || val == (maxStuds / 2).roundToDouble()) {
                          return Text(
                            '${val.toInt()}',
                            style: TextStyle(fontSize: 9, color: _textSecondary),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 20,
                      getTitlesWidget: (val, meta) {
                        final idx = val.toInt();
                        if (idx < 0 || idx >= displayPoints.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            displayPoints[idx].dateLabel,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                              color: _textSecondary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: _borderColor,
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(displayPoints.length, (i) {
                  final pt = displayPoints[i];
                  final double pVal = pt.present.toDouble();
                  final double sVal = pt.sick.toDouble();
                  final double permVal = pt.permission.toDouble();
                  final double aVal = pt.absent.toDouble();
                  final double totalRod = pVal + sVal + permVal + aVal;

                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: totalRod > 0 ? totalRod : 0.2,
                        width: displayPoints.length > 8 ? 11 : 15,
                        borderRadius: BorderRadius.circular(4),
                        rodStackItems: [
                          BarChartRodStackItem(0, pVal, _colorPresent),
                          BarChartRodStackItem(pVal, pVal + sVal, _colorSick),
                          BarChartRodStackItem(pVal + sVal, pVal + sVal + permVal, _colorPerm),
                          BarChartRodStackItem(
                            pVal + sVal + permVal,
                            totalRod,
                            _colorAbsent,
                          ),
                        ],
                        color: _colorPresent,
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, int value, int total, Color color) {
    final double percentage = total > 0 ? (value / total * 100) : 0;
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(
          '$value (${percentage.toStringAsFixed(0)}%)',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textPrimary),
        ),
      ],
    );
  }

  // ===========================================================================
  // INTERACTIVE SUBJECT SELECTOR + STUDENT FILTER / SEARCH BAR
  // ===========================================================================
  Widget _buildTopSubjectAndFilterBar(BuildContext context, {required bool isDesktop}) {
    return Obx(() {
      final selectedSubj = controller.selectedSubject.value;
      final range = controller.selectedDateRange.value;
      final dateText = range == null ? AppHelper.translate('all_dates') : "${AppHelper.dateFormat(timestamp: Timestamp.fromDate(range.start), format: 'd MMM')} - ${AppHelper.dateFormat(timestamp: Timestamp.fromDate(range.end), format: 'd MMM')}";

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (controller.subjects.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: controller.subjects.map((subj) {
                  final bool isSelected = selectedSubj?.id == subj.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: InkWell(
                      onTap: () {
                        if (!isSelected) {
                          controller.selectedSubject.value = subj;
                          controller.getAttendance();
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
                        decoration: BoxDecoration(
                          color: isSelected ? _primarySoft : (_isDark ? Colors.white.withOpacity(0.05) : _bgScaffold),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? _primarySoft : _borderColor,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Remix.book_open_line,
                              size: 13,
                              color: isSelected ? Colors.white : _textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              subj.name ?? 'Mapel',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                color: isSelected ? Colors.white : _textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildPillFilter(
                  icon: Remix.list_settings_line,
                  text: selectedSubj?.name ?? AppHelper.translate('select_subject'),
                  isPrimary: false,
                  onTap: _openSubjectPicker,
                ),
                const SizedBox(width: 8),
                _buildPillFilter(
                  icon: Remix.calendar_event_line,
                  text: dateText,
                  isPrimary: range != null,
                  onTap: () => _pickDateRange(context),
                ),
                if (isDesktop) ...[
                  const SizedBox(width: 8),
                  _buildPillFilter(
                    icon: Remix.add_line,
                    text: 'Tambah Sesi Absensi',
                    isPrimary: true,
                    onTap: () {
                      if (controller.selectedSubject.value == null) {
                        AppSnackbar.error(
                          context,
                          AppHelper.translate('please_select_subject_first'),
                        );
                        return;
                      }
                      controller.getToAdd(context);
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _buildStudentFilterAndSearchStrip() {
    return Obx(() {
      final String query = controller.studentSearchQuery.value;
      final String sort = controller.studentSortMode.value;
      final String f = controller.studentFilterMode.value;
      final int totalStudents = controller.listStudent.length;
      final int filteredCount = controller.filteredStudents.length;

      final String sortLabel = sort == 'lowest' ? '% Terendah' : (sort == 'highest' ? '% Tertinggi' : 'Nama A-Z');

      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 35,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => controller.studentSearchQuery.value = v,
                      style: TextStyle(fontSize: 12, color: _textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Cari nama siswa...',
                        hintStyle: TextStyle(fontSize: 11.5, color: _textSecondary),
                        prefixIcon: Icon(Remix.search_line, size: 14, color: _textSecondary),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Remix.close_circle_fill,
                                  size: 14,
                                  color: _textSecondary,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  controller.studentSearchQuery.value = '';
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: _cardBg,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: BorderSide(color: _borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: BorderSide(color: _borderColor),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    if (sort == 'name') {
                      controller.studentSortMode.value = 'lowest';
                    } else if (sort == 'lowest') {
                      controller.studentSortMode.value = 'highest';
                    } else {
                      controller.studentSortMode.value = 'name';
                    }
                  },
                  borderRadius: BorderRadius.circular(9),
                  child: Container(
                    height: 35,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.sort_asc, size: 13.5, color: _primarySoft),
                        const SizedBox(width: 5),
                        Text(
                          sortLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildStudentModeChip(
                    'all',
                    'Semua ($totalStudents)',
                    f == 'all',
                    _primarySoft,
                  ),
                  const SizedBox(width: 6),
                  _buildStudentModeChip(
                    'warning',
                    'Perlu Perhatian (<75% / Alpha)',
                    f == 'warning',
                    _colorAbsent,
                  ),
                  const SizedBox(width: 6),
                  _buildStudentModeChip(
                    'perfect',
                    'Hadir 100%',
                    f == 'perfect',
                    _colorPresent,
                  ),
                  if (query.isNotEmpty || f != 'all') ...[
                    const SizedBox(width: 8),
                    Text(
                      'Menampilkan $filteredCount siswa',
                      style: TextStyle(fontSize: 10.5, color: _textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildStudentModeChip(String key, String label, bool isSelected, Color color) {
    return InkWell(
      onTap: () => controller.studentFilterMode.value = key,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSelected ? color.withOpacity(0.4) : _borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? color : _textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildProgressCell(String studentId) {
    final double value = controller.getStudentAttendanceRate(studentId);
    final int percentageInt = (value * 100).round();

    Color color;
    if (value >= 0.75) {
      color = _colorPresent;
    } else if (value >= 0.5) {
      color = _colorSick;
    } else {
      color = _colorAbsent;
    }

    return Container(
      width: 56,
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              value: value,
              strokeWidth: 3.0,
              backgroundColor: _isDark ? Colors.grey[800] : const Color(0xFFF0F0F0),
              color: color,
              strokeCap: StrokeCap.round,
            ),
          ),
          Text(
            "$percentageInt%",
            style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w600, color: _textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCell(String value, Color color) {
    return Container(
      width: 40,
      alignment: Alignment.center,
      child: Text(
        value,
        style: TextStyle(fontWeight: FontWeight.w600, color: color, fontSize: 12),
      ),
    );
  }

  List<double> _getTrendData(String studentId) {
    if (controller.listData.isEmpty) return [0.0];

    final List<double> points = [];
    int totalSessions = 0;
    int presentCount = 0;

    for (int i = controller.listData.length - 1; i >= 0; i--) {
      totalSessions++;
      final raw = controller.listData[i].attendanceData?[studentId];
      final String status = raw is Map ? (raw['status'] ?? '').toString().toLowerCase() : (raw is String ? raw.toLowerCase() : '');
      if (status == 'present') {
        presentCount++;
      }
      points.add(presentCount / totalSessions);
    }

    return points;
  }

  Widget _buildTrendSparkline(String studentId, {double width = 80, double height = 24}) {
    final points = _getTrendData(studentId);
    final double lastValue = points.isNotEmpty ? points.last : 0.0;
    Color trendColor;
    if (lastValue >= 0.75) {
      trendColor = _colorPresent;
    } else if (lastValue >= 0.5) {
      trendColor = _colorSick;
    } else {
      trendColor = _colorAbsent;
    }

    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: CustomPaint(
        painter: _TrendLinePainter(
          dataPoints: points,
          color: trendColor,
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: _textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 12, color: _textPrimary, height: 1.4)),
        ),
      ],
    );
  }

  Widget _attStatusIcon(String status) {
    IconData icon;
    Color color;
    Color bgColor;
    switch (status.toLowerCase()) {
      case 'present':
        icon = Remix.check_line;
        color = _colorPresent;
        bgColor = _bgPresent;
        break;
      case 'absent':
      case 'alpha':
        icon = Remix.close_line;
        color = _colorAbsent;
        bgColor = _bgAbsent;
        break;
      case 'permission':
        icon = Remix.information_line;
        color = _colorPerm;
        bgColor = _bgPerm;
        break;
      case 'sick':
        icon = Remix.capsule_line;
        color = _colorSick;
        bgColor = _bgSick;
        break;
      default:
        icon = Remix.subtract_line;
        color = _colorNa;
        bgColor = _isDark ? Colors.grey[800]! : const Color(0xFFF5F5F5);
    }
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Icon(icon, size: 13, color: color),
    );
  }

  Widget _attStatusFullLabel(String status) {
    Color color;
    Color bg;
    String text;
    switch (status.toLowerCase()) {
      case 'present':
        color = _colorPresent;
        bg = _bgPresent;
        text = AppHelper.translate('present');
        break;
      case 'absent':
      case 'alpha':
        color = _colorAbsent;
        bg = _bgAbsent;
        text = AppHelper.translate('absent');
        break;
      case 'permission':
        color = _colorPerm;
        bg = _bgPerm;
        text = AppHelper.translate('permission');
        break;
      case 'sick':
        color = _colorSick;
        bg = _bgSick;
        text = AppHelper.translate('sick');
        break;
      default:
        color = _textSecondary;
        bg = _isDark ? Colors.grey[800]! : Colors.grey.shade100;
        text = '-';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: color, letterSpacing: 0.4),
      ),
    );
  }

  Widget _buildInfoLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: _textSecondary, letterSpacing: 0.8),
    );
  }

  Widget _buildSlotPills(SubjectAttendanceModel attendance) {
    final String slotsString = controller.formatSlots(attendance, context);
    if (slotsString.isEmpty) return Text("-", style: TextStyle(color: _textPrimary, fontSize: 12));
    final List<String> slots = slotsString.split(',').map((e) => e.trim()).toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: slots.map((slot) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _primarySoft.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            "${AppHelper.translate('slot')} $slot",
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _primarySoft),
          ),
        );
      }).toList(),
    );
  }

  void _confirmDelete(BuildContext context, String attendanceId) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          AppHelper.translate('delete_attendance'),
          style: TextStyle(color: _textPrimary, fontWeight: FontWeight.w600, fontSize: 16),
        ),
        content: Text(
          AppHelper.translate('delete_recap_desc'),
          style: TextStyle(color: _textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              AppHelper.translate('cancel'),
              style: TextStyle(fontWeight: FontWeight.w600, color: _textSecondary),
            ),
          ),
          DynamicButton(
            onTap: () {
              controller.deleteAttendance(context, attendanceId);
              Navigator.pop(dialogContext);
            },
            backgroundColor: _colorAbsent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            builder: (_) => Text(
              AppHelper.translate('delete'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  void exportToExcel() async {
    if (isExporting) return;
    setState(() => isExporting = true);

    try {
      final excel = excel_package.Excel.createExcel();
      final String defaultSheet = excel.getDefaultSheet()!;
      excel.rename(defaultSheet, 'Attendance');
      final excel_package.Sheet sheet = excel['Attendance'];

      final softBorder = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString("#D3D3D3"),
      );
      final headerBorder = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString("#A9A9A9"),
      );

      final metaStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        fontSize: 12,
        verticalAlign: excel_package.VerticalAlign.Center,
      );
      final titleStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        fontSize: 18,
        bold: true,
        verticalAlign: excel_package.VerticalAlign.Center,
      );
      final tableHeaderStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString("#E0E0E0"),
        topBorder: headerBorder,
        bottomBorder: headerBorder,
        leftBorder: headerBorder,
        rightBorder: headerBorder,
      );
      final dataStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        topBorder: softBorder,
        bottomBorder: softBorder,
        leftBorder: softBorder,
        rightBorder: softBorder,
      );

      final String subjectName = controller.selectedSubject.value?.name ?? 'Unknown';
      final String className = widget.classroom.name ?? '-';
      final String generatedTime = DateTime.now().toString().split('.')[0];

      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
        ..value = excel_package.TextCellValue('Rekap Absensi')
        ..cellStyle = titleStyle;
      sheet.setRowHeight(0, 30.0);
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1))
        ..value = excel_package.TextCellValue("${AppHelper.translate('class')}: $className")
        ..cellStyle = metaStyle;
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2))
        ..value = excel_package.TextCellValue("${AppHelper.translate('subject')}: $subjectName")
        ..cellStyle = metaStyle;
      sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3))
        ..value = excel_package.TextCellValue("Dicetak: $generatedTime")
        ..cellStyle = metaStyle;

      const int headerRowIndex = 5;
      final List<String> headers = ['No', AppHelper.translate('student_name').toTitleCase()];
      for (var attendance in controller.listData) {
        headers.add('${timestampToString(attendance.dateTime)}\n(${controller.formatSlots(attendance, context)})');
      }
      headers.addAll(['%', 'P', 'A', 'I', 'S']);

      sheet.setRowHeight(headerRowIndex, 35.0);
      for (var i = 0; i < headers.length; i++) {
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: headerRowIndex))
          ..value = excel_package.TextCellValue(headers[i])
          ..cellStyle = tableHeaderStyle;
      }

      int rowIndex = headerRowIndex + 1;
      for (int i = 0; i < controller.listStudent.length; i++) {
        final UserModel student = controller.listStudent[i];
        sheet.setRowHeight(rowIndex, 25.0);

        int countP = 0, countA = 0, countPe = 0, countS = 0;
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue((i + 1).toString())
          ..cellStyle = dataStyle;
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue(student.name ?? '')
          ..cellStyle = dataStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left);

        int colIndex = 2;
        for (var att in controller.listData) {
          final raw = att.attendanceData?[student.id];
          final String rawStatus = raw is Map ? (raw['status'] ?? '').toString() : (raw is String ? raw : '');
          String shortStatus = '-';
          switch (rawStatus.toLowerCase()) {
            case 'present':
              shortStatus = 'P';
              countP++;
              break;
            case 'absent':
            case 'alpha':
              shortStatus = 'A';
              countA++;
              break;
            case 'permission':
              shortStatus = 'I';
              countPe++;
              break;
            case 'sick':
              shortStatus = 'S';
              countS++;
              break;
          }
          sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex))
            ..value = excel_package.TextCellValue(shortStatus)
            ..cellStyle = dataStyle;
          colIndex++;
        }

        final double percent = controller.listData.isEmpty ? 0 : (countP / controller.listData.length);
        sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex))
          ..value = excel_package.TextCellValue("${(percent * 100).round()}%")
          ..cellStyle = dataStyle;
        colIndex++;

        final totals = [countP, countA, countPe, countS];
        for (int t = 0; t < totals.length; t++) {
          sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex + t, rowIndex: rowIndex))
            ..value = excel_package.IntCellValue(totals[t])
            ..cellStyle = dataStyle;
        }
        rowIndex++;
      }

      final fileBytes = excel.save();
      if (fileBytes != null) {
        final String fileName = 'Attendance_${controller.selectedSubject.value?.name ?? "Export"}_${DateTime.now().millisecondsSinceEpoch}';
        final Uint8List uint8list = Uint8List.fromList(fileBytes);
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: fileName,
            bytes: uint8list,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        } else {
          await FileSaver.instance.saveAs(
            name: fileName,
            bytes: uint8list,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        }
        AppSnackbar.success(context, AppHelper.translate('save'));
      }
    } catch (e) {
      debugPrint("Export Error: $e");
      AppSnackbar.error(context, "Gagal export");
    } finally {
      setState(() => isExporting = false);
    }
  }

  String timestampToString(Timestamp? timestamp) {
    return AppHelper.dateFormat(timestamp: timestamp ?? Timestamp.now(), format: 'd MMM');
  }

  Widget _buildPillFilter({
    required IconData icon,
    required String text,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: isPrimary ? _primarySoft.withOpacity(0.1) : (_isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04)),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isPrimary ? _primarySoft.withOpacity(0.32) : _borderColor,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: isPrimary ? _primarySoft : _textPrimary),
              const SizedBox(width: 6),
              Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  color: isPrimary ? _primarySoft : _textPrimary,
                ),
              ),
              if (!isPrimary) ...[
                const SizedBox(width: 4),
                Icon(Remix.arrow_down_s_line, size: 14, color: _textSecondary),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // DESKTOP DATA GRID (Explicitly wrapped in Obx inside ResponsiveBuilder)
  // ===========================================================================
  Widget _buildModernDataGrid(BoxConstraints constraints) {
    return Obx(() {
      // Explicitly subscribe to all filter/search/sort Rx variables inside Obx
      final _ = controller.studentSearchQuery.value;
      final __ = controller.studentFilterMode.value;
      final ___ = controller.studentSortMode.value;
      final ____ = controller.listData.length;
      final _____ = controller.listStudent.length;

      final students = controller.filteredStudents;
      final double minNeededWidth = 532 + (controller.listData.length * 70);
      final double targetWidth = math.max(constraints.maxWidth, minNeededWidth);

      return Container(
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: targetWidth,
              child: Column(
                children: [
                  // HEADER ROW
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: _isDark ? Colors.white.withOpacity(0.02) : Colors.black.withOpacity(0.02),
                      border: Border(bottom: BorderSide(color: _borderColor)),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 40,
                          child: Center(
                            child: Text(
                              '#',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSecondary),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 180,
                          child: Text(
                            AppHelper.translate('student_name').toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: _textSecondary,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 56,
                          child: Center(
                            child: Text(
                              '%',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSecondary),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 40,
                          child: Center(child: Icon(Remix.check_line, size: 14, color: _colorPresent)),
                        ),
                        SizedBox(
                          width: 40,
                          child: Center(child: Icon(Remix.close_line, size: 14, color: _colorAbsent)),
                        ),
                        SizedBox(
                          width: 40,
                          child: Center(child: Icon(Remix.information_line, size: 14, color: _colorPerm)),
                        ),
                        SizedBox(
                          width: 40,
                          child: Center(child: Icon(Remix.capsule_line, size: 14, color: _colorSick)),
                        ),
                        SizedBox(
                          width: 80,
                          child: Center(
                            child: Text(
                              AppHelper.translate("trend_label"),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ),
                        ...controller.listData.asMap().entries.map<Widget>((entry) {
                          final slots = controller.formatSlots(entry.value, context);
                          return SizedBox(
                            width: 70,
                            child: InkWell(
                              onTap: () => _showSessionOptions(entry.value, entry.key),
                              borderRadius: BorderRadius.circular(8),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    timestampToString(entry.value.dateTime),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: _primarySoft,
                                    ),
                                  ),
                                  if (slots.isNotEmpty)
                                    Text(
                                      'Slot $slots',
                                      style: TextStyle(fontSize: 9, color: _textSecondary),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  // BODY ROWS
                  if (students.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Text(
                        'Tidak ada siswa yang sesuai dengan pencarian/filter.',
                        style: TextStyle(fontSize: 12, color: _textSecondary),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: students.length,
                      separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
                      itemBuilder: (context, index) {
                        final student = students[index];
                        return Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 40,
                                child: Center(
                                  child: Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: _textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 180,
                                child: Text(
                                  student.name ?? '',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                    color: _textPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              _buildProgressCell(student.id ?? ''),
                              _buildStatCell(
                                controller.getTotalAttendance(status: 'present', studentId: student.id ?? ''),
                                _colorPresent,
                              ),
                              _buildStatCell(
                                controller.getTotalAttendance(status: 'absent', studentId: student.id ?? ''),
                                _colorAbsent,
                              ),
                              _buildStatCell(
                                controller.getTotalAttendance(status: 'permission', studentId: student.id ?? ''),
                                _colorPerm,
                              ),
                              _buildStatCell(
                                controller.getTotalAttendance(status: 'sick', studentId: student.id ?? ''),
                                _colorSick,
                              ),
                              _buildTrendSparkline(student.id ?? ''),
                              ...controller.listData.map<Widget>((attendance) {
                                final raw = attendance.attendanceData?[student.id];
                                final String status = raw is Map ? (raw['status'] ?? '').toString() : (raw is String ? raw : '');
                                return SizedBox(
                                  width: 70,
                                  child: Center(
                                    child: InkWell(
                                      onTap: () => viewAttDetails(attendance: attendance, student: student),
                                      borderRadius: BorderRadius.circular(8),
                                      child: _attStatusIcon(status),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildMobileSessionList() {
    return Obx(() {
      if (controller.listData.isEmpty) return const SizedBox.shrink();

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: controller.listData.asMap().entries.map((entry) {
            final index = entry.key;
            final attendance = entry.value;
            final slots = controller.formatSlots(attendance, context);
            return Padding(
              padding: const EdgeInsets.only(right: 7),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _showSessionOptions(attendance, index),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _primarySoft.withOpacity(0.22), width: 1),
                    ),
                    child: Row(
                      children: [
                        Icon(Remix.calendar_event_line, size: 12, color: _primarySoft),
                        const SizedBox(width: 5),
                        Text(
                          slots.isNotEmpty ? '${timestampToString(attendance.dateTime)} (Slot $slots)' : timestampToString(attendance.dateTime),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _primarySoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      );
    });
  }

  // ===========================================================================
  // MOBILE STUDENT LIST (Explicitly wrapped in Obx inside ResponsiveBuilder)
  // ===========================================================================
  Widget _buildMobileStudentList() {
    return Obx(() {
      // Explicitly subscribe to all filter/search/sort Rx variables inside Obx
      final _ = controller.studentSearchQuery.value;
      final __ = controller.studentFilterMode.value;
      final ___ = controller.studentSortMode.value;
      final ____ = controller.listData.length;
      final _____ = controller.listStudent.length;

      final students = controller.filteredStudents;
      if (students.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Center(
            child: Text(
              'Tidak ada siswa yang sesuai dengan pencarian/filter.',
              style: TextStyle(fontSize: 12, color: _textSecondary),
            ),
          ),
        );
      }

      return ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: students.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final student = students[index];
          final sid = student.id ?? '';
          final pCount = controller.getTotalAttendance(status: 'present', studentId: sid);
          final aCount = controller.getTotalAttendance(status: 'absent', studentId: sid);
          final sCount = controller.getTotalAttendance(status: 'sick', studentId: sid);
          final iCount = controller.getTotalAttendance(status: 'permission', studentId: sid);

          return Container(
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: _primarySoft.withOpacity(0.1),
                        child: Text(
                          '${index + 1}',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 10.5,
                            color: _primarySoft,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              student.name ?? '',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: _textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                _buildMiniInlineBadge('H:$pCount', _colorPresent),
                                const SizedBox(width: 4),
                                _buildMiniInlineBadge('A:$aCount', _colorAbsent),
                                const SizedBox(width: 4),
                                _buildMiniInlineBadge('S:$sCount', _colorSick),
                                const SizedBox(width: 4),
                                _buildMiniInlineBadge('I:$iCount', _colorPerm),
                                const SizedBox(width: 6),
                                _buildTrendSparkline(sid, width: 42, height: 12),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildProgressCell(sid),
                    ],
                  ),
                ),
                Divider(height: 1, color: _borderColor),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: _isDark ? Colors.white.withOpacity(0.01) : const Color(0xFFFAFAFA),
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: controller.listData.map((attendance) {
                        final raw = attendance.attendanceData?[student.id];
                        final String status = raw is Map ? (raw['status'] ?? '').toString() : (raw is String ? raw : '');
                        return Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: InkWell(
                            onTap: () => viewAttDetails(attendance: attendance, student: student),
                            borderRadius: BorderRadius.circular(7),
                            child: Column(
                              children: [
                                Text(
                                  timestampToString(attendance.dateTime),
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w500,
                                    color: _textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                _attStatusIcon(status),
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
      );
    });
  }

  Widget _buildMiniInlineBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  Widget _buildMobileTabletLayout(BuildContext context, {required bool isTablet}) {
    final double horizontalPadding = isTablet ? 24.0 : 14.0;

    return Obx(() {
      final isLoading = controller.isLoading.value || controller.gettingStudent.value;
      final isEmpty = controller.listData.isEmpty;

      return ListView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 12),
        children: [
          _buildTopSubjectAndFilterBar(context, isDesktop: false),
          const SizedBox(height: 12),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: Center(child: LoadingAnimationWidget()),
            )
          else if (isEmpty)
            _buildEmptyState()
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInteractiveAnalyticsSection(context, isDesktop: false),
                const SizedBox(height: 10),
                _buildMobileSessionList(),
                const SizedBox(height: 10),
                _buildStudentFilterAndSearchStrip(),
                const SizedBox(height: 10),
                _buildMobileStudentList(),
                SizedBox(height: MediaQuery.of(context).padding.bottom + 80),
              ],
            ),
        ],
      );
    });
  }

  Widget _buildDesktopLayout(BuildContext context, BoxConstraints constraints) {
    return Obx(() {
      final isLoading = controller.isLoading.value || controller.gettingStudent.value;
      final isEmpty = controller.listData.isEmpty;

      return Align(
        alignment: Alignment.topCenter,
        child: ListView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            _buildTopSubjectAndFilterBar(context, isDesktop: true),
            const SizedBox(height: 18),
            if (isLoading)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: LoadingAnimationWidget()),
              )
            else if (isEmpty)
              _buildEmptyState()
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInteractiveAnalyticsSection(context, isDesktop: true),
                  const SizedBox(height: 18),
                  _buildStudentFilterAndSearchStrip(),
                  const SizedBox(height: 14),
                  _buildModernDataGrid(constraints),
                  SizedBox(height: MediaQuery.of(context).padding.bottom + 80),
                ],
              ),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final scaffoldBg = _isDark ? Theme.of(context).scaffoldBackgroundColor : _bgScaffold;

    return Obx(
      () => Scaffold(
        backgroundColor: scaffoldBg,
        floatingActionButton: !isDesktop
            ? SlideTransition(
                position: _fabAnimation,
                child: FloatingActionButton.extended(
                  onPressed: () {
                    if (controller.selectedSubject.value == null) {
                      AppSnackbar.error(context, AppHelper.translate('please_select_subject_first'));
                      return;
                    }
                    controller.getToAdd(context);
                  },
                  backgroundColor: _primarySoft,
                  elevation: 3,
                  icon: const Icon(Remix.add_line, color: Colors.white, size: 20),
                  label: const Text(
                    'Sesi Baru',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
                ),
              )
            : null,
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
            '${AppHelper.translate('attendance_record')} • ${widget.classroom.name ?? ""}',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          actions: [
            if (controller.listData.isNotEmpty)
              IconButton(
                onPressed: exportToExcel,
                icon: isExporting ? const SizedBox(width: 16, height: 16, child: LoadingAnimationWidget()) : const Icon(Remix.file_excel_2_line, size: 18),
                tooltip: AppHelper.translate('export_excel'),
                splashRadius: 20,
              ),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  if (isDesktop && !_isDark) BoxShadow(color: _accentGlow, blurRadius: 36, spreadRadius: -5, offset: const Offset(0, 10)),
                ],
                border: Border.all(
                  color: _isDark ? Colors.white.withOpacity(0.05) : _borderColor,
                  width: 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: ResponsiveBuilder(
                  mobileBuilder: (context, constraints) => _buildMobileTabletLayout(context, isTablet: false),
                  tabletBuilder: (context, constraints) => _buildMobileTabletLayout(context, isTablet: true),
                  desktopBuilder: (context, constraints) => _buildDesktopLayout(context, constraints),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withOpacity(0.28), color.withOpacity(0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    canvas.drawPath(fillPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
