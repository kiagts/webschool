import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/student_point/views/student_point_recap_screen.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/custom_attendance_recap_controller.dart';
import 'custom_attendance_permission_form_screen.dart';
import 'custom_attendance_permission_list_screen.dart';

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

  /// Smart View Toggle:
  /// `true` = Tampilkan badge alasan perizinan di bawah baris siswa, `false` = Mode Ringkas
  final RxBool _showInlinePermissionBadges = true.obs;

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

  String _formatStatusLabel(String status) {
    if (status == 'late_and_early') {
      return AppHelper.translate('late_and_early');
    }
    if (status == 'skipping_activity') {
      return AppHelper.translate('skipping_activity_badge');
    }
    if (status == 'absent_from_school') {
      return AppHelper.translate('absent_from_school_badge');
    }
    if (status == 'menstruation' || status == 'dispensation') {
      return AppHelper.translate('permission');
    }
    return AppHelper.translate(status);
  }

  Future<void> _openPermissionFormScreen({
    String? preselectedStudentId,
    CustomAttendancePermissionModel? existingPermission,
  }) async {
    final res = await AppRoutes.pushGlobalScreen<bool>(
      child: CustomAttendancePermissionFormScreen(
        initialSession: controller.selectedSession.value,
        initialClassId: controller.selectedClass.value?.id,
        initialDate: controller.selectedDate.value,
        preselectedStudentId: preselectedStudentId,
        existingPermission: existingPermission,
      ),
    );
    if (res == true) {
      await controller.refreshAfterPermissionForm();
    }
  }

  /// Membuka Halaman Khusus Daftar Perizinan Siswa & Statistik (`CustomAttendancePermissionListScreen`)
  Future<void> _openPermissionListScreen() async {
    final res = await AppRoutes.pushGlobalScreen<bool>(
      child: CustomAttendancePermissionListScreen(
        initialSession: controller.selectedSession.value,
        initialClassId: controller.selectedClass.value?.id,
        initialDate: controller.selectedDate.value,
      ),
    );
    if (res == true) {
      await controller.refreshAfterPermissionForm();
    }
  }

  Future<void> _openPointRecapScreen() async {
    await AppRoutes.pushGlobalScreen(
      child: StudentPointRecapScreen(
        initialClassId: controller.selectedClass.value?.id,
        initialDate: controller.selectedDate.value,
      ),
    );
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
                                fontWeight: FontWeight.w600,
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
                          onTap: () => controller.setCategoryFilter(
                            'extracurricular',
                          ),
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
              fontWeight: FontWeight.w600,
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: selected ? _primarySoft : _textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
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
                    Wrap(
                      spacing: 6,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          "${s.formattedScheduleLabel} • ${s.startTime} - ${s.endTime}",
                          style: TextStyle(
                            fontSize: 10.5,
                            color: _textSecondary,
                          ),
                        ),
                        if (s.enableMenstruationPermit || s.category == 'prayer')
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: _colorMenstruation.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              AppHelper.translate('menstruation_short'),
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: _colorMenstruation,
                              ),
                            ),
                          ),
                      ],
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
                  fontWeight: FontWeight.w600,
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
                title: controller.isAllClassesMode.value ? "${AppHelper.translate('soft_sync')} (${AppHelper.translate('all_classes')})" : AppHelper.translate('soft_sync'),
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
                title: controller.isAllClassesMode.value ? "${AppHelper.translate('hard_sync')} (${AppHelper.translate('all_classes')})" : AppHelper.translate('hard_sync'),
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
              if (!controller.isAllClassesMode.value && controller.availableClasses.length > 1) ...[
                const SizedBox(height: 10),
                _buildSyncOptionTile(
                  title: AppHelper.translate('recap_and_finalize_all_classes_btn'),
                  subtitle: AppHelper.translate(
                    'recap_and_finalize_all_classes_desc',
                  ),
                  icon: Remix.stack_line,
                  color: _colorPresent,
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.compileAndSaveAllClassesRecap(
                      isFinal: true,
                      isHardSync: false,
                    );
                  },
                ),
              ],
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
                        permCount: permit,
                        sickCount: sick,
                        absentCount: absent,
                        presentColor: _colorPresent,
                        lateColor: _colorLate,
                        permColor: _colorPerm,
                        sickColor: _colorSick,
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
                            fontWeight: FontWeight.w600,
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
                                fontWeight: FontWeight.w600,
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
                          AppHelper.translate('permission'),
                          permit,
                          _colorPerm,
                        ),
                        _buildMiniLegendMetric(
                          AppHelper.translate('sick'),
                          sick,
                          _colorSick,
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

          // Grafik Distribusi Jam Kehadiran Dinamis (Menyesuaikan Jam Mulai & Selesai Kegiatan)
          Builder(
            builder: (_) {
              final buckets = controller.arrivalDistributionBuckets;
              final timeRangeLabel = activeSession != null ? '${activeSession.startTime} - ${activeSession.endTime}' : '';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Divider(height: 1, color: _borderColor),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          timeRangeLabel.isNotEmpty
                              ? AppHelper.translate(
                                  'attendance_time_chart_with_range',
                                  args: [timeRangeLabel],
                                )
                              : AppHelper.translate(
                                  'attendance_time_chart_title',
                                ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: _colorPresent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            AppHelper.translate('present'),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              color: _textSecondary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: _colorLate,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            AppHelper.translate('late'),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              color: _textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 44,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _CustomArrivalHistogramPainter(
                        buckets: buckets,
                        onTimeColor: _colorPresent,
                        lateColor: _colorLate,
                        textColor: _textSecondary,
                        isDark: _isDark,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // Filter Chips Kehadiran (Hadir, Telat, Pulang Cepat, Telat & Cepat, Izin, Sakit, Absen)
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
                (
                  'skipping_activity',
                  AppHelper.translate('skipping_activity_badge'),
                  r?.skippingActivityCount ?? 0,
                  const Color(0xFFE11D48),
                ),
                (
                  'absent_from_school',
                  AppHelper.translate('absent_from_school_badge'),
                  r?.absentFromSchoolCount ?? 0,
                  const Color(0xFF64748B),
                ),
              ];

              return Row(
                children: filterItems.map((item) {
                  final bool isSelected = controller.activeFilters.contains(
                    item.$1,
                  );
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
          final clsName = controller.isAllClassesMode.value ? AppHelper.translate('all_classes') : controller.selectedClass.value?.name;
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
                    fontWeight: FontWeight.w600,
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
            final isFinalized = controller.currentRecap.value?.isFinalized == true;
            final hasUnsavedChanges = controller.hasUnsavedChanges.value;
            final canSync = controller.selectedSession.value != null && controller.hasClassOrAllSelected && controller.canManageCurrentSession && !isFinalized;
            if (controller.isLoading.value) return const SizedBox.shrink();

            return Row(
              children: [
                if (canSync)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Center(
                      child: DynamicButton(
                        onTap: _showSyncOptionsBottomSheet,
                        backgroundColor: _primarySoft,
                        borderRadius: BorderRadius.circular(8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        builder: (_) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              hasData ? Remix.refresh_line : Remix.download_cloud_2_line,
                              size: 13.5,
                              color: Colors.white,
                            ),
                            if (!isMobile || !hasUnsavedChanges) ...[
                              const SizedBox(width: 4),
                              Text(
                                hasData ? AppHelper.translate('sync') : AppHelper.translate('pull_data'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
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
        if (controller.isLoading.value || !isMobile || controller.selectedSession.value == null || !controller.hasClassOrAllSelected || !controller.canManageCurrentSession) {
          return const SizedBox.shrink();
        }
        final isFinalized = controller.isAllClassesMode.value ? controller.areAllClassesFinalized : (controller.currentRecap.value?.isFinalized == true);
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
                            // Top Bar: Date Picker + Pilih Kegiatan + Tombol Buka Halaman Daftar Izin + Tambah Izin + Finalize/Sync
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
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _scaffoldBg,
                                              borderRadius: BorderRadius.circular(9),
                                              border: Border.all(
                                                color: _borderColor,
                                              ),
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
                                                  DateFormat(
                                                    isMobile ? 'dd MMM yy' : 'dd MMM yyyy',
                                                  ).format(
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
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: _showSessionCategorizedBottomSheet,
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: isMobile ? 9 : 11,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _scaffoldBg,
                                              borderRadius: BorderRadius.circular(9),
                                              border: Border.all(
                                                color: _borderColor,
                                              ),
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
                                                  isMobile
                                                      ? AppHelper.translate(
                                                          'session',
                                                        )
                                                      : AppHelper.translate(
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
                                        const SizedBox(width: 6),
                                        // Tombol Navigasi ke Halaman Khusus Daftar Perizinan Siswa & Statistik
                                        Obx(() {
                                          if (controller.selectedSession.value == null || !controller.hasClassOrAllSelected) {
                                            return const SizedBox.shrink();
                                          }
                                          final permCount = controller.totalActivePermissionsCount;
                                          return Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              InkWell(
                                                onTap: _openPermissionListScreen,
                                                borderRadius: BorderRadius.circular(9),
                                                child: Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal: isMobile ? 9 : 11,
                                                    vertical: 7,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: permCount > 0 ? _colorPerm.withOpacity(0.10) : _scaffoldBg,
                                                    borderRadius: BorderRadius.circular(
                                                      9,
                                                    ),
                                                    border: Border.all(
                                                      color: permCount > 0
                                                          ? _colorPerm.withOpacity(
                                                              0.40,
                                                            )
                                                          : _borderColor,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Remix.file_shield_2_line,
                                                        size: 14,
                                                        color: _colorPerm,
                                                      ),
                                                      const SizedBox(width: 5),
                                                      Text(
                                                        isMobile ? "${AppHelper.translate('permit')} ($permCount)" : "${AppHelper.translate('student_permission_list')} ($permCount)",
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.w600,
                                                          fontSize: 11.5,
                                                          color: permCount > 0 ? _colorPerm : _textPrimary,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              if (controller.canAccessStudentPointRecap) ...[
                                                const SizedBox(width: 6),
                                                InkWell(
                                                  onTap: _openPointRecapScreen,
                                                  borderRadius: BorderRadius.circular(9),
                                                  child: Container(
                                                    padding: EdgeInsets.symmetric(
                                                      horizontal: isMobile ? 9 : 11,
                                                      vertical: 7,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFF8B5CF6,
                                                      ).withOpacity(0.10),
                                                      borderRadius: BorderRadius.circular(
                                                        9,
                                                      ),
                                                      border: Border.all(
                                                        color: const Color(
                                                          0xFF8B5CF6,
                                                        ).withOpacity(0.38),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        const Icon(
                                                          Remix.medal_2_line,
                                                          size: 14,
                                                          color: Color(
                                                            0xFF8B5CF6,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 5),
                                                        Text(
                                                          isMobile
                                                              ? AppHelper.translate(
                                                                  'points_short',
                                                                )
                                                              : AppHelper.translate(
                                                                  'point_recap_btn',
                                                                ),
                                                          style: const TextStyle(
                                                            fontWeight: FontWeight.w600,
                                                            fontSize: 11.5,
                                                            color: Color(
                                                              0xFF8B5CF6,
                                                            ),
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
                                                      padding: EdgeInsets.symmetric(
                                                        horizontal: isMobile ? 8 : 10,
                                                        vertical: 7,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: _primarySoft.withOpacity(0.10),
                                                        borderRadius: BorderRadius.circular(
                                                          9,
                                                        ),
                                                        border: Border.all(
                                                          color: _primarySoft.withOpacity(0.35),
                                                        ),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            Remix.add_circle_line,
                                                            size: 14,
                                                            color: _primarySoft,
                                                          ),
                                                          if (!isMobile) ...[
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            Text(
                                                              AppHelper.translate(
                                                                'add_permission_btn',
                                                              ),
                                                              style: TextStyle(
                                                                fontWeight: FontWeight.w600,
                                                                fontSize: 11.5,
                                                                color: _primarySoft,
                                                              ),
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ],
                                          );
                                        }),
                                      ],
                                    ),
                                    Obx(() {
                                      final isFinalized = controller.isAllClassesMode.value ? controller.areAllClassesFinalized : (controller.currentRecap.value?.isFinalized == true);
                                      final hasData = controller.currentRecap.value != null || controller.studentDetailsMap.isNotEmpty;
                                      final ready = controller.selectedSession.value != null && controller.hasClassOrAllSelected && controller.canManageCurrentSession;

                                      if (!ready) {
                                        return const SizedBox.shrink();
                                      }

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
                                                    AppHelper.translate(
                                                      'finalize',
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
                                            const SizedBox(width: 8),
                                          ],
                                          if (!isFinalized)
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
                                                        ? AppHelper.translate(
                                                            'sync',
                                                          )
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

                            // KATEGORISASI TIPE JADWAL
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
                                                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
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

                            // Horizontal Session Selector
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
                                          onTap: () => controller.changeSession(
                                            session,
                                          ),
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
                                                    borderRadius: BorderRadius.circular(
                                                      4,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    _scheduleBadgeLabel(
                                                      session,
                                                    ),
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

                            // Classroom Selector Strip (Semua Kelas + Per Kelas)
                            if (controller.availableClasses.isNotEmpty) ...[
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        right: 6.0,
                                      ),
                                      child: InkWell(
                                        onTap: () => controller.changeClass(null),
                                        borderRadius: BorderRadius.circular(8),
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 150,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: controller.isAllClassesMode.value ? _primarySoft : _scaffoldBg,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: controller.isAllClassesMode.value ? _primarySoft : _borderColor,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Remix.stack_line,
                                                size: 12.5,
                                                color: controller.isAllClassesMode.value ? Colors.white : _textSecondary,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                "${AppHelper.translate('all_classes')} (${controller.availableClasses.length})",
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: controller.isAllClassesMode.value ? FontWeight.w600 : FontWeight.w500,
                                                  color: controller.isAllClassesMode.value ? Colors.white : _textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    ...controller.availableClasses.map((
                                      cls,
                                    ) {
                                      final isSelected = !controller.isAllClassesMode.value && controller.selectedClass.value?.id == cls.id;
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 6.0,
                                        ),
                                        child: InkWell(
                                          onTap: () => controller.changeClass(cls),
                                          borderRadius: BorderRadius.circular(8),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 150,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSelected ? _textPrimary : _scaffoldBg,
                                              borderRadius: BorderRadius.circular(
                                                8,
                                              ),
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
                                    }),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Analytics Card (Bersih tanpa blok daftar perizinan yang mengganggu)
                            Obx(() {
                              if (controller.selectedSession.value != null && controller.hasClassOrAllSelected && controller.isSessionActiveOnSelectedDate) {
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

                    // --- SECTION 2: STICKY SEARCH & SMART VIEW HEADER ---
                    Obx(() {
                      if (controller.selectedSession.value != null && controller.hasClassOrAllSelected && controller.isSessionActiveOnSelectedDate) {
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
                                      Expanded(
                                        child: Text(
                                          "${AppHelper.translate('student_list')} (${controller.filteredStudentDetails.length})",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12.5,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Obx(() {
                                        final showPermBadges = _showInlinePermissionBadges.value;
                                        return InkWell(
                                          onTap: () => _showInlinePermissionBadges.value = !showPermBadges,
                                          borderRadius: BorderRadius.circular(
                                            7,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _scaffoldBg,
                                              borderRadius: BorderRadius.circular(7),
                                              border: Border.all(
                                                color: _borderColor,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  showPermBadges ? Remix.file_shield_2_line : Remix.list_check_2,
                                                  size: 12,
                                                  color: _textSecondary,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  isMobile
                                                      ? (showPermBadges
                                                            ? AppHelper.translate(
                                                                'details',
                                                              )
                                                            : AppHelper.translate(
                                                                'compact_view',
                                                              ))
                                                      : (showPermBadges
                                                            ? AppHelper.translate(
                                                                'view_permission_details',
                                                              )
                                                            : AppHelper.translate(
                                                                'compact_view',
                                                              )),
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
                                            padding: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            child: InkWell(
                                              onTap: () => controller.toggleFilter('all'),
                                              child: Text(
                                                isMobile
                                                    ? AppHelper.translate(
                                                        'reset',
                                                      )
                                                    : AppHelper.translate(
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
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                          borderSide: BorderSide(
                                            color: _borderColor,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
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
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(40.0),
                                child: Column(
                                  children: [
                                    Icon(
                                      Remix.calendar_close_line,
                                      size: 36,
                                      color: _colorLate.withOpacity(0.65),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      AppHelper.translate(
                                        'event_not_scheduled_on_date',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "${s.title} • ${s.formattedScheduleLabel}",
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        if (!controller.hasClassOrAllSelected) {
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
                                    if (controller.currentRecap.value == null && controller.canManageCurrentSession) ...[
                                      const SizedBox(height: 14),
                                      DynamicButton(
                                        onTap: _showSyncOptionsBottomSheet,
                                        backgroundColor: _primarySoft,
                                        borderRadius: BorderRadius.circular(10),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 9,
                                        ),
                                        builder: (_) => Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Remix.download_cloud_2_line,
                                              size: 15,
                                              color: Colors.white,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              AppHelper.translate('sync_now'),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        return SliverList(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final entry = controller.filteredStudentDetails[index];
                            return _buildMinimalistStudentRow(
                              entry.key,
                              entry.value,
                            );
                          }, childCount: controller.filteredStudentDetails.length),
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
    } else if (detail.finalStatus == 'permission' || detail.finalStatus == 'menstruation' || detail.finalStatus == 'dispensation') {
      statusColor = _colorPerm;
    } else if (detail.finalStatus == 'sick') {
      statusColor = _colorSick;
    } else if (detail.finalStatus == 'late_and_early') {
      statusColor = Colors.deepOrange;
    } else if (detail.finalStatus == 'absent_from_school' || detail.isAbsentFromSchool) {
      statusColor = const Color(0xFF64748B);
    }

    final inTime = detail.checkIn.time != null ? DateFormat('HH:mm').format(detail.checkIn.time!.toDate()) : '--:--';
    final outTime = detail.checkOut.time != null ? DateFormat('HH:mm').format(detail.checkOut.time!.toDate()) : '--:--';
    final isFinalized = controller.currentRecap.value?.isFinalized == true;
    final requireCheckOut = controller.selectedSession.value?.requireCheckOut ?? false;

    final String statusLabel = _formatStatusLabel(detail.finalStatus);

    return Obx(() {
      final bool showPermBadge = _showInlinePermissionBadges.value;
      final activeCustomPerm = controller.getCustomPermissionForStudent(
        studentId,
      );
      final activeInstPerms = controller.getInstitutionPermissionsForStudent(
        studentId,
      );

      // Ringkasan label Alasan & Sumber Perizinan
      String? permBadgeText;
      Color permBadgeColor = _colorPerm;
      IconData permBadgeIcon = Remix.file_shield_2_line;

      if (activeCustomPerm != null || detail.hasCustomPermission || detail.isMenstruation || detail.isDispensation) {
        final isHaid = (activeCustomPerm?.isMenstruation ?? false) || detail.isMenstruation;
        final isDisp = (activeCustomPerm?.isDispensation ?? false) || detail.isDispensation;
        permBadgeColor = isHaid ? _colorMenstruation : (isDisp ? _colorDispensation : _colorPerm);
        permBadgeIcon = isHaid ? Remix.heart_pulse_line : (isDisp ? Remix.award_line : Remix.shield_check_line);

        if (activeCustomPerm != null) {
          final days = activeCustomPerm.totalDurationDays;
          final dayIdx = activeCustomPerm.dayNumberOn(
            controller.selectedDate.value,
          );
          permBadgeText = isHaid
              ? (days > 1
                    ? AppHelper.translate(
                        'menstruation_badge_day_n_of_m',
                        args: [
                          dayIdx.toString(),
                          days.toString(),
                          DateFormat(
                            'dd MMM',
                          ).format(activeCustomPerm.startDate.toDate()),
                          DateFormat(
                            'dd MMM',
                          ).format(activeCustomPerm.endDate.toDate()),
                        ],
                      )
                    : "${AppHelper.translate('menstruation_leave')} • ${activeCustomPerm.reason}")
              : "${activeCustomPerm.permissionTypeLabel} • ${activeCustomPerm.reason}";
        } else if (detail.isMenstruation) {
          permBadgeText = "${AppHelper.translate('menstruation_leave')} • ${detail.notes ?? AppHelper.translate('default_reason_menstruation')}";
        } else if (detail.isDispensation) {
          permBadgeText = "${AppHelper.translate('dispensation')} • ${detail.notes ?? '-'}";
        } else {
          permBadgeText = "${AppHelper.translate('custom_activity_permission_source')}${detail.notes != null && detail.notes!.isNotEmpty ? ' • ${detail.notes}' : ''}";
        }
      } else if (activeInstPerms.isNotEmpty || detail.hasInstitutionPermission) {
        final fullDay = activeInstPerms.firstWhereOrNull((p) => p.isFullDay);
        permBadgeColor = fullDay?.attendanceStatus == 'sick' ? _colorSick : _colorPerm;
        permBadgeIcon = Remix.hospital_line;
        permBadgeText = "${AppHelper.translate('school_full_day_permission_badge')} • ${fullDay?.reason ?? detail.notes ?? '-'}";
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
                    fontWeight: FontWeight.w600,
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
                        // Badge Status Kehadiran (Hadir / Telat / Pulang Cepat / Izin / Sakit / Absen)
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
                        if (controller.isAllClassesMode.value && detail.className.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5.5,
                              vertical: 1.5,
                            ),
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              detail.className,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: _primarySoft,
                              ),
                            ),
                          ),
                        ],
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

                    // Badge Deteksi Silang: Bolos Kegiatan (Masuk Sekolah) vs Tidak Masuk Sekolah (Alpa Harian) + Poin
                    if (detail.isAnyAbsent || detail.earnedPoints > 0) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        children: [
                          if (detail.isSkippingActivity)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE11D48).withOpacity(0.10),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: const Color(0xFFE11D48).withOpacity(0.35),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Remix.error_warning_line,
                                    size: 11,
                                    color: Color(0xFFE11D48),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    AppHelper.translate('skipping_activity_while_at_school'),
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFE11D48),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (detail.isAbsentFromSchool)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF64748B).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: const Color(0xFF64748B).withOpacity(0.35),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Remix.user_unfollow_line,
                                    size: 11,
                                    color: Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    AppHelper.translate('absent_from_school_and_activity'),
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (detail.earnedPoints > 0)
                            Builder(
                              builder: (_) {
                                final bool isPositiveReward = detail.behaviorType == 'reward_on_time';
                                final Color ptColor = isPositiveReward ? _colorPresent : const Color(0xFFF43F5E);
                                final String ptPrefix = isPositiveReward ? '+' : '-';
                                final IconData ptIcon = isPositiveReward ? Remix.medal_2_line : Remix.indeterminate_circle_line;
                                return GestureDetector(
                                  onTap: _openPointRecapScreen,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: ptColor.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(
                                        color: ptColor.withOpacity(0.38),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          ptIcon,
                                          size: 11,
                                          color: ptColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          "$ptPrefix${detail.earnedPoints.toStringAsFixed(1)} ${AppHelper.translate('points_short')}",
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w600,
                                            color: ptColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],

                    // Badge Detail Alasan & Sumber Perizinan (Klik untuk buka halaman Daftar Perizinan)
                    if (showPermBadge && permBadgeText != null) ...[
                      const SizedBox(height: 7),
                      GestureDetector(
                        onTap: _openPermissionListScreen,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: permBadgeColor.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: permBadgeColor.withOpacity(0.32),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                permBadgeIcon,
                                size: 11,
                                color: permBadgeColor,
                              ),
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

  void _showDeleteConfirmationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        constraints: const BoxConstraints(maxWidth: 440),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          AppHelper.translate('delete_recap_question'),
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5),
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
  final int permCount;
  final int sickCount;
  final int absentCount;
  final Color presentColor;
  final Color lateColor;
  final Color permColor;
  final Color sickColor;
  final Color absentColor;
  final bool isDark;

  _CustomRecapDonutChartPainter({
    required this.presentCount,
    required this.lateEarlyCount,
    required this.permCount,
    required this.sickCount,
    required this.absentCount,
    required this.presentColor,
    required this.lateColor,
    required this.permColor,
    required this.sickColor,
    required this.absentColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 7.5;
    final Rect rect = Offset(strokeWidth / 2, strokeWidth / 2) & Size(size.width - strokeWidth, size.height - strokeWidth);

    final int total = presentCount + lateEarlyCount + permCount + sickCount + absentCount;
    final Paint bgPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawArc(rect, 0, math.pi * 2, false, bgPaint);
    if (total <= 0) return;

    final segments = [
      (presentCount, presentColor),
      (lateEarlyCount, lateColor),
      (permCount, permColor),
      (sickCount, sickColor),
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

class _CustomArrivalHistogramPainter extends CustomPainter {
  final List<({String label, int onTime, int late})> buckets;
  final Color onTimeColor;
  final Color lateColor;
  final Color textColor;
  final bool isDark;

  _CustomArrivalHistogramPainter({
    required this.buckets,
    required this.onTimeColor,
    required this.lateColor,
    required this.textColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;

    const double labelH = 13.0;
    final double chartH = size.height - labelH - 3;
    final int n = buckets.length;
    final double slotW = size.width / n;
    final double barW = math.min(14.0, slotW * 0.46);

    int maxCount = 1;
    for (final b in buckets) {
      final tot = b.onTime + b.late;
      if (tot > maxCount) maxCount = tot;
    }

    for (int i = 0; i < n; i++) {
      final b = buckets[i];
      final double cx = (i + 0.5) * slotW;
      final Rect trackRect = Rect.fromLTWH(cx - barW / 2, 0, barW, chartH);

      canvas.drawRRect(
        RRect.fromRectAndRadius(trackRect, const Radius.circular(3.5)),
        Paint()..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06),
      );

      final int tot = b.onTime + b.late;
      if (tot > 0) {
        final double totH = (tot / maxCount) * chartH;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - barW / 2, chartH - totH, barW, totH),
            const Radius.circular(3.5),
          ),
          Paint()..color = lateColor,
        );

        if (b.onTime > 0) {
          final double onH = (b.onTime / maxCount) * chartH;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(cx - barW / 2, chartH - onH, barW, onH),
              const Radius.circular(3.5),
            ),
            Paint()..color = onTimeColor,
          );
        }
      }

      final tp = TextPainter(
        text: TextSpan(
          text: b.label,
          style: TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();

      tp.paint(canvas, Offset(cx - tp.width / 2, chartH + 2));
    }
  }

  @override
  bool shouldRepaint(covariant _CustomArrivalHistogramPainter oldDelegate) => true;
}

// =============================================================================
// BOTTOM SHEET EDIT STATUS KEGIATAN & ALASAN PERIZINAN SISWA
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
  bool isFetchingRaw = false;

  late String localStatus;
  late String? localReasonCategory;
  late TextEditingController noteController;
  late bool localIsOverride;

  /// Opsi simpan ke subcollection `custom_attendances/{sessionId}/permissions` (misal Izin Haid beberapa hari)
  bool saveAsCustomPermission = false;
  int selectedDurationDays = 1;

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
    localStatus = (widget.detail.finalStatus == 'menstruation' || widget.detail.finalStatus == 'dispensation') ? 'permission' : (widget.detail.finalStatus == 'absent' ? (widget.detail.isAbsentFromSchool ? 'absent_from_school' : 'skipping_activity') : widget.detail.finalStatus);
    localReasonCategory = widget.detail.permissionType ?? (widget.detail.isMenstruation ? 'menstruation' : (widget.detail.isDispensation ? 'dispensation' : null));
    localIsOverride = widget.detail.isManualOverride;
    noteController = TextEditingController(text: widget.detail.notes ?? '');

    if (localReasonCategory == 'menstruation' || localReasonCategory == 'dispensation') {
      saveAsCustomPermission = true;
    }
  }

  @override
  void dispose() {
    noteController.dispose();
    super.dispose();
  }

  Future<void> _handleReset() async {
    setState(() => isFetchingRaw = true);
    final rawData = await widget.controller.fetchRawStudentStatus(
      widget.studentId,
    );
    if (!mounted) return;
    setState(() {
      localStatus = rawData['status']?.toString() ?? 'absent';
      localReasonCategory = rawData['permission_type']?.toString();
      noteController.text = rawData['note']?.toString() ?? '';
      localIsOverride = false;
      saveAsCustomPermission = false;
      isFetchingRaw = false;
    });
  }

  void _selectReasonPreset(String reasonCategory) {
    final prevDefault = localReasonCategory != null
        ? CustomAttendancePermissionModel.defaultReasonForType(
            localReasonCategory!,
          )
        : '';
    setState(() {
      localReasonCategory = reasonCategory;
      localIsOverride = true;
      if (reasonCategory == 'sick') {
        localStatus = 'sick';
      } else if (reasonCategory == 'menstruation' || reasonCategory == 'permission') {
        localStatus = 'permission';
      } else if (reasonCategory == 'dispensation' && localStatus != 'present') {
        localStatus = 'permission';
      }

      if (reasonCategory == 'menstruation' || reasonCategory == 'dispensation') {
        saveAsCustomPermission = true;
      }

      final curText = noteController.text.trim();
      if (curText.isEmpty || curText == prevDefault) {
        if (reasonCategory == 'other') {
          noteController.clear();
        } else {
          noteController.text = CustomAttendancePermissionModel.defaultReasonForType(
            reasonCategory,
          );
        }
      }
    });
  }

  void _onApply() {
    final bool isChanged = (localStatus != widget.detail.finalStatus) || (localReasonCategory != widget.detail.permissionType) || (noteController.text.trim() != (widget.detail.notes ?? '')) || (localIsOverride != widget.detail.isManualOverride);

    widget.controller.updateStudentStatus(
      widget.studentId,
      localStatus,
      noteController.text,
      isChanged: isChanged,
      isManualOverride: localIsOverride,
      permissionTypeOverride: localReasonCategory,
      saveToCustomPermissionCollection: saveAsCustomPermission,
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

    final bool enableMenstruation = widget.controller.isMenstruationPermitEnabledForCurrentSession || localReasonCategory == 'menstruation';
    final int maxMenstruationDays = widget.controller.selectedSession.value?.defaultMenstruationDays ?? 7;

    // Pilihan Status Kehadiran (tanpa menstruasi/dispensasi di level status)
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
        'label': AppHelper.translate('skipping_activity_badge'),
        'value': 'skipping_activity',
        'color': _colorAbsent,
      },
      {
        'label': AppHelper.translate('absent_from_school_badge'),
        'value': 'absent_from_school',
        'color': const Color(0xFF64748B),
      },
    ];

    // Pilihan Cepat Kategori Alasan (termasuk Izin Haid / Menstruasi & Dispensasi)
    final reasonPresets = [
      if (enableMenstruation)
        (
          id: 'menstruation',
          label: AppHelper.translate('menstruation_leave'),
          icon: Remix.heart_pulse_line,
          color: _colorMenstruation,
        ),
      (
        id: 'dispensation',
        label: AppHelper.translate('dispensation'),
        icon: Remix.award_line,
        color: _colorDispensation,
      ),
      (
        id: 'permission',
        label: AppHelper.translate('activity_permission'),
        icon: Remix.mail_check_line,
        color: _colorPerm,
      ),
      (
        id: 'sick',
        label: AppHelper.translate('sick'),
        icon: Remix.hospital_line,
        color: _colorSick,
      ),
      (
        id: 'other',
        label: AppHelper.translate('others_label'),
        icon: Remix.edit_2_line,
        color: _primarySoft,
      ),
    ];

    final activeCustomPerm = widget.controller.getCustomPermissionForStudent(
      widget.studentId,
    );
    final activeInstPerms = widget.controller.getInstitutionPermissionsForStudent(widget.studentId);

    final double maxSheetHeight = MediaQuery.of(context).size.height * 0.86;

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
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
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
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            "${AppHelper.translate('class')} ${widget.detail.className} • ${AppHelper.translate('edit_activity_status_and_permission_subtitle')}",
                            style: TextStyle(
                              fontSize: 11,
                              color: textSecondary,
                            ),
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
                const SizedBox(height: 14),

                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Info Perizinan Aktif pada Siswa Ini (Jika Ada)
                        if (activeCustomPerm != null || activeInstPerms.isNotEmpty) ...[
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: (activeCustomPerm?.isMenstruation == true ? _colorMenstruation : _colorPerm).withOpacity(0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: (activeCustomPerm?.isMenstruation == true ? _colorMenstruation : _colorPerm).withOpacity(0.30),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (activeCustomPerm != null)
                                  Row(
                                    children: [
                                      Icon(
                                        activeCustomPerm.isMenstruation ? Remix.heart_pulse_line : Remix.shield_check_line,
                                        size: 15,
                                        color: activeCustomPerm.isMenstruation ? _colorMenstruation : _colorPerm,
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          "${activeCustomPerm.attendanceStatusLabel} • ${activeCustomPerm.permissionTypeLabel}: ${activeCustomPerm.reason} (${activeCustomPerm.formattedDateRange})",
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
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
                                      Icon(
                                        Remix.hospital_line,
                                        size: 15,
                                        color: _colorPerm,
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          "${AppHelper.translate('school_permission_source')}: ${AppHelper.translate('school_full_day_permission_badge')} • ${activeInstPerms.first.reason}",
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

                        // 1. Pilih Status Kehadiran
                        Text(
                          AppHelper.translate('attendance_status'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 7),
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
                                if (localStatus == 'sick' && localReasonCategory == null) {
                                  localReasonCategory = 'sick';
                                } else if (localStatus == 'permission' && localReasonCategory == null) {
                                  localReasonCategory = 'permission';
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
                                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                        color: isSelected ? activeColor : textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),

                        // 2. Pilih Alasan Cepat (Termasuk Izin Haid / Menstruasi & Dispensasi) + Keterangan
                        Text(
                          AppHelper.translate('permission_reason_or_note_label'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: reasonPresets.map((rp) {
                            final selected = localReasonCategory == rp.id;
                            return InkWell(
                              onTap: () => _selectReasonPreset(rp.id),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: selected ? rp.color.withOpacity(0.12) : scaffoldBg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: selected ? rp.color : borderColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(rp.icon, size: 13, color: rp.color),
                                    const SizedBox(width: 5),
                                    Text(
                                      rp.label,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                                        color: selected ? rp.color : textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: noteController,
                          maxLines: 2,
                          onChanged: (_) => setState(() => localIsOverride = true),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            hintText: AppHelper.translate(
                              'enter_reason_for_leave',
                            ),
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

                        // 3. Opsi Simpan ke Daftar Perizinan Kegiatan (Multi-Hari)
                        if (localStatus == 'permission' || localStatus == 'sick' || localReasonCategory == 'menstruation' || localReasonCategory == 'dispensation') ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: (localReasonCategory == 'menstruation' ? _colorMenstruation : (localReasonCategory == 'dispensation' ? _colorDispensation : _colorPerm)).withOpacity(0.05),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: (localReasonCategory == 'menstruation' ? _colorMenstruation : (localReasonCategory == 'dispensation' ? _colorDispensation : _colorPerm)).withOpacity(0.28),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      localReasonCategory == 'menstruation' ? Remix.heart_pulse_line : Remix.calendar_check_line,
                                      size: 15,
                                      color: localReasonCategory == 'menstruation' ? _colorMenstruation : (localReasonCategory == 'dispensation' ? _colorDispensation : _colorPerm),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        localReasonCategory == 'menstruation'
                                            ? AppHelper.translate(
                                                'record_to_menstruation_permission_toggle',
                                              )
                                            : AppHelper.translate(
                                                'record_to_activity_permission_toggle',
                                              ),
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
                                          onChanged: (val) => setState(
                                            () => saveAsCustomPermission = val,
                                          ),
                                          activeColor: Colors.white,
                                          activeTrackColor: localReasonCategory == 'menstruation' ? _colorMenstruation : (localReasonCategory == 'dispensation' ? _colorDispensation : _colorPerm),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (saveAsCustomPermission) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    AppHelper.translate(
                                      'permission_duration_auto_apply_label',
                                    ),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [1, 3, 5, maxMenstruationDays].toSet().toList().map((days) {
                                      final selected = selectedDurationDays == days;
                                      final accent = localReasonCategory == 'menstruation' ? _colorMenstruation : (localReasonCategory == 'dispensation' ? _colorDispensation : _colorPerm);
                                      return InkWell(
                                        onTap: () => setState(
                                          () => selectedDurationDays = days,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          7,
                                        ),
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
                                            days == 1
                                                ? AppHelper.translate(
                                                    'one_day_today_only',
                                                  )
                                                : "$days ${AppHelper.translate('days_label')}",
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
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                ),
                child: const Center(child: LoadingAnimationWidget()),
              ),
            ),
        ],
      ),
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
