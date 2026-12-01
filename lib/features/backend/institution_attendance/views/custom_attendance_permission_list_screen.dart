import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_permission_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/permission/student_menstruation_cycle_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/custom_attendance_permission_list_controller.dart';
import 'custom_attendance_permission_form_screen.dart';

/// Halaman Khusus Daftar Perizinan Siswa & Statistik Perizinan Kegiatan
/// (`CustomAttendancePermissionListScreen`).
///
/// Memisahkan daftar perizinan & statistik dari halaman Form dan halaman Recap
/// agar tidak mengganggu tampilan utama, mendukung tampilan mobile yang bersih,
/// mendukung parameter `session` maupun `initialSession`, menampilkan indikator
/// dampak Poin & Perlindungan Streak (`CustomAttendancePointConfig`),
/// serta menggunakan tipografi minimalis (`FontWeight.w400`–`w600`).
class CustomAttendancePermissionListScreen extends StatefulWidget {
  final CustomAttendanceSessionModel? session;
  final CustomAttendanceSessionModel? initialSession;
  final String? initialClassId;
  final DateTime? initialDate;
  final bool openedFromFormScreen;

  const CustomAttendancePermissionListScreen({
    super.key,
    this.session,
    this.initialSession,
    this.initialClassId,
    this.initialDate,
    this.openedFromFormScreen = false,
  });

  @override
  State<CustomAttendancePermissionListScreen> createState() => _CustomAttendancePermissionListScreenState();
}

class _CustomAttendancePermissionListScreenState extends State<CustomAttendancePermissionListScreen> {
  late final CustomAttendancePermissionListController controller;
  late final TextEditingController _searchCtrl;
  late final String _controllerTag;
  bool _hasPopped = false;
  bool _isNavigating = false;

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorAbsent = const Color(0xFFF43F5E);
  final Color _colorMenstruation = const Color(0xFFEC4899);
  final Color _colorDispensation = const Color(0xFF8B5CF6);
  final Color _colorTeal = const Color(0xFF0D9488);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    _controllerTag = 'custom_perm_list_${DateTime.now().microsecondsSinceEpoch}_$hashCode';
    controller = Get.put(
      CustomAttendancePermissionListController(
        context: context,
        session: widget.session,
        initialSession: widget.initialSession ?? widget.session,
        initialClassId: widget.initialClassId,
        initialDate: widget.initialDate,
      ),
      tag: _controllerTag,
    );
    _searchCtrl = TextEditingController(text: controller.searchQuery.value);
  }

  void _safePop([bool? result]) {
    if (_hasPopped || !mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    if (Navigator.of(context).canPop()) {
      _hasPopped = true;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(result ?? controller.hasMutatedData);
    }
  }

  @override
  void dispose() {
    final tag = _controllerTag;
    _searchCtrl.dispose();
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<CustomAttendancePermissionListController>(tag: tag)) {
        Get.delete<CustomAttendancePermissionListController>(
          tag: tag,
          force: true,
        );
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initRange = controller.selectedDateRange.value ?? drp.DateRange(controller.selectedDate.value, controller.selectedDate.value);
    final picked = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initRange,
        minDate: DateTime(now.year - 1, now.month, now.day),
        maxDate: now.add(const Duration(days: 365)),
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );
    if (picked != null) {
      await controller.changeDateRange(picked);
    }
  }

  String _formatSelectedDateOrRange(bool isMobile) {
    final r = controller.selectedDateRange.value;
    if (r == null || (r.start.year == r.end.year && r.start.month == r.end.month && r.start.day == r.end.day)) {
      final d = r?.start ?? controller.selectedDate.value;
      return DateFormat(isMobile ? 'dd MMM yy' : 'dd MMM yyyy').format(d);
    }
    return "${DateFormat('dd MMM').format(r.start)} - ${DateFormat(isMobile ? 'dd MMM yy' : 'dd MMM yyyy').format(r.end)}";
  }

  void _showMenstruationCycleDetailDialog(
    CustomAttendancePermissionModel perm,
  ) {
    final cycle = controller.getOrBuildCycleForPermission(perm);
    final verification = cycle.evaluateTrustVerification(
      referenceDate: perm.startDate.toDate(),
      requestedDurationDays: perm.totalDurationDays,
      maxAllowedDays: controller.selectedSession.value?.defaultMenstruationDays ?? 7,
      ignoreLogId: perm.id,
    );

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: _borderColor),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MenstrualCyclePhaseCard(
                  cycleModel: cycle,
                  verification: verification,
                  selectedDurationDays: perm.totalDurationDays,
                  isDark: _isDark,
                ),
                const SizedBox(height: 12),
                DynamicButton(
                  onTap: () => Navigator.pop(ctx),
                  backgroundColor: _primarySoft,
                  borderRadius: BorderRadius.circular(8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  builder: (_) => Text(
                    AppHelper.translate('understand_and_close_btn'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAdjustCustomPermissionDaysDialog(
    CustomAttendancePermissionModel perm,
  ) {
    final startDt = perm.startDate.toDate();
    final startOnly = DateTime(startDt.year, startDt.month, startDt.day);
    final initEnd = perm.endDate.toDate();
    DateTime tempEnd = DateTime(initEnd.year, initEnd.month, initEnd.day);
    final isHaid = perm.isMenstruation;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final int totalDays = tempEnd.difference(startOnly).inDays + 1;
          return Dialog(
            backgroundColor: _cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: _borderColor),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _primarySoft.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            Remix.calendar_check_line,
                            size: 18,
                            color: _primarySoft,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppHelper.translate('adjust_permission_days_title'),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                              Text(
                                "${perm.studentName} • ${perm.permissionTypeLabel}",
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${DateFormat('dd MMM yyyy').format(startOnly)} – ${DateFormat('dd MMM yyyy').format(tempEnd)}",
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            "${AppHelper.translate('total_duration_days_label')}: $totalDays ${AppHelper.translate('days_label')}",
                            style: TextStyle(
                              fontSize: 11,
                              color: _primarySoft,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppHelper.translate('adjust_permission_days_hint'),
                      style: TextStyle(
                        fontSize: 11,
                        color: _textSecondary,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final delta in [-2, -1, 1, 2, 3])
                          InkWell(
                            onTap: () {
                              final candidate = tempEnd.add(Duration(days: delta));
                              if (!candidate.isBefore(startOnly)) {
                                setDialogState(() => tempEnd = candidate);
                              }
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: delta > 0 ? _primarySoft.withOpacity(0.10) : _colorAbsent.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: delta > 0 ? _primarySoft.withOpacity(0.30) : _colorAbsent.withOpacity(0.30),
                                ),
                              ),
                              child: Text(
                                "${delta > 0 ? '+$delta' : '$delta'} ${AppHelper.translate('days_label')}",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: delta > 0 ? _primarySoft : _colorAbsent,
                                ),
                              ),
                            ),
                          ),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: tempEnd,
                              firstDate: startOnly,
                              lastDate: startOnly.add(const Duration(days: 365)),
                            );
                            if (picked != null) {
                              setDialogState(() => tempEnd = picked);
                            }
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _scaffoldBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Remix.calendar_line,
                                  size: 13,
                                  color: _textPrimary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  AppHelper.translate('select_end_date_btn'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: _textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            AppHelper.translate('cancel'),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _textSecondary,
                            ),
                          ),
                        ),
                        if (perm.totalDurationDays > 1)
                          DynamicButton(
                            onTap: () {
                              Navigator.pop(ctx);
                              controller.endOrDeletePermission(
                                perm,
                                endEarlyToday: true,
                              );
                            },
                            backgroundColor: _colorPresent,
                            borderRadius: BorderRadius.circular(8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                            builder: (_) => Text(
                              isHaid
                                  ? AppHelper.translate(
                                      'menstruation_ended_today_btn',
                                    )
                                  : AppHelper.translate(
                                      'end_permission_today_btn',
                                    ),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        DynamicButton(
                          onTap: () {
                            Navigator.pop(ctx);
                            controller.adjustPermissionDuration(perm, tempEnd);
                          },
                          backgroundColor: _primarySoft,
                          borderRadius: BorderRadius.circular(8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          builder: (_) => Text(
                            AppHelper.translate('save'),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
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
        },
      ),
    );
  }

  Future<void> _openPermissionForm({
    CustomAttendancePermissionModel? existingPermission,
  }) async {
    if (_isNavigating || _hasPopped || !mounted) return;
    // Jika halaman daftar izin ini dibuka dari halaman Form Izin dan pengguna menekan "+ Tambah Izin",
    // cukup kembali (pop) ke halaman Form Izin yang sudah terbuka agar tidak terjadi duplicate push.
    if (widget.openedFromFormScreen && existingPermission == null) {
      _safePop(controller.hasMutatedData);
      return;
    }
    _isNavigating = true;
    try {
      final res = await AppRoutes.pushGlobalScreen<bool>(
        child: CustomAttendancePermissionFormScreen(
          initialSession: controller.selectedSession.value,
          initialClassId: controller.selectedClass.value?.id,
          initialDate: controller.selectedDate.value,
          existingPermission: existingPermission,
          openedFromListScreen: true,
        ),
      );
      if (res == true && mounted) {
        controller.hasMutatedData = true;
        await controller.fetchPermissionsData();
      }
    } finally {
      _isNavigating = false;
    }
  }

  void _showPermissionPointGuideDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: _cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _borderColor),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: _primarySoft.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Remix.shield_check_line,
                            size: 18,
                            color: _primarySoft,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppHelper.translate(
                                  'permission_list_guide_dialog_title',
                                ),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                AppHelper.translate(
                                  'permission_list_guide_dialog_subtitle',
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w400,
                                  color: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () => Navigator.pop(ctx),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Remix.close_line,
                              size: 18,
                              color: _textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildGuideInfoBlock(
                      icon: Remix.ri_snowflake_line,
                      color: _colorTeal,
                      title: AppHelper.translate(
                        'permission_guide_streak_freeze_title',
                      ),
                      desc: AppHelper.translate(
                        'permission_guide_streak_freeze_desc',
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildGuideInfoBlock(
                      icon: Remix.file_shield_2_line,
                      color: _colorPerm,
                      title: AppHelper.translate(
                        'permission_guide_full_day_exempt_title',
                      ),
                      desc: AppHelper.translate(
                        'permission_guide_full_day_exempt_desc',
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildGuideInfoBlock(
                      icon: Remix.calendar_check_line,
                      color: _colorMenstruation,
                      title: AppHelper.translate(
                        'permission_guide_end_early_title',
                      ),
                      desc: AppHelper.translate(
                        'permission_guide_end_early_desc',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerRight,
                      child: DynamicButton(
                        onTap: () => Navigator.pop(ctx),
                        backgroundColor: _primarySoft,
                        borderRadius: BorderRadius.circular(9),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        builder: (_) => Text(
                          AppHelper.translate('understand_and_close_btn'),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGuideInfoBlock({
    required IconData icon,
    required Color color,
    required String title,
    required String desc,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: _textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'present':
        return _colorPresent;
      case 'sick':
        return _colorSick;
      case 'absent':
        return _colorAbsent;
      case 'permission':
      default:
        return _colorPerm;
    }
  }

  Color _reasonCategoryColor(String reasonType) {
    switch (reasonType) {
      case 'menstruation':
        return _colorMenstruation;
      case 'dispensation':
        return _colorDispensation;
      case 'sick':
        return _colorSick;
      case 'permission':
      default:
        return _colorPerm;
    }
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
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: () => _safePop(controller.hasMutatedData),
        ),
        title: Obx(() {
          final sessionTitle = controller.selectedSession.value?.title;
          return Text(
            sessionTitle != null ? "${AppHelper.translate('custom_activity_permission_list_title')} • $sessionTitle" : AppHelper.translate('custom_activity_permission_list_title'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          );
        }),
        actions: [
          Obx(() {
            if (controller.isLoading.value || !controller.canManageCurrentSession) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: DynamicButton(
                  onTap: () => _openPermissionForm(),
                  backgroundColor: _primarySoft,
                  borderRadius: BorderRadius.circular(8),
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 10 : 12,
                    vertical: 7,
                  ),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.add_line,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isMobile ? AppHelper.translate('add') : AppHelper.translate('add_permission_btn'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                          fontSize: 11,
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
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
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
                          12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ── 1. Baris Filter Tanggal, Cakupan Tanggal, & Sesi Kegiatan ──
                            _buildTopControlsBar(isMobile),
                            const SizedBox(height: 12),

                            // ── 2. Strip Filter Kelas (Semua Kelas + Per Kelas) ───────────
                            _buildClassFilterStrip(),
                            const SizedBox(height: 14),

                            // ── 3. Kartu Statistik Perizinan (Status, Alasan, & Streak) ────
                            _buildStatisticsOverviewCard(isDesktop),
                            const SizedBox(height: 14),

                            // ── 4. Tab Sumber Izin & Filter Status / Alasan / Pencarian ───
                            _buildSourceTabsAndFilters(isMobile),
                          ],
                        ),
                      ),
                    ),

                    // ── 5. Daftar Perizinan Siswa ─────────────────────────────────
                    SliverPadding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 16 : 24,
                      ),
                      sliver: Obx(() {
                        if (controller.isFetchingPermissions.value || controller.isActionProcessing.value) {
                          return const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.all(40.0),
                              child: Center(child: LoadingAnimationWidget()),
                            ),
                          );
                        }

                        if (controller.activeSourceTab.value == 0) {
                          final list = controller.filteredCustomPermissions;
                          if (list.isEmpty) {
                            return SliverToBoxAdapter(
                              child: _buildEmptyState(
                                AppHelper.translate(
                                  'no_active_custom_permissions_on_session',
                                ),
                              ),
                            );
                          }
                          return SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _buildCustomPermissionCard(list[index]),
                              childCount: list.length,
                            ),
                          );
                        } else {
                          final schoolList = controller.filteredSchoolPermissions;
                          if (schoolList.isEmpty) {
                            return SliverToBoxAdapter(
                              child: _buildEmptyState(
                                AppHelper.translate(
                                  'no_active_school_permissions_on_date',
                                ),
                              ),
                            );
                          }
                          return SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => _buildSchoolPermissionCard(
                                schoolList[index],
                              ),
                              childCount: schoolList.length,
                            ),
                          );
                        }
                      }),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 48)),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopControlsBar(bool isMobile) {
    return Obx(() {
      final onlyDate = controller.onlyActiveOnDate.value;
      final curSession = controller.selectedSession.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                InkWell(
                  onTap: _pickDate,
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
                          _formatSelectedDateOrRange(isMobile),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: _textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildMiniScopeTab(
                        label: AppHelper.translate('active_on_this_date'),
                        active: onlyDate,
                        onTap: () => controller.toggleDateScope(true),
                      ),
                      _buildMiniScopeTab(
                        label: AppHelper.translate('all_dates'),
                        active: !onlyDate,
                        onTap: () => controller.toggleDateScope(false),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Dropdown Pilih Sesi Kegiatan
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Builder(
              builder: (_) {
                final seenIds = <String>{};
                final uniqueSessions = controller.allSessions.where((s) {
                  if (s.id.isEmpty || seenIds.contains(s.id)) return false;
                  seenIds.add(s.id);
                  return true;
                }).toList();
                final safeSession = uniqueSessions.firstWhereOrNull(
                  (s) => s.id == curSession?.id,
                );
                return DropdownButtonHideUnderline(
                  child: DropdownButton<CustomAttendanceSessionModel>(
                    value: safeSession,
                    isExpanded: true,
                    icon: Icon(
                      Remix.arrow_down_s_line,
                      size: 16,
                      color: _textSecondary,
                    ),
                    items: uniqueSessions.map((s) {
                      return DropdownMenuItem(
                        value: s,
                        child: Text(
                          "${s.title} (${s.startTime} - ${s.endTime})",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: _textPrimary,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) controller.changeSession(val);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      );
    });
  }

  Widget _buildMiniScopeTab({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
        decoration: BoxDecoration(
          color: active ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? Colors.white : _textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildClassFilterStrip() {
    return Obx(() {
      final classes = controller.availableClasses;
      final isAll = controller.selectedClass.value == null;

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InkWell(
                onTap: () => controller.changeClass(null),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isAll ? _primarySoft : _scaffoldBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isAll ? _primarySoft : _borderColor,
                    ),
                  ),
                  child: Text(
                    AppHelper.translate('all_classes'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isAll ? FontWeight.w600 : FontWeight.w400,
                      color: isAll ? Colors.white : _textSecondary,
                    ),
                  ),
                ),
              ),
            ),
            ...classes.map((ClassroomModel cls) {
              final selected = controller.selectedClass.value?.id == cls.id;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  onTap: () => controller.changeClass(cls),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? _textPrimary : _scaffoldBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selected ? _textPrimary : _borderColor,
                      ),
                    ),
                    child: Text(
                      cls.name ?? '-',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected ? _cardBg : _textSecondary,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      );
    });
  }

  /// Kartu Statistik Perizinan Siswa (Status Kehadiran, Kategori Alasan, & Info Panduan Poin/Streak)
  Widget _buildStatisticsOverviewCard(bool isDesktop) {
    return Obx(() {
      final stats = controller.permissionStatistics;
      final isPrayer = controller.isMenstruationEnabledForSession || stats.reasonMenstruationCount > 0;

      final statusItems = [
        (
          key: 'permission',
          label: AppHelper.translate('permission'),
          count: stats.statusPermissionCount,
          color: _colorPerm,
        ),
        (
          key: 'sick',
          label: AppHelper.translate('sick'),
          count: stats.statusSickCount,
          color: _colorSick,
        ),
        (
          key: 'present',
          label: AppHelper.translate('present'),
          count: stats.statusPresentCount,
          color: _colorPresent,
        ),
        (
          key: 'absent',
          label: AppHelper.translate('absent'),
          count: stats.statusAbsentCount,
          color: _colorAbsent,
        ),
      ];

      final reasonItems = [
        if (isPrayer)
          (
            key: 'menstruation',
            label: AppHelper.translate('menstruation_leave'),
            count: stats.reasonMenstruationCount,
            color: _colorMenstruation,
            icon: Remix.heart_pulse_line,
          ),
        (
          key: 'dispensation',
          label: AppHelper.translate('dispensation'),
          count: stats.reasonDispensationCount,
          color: _colorDispensation,
          icon: Remix.award_line,
        ),
        (
          key: 'permission',
          label: AppHelper.translate('activity_permission'),
          count: stats.reasonActivityPermitCount,
          color: _colorPerm,
          icon: Remix.mail_check_line,
        ),
        (
          key: 'sick',
          label: AppHelper.translate('sick'),
          count: stats.reasonSickCount,
          color: _colorSick,
          icon: Remix.hospital_line,
        ),
      ];

      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Remix.pie_chart_2_line,
                    size: 16,
                    color: _primarySoft,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate(
                          'permission_and_form_statistics_title',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "${AppHelper.translate('total_permissions_label')}: ${stats.totalCombined}"
                        "${stats.streakProtectedCount > 0 ? ' • ${AppHelper.translate('streak_protected_count_label', args: [stats.streakProtectedCount.toString()])}' : ''}",
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w400,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Tombol Panduan: di mobile hanya ikon rata atas dengan judul, di desktop ikon + teks
                InkWell(
                  onTap: _showPermissionPointGuideDialog,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 9 : 7,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _primarySoft.withOpacity(0.22),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Remix.question_line,
                          size: 13.5,
                          color: _primarySoft,
                        ),
                        if (isDesktop) ...[
                          const SizedBox(width: 5),
                          Text(
                            AppHelper.translate('permission_point_guide_btn'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: _primarySoft,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Baris 1: Rincian Berdasarkan Status Kehadiran (Izin, Sakit, Hadir, Absen)
            Text(
              AppHelper.translate('permission_status_breakdown_label'),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: _textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: statusItems.map((st) {
                final active = controller.selectedStatusFilter.value == st.key;
                return InkWell(
                  onTap: () {
                    controller.selectedStatusFilter.value = active ? 'all' : st.key;
                  },
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: active ? st.color.withOpacity(0.14) : _cardBg,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: active ? st.color : _borderColor,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: st.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          "${st.label}: ${st.count}",
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                            color: active ? st.color : _textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),

            // Baris 2: Rincian Berdasarkan Alasan (Haid, Dispensasi, Izin Kegiatan, Sakit)
            Text(
              AppHelper.translate('permission_reason_breakdown_label'),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: _textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: reasonItems.map((rs) {
                final active = controller.selectedReasonFilter.value == rs.key;
                return InkWell(
                  onTap: () {
                    controller.activeSourceTab.value = 0;
                    controller.selectedReasonFilter.value = active ? 'all' : rs.key;
                  },
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: active ? rs.color.withOpacity(0.14) : rs.color.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: active ? rs.color : rs.color.withOpacity(0.26),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(rs.icon, size: 12, color: rs.color),
                        const SizedBox(width: 5),
                        Text(
                          "${rs.label}: ${rs.count}",
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                            color: _textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildSourceTabsAndFilters(bool isMobile) {
    return Obx(() {
      final tab = controller.activeSourceTab.value;
      final stats = controller.permissionStatistics;
      final statusF = controller.selectedStatusFilter.value;
      final reasonF = controller.selectedReasonFilter.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => controller.activeSourceTab.value = 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: tab == 0 ? _cardBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        "${AppHelper.translate('custom_activity_permission_source')} (${stats.customCount})",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: tab == 0 ? FontWeight.w600 : FontWeight.w400,
                          color: tab == 0 ? _textPrimary : _textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => controller.activeSourceTab.value = 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: tab == 1 ? _cardBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        "${AppHelper.translate('school_permission_source')} (${stats.schoolFullDayCount})",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: tab == 1 ? FontWeight.w600 : FontWeight.w400,
                          color: tab == 1 ? _textPrimary : _textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (val) => controller.searchQuery.value = val,
                    style: TextStyle(fontSize: 12, color: _textPrimary),
                    decoration: InputDecoration(
                      hintText: AppHelper.translate('search_student_name'),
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
              if (statusF != 'all' || reasonF != 'all') ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    controller.selectedStatusFilter.value = 'all';
                    controller.selectedReasonFilter.value = 'all';
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _colorAbsent.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      AppHelper.translate('reset'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _colorAbsent,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      );
    });
  }

  Widget _buildCustomPermissionCard(CustomAttendancePermissionModel perm) {
    final sColor = _statusColor(perm.attendanceStatus);
    final rColor = _reasonCategoryColor(perm.permissionType);
    final canManage = controller.canManageCurrentSession;
    final days = perm.totalDurationDays;
    final dayIdx = perm.dayNumberOn(controller.selectedDate.value);
    final isHaid = perm.isMenstruation;
    final pointImpact = controller.evaluateCustomPermissionPointImpact(perm);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Badge Status Kehadiran (present / permission / sick / absent)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: sColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            "${AppHelper.translate('status')}: ${perm.attendanceStatusLabel}",
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: sColor,
                            ),
                          ),
                        ),
                        // Badge Kategori Alasan (Menstruasi / Dispensasi / Izin / Sakit)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: rColor.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: rColor.withOpacity(0.30)),
                          ),
                          child: Text(
                            perm.permissionTypeLabel,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: rColor,
                            ),
                          ),
                        ),
                        if (perm.className.isNotEmpty && perm.className != '-')
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              perm.className,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w500,
                                color: _primarySoft,
                              ),
                            ),
                          ),
                        // Badge Dampak Poin Siswa
                        if (pointImpact.isPointsEnabled)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6.5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: pointImpact.isNeutral
                                  ? _cardBg
                                  : pointImpact.isPositive
                                  ? _colorPresent.withOpacity(0.12)
                                  : _colorAbsent.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: pointImpact.isNeutral
                                    ? _borderColor
                                    : pointImpact.isPositive
                                    ? _colorPresent.withOpacity(0.35)
                                    : _colorAbsent.withOpacity(0.35),
                              ),
                            ),
                            child: Text(
                              pointImpact.pointBadgeLabel,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: pointImpact.isNeutral
                                    ? _textSecondary
                                    : pointImpact.isPositive
                                    ? _colorPresent
                                    : _colorAbsent,
                              ),
                            ),
                          ),
                        // Badge Perlindungan Streak (Freeze Streak)
                        if (pointImpact.streakBadgeLabel != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6.5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _colorTeal.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: _colorTeal.withOpacity(0.28),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Remix.ri_snowflake_line,
                                  size: 10,
                                  color: _colorTeal,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    pointImpact.streakBadgeLabel!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w500,
                                      color: _colorTeal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      perm.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              if (canManage) ...[
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => _openPermissionForm(existingPermission: perm),
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Icon(
                          Remix.edit_2_line,
                          size: 14,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: () => controller.endOrDeletePermission(perm),
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _colorAbsent.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Icon(
                          Remix.delete_bin_line,
                          size: 14,
                          color: _colorAbsent,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 5),
          Text(
            "${AppHelper.translate('permission_reason_or_note_label')}: ${perm.reason.isNotEmpty ? perm.reason : perm.permissionTypeLabel}",
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            days > 1
                ? "${AppHelper.translate('permission_valid_range_day_n_of_m', args: [perm.formattedDateRange, dayIdx.toString(), days.toString()])} • ${AppHelper.translate('recorded_by')}: ${perm.issuerName ?? AppHelper.translate('officer')}"
                : "${AppHelper.translate('valid_period')}: ${perm.formattedDateRange} • ${AppHelper.translate('recorded_by')}: ${perm.issuerName ?? AppHelper.translate('officer')}",
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w400,
              color: _textSecondary,
            ),
          ),
          if (canManage) ...[
            const SizedBox(height: 9),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (isHaid)
                  InkWell(
                    onTap: () => _showMenstruationCycleDetailDialog(perm),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _colorMenstruation.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: _colorMenstruation.withOpacity(0.30),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.heart_pulse_line,
                            size: 12,
                            color: _colorMenstruation,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            AppHelper.translate('cycle_check_short_btn'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: _colorMenstruation,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (days > 1)
                  InkWell(
                    onTap: () => controller.endOrDeletePermission(
                      perm,
                      endEarlyToday: true,
                    ),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _colorPresent.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: _colorPresent.withOpacity(0.30),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.checkbox_circle_line,
                            size: 12,
                            color: _colorPresent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isHaid
                                ? AppHelper.translate(
                                    'menstruation_ended_today_btn',
                                  )
                                : AppHelper.translate(
                                    'end_permission_today_btn',
                                  ),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: _colorPresent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                InkWell(
                  onTap: () => _showAdjustCustomPermissionDaysDialog(perm),
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: _primarySoft.withOpacity(0.30),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Remix.calendar_check_line,
                          size: 12,
                          color: _primarySoft,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppHelper.translate('adjust_days_short_btn'),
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
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSchoolPermissionCard(StudentPermissionModel perm) {
    final isSick = perm.attendanceStatus == 'sick';
    final color = isSick ? _colorSick : _colorPerm;
    final stName = controller.resolveStudentName(perm.studentId);
    final stClass = controller.resolveStudentClass(
      perm.studentId,
      perm.classroomId,
    );
    final pointImpact = controller.evaluateSchoolPermissionPointImpact(perm);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              isSick ? Remix.hospital_line : Remix.file_shield_2_line,
              size: 17,
              color: color,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        "${AppHelper.translate('status')}: ${AppHelper.translate(perm.attendanceStatus)}",
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        AppHelper.translate('school_full_day_permission_badge'),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: _primarySoft,
                        ),
                      ),
                    ),
                    if (stClass != '-')
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _cardBg,
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Text(
                          stClass,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                      ),
                    if (pointImpact.isPointsEnabled)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6.5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: pointImpact.isNeutral ? _cardBg : _colorAbsent.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: pointImpact.isNeutral ? _borderColor : _colorAbsent.withOpacity(0.35),
                          ),
                        ),
                        child: Text(
                          pointImpact.pointBadgeLabel,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: pointImpact.isNeutral ? _textSecondary : _colorAbsent,
                          ),
                        ),
                      ),
                    if (pointImpact.exemptBadgeLabel != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6.5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _colorPresent.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: _colorPresent.withOpacity(0.28),
                          ),
                        ),
                        child: Text(
                          pointImpact.exemptBadgeLabel!,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                            color: _colorPresent,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  stName,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  "${AppHelper.translate('permission_reason_or_note_label')}: ${perm.reason}",
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "${AppHelper.translate('recorded_by')}: ${perm.issuerName ?? AppHelper.translate('officer')}",
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w400,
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

  Widget _buildEmptyState(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42),
      child: Center(
        child: Column(
          children: [
            Icon(
              Remix.file_shield_2_line,
              size: 36,
              color: _textSecondary.withOpacity(0.35),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: _textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
