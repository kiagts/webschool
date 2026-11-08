import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_permission_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/custom_attendance_recap_controller.dart';
import 'custom_attendance_permission_form_screen.dart';

class CustomAttendanceRecapScreen extends StatefulWidget {
  final CustomAttendanceSessionModel? initialSession;
  final DateTime? initialDate;

  const CustomAttendanceRecapScreen({
    super.key,
    this.initialSession,
    this.initialDate,
  });

  @override
  State<CustomAttendanceRecapScreen> createState() => _CustomAttendanceRecapScreenState();
}

class _CustomAttendanceRecapScreenState extends State<CustomAttendanceRecapScreen> {
  late CustomAttendanceRecapController controller;

  /// Smart View Toggle (layaknya di InstitutionAttendanceRecapScreen):
  /// `true` = Tampilkan badge perizinan & slot jam pelajaran di bawah baris siswa, `false` = Mode Ringkas
  final RxBool _showInlineSlots = true.obs;

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorAbsent = const Color(0xFFF43F5E);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorLate = const Color(0xFFF97316);
  final Color _colorMenstruation = const Color(0xFFEC4899);
  final Color _colorDispensation = const Color(0xFF8B5CF6);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.50);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CustomAttendanceRecapController(
        context: context,
        initialSession: widget.initialSession,
        initialDate: widget.initialDate,
      ),
    );
  }

  @override
  void dispose() {
    if (Get.isRegistered<CustomAttendanceRecapController>()) {
      Get.delete<CustomAttendanceRecapController>();
    }
    super.dispose();
  }

  String _scheduleTypeOf(CustomAttendanceSessionModel s) {
    if (s.isRecurring || s.scheduleType == 'recurring') return 'recurring';
    if (s.isDateRange) return 'date_range';
    return 'single';
  }

  String _scheduleBadgeLabel(CustomAttendanceSessionModel s) {
    switch (_scheduleTypeOf(s)) {
      case 'recurring':
        return AppHelper.translate('recurring_short');
      case 'date_range':
        return AppHelper.translate('date_range');
      default:
        return AppHelper.translate('one_time_date');
    }
  }

  String _formatStatusLabel(String status, {bool isDispensation = false}) {
    if (isDispensation || status == 'dispensation') {
      return AppHelper.translate('dispensation');
    }
    if (status == 'menstruation') return AppHelper.translate('menstruation_short');
    if (status == 'late_and_early') return AppHelper.translate('late_and_early');
    return AppHelper.translate(status);
  }

  Future<void> _openPermissionFormScreen({
    String? preselectedStudentId,
    CustomAttendancePermissionModel? existingPermission,
  }) async {
    final res = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CustomAttendancePermissionFormScreen(
          initialSession: controller.selectedSession.value,
          initialClassId: controller.selectedClass.value?.id,
          initialDate: controller.selectedDate.value,
          preselectedStudentId: preselectedStudentId,
          existingPermission: existingPermission,
        ),
      ),
    );
    if (res == true) {
      await controller.refreshAfterPermissionForm();
    }
  }

  Future<void> _pickDate(BuildContext context) async {
    final session = controller.selectedSession.value;
    if (session != null && (_scheduleTypeOf(session) == 'single')) {
      controller.changeDate(session.date.toDate());
      return;
    }

    final now = DateTime.now();
    DateTime firstDate = DateTime(now.year - 1, now.month, now.day);
    DateTime lastDate = now.add(const Duration(days: 365));
    DateTime initialDate = controller.selectedDate.value;

    if (session != null && session.isDateRange && session.endDate != null) {
      final s = session.date.toDate();
      final e = session.endDate!.toDate();
      firstDate = DateTime(s.year, s.month, s.day);
      lastDate = DateTime(e.year, e.month, e.day);
      if (initialDate.isBefore(firstDate)) initialDate = firstDate;
      if (initialDate.isAfter(lastDate)) initialDate = lastDate;
    }

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      controller.changeDate(picked);
    }
  }

  void _showSessionCategorizedBottomSheet() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.84,
          ),
          child: Obx(() {
            final schedFilter = controller.selectedScheduleType.value;
            final catFilter = controller.selectedCategoryFilter.value;
            final currentSession = controller.selectedSession.value;

            final recurringList = controller.recurringSessions;
            final singleList = controller.singleDateSessions;
            final rangeList = controller.dateRangeSessions;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(top: 14, bottom: 14),
                    decoration: BoxDecoration(
                      color: _borderColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate(
                                'select_event_and_schedule_category',
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: _textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppHelper.translate(
                                'categorized_by_recurring_single_date_range',
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                color: _textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Icon(
                            Remix.close_line,
                            color: _textSecondary,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Filter Tipe Jadwal (Semua | Rutin | Satu Tanggal | Rentang Tanggal)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildSheetFilterChip(
                          label: "${AppHelper.translate('all_schedules')} (${controller.allSessions.length})",
                          icon: Remix.apps_2_line,
                          active: schedFilter == 'all',
                          onTap: () => controller.setScheduleTypeFilter('all'),
                        ),
                        const SizedBox(width: 6),
                        _buildSheetFilterChip(
                          label: "${AppHelper.translate('recurring_short')} (${recurringList.length})",
                          icon: Remix.repeat_line,
                          active: schedFilter == 'recurring',
                          onTap: () => controller.setScheduleTypeFilter('recurring'),
                        ),
                        const SizedBox(width: 6),
                        _buildSheetFilterChip(
                          label: "${AppHelper.translate('one_time_date')} (${singleList.length})",
                          icon: Remix.calendar_event_line,
                          active: schedFilter == 'single',
                          onTap: () => controller.setScheduleTypeFilter('single'),
                        ),
                        const SizedBox(width: 6),
                        _buildSheetFilterChip(
                          label: "${AppHelper.translate('date_range')} (${rangeList.length})",
                          icon: Remix.calendar_2_line,
                          active: schedFilter == 'date_range',
                          onTap: () => controller.setScheduleTypeFilter('date_range'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Filter Kategori Kegiatan
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildSheetFilterChip(
                          label: AppHelper.translate("all"),
                          active: catFilter == 'all',
                          onTap: () => controller.setCategoryFilter('all'),
                        ),
                        const SizedBox(width: 6),
                        _buildSheetFilterChip(
                          label: AppHelper.translate("prayer_worship"),
                          active: catFilter == 'prayer',
                          onTap: () => controller.setCategoryFilter('prayer'),
                        ),
                        const SizedBox(width: 6),
                        _buildSheetFilterChip(
                          label: AppHelper.translate("daily_habit_routine"),
                          active: catFilter == 'routine',
                          onTap: () => controller.setCategoryFilter('routine'),
                        ),
                        const SizedBox(width: 6),
                        _buildSheetFilterChip(
                          label: AppHelper.translate("extracurricular_club"),
                          active: catFilter == 'extracurricular',
                          onTap: () => controller.setCategoryFilter('extracurricular'),
                        ),
                        const SizedBox(width: 6),
                        _buildSheetFilterChip(
                          label: AppHelper.translate("special_event_seminar"),
                          active: catFilter == 'event',
                          onTap: () => controller.setCategoryFilter('event'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: _borderColor),

                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (schedFilter == 'all' || schedFilter == 'recurring') ...[
                        _buildCategorySectionHeader(
                          title: AppHelper.translate('recurring_schedule'),
                          count: recurringList.length,
                          icon: Remix.repeat_line,
                          color: _primarySoft,
                        ),
                        if (recurringList.isEmpty)
                          _buildEmptyCategoryHint(
                            AppHelper.translate('no_recurring_events'),
                          )
                        else
                          ...recurringList.map(
                            (s) => _buildSessionPickerTile(
                              ctx,
                              s,
                              currentSession?.id == s.id,
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                      if (schedFilter == 'all' || schedFilter == 'single') ...[
                        _buildCategorySectionHeader(
                          title: AppHelper.translate('one_time_date'),
                          count: singleList.length,
                          icon: Remix.calendar_event_line,
                          color: _colorPresent,
                        ),
                        if (singleList.isEmpty)
                          _buildEmptyCategoryHint(
                            AppHelper.translate('no_single_date_events'),
                          )
                        else
                          ...singleList.map(
                            (s) => _buildSessionPickerTile(
                              ctx,
                              s,
                              currentSession?.id == s.id,
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                      if (schedFilter == 'all' || schedFilter == 'date_range') ...[
                        _buildCategorySectionHeader(
                          title: AppHelper.translate('date_range'),
                          count: rangeList.length,
                          icon: Remix.calendar_2_line,
                          color: _colorPerm,
                        ),
                        if (rangeList.isEmpty)
                          _buildEmptyCategoryHint(
                            AppHelper.translate('no_date_range_events'),
                          )
                        else
                          ...rangeList.map(
                            (s) => _buildSessionPickerTile(
                              ctx,
                              s,
                              currentSession?.id == s.id,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildCategorySectionHeader({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            "$title ($count)",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCategoryHint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          color: _textSecondary,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }

  Widget _buildSessionPickerTile(
    BuildContext ctx,
    CustomAttendanceSessionModel s,
    bool selected,
  ) {
    Color badgeColor = _primarySoft;
    if (_scheduleTypeOf(s) == 'single') {
      badgeColor = _colorPresent;
    } else if (_scheduleTypeOf(s) == 'date_range') {
      badgeColor = _colorPerm;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () {
          Navigator.pop(ctx);
          controller.changeSession(s);
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? _primarySoft.withOpacity(0.08) : _scaffoldBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? _primarySoft.withOpacity(0.45) : _borderColor,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: badgeColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  s.category == 'prayer' ? Remix.sparkling_line : (s.isRecurring ? Remix.repeat_line : (s.isDateRange ? Remix.calendar_2_line : Remix.calendar_event_line)),
                  size: 16,
                  color: badgeColor,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.title,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: selected ? _primarySoft : _textPrimary,
                            ),
                          ),
                        ),
                        if (s.enableMenstruationPermit || s.category == 'prayer') ...[
                          Container(
                            margin: const EdgeInsets.only(right: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: _colorMenstruation.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              AppHelper.translate('menstruation_leave'),
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: _colorMenstruation,
                              ),
                            ),
                          ),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            _scheduleBadgeLabel(s),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: badgeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      "${s.formattedScheduleLabel} • ${s.startTime} - ${s.endTime}",
                      style: TextStyle(fontSize: 10.5, color: _textSecondary),
                    ),
                  ],
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                Icon(Remix.check_line, size: 16, color: _primarySoft),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSheetFilterChip({
    required String label,
    IconData? icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? _textPrimary : _scaffoldBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? _textPrimary : _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: active ? _cardBg : _textSecondary),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: active ? _cardBg : _textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditStatusBottomSheet(
    String studentId,
    CustomAttendanceStudentDetail detail,
  ) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (ctx) => _CustomEditStatusBottomSheet(
        studentId: studentId,
        detail: detail,
        controller: controller,
      ),
    );
  }

  /// Menampilkan Bottom Sheet Manajemen Perizinan Siswa (Subcollection `custom_attendances/{sessionId}/permissions` & Izin Sekolah)
  void _showPermissionManagerBottomSheet({String? preselectedStudentId}) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (ctx) => _CustomPermissionManagerBottomSheet(
        controller: controller,
        preselectedStudentId: preselectedStudentId,
        onOpenFullForm: () {
          Navigator.pop(ctx);
          _openPermissionFormScreen(preselectedStudentId: preselectedStudentId);
        },
      ),
    );
  }

  void _showSyncOptionsBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('sync_options'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.translate('select_sync_method'),
                style: TextStyle(color: _textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 18),
              _buildSyncOptionTile(
                title: AppHelper.translate('soft_sync'),
                subtitle: AppHelper.translate('soft_sync_desc'),
                icon: Remix.refresh_line,
                color: _primarySoft,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(
                    isFinal: false,
                    isHardSync: false,
                  );
                },
              ),
              const SizedBox(height: 10),
              _buildSyncOptionTile(
                title: AppHelper.translate('hard_sync'),
                subtitle: AppHelper.translate('hard_sync_desc'),
                icon: Remix.refresh_fill,
                color: _colorAbsent,
                onTap: () {
                  Navigator.pop(ctx);
                  controller.compileAndSaveRecap(
                    isFinal: false,
                    isHardSync: true,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSyncOptionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: _textSecondary, fontSize: 11),
                  ),
                ],
              ),
            ),
            Icon(Remix.arrow_right_s_line, size: 18, color: _textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildRecapVisualAnalyticsCard(CustomAttendanceRecapModel? recap) {
    final int total = recap?.totalStudents ?? controller.classStudentsList.length;
    final int present = recap?.presentCount ?? 0;
    final int lateCount = recap?.lateCount ?? 0;
    final int earlyCount = recap?.earlyCount ?? 0;
    final int permit = recap?.permitCount ?? 0;
    final int sick = recap?.sickCount ?? 0;
    final int menstruation = recap?.menstruationCount ?? 0;
    final int absent = recap?.absentCount ?? 0;

    final int effectivePresent = present + lateCount + earlyCount;
    final int rate = total > 0 ? ((effectivePresent / total) * 100).clamp(0, 100).round() : 0;

    final activeSession = controller.selectedSession.value;
    final bool showMenstruation = controller.isMenstruationPermitEnabledForCurrentSession || menstruation > 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(72, 72),
                      painter: _CustomRecapDonutChartPainter(
                        presentCount: present,
                        lateEarlyCount: lateCount + earlyCount,
                        permSickCount: permit + sick,
                        menstruationCount: menstruation,
                        absentCount: absent,
                        presentColor: _colorPresent,
                        lateColor: _colorLate,
                        permColor: _colorPerm,
                        menstruationColor: _colorMenstruation,
                        absentColor: _colorAbsent,
                        isDark: _isDark,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "$rate%",
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: _textPrimary,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          AppHelper.translate('present'),
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (activeSession != null) ...[
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _scheduleBadgeLabel(activeSession),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: _primarySoft,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              "${activeSession.startTime} - ${activeSession.endTime} • ${activeSession.formattedScheduleLabel}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: _textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        _buildMiniLegendMetric(
                          AppHelper.translate('present'),
                          present,
                          _colorPresent,
                        ),
                        _buildMiniLegendMetric(
                          AppHelper.translate('late_or_early'),
                          lateCount + earlyCount,
                          _colorLate,
                        ),
                        _buildMiniLegendMetric(
                          AppHelper.translate('permit_or_sick'),
                          permit + sick,
                          _colorPerm,
                        ),
                        if (showMenstruation)
                          _buildMiniLegendMetric(
                            AppHelper.translate('menstruation_short'),
                            menstruation,
                            _colorMenstruation,
                          ),
                        _buildMiniLegendMetric(
                          AppHelper.translate('absent'),
                          absent,
                          _colorAbsent,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Filter Chips Kehadiran & Bentuk Izin
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Obx(() {
              final r = controller.currentRecap.value;
              final permStats = controller.permissionStatsSummary;
              final lateAndEarlyCount = r?.lateAndEarlyCount ?? (r?.attendanceData.values.where((d) => d.finalStatus == 'late_and_early').length ?? 0);
              final menstruationCount = permStats.menstruationCount;
              final dispensationCount = permStats.dispensationCount;
              final enableMenstruation = controller.isMenstruationPermitEnabledForCurrentSession || menstruationCount > 0;

              final filterItems = [
                (
                  'present',
                  AppHelper.translate('present'),
                  r?.presentCount ?? 0,
                  _colorPresent,
                ),
                (
                  'late',
                  AppHelper.translate('late'),
                  r?.lateCount ?? 0,
                  _colorLate,
                ),
                (
                  'early',
                  AppHelper.translate('early_leave'),
                  r?.earlyCount ?? 0,
                  Colors.blue,
                ),
                (
                  'late_and_early',
                  AppHelper.translate('late_and_early'),
                  lateAndEarlyCount,
                  Colors.deepOrange,
                ),
                if (enableMenstruation)
                  (
                    'menstruation',
                    AppHelper.translate('menstruation_short'),
                    menstruationCount,
                    _colorMenstruation,
                  ),
                (
                  'dispensation',
                  AppHelper.translate('dispensation'),
                  dispensationCount,
                  _colorDispensation,
                ),
                (
                  'permission',
                  AppHelper.translate('permission'),
                  permStats.regularPermitCount,
                  _colorPerm,
                ),
                (
                  'sick',
                  AppHelper.translate('sick'),
                  permStats.sickCount,
                  _colorSick,
                ),
                (
                  'absent',
                  AppHelper.translate('absent'),
                  r?.absentCount ?? 0,
                  _colorAbsent,
                ),
              ];

              return Row(
                children: filterItems.map((item) {
                  final bool isSelected = controller.activeFilters.contains(item.$1);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => controller.toggleFilter(item.$1),
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? _textPrimary : _cardBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected ? _textPrimary : _borderColor,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: item.$4,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              "${item.$2} (${item.$3})",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                color: isSelected ? _cardBg : _textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            }),
          ),

          const SizedBox(height: 14),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 12),

          // --- SEKSI STATISTIK PERIZINAN & STATISTIK BENTUK IZIN + TOMBOL TAMBAH IZIN (PETUGAS / ADMIN / PRINCIPAL) ---
          _buildPermissionBreakdownStatsSection(),
        ],
      ),
    );
  }

  /// Panel Statistik Perizinan & Statistik Bentuk Izin (Izin Haid, Dispensasi, Izin, Sakit, serta Sumber Izin)
  Widget _buildPermissionBreakdownStatsSection() {
    return Obx(() {
      final stats = controller.permissionStatsSummary;
      final bool isPrayer = controller.isMenstruationPermitEnabledForCurrentSession || stats.menstruationCount > 0;
      final bool canManage = controller.canManageCurrentSession;

      final formTypes = [
        if (isPrayer)
          (
            key: 'menstruation',
            label: AppHelper.translate('menstruation_leave'),
            count: stats.menstruationCount,
            color: _colorMenstruation,
            icon: Remix.heart_pulse_line,
          ),
        (
          key: 'dispensation',
          label: AppHelper.translate('dispensation'),
          count: stats.dispensationCount,
          color: _colorDispensation,
          icon: Remix.award_line,
        ),
        (
          key: 'permission',
          label: AppHelper.translate('permission'),
          count: stats.regularPermitCount,
          color: _colorPerm,
          icon: Remix.mail_check_line,
        ),
        (
          key: 'sick',
          label: AppHelper.translate('sick'),
          count: stats.sickCount,
          color: _colorSick,
          icon: Remix.hospital_line,
        ),
      ];

      return Container(
        padding: const EdgeInsets.all(12),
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
                Icon(
                  isPrayer ? Remix.heart_pulse_line : Remix.pie_chart_2_line,
                  size: 15,
                  color: isPrayer ? _colorMenstruation : _primarySoft,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    AppHelper.translate('permission_and_form_statistics_title'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "${AppHelper.translate('total_permissions_label')}: ${stats.totalPermissions} (${stats.permissionRatePct.toStringAsFixed(0)}%)",
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _primarySoft,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Progress Bar Proporsi Bentuk Izin
            if (stats.totalPermissions > 0) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 6,
                  child: Row(
                    children: formTypes.where((f) => f.count > 0).map((f) {
                      return Expanded(
                        flex: f.count,
                        child: Container(color: f.color),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 9),
            ],

            // Statistik Bentuk Izin (Izin Haid, Dispensasi, Izin, Sakit)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: formTypes.map((item) {
                final int pct = stats.totalPermissions > 0 ? ((item.count / stats.totalPermissions) * 100).round() : 0;
                return InkWell(
                  onTap: () => controller.toggleFilter(item.key),
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: item.color.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: item.color.withOpacity(0.28)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(item.icon, size: 12, color: item.color),
                        const SizedBox(width: 5),
                        Text(
                          "${item.label}: ${item.count}",
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _textPrimary,
                          ),
                        ),
                        if (stats.totalPermissions > 0) ...[
                          const SizedBox(width: 4),
                          Text(
                            "($pct%)",
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: item.color,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),

            // Baris Sumber Perizinan & Tombol Tambah Izin untuk Petugas Absen / Admin / Principal
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      Text(
                        "${AppHelper.translate('custom_activity_permission_source')}: ${stats.customSourceCount}",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      Text(
                        "${AppHelper.translate('school_permission_source')}: ${stats.institutionSourceCount}",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () => _showPermissionManagerBottomSheet(),
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.file_list_3_line, size: 12, color: _primarySoft),
                        const SizedBox(width: 4),
                        Text(
                          AppHelper.translate('view_permission_details'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _primarySoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (canManage) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => _openPermissionFormScreen(),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                      decoration: BoxDecoration(
                        color: isPrayer ? _colorMenstruation : _primarySoft,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Remix.add_line, size: 12, color: Colors.white),
                          const SizedBox(width: 3),
                          Text(
                            isPrayer ? AppHelper.translate('add_permission_or_menstruation_btn') : AppHelper.translate('add_permission_btn'),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _buildMiniLegendMetric(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          "$label: $count",
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _textPrimary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: _textPrimary),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Obx(() {
          final isFinalized = controller.currentRecap.value?.isFinalized ?? false;
          final hasData = controller.currentRecap.value != null;
          final clsName = controller.selectedClass.value?.name;
          final sessionTitle = controller.selectedSession.value?.title;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  sessionTitle != null ? "${AppHelper.translate('custom_attendance_recap')} • $sessionTitle${clsName != null ? ' ($clsName)' : ''}" : AppHelper.translate('custom_attendance_recap'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                  ),
                ),
              ),
              if (hasData) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: isFinalized ? _colorPresent : _colorLate,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isFinalized ? AppHelper.translate('final') : AppHelper.translate('draft'),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        }),
        actions: [
          Obx(() {
            final hasData = controller.currentRecap.value != null;
            final hasUnsavedChanges = controller.hasUnsavedChanges.value;
            if (controller.isLoading.value) return const SizedBox.shrink();

            return Row(
              children: [
                if (hasData && controller.canManageCurrentSession)
                  IconButton(
                    icon: Icon(
                      Remix.delete_bin_6_line,
                      color: _textSecondary,
                      size: 17,
                    ),
                    tooltip: AppHelper.translate('delete_recap'),
                    onPressed: _showDeleteConfirmationDialog,
                  ),
                if (hasUnsavedChanges)
                  Padding(
                    padding: const EdgeInsets.only(right: 16, left: 4),
                    child: Center(
                      child: DynamicButton(
                        onTap: () => controller.saveLocalChanges(),
                        backgroundColor: _primarySoft,
                        borderRadius: BorderRadius.circular(8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        builder: (_) => Row(
                          children: [
                            const Icon(
                              Remix.save_3_line,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate('save'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (!hasUnsavedChanges) const SizedBox(width: 12),
              ],
            );
          }),
        ],
      ),
      floatingActionButton: Obx(() {
        if (controller.isLoading.value || !isMobile || controller.selectedSession.value == null || controller.selectedClass.value == null || !controller.isSessionActiveOnSelectedDate || !controller.canManageCurrentSession) {
          return const SizedBox.shrink();
        }
        final isFinalized = controller.currentRecap.value?.isFinalized == true;
        if (isFinalized) return const SizedBox.shrink();

        return FloatingActionButton.extended(
          onPressed: _showSyncOptionsBottomSheet,
          backgroundColor: _primarySoft,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          icon: const Icon(Remix.refresh_line, color: Colors.white, size: 17),
          label: Text(
            AppHelper.translate('sync'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        );
      }),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const Center(child: LoadingAnimationWidget());
                }

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isMobile ? 16 : 24,
                          18,
                          isMobile ? 16 : 24,
                          14,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top Bar: Date Picker + Pilih Kegiatan + Tombol Perizinan Siswa + Form Izin + Finalize/Sync Actions
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minWidth: MediaQuery.of(context).size.width - (isMobile ? 32 : 96),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: () => _pickDate(context),
                                          borderRadius: BorderRadius.circular(9),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _scaffoldBg,
                                              borderRadius: BorderRadius.circular(9),
                                              border: Border.all(color: _borderColor),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Remix.calendar_line,
                                                  size: 14,
                                                  color: _primarySoft,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  DateFormat('dd MMM yyyy').format(
                                                    controller.selectedDate.value,
                                                  ),
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 11.5,
                                                    color: _textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: _showSessionCategorizedBottomSheet,
                                          borderRadius: BorderRadius.circular(9),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _scaffoldBg,
                                              borderRadius: BorderRadius.circular(9),
                                              border: Border.all(color: _borderColor),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Remix.filter_3_line,
                                                  size: 14,
                                                  color: _primarySoft,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  AppHelper.translate(
                                                    'category_and_session',
                                                  ),
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 11.5,
                                                    color: _textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        // Tombol Perizinan Siswa & Izin Haid (untuk Petugas Absen, Admin, Principal)
                                        Obx(() {
                                          if (controller.selectedSession.value == null || controller.selectedClass.value == null) {
                                            return const SizedBox.shrink();
                                          }
                                          final permCount = controller.permissionStatsSummary.totalPermissions;
                                          final isPrayer = controller.isMenstruationPermitEnabledForCurrentSession;
                                          return Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              InkWell(
                                                onTap: () => _showPermissionManagerBottomSheet(),
                                                borderRadius: BorderRadius.circular(9),
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 11,
                                                    vertical: 7,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: permCount > 0 ? (isPrayer ? _colorMenstruation.withOpacity(0.10) : _colorPerm.withOpacity(0.10)) : _scaffoldBg,
                                                    borderRadius: BorderRadius.circular(9),
                                                    border: Border.all(
                                                      color: permCount > 0 ? (isPrayer ? _colorMenstruation.withOpacity(0.40) : _colorPerm.withOpacity(0.40)) : _borderColor,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        isPrayer ? Remix.heart_pulse_line : Remix.file_shield_2_line,
                                                        size: 14,
                                                        color: isPrayer ? _colorMenstruation : _colorPerm,
                                                      ),
                                                      const SizedBox(width: 5),
                                                      Text(
                                                        isPrayer ? "${AppHelper.translate('student_permissions_and_menstruation_btn')} ($permCount)" : "${AppHelper.translate('student_permissions')} ($permCount)",
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.w600,
                                                          fontSize: 11.5,
                                                          color: permCount > 0 ? (isPrayer ? _colorMenstruation : _colorPerm) : _textPrimary,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              if (controller.canManageCurrentSession) ...[
                                                const SizedBox(width: 6),
                                                InkWell(
                                                  onTap: () => _openPermissionFormScreen(),
                                                  borderRadius: BorderRadius.circular(9),
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 7,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: (isPrayer ? _colorMenstruation : _primarySoft).withOpacity(0.10),
                                                      borderRadius: BorderRadius.circular(9),
                                                      border: Border.all(
                                                        color: (isPrayer ? _colorMenstruation : _primarySoft).withOpacity(0.35),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Remix.add_circle_line,
                                                          size: 14,
                                                          color: isPrayer ? _colorMenstruation : _primarySoft,
                                                        ),
                                                        const SizedBox(width: 4),
                                                        Text(
                                                          isPrayer ? AppHelper.translate('add_permission_or_menstruation_btn') : AppHelper.translate('add_permission_btn'),
                                                          style: TextStyle(
                                                            fontWeight: FontWeight.w600,
                                                            fontSize: 11.5,
                                                            color: isPrayer ? _colorMenstruation : _primarySoft,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          );
                                        }),
                                      ],
                                    ),
                                    Obx(() {
                                      final isFinalized = controller.currentRecap.value?.isFinalized == true;
                                      final hasData = controller.currentRecap.value != null;
                                      final ready = controller.selectedSession.value != null && controller.selectedClass.value != null && controller.isSessionActiveOnSelectedDate && controller.canManageCurrentSession;

                                      if (!ready) return const SizedBox.shrink();

                                      return Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const SizedBox(width: 8),
                                          if (isFinalized)
                                            DynamicButton(
                                              onTap: () => controller.unfinalizeRecap(),
                                              backgroundColor: _scaffoldBg,
                                              borderRadius: BorderRadius.circular(9),
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 11,
                                                vertical: 7,
                                              ),
                                              builder: (_) => Row(
                                                children: [
                                                  Icon(
                                                    Remix.lock_unlock_line,
                                                    size: 13,
                                                    color: _textSecondary,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    AppHelper.translate(
                                                      'unfinalize',
                                                    ),
                                                    style: TextStyle(
                                                      color: _textSecondary,
                                                      fontWeight: FontWeight.w600,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (!isFinalized && hasData) ...[
                                            DynamicButton(
                                              onTap: () => controller.finalizeRecap(),
                                              backgroundColor: _colorPresent,
                                              borderRadius: BorderRadius.circular(9),
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 11,
                                                vertical: 7,
                                              ),
                                              builder: (_) => Row(
                                                children: [
                                                  const Icon(
                                                    Remix.lock_2_line,
                                                    size: 13,
                                                    color: Colors.white,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    AppHelper.translate('finalize'),
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight: FontWeight.w600,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                          if (!isFinalized && !isMobile)
                                            DynamicButton(
                                              onTap: _showSyncOptionsBottomSheet,
                                              backgroundColor: _primarySoft,
                                              borderRadius: BorderRadius.circular(9),
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 11,
                                                vertical: 7,
                                              ),
                                              builder: (_) => Row(
                                                children: [
                                                  Icon(
                                                    hasData ? Remix.refresh_line : Remix.download_cloud_2_line,
                                                    size: 13,
                                                    color: Colors.white,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    hasData
                                                        ? AppHelper.translate('sync')
                                                        : AppHelper.translate(
                                                            'pull_data',
                                                          ),
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight: FontWeight.w600,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // KATEGORISASI TIPE JADWAL: Semua | Rutin (Recurring) | Satu Tanggal (Single) | Rentang Tanggal (Date Range)
                            Obx(() {
                              final schedType = controller.selectedScheduleType.value;
                              final recCount = controller.recurringSessions.length;
                              final singleCount = controller.singleDateSessions.length;
                              final rangeCount = controller.dateRangeSessions.length;
                              final allCount = controller.allSessions.length;

                              final tabs = [
                                (
                                  'all',
                                  '${AppHelper.translate('all')} ($allCount)',
                                  Remix.apps_2_line,
                                ),
                                (
                                  'recurring',
                                  '${AppHelper.translate('recurring_short')} ($recCount)',
                                  Remix.repeat_line,
                                ),
                                (
                                  'single',
                                  '${AppHelper.translate('one_time_date')} ($singleCount)',
                                  Remix.calendar_event_line,
                                ),
                                (
                                  'date_range',
                                  '${AppHelper.translate('date_range')} ($rangeCount)',
                                  Remix.calendar_2_line,
                                ),
                              ];

                              return SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  children: tabs.map((t) {
                                    final active = schedType == t.$1;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: GestureDetector(
                                        onTap: () => controller.setScheduleTypeFilter(t.$1),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 11,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: active ? _primarySoft.withOpacity(0.12) : _scaffoldBg,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: active ? _primarySoft : _borderColor,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                t.$3,
                                                size: 13,
                                                color: active ? _primarySoft : _textSecondary,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                t.$2,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                                  color: active ? _primarySoft : _textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              );
                            }),
                            const SizedBox(height: 10),

                            // Horizontal Session Selector (Sesuai Kategori Jadwal yang Dipilih)
                            Obx(() {
                              final sessions = controller.filteredSessions;
                              if (sessions.isEmpty) {
                                return Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  margin: const EdgeInsets.only(bottom: 12),
                                  decoration: BoxDecoration(
                                    color: _scaffoldBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: _borderColor),
                                  ),
                                  child: Text(
                                    AppHelper.translate(
                                      'no_events_in_this_schedule_category',
                                    ),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: _textSecondary,
                                    ),
                                  ),
                                );
                              }

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: SizedBox(
                                  height: 34,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    physics: const BouncingScrollPhysics(),
                                    itemCount: sessions.length,
                                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                                    itemBuilder: (context, index) {
                                      return Obx(() {
                                        final session = sessions[index];
                                        final isSelected = controller.selectedSession.value?.id == session.id;
                                        return GestureDetector(
                                          onTap: () => controller.changeSession(session),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSelected ? _primarySoft : _scaffoldBg,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isSelected ? _primarySoft : _borderColor,
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  session.title,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                                    color: isSelected ? Colors.white : _textPrimary,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 5,
                                                    vertical: 1.5,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: isSelected ? Colors.white.withOpacity(0.20) : _borderColor,
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    _scheduleBadgeLabel(session),
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.w600,
                                                      color: isSelected ? Colors.white : _textSecondary,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      });
                                    },
                                  ),
                                ),
                              );
                            }),

                            // Classroom Selector Strip
                            if (controller.availableClasses.isNotEmpty) ...[
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  children: controller.availableClasses.map((cls) {
                                    final isSelected = controller.selectedClass.value?.id == cls.id;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6.0),
                                      child: InkWell(
                                        onTap: () => controller.changeClass(cls),
                                        borderRadius: BorderRadius.circular(8),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 150),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected ? _textPrimary : _scaffoldBg,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: isSelected ? _textPrimary : _borderColor,
                                            ),
                                          ),
                                          child: Text(
                                            cls.name ?? AppHelper.translate('unknown'),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                              color: isSelected ? _cardBg : _textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Analytics Card
                            Obx(() {
                              if (controller.selectedSession.value != null && controller.selectedClass.value != null && controller.isSessionActiveOnSelectedDate) {
                                return _buildRecapVisualAnalyticsCard(
                                  controller.currentRecap.value,
                                );
                              }
                              return const SizedBox.shrink();
                            }),
                          ],
                        ),
                      ),
                    ),

                    // --- SECTION 2: STICKY SEARCH & SMART VIEW HEADER (LAYAKNYA INSTITUTION RECAP) ---
                    Obx(() {
                      if (controller.selectedSession.value != null && controller.selectedClass.value != null && controller.isSessionActiveOnSelectedDate) {
                        return SliverPersistentHeader(
                          pinned: true,
                          delegate: _CustomStickyFilterDelegate(
                            height: 92,
                            child: Container(
                              color: _cardBg,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        "${AppHelper.translate('student_list')} (${controller.filteredStudentDetails.length})",
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12.5,
                                          color: _textPrimary,
                                        ),
                                      ),
                                      const Spacer(),
                                      // Smart View Toggle: Detail Jam & Izin vs Ringkas (Layaknya InstitutionAttendanceRecapScreen)
                                      Obx(() {
                                        final showSlots = _showInlineSlots.value;
                                        return InkWell(
                                          onTap: () => _showInlineSlots.value = !showSlots,
                                          borderRadius: BorderRadius.circular(7),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: _scaffoldBg,
                                              borderRadius: BorderRadius.circular(7),
                                              border: Border.all(color: _borderColor),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  showSlots ? Remix.layout_grid_line : Remix.list_check_2,
                                                  size: 12,
                                                  color: _textSecondary,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  showSlots ? AppHelper.translate('permission_and_slot_details_view') : AppHelper.translate('compact_view'),
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: _textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }),
                                      Obx(() {
                                        if (controller.activeFilters.isNotEmpty) {
                                          return Padding(
                                            padding: const EdgeInsets.only(left: 6),
                                            child: InkWell(
                                              onTap: () => controller.toggleFilter('all'),
                                              child: Text(
                                                AppHelper.translate(
                                                  'reset_filter',
                                                ),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: _colorAbsent,
                                                ),
                                              ),
                                            ),
                                          );
                                        }
                                        return const SizedBox.shrink();
                                      }),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 36,
                                    child: TextField(
                                      onChanged: (val) => controller.searchQuery.value = val,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: AppHelper.translate(
                                          'search_student_name',
                                        ),
                                        hintStyle: TextStyle(
                                          fontSize: 11.5,
                                          color: _textSecondary,
                                        ),
                                        prefixIcon: Icon(
                                          Remix.search_line,
                                          size: 15,
                                          color: _textSecondary,
                                        ),
                                        filled: true,
                                        fillColor: _scaffoldBg,
                                        contentPadding: EdgeInsets.zero,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(9),
                                          borderSide: BorderSide(
                                            color: _borderColor,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(9),
                                          borderSide: BorderSide(
                                            color: _borderColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }
                      return const SliverToBoxAdapter(child: SizedBox.shrink());
                    }),

                    // --- SECTION 3: STUDENT LIST ---
                    SliverPadding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 16 : 24,
                      ),
                      sliver: Obx(() {
                        if (controller.isFetchingData.value || controller.isProcessingRecap.value) {
                          return const SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.all(40.0),
                                child: LoadingAnimationWidget(),
                              ),
                            ),
                          );
                        }

                        if (controller.selectedSession.value == null) {
                          return SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(48.0),
                                child: Column(
                                  children: [
                                    Icon(
                                      Remix.calendar_event_line,
                                      size: 36,
                                      color: _textSecondary.withOpacity(0.35),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      AppHelper.translate(
                                        'select_event_session_first',
                                      ),
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        if (!controller.isSessionActiveOnSelectedDate) {
                          final s = controller.selectedSession.value!;
                          return SliverToBoxAdapter(
                            child: Container(
                              margin: const EdgeInsets.only(top: 16),
                              padding: const EdgeInsets.symmetric(
                                vertical: 32,
                                horizontal: 20,
                              ),
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Remix.calendar_event_line,
                                    size: 38,
                                    color: _colorLate,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    AppHelper.translate(
                                      'event_not_scheduled_on_date',
                                    ),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    AppHelper.translate(
                                      'event_not_scheduled_on_date_desc',
                                      args: [
                                        s.title,
                                        _scheduleBadgeLabel(s),
                                        s.formattedScheduleLabel,
                                        DateFormat('EEEE, dd MMM yyyy').format(controller.selectedDate.value),
                                      ],
                                    ),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (controller.selectedClass.value == null) {
                          return SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(50.0),
                                child: Column(
                                  children: [
                                    Icon(
                                      Remix.stack_line,
                                      size: 36,
                                      color: _textSecondary.withOpacity(0.3),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      AppHelper.translate(
                                        'select_class_filter',
                                      ),
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        if (controller.filteredStudentDetails.isEmpty) {
                          return SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(40.0),
                                child: Column(
                                  children: [
                                    Icon(
                                      Remix.inbox_archive_line,
                                      size: 36,
                                      color: _textSecondary.withOpacity(0.3),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      controller.currentRecap.value == null
                                          ? AppHelper.translate('pull_data')
                                          : AppHelper.translate(
                                              'data_not_found',
                                            ),
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 12,
                                      ),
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
                              final entry = controller.filteredStudentDetails[index];
                              return _buildMinimalistStudentRow(
                                entry.key,
                                entry.value,
                              );
                            },
                            childCount: controller.filteredStudentDetails.length,
                          ),
                        );
                      }),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 90)),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMinimalistStudentRow(
    String studentId,
    CustomAttendanceStudentDetail detail,
  ) {
    Color statusColor = _colorAbsent;
    if (detail.finalStatus == 'present') {
      statusColor = _colorPresent;
    } else if (detail.finalStatus == 'late') {
      statusColor = _colorLate;
    } else if (detail.finalStatus == 'early') {
      statusColor = Colors.blue;
    } else if (detail.finalStatus == 'menstruation') {
      statusColor = _colorMenstruation;
    } else if (detail.isDispensation) {
      statusColor = _colorDispensation;
    } else if (detail.finalStatus == 'permission') {
      statusColor = _colorPerm;
    } else if (detail.finalStatus == 'sick') {
      statusColor = _colorSick;
    } else if (detail.finalStatus == 'late_and_early') {
      statusColor = Colors.deepOrange;
    }

    final inTime = detail.checkIn.time != null ? DateFormat('HH:mm').format(detail.checkIn.time!.toDate()) : '--:--';
    final outTime = detail.checkOut.time != null ? DateFormat('HH:mm').format(detail.checkOut.time!.toDate()) : '--:--';
    final isFinalized = controller.currentRecap.value?.isFinalized == true;
    final requireCheckOut = controller.selectedSession.value?.requireCheckOut ?? false;

    final String statusLabel = _formatStatusLabel(
      detail.finalStatus,
      isDispensation: detail.isDispensation,
    );
    final sortedSlots = detail.slots.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));

    return Obx(() {
      final bool showSlots = _showInlineSlots.value;
      final activeCustomPerm = controller.getCustomPermissionForStudent(studentId);
      final activeInstPerms = controller.getInstitutionPermissionsForStudent(studentId);

      // Ringkasan label sumber perizinan
      String? permBadgeText;
      Color permBadgeColor = _colorPerm;
      IconData permBadgeIcon = Remix.file_shield_2_line;

      if (activeCustomPerm != null || detail.hasCustomPermission || detail.isMenstruation) {
        final isHaid = (activeCustomPerm?.permissionType == 'menstruation') || detail.isMenstruation;
        final isDisp = (activeCustomPerm?.permissionType == 'dispensation') || detail.isDispensation;
        permBadgeColor = isHaid ? _colorMenstruation : (isDisp ? _colorDispensation : _colorPerm);
        permBadgeIcon = isHaid ? Remix.heart_pulse_line : (isDisp ? Remix.award_line : Remix.shield_check_line);
        if (activeCustomPerm != null) {
          final days = activeCustomPerm.totalDurationDays;
          final dayIdx = activeCustomPerm.dayNumberOn(controller.selectedDate.value);
          permBadgeText = isHaid
              ? (days > 1
                    ? AppHelper.translate(
                        'menstruation_badge_day_n_of_m',
                        args: [
                          dayIdx.toString(),
                          days.toString(),
                          DateFormat('dd MMM').format(activeCustomPerm.startDate.toDate()),
                          DateFormat('dd MMM').format(activeCustomPerm.endDate.toDate()),
                        ],
                      )
                    : "${AppHelper.translate('menstruation_leave')} • 1 ${AppHelper.translate('days_label')}")
              : "${activeCustomPerm.permissionTypeLabel} • ${activeCustomPerm.reason}";
        } else if (detail.isMenstruation) {
          permBadgeText = AppHelper.translate('default_reason_menstruation');
        } else if (detail.isDispensation) {
          permBadgeText = "${AppHelper.translate('dispensation')} • ${detail.notes ?? '-'}";
        } else {
          permBadgeText = AppHelper.translate('custom_activity_permission_source');
        }
      } else if (activeInstPerms.isNotEmpty || detail.hasInstitutionPermission) {
        final fullDay = activeInstPerms.firstWhereOrNull((p) => p.isFullDay || p.affectDailyStatus);
        if (fullDay != null || detail.permissionSource == 'institution_full_day') {
          permBadgeColor = fullDay?.attendanceStatus == 'sick' ? _colorSick : _colorPerm;
          permBadgeIcon = Remix.hospital_line;
          permBadgeText = "${AppHelper.translate('school_full_day_permission_badge')} • ${fullDay?.reason ?? detail.notes ?? '-'}";
        } else {
          permBadgeColor = _colorPerm;
          permBadgeIcon = Remix.time_line;
          permBadgeText = "${AppHelper.translate('school_slot_permission_badge')} • ${activeInstPerms.first.reason}";
        }
      }

      return InkWell(
        onTap: (isFinalized || !controller.canManageCurrentSession) ? null : () => _showEditStatusBottomSheet(studentId, detail),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: _borderColor)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _borderColor),
                ),
                alignment: Alignment.center,
                child: Text(
                  detail.name.isNotEmpty ? detail.name[0].toUpperCase() : '?',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: _textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            detail.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: _textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: detail.isMenstruation ? _colorMenstruation.withOpacity(0.10) : (detail.isDispensation ? _colorDispensation.withOpacity(0.10) : _scaffoldBg),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: detail.isMenstruation ? _colorMenstruation.withOpacity(0.35) : (detail.isDispensation ? _colorDispensation.withOpacity(0.35) : _borderColor),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: detail.isMenstruation ? _colorMenstruation : (detail.isDispensation ? _colorDispensation : _textPrimary),
                                ),
                              ),
                              if (detail.isManualOverride) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  Remix.edit_2_fill,
                                  size: 8.5,
                                  color: detail.isMenstruation ? _colorMenstruation : _textSecondary,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          requireCheckOut ? "$inTime → $outTime" : "${AppHelper.translate('check_in_time')}: $inTime",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        if (detail.notes != null && detail.notes!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "• ${detail.notes}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: detail.isMenstruation ? _colorMenstruation : (detail.isDispensation ? _colorDispensation : _primarySoft),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),

                    // Badge Perizinan Siswa & Detail Slot Jam Pelajaran (Layaknya InstitutionAttendanceRecapScreen)
                    if (showSlots && (permBadgeText != null || sortedSlots.isNotEmpty)) ...[
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: [
                          if (permBadgeText != null)
                            GestureDetector(
                              onTap: () => _showPermissionManagerBottomSheet(
                                preselectedStudentId: studentId,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: permBadgeColor.withOpacity(0.10),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(color: permBadgeColor.withOpacity(0.32)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(permBadgeIcon, size: 11, color: permBadgeColor),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        permBadgeText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w600,
                                          color: permBadgeColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ...sortedSlots.map((slotDetail) {
                            Color dotColor = _textSecondary.withOpacity(0.3);
                            IconData dialogIcon = Remix.subtract_line;
                            bool isSet = true;

                            if (slotDetail.status == 'present') {
                              dotColor = _colorPresent;
                              dialogIcon = Remix.check_line;
                            } else if (slotDetail.status == 'absent') {
                              dotColor = _colorAbsent;
                              dialogIcon = Remix.close_line;
                            } else if (slotDetail.status == 'permission') {
                              dotColor = _colorPerm;
                              dialogIcon = Remix.mail_check_line;
                            } else if (slotDetail.status == 'sick') {
                              dotColor = _colorSick;
                              dialogIcon = Remix.heart_pulse_line;
                            } else {
                              isSet = false;
                            }

                            final meta = controller.currentRecap.value?.slotMetadata[slotDetail.slotNumber.toString()];
                            final subjName = meta?.subjectName ?? '-';

                            return GestureDetector(
                              onTap: () => _showSlotDetailDialog(
                                detail.name,
                                slotDetail,
                                meta,
                                dotColor,
                                dialogIcon,
                              ),
                              child: Opacity(
                                opacity: isSet ? 1.0 : 0.45,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: _scaffoldBg,
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(color: _borderColor),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: dotColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        "J${slotDetail.slotNumber} • $subjName",
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w500,
                                          color: _textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  /// Dialog Detail Slot Jam Pelajaran (Identik dengan InstitutionAttendanceRecapScreen)
  void _showSlotDetailDialog(
    String studentName,
    CustomSlotAttendanceDetail slotDetail,
    CustomClassSlotMetadata? meta,
    Color color,
    IconData icon,
  ) {
    String statusText = AppHelper.translate('not_yet_attended');
    if (slotDetail.status == 'present') {
      statusText = AppHelper.translate('present');
    } else if (slotDetail.status == 'absent') {
      statusText = AppHelper.translate('absent_without_reason');
    } else if (slotDetail.status == 'permission') {
      statusText = AppHelper.translate('permission');
    } else if (slotDetail.status == 'sick') {
      statusText = AppHelper.translate('sick');
    }

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 420, minWidth: 280),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        contentPadding: const EdgeInsets.all(22),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusText,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: _textPrimary,
                        ),
                      ),
                      Text(
                        "${AppHelper.translate('slot_period_label')} ${slotDetail.slotNumber} • ${meta?.timeRange ?? '-'}",
                        style: TextStyle(color: _textSecondary, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _buildDetailRow(
              Remix.book_open_line,
              AppHelper.translate('subject'),
              meta?.subjectName ?? '-',
            ),
            const SizedBox(height: 10),
            _buildDetailRow(
              Remix.user_location_line,
              AppHelper.translate('teacher_in_charge'),
              meta?.teacherName ?? '-',
            ),
            if (slotDetail.isManualOverride) ...[
              const SizedBox(height: 10),
              _buildDetailRow(
                Remix.user_settings_line,
                AppHelper.translate("edited_by_label"),
                slotDetail.editedByName ?? AppHelper.translate('officer'),
              ),
            ],
            if (slotDetail.notes != null && slotDetail.notes!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderColor),
                ),
                child: Text(
                  slotDetail.notes!,
                  style: TextStyle(fontSize: 12, color: _textPrimary),
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: DynamicButton(
                onTap: () => Navigator.pop(ctx),
                backgroundColor: _primarySoft,
                borderRadius: BorderRadius.circular(10),
                padding: const EdgeInsets.symmetric(vertical: 10),
                builder: (_) => Text(
                  AppHelper.translate('close'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String value) {
    return Row(
      children: [
        Icon(icon, size: 15, color: _textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 10, color: _textSecondary)),
              Text(
                value,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showDeleteConfirmationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        constraints: const BoxConstraints(maxWidth: 440),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          AppHelper.translate('delete_recap_question'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
        ),
        content: Text(
          AppHelper.translate('delete_recap_desc'),
          style: TextStyle(fontSize: 13, color: _textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate('cancel'),
              style: TextStyle(color: _textSecondary),
            ),
          ),
          DynamicButton(
            onTap: () {
              Navigator.pop(ctx);
              controller.deleteRecap();
            },
            backgroundColor: Colors.redAccent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            builder: (_) => Text(
              AppHelper.translate('delete_recap'),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomRecapDonutChartPainter extends CustomPainter {
  final int presentCount;
  final int lateEarlyCount;
  final int permSickCount;
  final int menstruationCount;
  final int absentCount;
  final Color presentColor;
  final Color lateColor;
  final Color permColor;
  final Color menstruationColor;
  final Color absentColor;
  final bool isDark;

  _CustomRecapDonutChartPainter({
    required this.presentCount,
    required this.lateEarlyCount,
    required this.permSickCount,
    this.menstruationCount = 0,
    required this.absentCount,
    required this.presentColor,
    required this.lateColor,
    required this.permColor,
    required this.menstruationColor,
    required this.absentColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 7.5;
    final Rect rect = Offset(strokeWidth / 2, strokeWidth / 2) & Size(size.width - strokeWidth, size.height - strokeWidth);

    final int total = presentCount + lateEarlyCount + permSickCount + menstruationCount + absentCount;
    final Paint bgPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawArc(rect, 0, math.pi * 2, false, bgPaint);
    if (total <= 0) return;

    final segments = [
      (presentCount, presentColor),
      (lateEarlyCount, lateColor),
      (permSickCount, permColor),
      (menstruationCount, menstruationColor),
      (absentCount, absentColor),
    ];

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.$1 <= 0) continue;
      final double sweep = (seg.$1 / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..color = seg.$2
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.butt,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _CustomRecapDonutChartPainter oldDelegate) => true;
}

// =============================================================================
// BOTTOM SHEET EDIT STATUS & LIHAT PERIZINAN SISWA (2 TAB LAYAKNYA INSTITUTION RECAP)
// =============================================================================
class _CustomEditStatusBottomSheet extends StatefulWidget {
  final String studentId;
  final CustomAttendanceStudentDetail detail;
  final CustomAttendanceRecapController controller;

  const _CustomEditStatusBottomSheet({
    required this.studentId,
    required this.detail,
    required this.controller,
  });

  @override
  State<_CustomEditStatusBottomSheet> createState() => _CustomEditStatusBottomSheetState();
}

class _CustomEditStatusBottomSheetState extends State<_CustomEditStatusBottomSheet> {
  int currentTab = 0;
  bool isFetchingRaw = false;

  late String localStatus;
  late TextEditingController noteController;
  late bool localIsOverride;

  /// Opsi simpan ke subcollection `custom_attendances/{sessionId}/permissions` (misal Izin Haid beberapa hari)
  bool saveAsCustomPermission = false;
  int selectedDurationDays = 1;

  List<CustomSlotAttendanceDetail> sortedSlots = [];
  Map<int, String> slotStatusUpdates = {};
  Map<int, TextEditingController> slotNoteControllers = {};
  Map<int, bool> localSlotOverrides = {};

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorAbsent = const Color(0xFFF43F5E);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorLate = const Color(0xFFF97316);
  final Color _colorMenstruation = const Color(0xFFEC4899);
  final Color _colorDispensation = const Color(0xFF8B5CF6);

  @override
  void initState() {
    super.initState();
    localStatus = widget.detail.isDispensation ? 'dispensation' : widget.detail.finalStatus;
    localIsOverride = widget.detail.isManualOverride;
    noteController = TextEditingController(text: widget.detail.notes ?? '');

    if (localStatus == 'menstruation' || localStatus == 'dispensation') {
      saveAsCustomPermission = true;
    }

    sortedSlots = widget.detail.slots.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));

    for (var slot in sortedSlots) {
      slotStatusUpdates[slot.slotNumber] = slot.status;
      localSlotOverrides[slot.slotNumber] = slot.isManualOverride;
      slotNoteControllers[slot.slotNumber] = TextEditingController(text: slot.notes ?? '');
    }
  }

  @override
  void dispose() {
    noteController.dispose();
    for (var ctrl in slotNoteControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _handleReset() async {
    setState(() => isFetchingRaw = true);
    final rawData = await widget.controller.fetchRawStudentStatus(widget.studentId);
    if (!mounted) return;
    setState(() {
      localStatus = rawData['permission_type'] == 'dispensation' ? 'dispensation' : (rawData['status'] ?? 'absent');
      noteController.text = rawData['note'] ?? '';
      localIsOverride = false;
      saveAsCustomPermission = false;
      isFetchingRaw = false;
    });
  }

  Future<void> _handleResetSlot(int slotNumber) async {
    setState(() => isFetchingRaw = true);
    final rawData = await widget.controller.fetchRawStudentStatus(
      widget.studentId,
      slotNumber: slotNumber,
    );
    if (!mounted) return;
    setState(() {
      slotStatusUpdates[slotNumber] = rawData['status'];
      slotNoteControllers[slotNumber]!.text = rawData['note'] ?? '';
      localSlotOverrides[slotNumber] = false;
      isFetchingRaw = false;
    });
  }

  void _onApply() {
    final Map<int, String> changedSlotStatus = {};
    final Map<int, String> changedSlotNotes = {};
    final Map<int, bool> changedSlotOverrides = {};

    for (var slot in sortedSlots) {
      final currentStatus = slotStatusUpdates[slot.slotNumber];
      final currentNote = slotNoteControllers[slot.slotNumber]!.text.trim();
      final originalNote = slot.notes ?? '';

      bool slotChanged = false;
      if (currentStatus != slot.status) {
        changedSlotStatus[slot.slotNumber] = currentStatus!;
        slotChanged = true;
      }
      if (currentNote != originalNote) {
        changedSlotNotes[slot.slotNumber] = currentNote;
        slotChanged = true;
      }
      if (slotChanged || localSlotOverrides[slot.slotNumber] != slot.isManualOverride) {
        changedSlotOverrides[slot.slotNumber] = localSlotOverrides[slot.slotNumber]!;
      }
    }

    final String prevEffective = widget.detail.isDispensation ? 'dispensation' : widget.detail.finalStatus;
    final bool isChanged = (localStatus != prevEffective) || (noteController.text.trim() != (widget.detail.notes ?? '')) || (localIsOverride != widget.detail.isManualOverride);

    widget.controller.updateStudentStatus(
      widget.studentId,
      localStatus,
      noteController.text,
      isChanged: isChanged,
      isManualOverride: localIsOverride,
      permissionTypeOverride: localStatus == 'dispensation' ? 'dispensation' : null,
      slotStatusUpdates: changedSlotStatus.isEmpty ? null : changedSlotStatus,
      slotNoteUpdates: changedSlotNotes.isEmpty ? null : changedSlotNotes,
      slotManualOverrides: changedSlotOverrides.isEmpty ? null : changedSlotOverrides,
      saveToCustomPermissionCollection: saveAsCustomPermission && (localStatus == 'menstruation' || localStatus == 'dispensation' || localStatus == 'permission' || localStatus == 'sick'),
      permissionDurationDays: selectedDurationDays,
    );

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardBg = theme.cardColor;
    final scaffoldBg = theme.brightness == Brightness.dark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final borderColor = theme.dividerColor.withOpacity(0.08);
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary = theme.colorScheme.onSurface.withOpacity(0.5);

    final bool enableMenstruation = widget.controller.isMenstruationPermitEnabledForCurrentSession || localStatus == 'menstruation';
    final int maxMenstruationDays = widget.controller.selectedSession.value?.defaultMenstruationDays ?? 7;

    final statusOptions = [
      {
        'label': AppHelper.translate('present'),
        'value': 'present',
        'color': _colorPresent,
      },
      {
        'label': AppHelper.translate('late'),
        'value': 'late',
        'color': _colorLate,
      },
      {
        'label': AppHelper.translate('early_leave'),
        'value': 'early',
        'color': Colors.blue,
      },
      {
        'label': AppHelper.translate('late_and_early'),
        'value': 'late_and_early',
        'color': Colors.deepOrange,
      },
      if (enableMenstruation)
        {
          'label': AppHelper.translate('menstruation_leave'),
          'value': 'menstruation',
          'color': _colorMenstruation,
        },
      {
        'label': AppHelper.translate('dispensation'),
        'value': 'dispensation',
        'color': _colorDispensation,
      },
      {
        'label': AppHelper.translate('permission'),
        'value': 'permission',
        'color': _colorPerm,
      },
      {
        'label': AppHelper.translate('sick'),
        'value': 'sick',
        'color': _colorSick,
      },
      {
        'label': AppHelper.translate('absent'),
        'value': 'absent',
        'color': _colorAbsent,
      },
    ];

    final activeCustomPerm = widget.controller.getCustomPermissionForStudent(widget.studentId);
    final activeInstPerms = widget.controller.getInstitutionPermissionsForStudent(widget.studentId);

    final double maxSheetHeight = MediaQuery.of(context).size.height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: Stack(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(context).viewInsets.bottom + 18,
            ),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.22),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.detail.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            "${AppHelper.translate('class')} ${widget.detail.className} • ${AppHelper.translate('edit_activity_status_and_permission_subtitle')}",
                            style: TextStyle(fontSize: 11, color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: scaffoldBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: borderColor),
                        ),
                        child: Icon(
                          Remix.close_line,
                          size: 17,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Tab Bar: Tab 1 (Status Kegiatan & Izin Haid) | Tab 2 (Izin Sekolah & Jam Pelajaran)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: scaffoldBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildTabPill(
                          AppHelper.translate('activity_status_and_menstruation_tab'),
                          currentTab == 0,
                          () => setState(() => currentTab = 0),
                          cardBg,
                          textPrimary,
                          textSecondary,
                        ),
                      ),
                      Expanded(
                        child: _buildTabPill(
                          "${AppHelper.translate('school_and_slot_permission_tab')} (${sortedSlots.length})",
                          currentTab == 1,
                          () => setState(() => currentTab = 1),
                          cardBg,
                          textPrimary,
                          textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (currentTab == 0) ...[
                          // Info Perizinan Aktif pada Siswa Ini (Jika Ada)
                          if (activeCustomPerm != null || activeInstPerms.isNotEmpty) ...[
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: (activeCustomPerm?.permissionType == 'menstruation' ? _colorMenstruation : _colorPerm).withOpacity(0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: (activeCustomPerm?.permissionType == 'menstruation' ? _colorMenstruation : _colorPerm).withOpacity(0.30),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (activeCustomPerm != null)
                                    Row(
                                      children: [
                                        Icon(
                                          activeCustomPerm.permissionType == 'menstruation' ? Remix.heart_pulse_line : Remix.shield_check_line,
                                          size: 15,
                                          color: activeCustomPerm.permissionType == 'menstruation' ? _colorMenstruation : _colorPerm,
                                        ),
                                        const SizedBox(width: 7),
                                        Expanded(
                                          child: Text(
                                            activeCustomPerm.permissionType == 'menstruation'
                                                ? "${AppHelper.translate('menstruation_leave')} (${DateFormat('dd MMM').format(activeCustomPerm.startDate.toDate())} - ${DateFormat('dd MMM yyyy').format(activeCustomPerm.endDate.toDate())})"
                                                : "${activeCustomPerm.permissionTypeLabel}: ${activeCustomPerm.reason}",
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  if (activeInstPerms.isNotEmpty) ...[
                                    if (activeCustomPerm != null) const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Icon(Remix.hospital_line, size: 15, color: _colorPerm),
                                        const SizedBox(width: 7),
                                        Expanded(
                                          child: Text(
                                            "${AppHelper.translate('school_permission_source')}: ${activeInstPerms.first.isFullDay ? AppHelper.translate('school_full_day_permission_badge') : AppHelper.translate('school_slot_permission_badge')} • ${activeInstPerms.first.reason}",
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],

                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: statusOptions.map<Widget>((item) {
                              final isSelected = localStatus == item['value'];
                              final activeColor = item['color'] as Color;
                              return GestureDetector(
                                onTap: () => setState(() {
                                  localStatus = item['value'] as String;
                                  localIsOverride = true;
                                  if (localStatus == 'menstruation') {
                                    saveAsCustomPermission = true;
                                    if (noteController.text.trim().isEmpty) {
                                      noteController.text = CustomAttendancePermissionModel.defaultReasonForType('menstruation');
                                    }
                                  } else if (localStatus == 'dispensation') {
                                    saveAsCustomPermission = true;
                                  }
                                }),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected ? activeColor.withOpacity(0.10) : scaffoldBg,
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(
                                      color: isSelected ? activeColor.withOpacity(0.5) : borderColor,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: activeColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        item['label'] as String,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                          color: isSelected ? activeColor : textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),

                          // Opsi Rentang Hari Izin Haid / Dispensasi / Izin Kegiatan ke Subcollection `permissions`
                          if (localStatus == 'menstruation' || localStatus == 'dispensation' || localStatus == 'permission' || localStatus == 'sick') ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: (localStatus == 'menstruation' ? _colorMenstruation : (localStatus == 'dispensation' ? _colorDispensation : _colorPerm)).withOpacity(0.05),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: (localStatus == 'menstruation' ? _colorMenstruation : (localStatus == 'dispensation' ? _colorDispensation : _colorPerm)).withOpacity(0.28),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        localStatus == 'menstruation' ? Remix.heart_pulse_line : Remix.calendar_check_line,
                                        size: 15,
                                        color: localStatus == 'menstruation' ? _colorMenstruation : (localStatus == 'dispensation' ? _colorDispensation : _colorPerm),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          localStatus == 'menstruation' ? AppHelper.translate('record_to_menstruation_permission_toggle') : AppHelper.translate('record_to_activity_permission_toggle'),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        height: 22,
                                        child: Transform.scale(
                                          scale: 0.74,
                                          child: Switch(
                                            value: saveAsCustomPermission,
                                            onChanged: (val) => setState(() => saveAsCustomPermission = val),
                                            activeColor: Colors.white,
                                            activeTrackColor: localStatus == 'menstruation' ? _colorMenstruation : (localStatus == 'dispensation' ? _colorDispensation : _colorPerm),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (saveAsCustomPermission) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      AppHelper.translate('permission_duration_auto_apply_label'),
                                      style: TextStyle(fontSize: 10.5, color: textSecondary),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [1, 3, 5, maxMenstruationDays].toSet().toList().map((days) {
                                        final selected = selectedDurationDays == days;
                                        final accent = localStatus == 'menstruation' ? _colorMenstruation : (localStatus == 'dispensation' ? _colorDispensation : _colorPerm);
                                        return InkWell(
                                          onTap: () => setState(() => selectedDurationDays = days),
                                          borderRadius: BorderRadius.circular(7),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: selected ? accent : cardBg,
                                              borderRadius: BorderRadius.circular(7),
                                              border: Border.all(
                                                color: selected ? accent : borderColor,
                                              ),
                                            ),
                                            child: Text(
                                              days == 1 ? AppHelper.translate('one_day_today_only') : "$days ${AppHelper.translate('days_label')}",
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                                color: selected ? Colors.white : textPrimary,
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 14),
                          TextField(
                            controller: noteController,
                            maxLines: 2,
                            onChanged: (_) => setState(() => localIsOverride = true),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: InputDecoration(
                              hintText: AppHelper.translate('enter_reason_for_leave'),
                              hintStyle: TextStyle(
                                fontSize: 11.5,
                                color: textSecondary.withOpacity(0.6),
                              ),
                              filled: true,
                              fillColor: scaffoldBg,
                              contentPadding: const EdgeInsets.all(12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: borderColor),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(color: borderColor),
                              ),
                            ),
                          ),
                          if (localIsOverride) ...[
                            const SizedBox(height: 12),
                            InkWell(
                              onTap: _handleReset,
                              child: Text(
                                AppHelper.translate('preview_reset_original'),
                                style: TextStyle(
                                  color: _colorAbsent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ] else ...[
                          // TAB 2: PERIZINAN SEKOLAH & STATUS PER JAM PELAJARAN (LAYAKNYA INSTITUTION RECAP)
                          if (activeInstPerms.isNotEmpty) ...[
                            ...activeInstPerms.map((perm) {
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: _colorPerm.withOpacity(0.07),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: _colorPerm.withOpacity(0.28)),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Remix.file_shield_2_line, size: 16, color: _colorPerm),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            perm.isFullDay ? "${AppHelper.translate('school_full_day_permission_badge')} (${perm.attendanceStatus.toUpperCase()})" : AppHelper.translate('school_slot_permission_badge'),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: textPrimary,
                                            ),
                                          ),
                                          Text(
                                            "${AppHelper.translate('notes')}: ${perm.reason} • ${AppHelper.translate('recorded_by')}: ${perm.issuerName ?? AppHelper.translate('officer')}",
                                            style: TextStyle(fontSize: 10.5, color: textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                          sortedSlots.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 20),
                                  child: Center(
                                    child: Text(
                                      AppHelper.translate("no_subject_slot_today"),
                                      style: TextStyle(color: textSecondary, fontSize: 12),
                                    ),
                                  ),
                                )
                              : Column(
                                  children: sortedSlots.map<Widget>((slot) {
                                    final meta = widget.controller.currentRecap.value?.slotMetadata[slot.slotNumber.toString()];
                                    final subjName = meta?.subjectName ?? '-';
                                    final currentSlotStatus = slotStatusUpdates[slot.slotNumber];
                                    final isSlotOverridden = localSlotOverrides[slot.slotNumber] ?? false;

                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(11),
                                      decoration: BoxDecoration(
                                        color: scaffoldBg,
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  "${AppHelper.translate('slot_period_label')} ${slot.slotNumber} • $subjName (${meta?.timeRange ?? '-'})",
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 12,
                                                    color: textPrimary,
                                                  ),
                                                ),
                                              ),
                                              if (isSlotOverridden)
                                                InkWell(
                                                  onTap: () => _handleResetSlot(slot.slotNumber),
                                                  child: Text(
                                                    AppHelper.translate('reset'),
                                                    style: TextStyle(
                                                      color: _colorAbsent,
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children:
                                                [
                                                  {
                                                    'label': AppHelper.translate('present'),
                                                    'value': 'present',
                                                    'color': _colorPresent,
                                                  },
                                                  {
                                                    'label': AppHelper.translate('permission'),
                                                    'value': 'permission',
                                                    'color': _colorPerm,
                                                  },
                                                  {
                                                    'label': AppHelper.translate('sick'),
                                                    'value': 'sick',
                                                    'color': _colorSick,
                                                  },
                                                  {
                                                    'label': AppHelper.translate('absent'),
                                                    'value': 'absent',
                                                    'color': _colorAbsent,
                                                  },
                                                  {
                                                    'label': AppHelper.translate('empty_slot_status'),
                                                    'value': 'none',
                                                    'color': Colors.grey,
                                                  },
                                                ].map<Widget>((item) {
                                                  final isSelected = currentSlotStatus == item['value'];
                                                  final activeColor = item['color'] as Color;
                                                  return GestureDetector(
                                                    onTap: () => setState(() {
                                                      slotStatusUpdates[slot.slotNumber] = item['value'] as String;
                                                      localSlotOverrides[slot.slotNumber] = true;
                                                    }),
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 9,
                                                        vertical: 5,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: isSelected ? activeColor.withOpacity(0.12) : cardBg,
                                                        borderRadius: BorderRadius.circular(7),
                                                        border: Border.all(
                                                          color: isSelected ? activeColor.withOpacity(0.5) : borderColor,
                                                        ),
                                                      ),
                                                      child: Text(
                                                        item['label'] as String,
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                                          color: isSelected ? activeColor : textSecondary,
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                          ),
                                          const SizedBox(height: 9),
                                          SizedBox(
                                            height: 36,
                                            child: TextField(
                                              controller: slotNoteControllers[slot.slotNumber],
                                              onChanged: (_) => setState(() {
                                                localSlotOverrides[slot.slotNumber] = true;
                                              }),
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w500,
                                                color: textPrimary,
                                              ),
                                              decoration: InputDecoration(
                                                hintText: AppHelper.translate(
                                                  'slot_note_optional_hint',
                                                  args: [slot.slotNumber.toString()],
                                                ),
                                                hintStyle: TextStyle(
                                                  fontSize: 11,
                                                  color: textSecondary.withOpacity(0.65),
                                                ),
                                                prefixIcon: Icon(
                                                  Remix.sticky_note_line,
                                                  size: 14,
                                                  color: textSecondary,
                                                ),
                                                filled: true,
                                                fillColor: cardBg,
                                                contentPadding: const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 0,
                                                ),
                                                border: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                  borderSide: BorderSide(color: borderColor),
                                                ),
                                                enabledBorder: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                  borderSide: BorderSide(color: borderColor),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(11),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            color: scaffoldBg,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: borderColor),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            AppHelper.translate('cancel'),
                            style: TextStyle(
                              color: textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: DynamicButton(
                        onTap: isFetchingRaw ? null : _onApply,
                        backgroundColor: _primarySoft,
                        borderRadius: BorderRadius.circular(11),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        builder: (_) => Text(
                          AppHelper.translate('apply'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (isFetchingRaw)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.15),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: const Center(child: LoadingAnimationWidget()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabPill(
    String label,
    bool active,
    VoidCallback onTap,
    Color cardBg,
    Color textPrimary,
    Color textSecondary,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
        decoration: BoxDecoration(
          color: active ? cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? textPrimary : textSecondary,
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// BOTTOM SHEET MANAJEMEN PERIZINAN KHUSUS KEGIATAN (SUBCOLLECTION `permissions`) & PERIZINAN SEKOLAH
// =============================================================================
class _CustomPermissionManagerBottomSheet extends StatefulWidget {
  final CustomAttendanceRecapController controller;
  final String? preselectedStudentId;
  final VoidCallback? onOpenFullForm;

  const _CustomPermissionManagerBottomSheet({
    required this.controller,
    this.preselectedStudentId,
    this.onOpenFullForm,
  });

  @override
  State<_CustomPermissionManagerBottomSheet> createState() => _CustomPermissionManagerBottomSheetState();
}

class _CustomPermissionManagerBottomSheetState extends State<_CustomPermissionManagerBottomSheet> {
  int activeTab = 0; // 0 = Perizinan Kegiatan / Haid, 1 = Perizinan Sekolah, 2 = Form Tambah Izin Cepat
  StudentAdmissionModel? selectedStudent;
  String selectedPermissionType = 'menstruation';
  late DateTime startDate;
  late DateTime endDate;
  final TextEditingController reasonCtrl = TextEditingController();

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorMenstruation = const Color(0xFFEC4899);
  final Color _colorDispensation = const Color(0xFF8B5CF6);

  @override
  void initState() {
    super.initState();
    final d = widget.controller.selectedDate.value;
    startDate = DateTime(d.year, d.month, d.day);
    endDate = startDate;

    final bool isPrayer = widget.controller.isMenstruationPermitEnabledForCurrentSession;
    selectedPermissionType = isPrayer ? 'menstruation' : 'permission';
    reasonCtrl.text = isPrayer ? CustomAttendancePermissionModel.defaultReasonForType('menstruation') : '';

    if (widget.preselectedStudentId != null) {
      selectedStudent = widget.controller.classStudentsList.firstWhereOrNull(
        (s) => s.userId == widget.preselectedStudentId,
      );
      if (selectedStudent != null) {
        final existing = widget.controller.getCustomPermissionForStudent(
          widget.preselectedStudentId!,
        );
        if (existing == null && widget.controller.canManageCurrentSession) {
          activeTab = 2;
        }
      }
    } else if (widget.controller.classStudentsList.isNotEmpty) {
      selectedStudent = widget.controller.classStudentsList.first;
    }
  }

  @override
  void dispose() {
    reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPermDate({required bool isEnd}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isEnd ? endDate : startDate,
      firstDate: isEnd ? startDate : startDate.subtract(const Duration(days: 30)),
      lastDate: startDate.add(const Duration(days: 60)),
    );
    if (picked != null) {
      setState(() {
        if (isEnd) {
          endDate = picked;
        } else {
          startDate = picked;
          if (endDate.isBefore(startDate)) {
            endDate = startDate;
          }
        }
      });
    }
  }

  Future<void> _submitNewPermission() async {
    if (selectedStudent == null || selectedStudent!.userId == null) return;
    final ok = await widget.controller.saveCustomAttendancePermission(
      studentId: selectedStudent!.userId!,
      studentName: selectedStudent!.name ?? AppHelper.translate('students'),
      permissionType: selectedPermissionType,
      reason: reasonCtrl.text,
      startDate: startDate,
      endDate: endDate,
    );
    if (ok && mounted) {
      setState(() => activeTab = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardBg = theme.cardColor;
    final scaffoldBg = theme.brightness == Brightness.dark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final borderColor = theme.dividerColor.withOpacity(0.08);
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary = theme.colorScheme.onSurface.withOpacity(0.55);

    final bool canManage = widget.controller.canManageCurrentSession;
    final bool isPrayer = widget.controller.isMenstruationPermitEnabledForCurrentSession;
    final double maxH = MediaQuery.of(context).size.height * 0.88;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: Container(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 18,
        ),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Obx(() {
          final customPerms = widget.controller.activeCustomPermissions;
          final instPerms = widget.controller.activeInstitutionPermissions;
          final permStats = widget.controller.permissionStatsSummary;

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.22),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isPrayer ? AppHelper.translate('activity_and_menstruation_permissions_sheet_title') : AppHelper.translate('student_permissions_in_activity_sheet_title'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          "${widget.controller.selectedSession.value?.title ?? '-'} • ${AppHelper.translate('class')} ${widget.controller.selectedClass.value?.name ?? '-'} • ${DateFormat('dd MMM yyyy').format(widget.controller.selectedDate.value)}",
                          style: TextStyle(fontSize: 11, color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (canManage && widget.onOpenFullForm != null)
                    DynamicButton(
                      onTap: widget.onOpenFullForm,
                      backgroundColor: isPrayer ? _colorMenstruation : _primarySoft,
                      borderRadius: BorderRadius.circular(8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      builder: (_) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Remix.external_link_line, size: 13, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            isPrayer ? AppHelper.translate('open_permission_or_menstruation_form_btn') : AppHelper.translate('open_permission_form_btn'),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: scaffoldBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor),
                      ),
                      child: Icon(Remix.close_line, size: 17, color: textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Ringkasan Statistik Bentuk Izin di dalam BottomSheet
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: scaffoldBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      "${AppHelper.translate('total_permissions_label')}: ${permStats.totalPermissions} (${permStats.permissionRatePct.toStringAsFixed(0)}%)",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _primarySoft,
                      ),
                    ),
                    if (isPrayer || permStats.menstruationCount > 0)
                      Text(
                        "${AppHelper.translate('menstruation_short')}: ${permStats.menstruationCount}",
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _colorMenstruation,
                        ),
                      ),
                    Text(
                      "${AppHelper.translate('dispensation')}: ${permStats.dispensationCount}",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _colorDispensation,
                      ),
                    ),
                    Text(
                      "${AppHelper.translate('permission')}: ${permStats.regularPermitCount}",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _colorPerm,
                      ),
                    ),
                    Text(
                      "${AppHelper.translate('sick')}: ${permStats.sickCount}",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _colorSick,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Tab Selector
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: scaffoldBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSheetTabButton(
                        label: "${AppHelper.translate('custom_activity_permission_source')} (${customPerms.length})",
                        active: activeTab == 0,
                        onTap: () => setState(() => activeTab = 0),
                        cardBg: cardBg,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
                    ),
                    Expanded(
                      child: _buildSheetTabButton(
                        label: "${AppHelper.translate('school_permission_source')} (${instPerms.length})",
                        active: activeTab == 1,
                        onTap: () => setState(() => activeTab = 1),
                        cardBg: cardBg,
                        textPrimary: textPrimary,
                        textSecondary: textSecondary,
                      ),
                    ),
                    if (canManage)
                      Expanded(
                        child: _buildSheetTabButton(
                          label: "+ ${AppHelper.translate('quick_input_permission_tab')}",
                          active: activeTab == 2,
                          onTap: () => setState(() => activeTab = 2),
                          cardBg: cardBg,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: activeTab == 0
                      ? _buildCustomPermsList(
                          customPerms,
                          scaffoldBg,
                          borderColor,
                          textPrimary,
                          textSecondary,
                          canManage,
                        )
                      : activeTab == 1
                      ? _buildInstitutionPermsList(
                          instPerms,
                          scaffoldBg,
                          borderColor,
                          textPrimary,
                          textSecondary,
                        )
                      : _buildAddPermissionForm(
                          cardBg,
                          scaffoldBg,
                          borderColor,
                          textPrimary,
                          textSecondary,
                          isPrayer,
                        ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildSheetTabButton({
    required String label,
    required bool active,
    required VoidCallback onTap,
    required Color cardBg,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6.5),
        decoration: BoxDecoration(
          color: active ? cardBg : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? textPrimary : textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildCustomPermsList(
    List<CustomAttendancePermissionModel> list,
    Color scaffoldBg,
    Color borderColor,
    Color textPrimary,
    Color textSecondary,
    bool canManage,
  ) {
    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Column(
            children: [
              Icon(
                Remix.heart_pulse_line,
                size: 34,
                color: textSecondary.withOpacity(0.35),
              ),
              const SizedBox(height: 8),
              Text(
                AppHelper.translate('no_active_custom_permissions_on_session'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: list.map((perm) {
        final isHaid = perm.permissionType == 'menstruation';
        final isDisp = perm.permissionType == 'dispensation';
        final color = isHaid ? _colorMenstruation : (isDisp ? _colorDispensation : (perm.permissionType == 'sick' ? _colorSick : _colorPerm));
        final days = perm.totalDurationDays;
        final dayIdx = perm.dayNumberOn(widget.controller.selectedDate.value);

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scaffoldBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.30)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      perm.permissionTypeLabel.toUpperCase(),
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      perm.studentName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  if (canManage) ...[
                    if (days > 1 && dayIdx > 1)
                      TextButton(
                        onPressed: () => widget.controller.endOrDeleteCustomPermission(
                          perm,
                          endYesterday: true,
                        ),
                        child: Text(
                          isHaid ? AppHelper.translate('menstruation_ended_today_btn') : AppHelper.translate('end_permission_today_btn'),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _primarySoft,
                          ),
                        ),
                      ),
                    IconButton(
                      icon: const Icon(Remix.delete_bin_line, size: 16, color: Colors.redAccent),
                      tooltip: AppHelper.translate('delete_permission'),
                      onPressed: () => widget.controller.endOrDeleteCustomPermission(perm),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                days > 1
                    ? AppHelper.translate(
                        'permission_valid_range_day_n_of_m',
                        args: [perm.formattedDateRange, dayIdx.toString(), days.toString()],
                      )
                    : "${AppHelper.translate('valid_period')}: ${perm.formattedDateRange}",
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textPrimary),
              ),
              if (perm.reason.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  "${AppHelper.translate('notes')}: ${perm.reason} • ${AppHelper.translate('recorded_by')}: ${perm.issuerName ?? AppHelper.translate('officer')}",
                  style: TextStyle(fontSize: 10.5, color: textSecondary),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildInstitutionPermsList(
    List<StudentPermissionModel> list,
    Color scaffoldBg,
    Color borderColor,
    Color textPrimary,
    Color textSecondary,
  ) {
    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Column(
            children: [
              Icon(
                Remix.file_shield_2_line,
                size: 34,
                color: textSecondary.withOpacity(0.35),
              ),
              const SizedBox(height: 8),
              Text(
                AppHelper.translate('no_active_school_permissions_on_date'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: list.map((perm) {
        final isSick = perm.attendanceStatus == 'sick';
        final color = isSick ? _colorSick : _colorPerm;
        final stModel = widget.controller.classStudentsList.firstWhereOrNull(
          (s) => s.userId == perm.studentId,
        );
        final stName = stModel?.name ?? widget.controller.currentRecap.value?.attendanceData[perm.studentId]?.name ?? perm.studentId;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scaffoldBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  isSick ? Remix.heart_pulse_line : Remix.mail_check_line,
                  size: 16,
                  color: color,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            stName,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            perm.isFullDay ? AppHelper.translate('school_full_day_permission_badge') : AppHelper.translate('school_slot_permission_badge'),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      "${AppHelper.translate(perm.attendanceStatus)} • ${perm.reason}",
                      style: TextStyle(fontSize: 11, color: textPrimary),
                    ),
                    Text(
                      "${AppHelper.translate('recorded_by')}: ${perm.issuerName ?? AppHelper.translate('officer')}",
                      style: TextStyle(fontSize: 10.5, color: textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAddPermissionForm(
    Color cardBg,
    Color scaffoldBg,
    Color borderColor,
    Color textPrimary,
    Color textSecondary,
    bool isPrayer,
  ) {
    final students = widget.controller.classStudentsList;
    final maxMenstruationDays = widget.controller.selectedSession.value?.defaultMenstruationDays ?? 7;

    final permTypes = [
      if (isPrayer)
        {
          'id': 'menstruation',
          'label': AppHelper.translate('menstruation_leave_option_title'),
          'color': _colorMenstruation,
        },
      {
        'id': 'permission',
        'label': AppHelper.translate('activity_permission'),
        'color': _colorPerm,
      },
      {
        'id': 'dispensation',
        'label': AppHelper.translate('dispensation_or_duty_title'),
        'color': _colorDispensation,
      },
      {
        'id': 'sick',
        'label': AppHelper.translate('sick'),
        'color': _colorSick,
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('select_student_label'),
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: textSecondary),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: scaffoldBg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: borderColor),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<StudentAdmissionModel>(
              value: selectedStudent,
              isExpanded: true,
              items: students.map((s) {
                return DropdownMenuItem(
                  value: s,
                  child: Text(
                    s.name ?? '-',
                    style: TextStyle(fontSize: 12.5, color: textPrimary),
                  ),
                );
              }).toList(),
              onChanged: (val) => setState(() => selectedStudent = val),
            ),
          ),
        ),
        const SizedBox(height: 12),

        Text(
          AppHelper.translate('permission_form_type_label'),
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: textSecondary),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: permTypes.map((pt) {
            final id = pt['id'] as String;
            final label = pt['label'] as String;
            final color = pt['color'] as Color;
            final selected = selectedPermissionType == id;
            return InkWell(
              onTap: () => setState(() {
                final defaultM = CustomAttendancePermissionModel.defaultReasonForType('menstruation');
                selectedPermissionType = id;
                if (id == 'menstruation') {
                  reasonCtrl.text = defaultM;
                } else if (reasonCtrl.text == defaultM) {
                  reasonCtrl.clear();
                }
              }),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: selected ? color.withOpacity(0.12) : scaffoldBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: selected ? color : borderColor),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? color : textPrimary,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),

        Text(
          AppHelper.translate('permission_duration_and_date_range_title'),
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: textSecondary),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [1, 3, 5, maxMenstruationDays].toSet().toList().map((dCount) {
            final curDiff = endDate.difference(startDate).inDays + 1;
            final isSel = curDiff == dCount;
            return InkWell(
              onTap: () => setState(() {
                endDate = startDate.add(Duration(days: dCount - 1));
              }),
              borderRadius: BorderRadius.circular(7),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                decoration: BoxDecoration(
                  color: isSel ? _primarySoft : scaffoldBg,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: isSel ? _primarySoft : borderColor),
                ),
                child: Text(
                  dCount == 1 ? AppHelper.translate('one_day_today_only') : "$dCount ${AppHelper.translate('days_label')}",
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isSel ? Colors.white : textPrimary,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => _pickPermDate(isEnd: false),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: scaffoldBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "${AppHelper.translate('start_date')}: ${DateFormat('dd MMM yyyy').format(startDate)}",
                        style: TextStyle(fontSize: 11, color: textPrimary),
                      ),
                      Icon(Remix.calendar_line, size: 14, color: textSecondary),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: () => _pickPermDate(isEnd: true),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: scaffoldBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "${AppHelper.translate('end_date')}: ${DateFormat('dd MMM yyyy').format(endDate)}",
                        style: TextStyle(fontSize: 11, color: textPrimary),
                      ),
                      Icon(Remix.calendar_line, size: 14, color: textSecondary),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),
        TextField(
          controller: reasonCtrl,
          maxLines: 2,
          style: TextStyle(fontSize: 12, color: textPrimary),
          decoration: InputDecoration(
            hintText: AppHelper.translate('permission_reason_hint'),
            hintStyle: TextStyle(fontSize: 11.5, color: textSecondary),
            filled: true,
            fillColor: scaffoldBg,
            contentPadding: const EdgeInsets.all(11),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: borderColor),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: Obx(
            () => DynamicButton(
              onTap: widget.controller.isSavingPermission.value ? null : _submitNewPermission,
              backgroundColor: selectedPermissionType == 'menstruation' ? _colorMenstruation : _primarySoft,
              borderRadius: BorderRadius.circular(10),
              padding: const EdgeInsets.symmetric(vertical: 11),
              isLoading: widget.controller.isSavingPermission.value,
              builder: (_) => Text(
                AppHelper.translate('save_activity_permission_btn'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CustomStickyFilterDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _CustomStickyFilterDelegate({required this.child, required this.height});

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: height,
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  bool shouldRebuild(covariant _CustomStickyFilterDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}
