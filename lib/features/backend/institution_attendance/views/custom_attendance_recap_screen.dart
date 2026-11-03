import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/custom_attendance_recap_controller.dart';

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

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorAbsent = const Color(0xFFF43F5E);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorLate = const Color(0xFFF97316);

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
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (ctx) => _CustomEditStatusBottomSheet(
        studentId: studentId,
        detail: detail,
        controller: controller,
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
    final int total = recap?.totalStudents ?? 0;
    final int present = recap?.presentCount ?? 0;
    final int lateCount = recap?.lateCount ?? 0;
    final int earlyCount = recap?.earlyCount ?? 0;
    final int permit = recap?.permitCount ?? 0;
    final int sick = recap?.sickCount ?? 0;
    final int absent = recap?.absentCount ?? 0;

    final int effectivePresent = present + lateCount + earlyCount;
    final int rate = total > 0 ? ((effectivePresent / total) * 100).clamp(0, 100).round() : 0;

    final activeSession = controller.selectedSession.value;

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
                        absentCount: absent,
                        presentColor: _colorPresent,
                        lateColor: _colorLate,
                        permColor: _colorPerm,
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Obx(() {
              final r = controller.currentRecap.value;
              final lateAndEarlyCount = r?.lateAndEarlyCount ?? (r?.attendanceData.values.where((d) => d.finalStatus == 'late_and_early').length ?? 0);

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
                (
                  'permission',
                  AppHelper.translate('permission'),
                  r?.permitCount ?? 0,
                  _colorPerm,
                ),
                (
                  'sick',
                  AppHelper.translate('sick'),
                  r?.sickCount ?? 0,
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
        ],
      ),
    );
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
                            // Top Bar: Date Picker + Pilih Kegiatan + Finalize/Sync Actions
                            Row(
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
                                const Spacer(),
                                Obx(() {
                                  final isFinalized = controller.currentRecap.value?.isFinalized == true;
                                  final hasData = controller.currentRecap.value != null;
                                  final ready = controller.selectedSession.value != null && controller.selectedClass.value != null && controller.isSessionActiveOnSelectedDate && controller.canManageCurrentSession;

                                  if (!ready) return const SizedBox.shrink();

                                  return Row(
                                    children: [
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

                    // --- SECTION 2: STICKY SEARCH HEADER ---
                    Obx(() {
                      if (controller.selectedSession.value != null && controller.selectedClass.value != null && controller.isSessionActiveOnSelectedDate) {
                        return SliverPersistentHeader(
                          pinned: true,
                          delegate: _CustomStickyFilterDelegate(
                            height: 88,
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
                                      Obx(() {
                                        if (controller.activeFilters.isNotEmpty) {
                                          return InkWell(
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

    final String statusLabel = AppHelper.translate(detail.finalStatus);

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
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: _borderColor),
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
                                color: _textPrimary,
                              ),
                            ),
                            if (detail.isManualOverride) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Remix.edit_2_fill,
                                size: 8.5,
                                color: _textSecondary,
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
                              color: _primarySoft,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
  final int absentCount;
  final Color presentColor;
  final Color lateColor;
  final Color permColor;
  final Color absentColor;
  final bool isDark;

  _CustomRecapDonutChartPainter({
    required this.presentCount,
    required this.lateEarlyCount,
    required this.permSickCount,
    required this.absentCount,
    required this.presentColor,
    required this.lateColor,
    required this.permColor,
    required this.absentColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 7.5;
    final Rect rect = Offset(strokeWidth / 2, strokeWidth / 2) & Size(size.width - strokeWidth, size.height - strokeWidth);

    final int total = presentCount + lateEarlyCount + permSickCount + absentCount;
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
  bool isFetchingRaw = false;
  late String localStatus;
  late TextEditingController noteController;
  late bool localIsOverride;

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorAbsent = const Color(0xFFF43F5E);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorLate = const Color(0xFFF97316);

  @override
  void initState() {
    super.initState();
    localStatus = widget.detail.finalStatus;
    localIsOverride = widget.detail.isManualOverride;
    noteController = TextEditingController(text: widget.detail.notes ?? '');
  }

  @override
  void dispose() {
    noteController.dispose();
    super.dispose();
  }

  Future<void> _handleReset() async {
    setState(() => isFetchingRaw = true);
    final rawData = await widget.controller.fetchRawStudentStatus(widget.studentId);
    if (!mounted) return;
    setState(() {
      localStatus = rawData['status'];
      noteController.text = rawData['note'] ?? '';
      localIsOverride = false;
      isFetchingRaw = false;
    });
  }

  void _onApply() {
    final bool isChanged = (localStatus != widget.detail.finalStatus) || (noteController.text.trim() != (widget.detail.notes ?? '')) || (localIsOverride != widget.detail.isManualOverride);

    widget.controller.updateStudentStatus(
      widget.studentId,
      localStatus,
      noteController.text,
      isChanged: isChanged,
      isManualOverride: localIsOverride,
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

    return Stack(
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
                          "${AppHelper.translate('class')} ${widget.detail.className} • ${AppHelper.translate('change_attendance_status')}",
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
              const SizedBox(height: 16),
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
              const SizedBox(height: 16),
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
