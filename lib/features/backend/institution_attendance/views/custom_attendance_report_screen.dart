import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/custom_attendance_report_controller.dart';
import 'custom_attendance_list_screen.dart';
import 'attendance_records_screen.dart';
import 'custom_attendance_recap_screen.dart';

class CustomAttendanceReportScreen extends StatefulWidget {
  final CustomAttendanceSessionModel? session;

  const CustomAttendanceReportScreen({super.key, this.session});

  @override
  State<CustomAttendanceReportScreen> createState() => _CustomAttendanceReportScreenState();
}

class _CustomAttendanceReportScreenState extends State<CustomAttendanceReportScreen> {
  late final CustomAttendanceReportController controller;
  late final TextEditingController _searchCtrl;

  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);

  String get _tag => 'custom_report_${widget.session?.id ?? "sidebar_main"}';

  // --- MODERN MINIMALIST PALETTE (Sama dengan InstitutionAttendanceReportScreen) ---
  final Color _primarySoft = const Color(0xFF4F46E5); // Indigo
  final Color _successSoft = const Color(0xFF10B981); // Emerald
  final Color _dangerSoft = const Color(0xFFF43F5E); // Rose
  final Color _warningSoft = const Color(0xFFF59E0B); // Amber
  final Color _infoSoft = const Color(0xFF3B82F6); // Blue
  final Color _lateEarlySoft = const Color(0xFFF97316); // Orange

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.52);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CustomAttendanceReportController(
        context: context,
        initialSession: widget.session,
      ),
      tag: _tag,
    );
    _searchCtrl = TextEditingController(text: controller.searchQuery.value);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _isFabVisible.dispose();
    if (Get.isRegistered<CustomAttendanceReportController>(tag: _tag)) {
      Get.delete<CustomAttendanceReportController>(tag: _tag);
    }
    super.dispose();
  }

  Future<void> _showDateRangePicker() async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now(), DateTime.now());

    final picked = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initial,
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );

    if (picked != null) controller.updateDateRange(picked);
  }

  String _formatDateRange(drp.DateRange? range) {
    if (range == null) return AppHelper.translate("select_date");
    if (range.start.year == range.end.year && range.start.month == range.end.month && range.start.day == range.end.day) {
      return DateFormat('dd MMM yyyy').format(range.start);
    }
    return "${DateFormat('d MMM').format(range.start)} - ${DateFormat('d MMM yyyy').format(range.end)}";
  }

  /// Bottom sheet pilihan ekspor untuk Mobile & Tablet (Cetak PDF Vektor atau Export Excel)
  void _showExportOptionsModal() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Text(
                AppHelper.translate("print_and_export_attendance_report"),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.translate("choose_custom_report_document_format_subtitle"),
                style: TextStyle(fontSize: 11.5, color: _textSecondary),
              ),
              const SizedBox(height: 16),
              _buildExportOptionTile(
                ctx: ctx,
                icon: Remix.printer_line,
                color: _primarySoft,
                title: AppHelper.translate("print_download_pdf"),
                subtitle: AppHelper.translate("pdf_custom_vector_report_subtitle"),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.exportToPdf();
                },
              ),
              const SizedBox(height: 10),
              _buildExportOptionTile(
                ctx: ctx,
                icon: Remix.file_excel_2_line,
                color: _successSoft,
                title: AppHelper.translate("export_excel_spreadsheet"),
                subtitle: AppHelper.translate("excel_custom_multi_sheet_subtitle"),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.exportToExcel();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExportOptionTile({
    required BuildContext ctx,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 10.5, color: _textSecondary),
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

  /// Bottom sheet untuk memilih Sesi Kegiatan, filter kategori, atau membuka halaman Kelola Kegiatan
  void _showSessionsBottomSheet() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: Obx(() {
            final activeCat = controller.selectedCategoryFilter.value;
            final activeSched = controller.selectedScheduleTypeFilter.value;
            final sessions = controller.filteredSessions;
            final recurringList = controller.recurringSessions;
            final singleList = controller.singleDateSessions;
            final rangeList = controller.dateRangeSessions;
            final currentSession = controller.activeSession.value;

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
                    children: [
                      Expanded(
                        child: Text(
                          AppHelper.translate("custom_attendance_report"),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: _textPrimary,
                          ),
                        ),
                      ),
                      if (controller.canManageActivities.value)
                        InkWell(
                          onTap: () async {
                            Navigator.pop(ctx);
                            await AppRoutes.pushGlobalScreen(
                              child: const CustomAttendanceListScreen(),
                            );
                            await controller.fetchAllSessions();
                            await controller.fetchReportData();
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Remix.settings_4_line,
                                  size: 14,
                                  color: _primarySoft,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  AppHelper.translate("manage_events"),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: _primarySoft,
                                  ),
                                ),
                              ],
                            ),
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
                        _buildCategorySheetChip(
                          label: "${AppHelper.translate('all_schedules')} (${controller.allSessions.length})",
                          active: activeSched == 'all',
                          onTap: () => controller.setScheduleTypeFilter('all'),
                        ),
                        const SizedBox(width: 6),
                        _buildCategorySheetChip(
                          label: "${AppHelper.translate('recurring_short')} (${recurringList.length})",
                          active: activeSched == 'recurring',
                          onTap: () => controller.setScheduleTypeFilter('recurring'),
                        ),
                        const SizedBox(width: 6),
                        _buildCategorySheetChip(
                          label: "${AppHelper.translate('one_time_date')} (${singleList.length})",
                          active: activeSched == 'single',
                          onTap: () => controller.setScheduleTypeFilter('single'),
                        ),
                        const SizedBox(width: 6),
                        _buildCategorySheetChip(
                          label: "${AppHelper.translate('date_range')} (${rangeList.length})",
                          active: activeSched == 'date_range',
                          onTap: () => controller.setScheduleTypeFilter('date_range'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // Filter Kategori Kegiatan di dalam BottomSheet
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildCategorySheetChip(
                          label: AppHelper.translate("all"),
                          active: activeCat == 'all',
                          onTap: () => controller.setCategoryFilter('all'),
                        ),
                        const SizedBox(width: 6),
                        _buildCategorySheetChip(
                          label: AppHelper.translate("prayer_worship"),
                          active: activeCat == 'prayer',
                          onTap: () => controller.setCategoryFilter('prayer'),
                        ),
                        const SizedBox(width: 6),
                        _buildCategorySheetChip(
                          label: AppHelper.translate("daily_habit_routine"),
                          active: activeCat == 'routine',
                          onTap: () => controller.setCategoryFilter('routine'),
                        ),
                        const SizedBox(width: 6),
                        _buildCategorySheetChip(
                          label: AppHelper.translate("extracurricular_club"),
                          active: activeCat == 'extracurricular',
                          onTap: () => controller.setCategoryFilter('extracurricular'),
                        ),
                        const SizedBox(width: 6),
                        _buildCategorySheetChip(
                          label: AppHelper.translate("special_event_seminar"),
                          active: activeCat == 'event',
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
                      // Opsi Gabungan Semua Kegiatan
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          onTap: () {
                            controller.selectSession(null);
                            Navigator.pop(ctx);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: currentSession == null ? _primarySoft.withOpacity(0.08) : _scaffoldBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: currentSession == null ? _primarySoft.withOpacity(0.4) : _borderColor,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Remix.apps_2_line,
                                  size: 16,
                                  color: currentSession == null ? _primarySoft : _textSecondary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    "${AppHelper.translate('all_activities')} (${sessions.length} ${AppHelper.translate('session')})",
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: currentSession == null ? _primarySoft : _textPrimary,
                                    ),
                                  ),
                                ),
                                if (currentSession == null)
                                  Icon(
                                    Remix.check_line,
                                    size: 16,
                                    color: _primarySoft,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (activeSched == 'all' || activeSched == 'recurring') ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            "Jadwal Rutin / Mingguan (${recurringList.length})",
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                        ...recurringList.map((s) => _buildSessionPickerItemTile(ctx, s, currentSession?.id == s.id)),
                        const SizedBox(height: 10),
                      ],
                      if (activeSched == 'all' || activeSched == 'single') ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            "Satu Tanggal / Single Date (${singleList.length})",
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                        ...singleList.map((s) => _buildSessionPickerItemTile(ctx, s, currentSession?.id == s.id)),
                        const SizedBox(height: 10),
                      ],
                      if (activeSched == 'all' || activeSched == 'date_range') ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            "Rentang Tanggal / Date Range (${rangeList.length})",
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                        ...rangeList.map((s) => _buildSessionPickerItemTile(ctx, s, currentSession?.id == s.id)),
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

  Widget _buildSessionPickerItemTile(
    BuildContext ctx,
    CustomAttendanceSessionModel s,
    bool selected,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () {
          controller.selectSession(s);
          Navigator.pop(ctx);
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? _primarySoft.withOpacity(0.08) : _scaffoldBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? _primarySoft.withOpacity(0.4) : _borderColor,
            ),
          ),
          child: Row(
            children: [
              Icon(
                s.category == 'prayer' ? Remix.sparkling_line : (s.isRecurring ? Remix.repeat_line : (s.isDateRange ? Remix.calendar_2_line : Remix.calendar_event_line)),
                size: 16,
                color: selected ? _primarySoft : _textSecondary,
              ),
              const SizedBox(width: 10),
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
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _primarySoft.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            (s.isRecurring ? 'Rutin' : (s.isDateRange ? AppHelper.translate('date_range') : AppHelper.translate('one_time_date'))),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: _primarySoft,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${s.formattedScheduleLabel} • ${s.startTime} - ${s.endTime}",
                      style: TextStyle(
                        fontSize: 10.5,
                        color: _textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(
                  Remix.check_line,
                  size: 16,
                  color: _primarySoft,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategorySheetChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
        decoration: BoxDecoration(
          color: active ? _textPrimary : _scaffoldBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? _textPrimary : _borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? _cardBg : _textSecondary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isPushedDetail = widget.session != null;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: isPushedDetail ? _scaffoldBg : Colors.transparent,
      appBar: isPushedDetail
          ? AppBar(
              backgroundColor: _cardBg,
              elevation: 0,
              scrolledUnderElevation: 0,
              foregroundColor: _textPrimary,
              centerTitle: true,
              leading: IconButton(
                icon: const Icon(Remix.arrow_left_s_line, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
              title: Obx(
                () => Text(
                  controller.activeSession.value?.title ?? widget.session!.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          : null,
      floatingActionButton: isMobile
          ? ValueListenableBuilder<bool>(
              valueListenable: _isFabVisible,
              builder: (context, isVisible, child) {
                return AnimatedSlide(
                  offset: isVisible ? Offset.zero : const Offset(0, 2.5),
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: (isMobile && widget.session == null) ? 80.0 : 16.0,
                    ),
                    child: Obx(() {
                      final busy = controller.isExporting.value || controller.isExportingPdf.value;
                      return FloatingActionButton.extended(
                        onPressed: busy ? null : _showExportOptionsModal,
                        backgroundColor: _primarySoft,
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        icon: busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: LoadingAnimationWidget(),
                              )
                            : const Icon(
                                Remix.download_2_line,
                                color: Colors.white,
                                size: 16,
                              ),
                        label: Text(
                          AppHelper.translate("pdf_or_excel"),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    }),
                  ),
                );
              },
            )
          : null,
      body: Stack(
        children: [
          SizedBox.expand(
            child: Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: isPushedDetail ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
                border: (!isPushedDetail && isDesktop) ? Border.all(color: theme.dividerColor.withOpacity(0.04), width: 1.0) : null,
                boxShadow: (!isPushedDetail && !isDesktop)
                    ? [
                        BoxShadow(
                          color: theme.shadowColor.withOpacity(0.015),
                          blurRadius: 15,
                          offset: const Offset(0, -2),
                        ),
                      ]
                    : null,
              ),
              child: ClipRRect(
                borderRadius: isPushedDetail ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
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
                      // --- SECTION 1: HEADER & CATCHY ANALYTICS GRAPH ---
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            isMobile ? 16 : 24,
                            16,
                            isMobile ? 16 : 24,
                            12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildTopHeader(isMobile),
                              const SizedBox(height: 14),
                              _buildCatchyReportAnalyticsCard(isMobile),
                            ],
                          ),
                        ),
                      ),

                      // --- SECTION 2: STICKY CLASS PILLS, SMART VIEW & SEARCH ---
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _StickyHeaderDelegate(
                          height: 92.0,
                          child: Container(
                            color: _cardBg,
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 16 : 24,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Horizontal Class Selector Pills
                                Obx(() {
                                  if (controller.availableClassrooms.isEmpty) {
                                    return const SizedBox.shrink();
                                  }
                                  return SizedBox(
                                    height: 30,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      physics: const BouncingScrollPhysics(),
                                      itemCount: controller.availableClassrooms.length,
                                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                                      itemBuilder: (context, idx) {
                                        return Obx(() {
                                          final cls = controller.availableClassrooms[idx];
                                          final active = controller.selectedClassroom.value == cls;
                                          return GestureDetector(
                                            onTap: () => controller.updateClassFilter(cls),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 11,
                                              ),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: active ? _textPrimary : _scaffoldBg,
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: active ? _textPrimary : _borderColor,
                                                ),
                                              ),
                                              child: Text(
                                                cls,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                                                  color: active ? _cardBg : _textSecondary,
                                                ),
                                              ),
                                            ),
                                          );
                                        });
                                      },
                                    ),
                                  );
                                }),
                                const SizedBox(height: 8),

                                // Search Bar & Smart View Mode Toggle (Ringkas | Per Kelas | Rajin & Bolos)
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 34,
                                        child: TextField(
                                          controller: _searchCtrl,
                                          onChanged: (v) => controller.searchQuery.value = v,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: _textPrimary,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: AppHelper.translate('search_student_or_class_hint'),
                                            hintStyle: TextStyle(
                                              fontSize: 11,
                                              color: _textSecondary,
                                            ),
                                            prefixIcon: Icon(
                                              Remix.search_line,
                                              size: 14,
                                              color: _textSecondary,
                                            ),
                                            suffixIcon: Obx(
                                              () => controller.searchQuery.value.isNotEmpty
                                                  ? IconButton(
                                                      padding: EdgeInsets.zero,
                                                      icon: Icon(
                                                        Remix.close_circle_fill,
                                                        size: 14,
                                                        color: _textSecondary,
                                                      ),
                                                      onPressed: () {
                                                        _searchCtrl.clear();
                                                        controller.searchQuery.value = '';
                                                      },
                                                    )
                                                  : const SizedBox.shrink(),
                                            ),
                                            filled: true,
                                            fillColor: _scaffoldBg,
                                            contentPadding: EdgeInsets.zero,
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(
                                                8,
                                              ),
                                              borderSide: BorderSide(
                                                color: _borderColor,
                                              ),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(
                                                8,
                                              ),
                                              borderSide: BorderSide(
                                                color: _borderColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Obx(() {
                                      final mode = controller.smartViewMode.value;
                                      return Container(
                                        height: 34,
                                        padding: const EdgeInsets.all(2.5),
                                        decoration: BoxDecoration(
                                          color: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: _borderColor),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _buildSmartViewPill(
                                              icon: Remix.list_check_2,
                                              label: AppHelper.translate('smart_view_compact'),
                                              active: mode == 'compact',
                                              isMobile: isMobile,
                                              onTap: () => controller.smartViewMode.value = 'compact',
                                            ),
                                            _buildSmartViewPill(
                                              icon: Remix.folder_3_line,
                                              label: AppHelper.translate('smart_view_by_class'),
                                              active: mode == 'by_class',
                                              isMobile: isMobile,
                                              onTap: () => controller.smartViewMode.value = 'by_class',
                                            ),
                                            _buildSmartViewPill(
                                              icon: Remix.medal_line,
                                              label: AppHelper.translate('diligent_and_truant_tab'),
                                              active: mode == 'insights',
                                              isMobile: isMobile,
                                              onTap: () => controller.smartViewMode.value = 'insights',
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // --- SECTION 3: STUDENT LIST (COMPACT / BY CLASS / RAJIN & BOLOS) ---
                      _buildStudentList(isMobile),
                      SliverToBoxAdapter(
                        child: SizedBox(height: isMobile ? 80 : 40),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // --- LOADING INDICATOR OVERLAY SAAT EXPORT EXCEL / CETAK PDF ---
          Obx(() {
            final isBusy = controller.isExporting.value || controller.isExportingPdf.value;
            if (!isBusy) return const SizedBox.shrink();

            final isPdf = controller.isExportingPdf.value;
            final Color accentColor = isPdf ? _primarySoft : _successSoft;

            return Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.38),
                alignment: Alignment.center,
                child: Container(
                  width: 285,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.10),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const SizedBox(
                          width: 26,
                          height: 26,
                          child: LoadingAnimationWidget(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isPdf ? Remix.printer_line : Remix.file_excel_2_line,
                            size: 15,
                            color: accentColor,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isPdf ? AppHelper.translate("preparing_pdf_document") : AppHelper.translate("preparing_excel_spreadsheet"),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        controller.exportStatusMessage.value.isNotEmpty ? controller.exportStatusMessage.value : AppHelper.translate("please_wait_a_moment"),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: _textSecondary,
                          height: 1.3,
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
    );
  }

  Widget _buildSmartViewPill({
    required IconData icon,
    required String label,
    required bool active,
    required bool isMobile,
    required VoidCallback onTap,
  }) {
    final pill = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 9 : 9,
          vertical: 4.5,
        ),
        decoration: BoxDecoration(
          color: active ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.center,
        child: isMobile
            ? Icon(
                icon,
                size: 14.5,
                color: active ? Colors.white : _textSecondary,
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 13.5,
                    color: active ? Colors.white : _textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      color: active ? Colors.white : _textSecondary,
                    ),
                  ),
                ],
              ),
      ),
    );
    return isMobile ? Tooltip(message: label, child: pill) : pill;
  }

  // ===========================================================================
  // TOP HEADER (CLEAN MOBILE-FIRST, TIDAK MEMBUAT TEKS TERJEPIT)
  // ===========================================================================
  Widget _buildTopHeader(bool isMobile) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("custom_attendance_report"),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Obx(() {
                final sessionName = controller.activeSession.value?.title ?? AppHelper.translate('all_activities');
                return Text(
                  "$sessionName • ${_formatDateRange(controller.selectedDateRange.value)}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: _textSecondary),
                );
              }),
            ],
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: _showDateRangePicker,
          borderRadius: BorderRadius.circular(9),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.calendar_line, size: 14, color: _primarySoft),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Obx(
                    () => Text(
                      _formatDateRange(controller.selectedDateRange.value),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _textPrimary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Obx(() {
          if (!controller.canAccessAttendanceRecords.value) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(left: 6),
            child: InkWell(
              onTap: () async {
                await AppRoutes.pushGlobalScreen(
                  child: AttendanceRecordsScreen(
                    isEventMode: true,
                    initialSession: controller.activeSession.value,
                    initialDate: controller.selectedDateRange.value?.start,
                  ),
                );
                await controller.fetchReportData();
              },
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: _primarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Remix.qr_scan_2_line,
                      size: 14,
                      color: Colors.white,
                    ),
                    if (!isMobile) ...[
                      const SizedBox(width: 5),
                      Text(
                        AppHelper.translate('attendance_records'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
        Obx(() {
          // Tombol Rekap HANYA muncul untuk Admin, Principal, atau Guru/Staff yang ditugaskan & memiliki izin rekap
          if (!controller.canAccessRecap.value) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(left: 6),
            child: InkWell(
              onTap: () async {
                await AppRoutes.pushGlobalScreen(
                  child: CustomAttendanceRecapScreen(
                    initialSession: controller.activeSession.value,
                    initialDate: controller.selectedDateRange.value?.start,
                  ),
                );
                await controller.fetchReportData();
              },
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.file_list_3_line, size: 14, color: _primarySoft),
                    if (!isMobile) ...[
                      const SizedBox(width: 5),
                      Text(
                        AppHelper.translate('custom_attendance_recap'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(width: 6),
        InkWell(
          onTap: _showSessionsBottomSheet,
          borderRadius: BorderRadius.circular(9),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.calendar_event_line, size: 14, color: _textPrimary),
                if (!isMobile) ...[
                  const SizedBox(width: 5),
                  Text(
                    AppHelper.translate("activity"),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: _textPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (!isMobile) ...[
          Obx(() {
            // Tombol Manage Activities (Kelola Kegiatan) HANYA untuk Admin atau Principal
            if (!controller.canManageActivities.value) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(left: 6),
              child: InkWell(
                onTap: () async {
                  await AppRoutes.pushGlobalScreen(
                    child: const CustomAttendanceListScreen(),
                  );
                  await controller.fetchAllSessions();
                  await controller.fetchReportData();
                },
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.settings_4_line, size: 14, color: _textPrimary),
                      const SizedBox(width: 5),
                      Text(
                        AppHelper.translate("manage_events"),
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
            );
          }),
          const SizedBox(width: 6),
          Obx(() {
            final isBusy = controller.isExporting.value || controller.isExportingPdf.value;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DynamicButton(
                  onTap: isBusy ? null : () => controller.exportToPdf(),
                  backgroundColor: _primarySoft,
                  borderRadius: BorderRadius.circular(9),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.printer_line,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        controller.isExportingPdf.value ? "PDF..." : AppHelper.translate("print_pdf"),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                DynamicButton(
                  onTap: isBusy ? null : () => controller.exportToExcel(),
                  backgroundColor: _successSoft,
                  borderRadius: BorderRadius.circular(9),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  builder: (_) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.file_excel_2_line,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        controller.isExporting.value ? "Excel..." : AppHelper.translate("export_excel"),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }),
        ],
      ],
    );
  }

  // ===========================================================================
  // CATCHY REPORT ANALYTICS CARD (RADIAL DONUT + TREND BARS + FILTER CHIPS)
  // ===========================================================================
  Widget _buildCatchyReportAnalyticsCard(bool isMobile) {
    return Obx(() {
      final double rate = controller.overallRate;
      final int presentVal = controller.totalPresent.value + controller.totalEarly.value + controller.totalLate.value + controller.totalLateAndEarly.value;
      final int permitVal = controller.totalPermission.value;
      final int sickVal = controller.totalSick.value;
      final int absentVal = controller.totalAbsent.value;

      final trendBars = controller.sessionTrendBars;
      final sessions = controller.filteredSessions;
      final currentSession = controller.activeSession.value;

      return Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top bar: Quick Session Selector Pills + Reset Filter
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildSessionTogglePill(
                          label: AppHelper.translate("all_activities"),
                          active: currentSession == null,
                          onTap: () => controller.selectSession(null),
                        ),
                        ...sessions.map((s) {
                          final active = currentSession?.id == s.id;
                          return Padding(
                            padding: const EdgeInsets.only(left: 5),
                            child: _buildSessionTogglePill(
                              label: s.title,
                              active: active,
                              onTap: () => controller.selectSession(s),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                if (controller.activeFilters.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => controller.toggleFilter('all'),
                    child: Text(
                      AppHelper.translate("reset_filter"),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _dangerSoft,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),

            // Middle: Radial Donut Ring + Trend Graph
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 66,
                  height: 66,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(66, 66),
                        painter: _EventReportDonutRingPainter(
                          present: presentVal,
                          permit: permitVal,
                          sick: sickVal,
                          absent: absentVal,
                          isDark: _isDark,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "${rate.toStringAsFixed(0)}%",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppHelper.translate("present"),
                            style: TextStyle(
                              fontSize: 8.5,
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
                  child: trendBars.isEmpty
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentSession?.title ?? AppHelper.translate("activity_attendance_summary_title"),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: _textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppHelper.translate("select_activity_or_date_for_chart_hint"),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: _textSecondary,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    currentSession != null ? "${currentSession.title} (${trendBars.length} ${AppHelper.translate('session')})" : "${AppHelper.translate('activity_attendance_trend')} (${trendBars.length} ${AppHelper.translate('session')})",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: _textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: _successSoft,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 3.5),
                                    Text(
                                      AppHelper.translate('present'),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: _textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: _infoSoft,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 3.5),
                                    Text(
                                      AppHelper.translate('permit_or_sick_col'),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: _textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: isMobile ? 74 : 84,
                              width: double.infinity,
                              child: CustomPaint(
                                painter: _EventSessionTrendBarPainter(
                                  bars: trendBars,
                                  presentColor: _successSoft,
                                  permitColor: _infoSoft,
                                  textColor: _textSecondary,
                                  isDark: _isDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            Divider(height: 1, color: _borderColor),
            const SizedBox(height: 10),

            // Bottom: Interactive Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildFilterStatPill(
                    AppHelper.translate("present"),
                    controller.totalPresent.value,
                    _successSoft,
                    'present',
                  ),
                  const SizedBox(width: 6),
                  _buildFilterStatPill(
                    AppHelper.translate("late_short"),
                    controller.totalLate.value,
                    _warningSoft,
                    'late',
                  ),
                  const SizedBox(width: 6),
                  _buildFilterStatPill(
                    AppHelper.translate("early_leave"),
                    controller.totalEarly.value,
                    _infoSoft,
                    'early',
                  ),
                  const SizedBox(width: 6),
                  _buildFilterStatPill(
                    AppHelper.translate("permission"),
                    controller.totalPermission.value,
                    _primarySoft,
                    'permission',
                  ),
                  const SizedBox(width: 6),
                  _buildFilterStatPill(
                    AppHelper.translate("sick"),
                    controller.totalSick.value,
                    Colors.amber,
                    'sick',
                  ),
                  const SizedBox(width: 6),
                  _buildFilterStatPill(
                    AppHelper.translate("filter_skipping_activity"),
                    controller.totalSkippingActivity.value,
                    _lateEarlySoft,
                    'skipping_activity',
                  ),
                  const SizedBox(width: 6),
                  _buildFilterStatPill(
                    AppHelper.translate("filter_absent_from_school"),
                    controller.totalAbsentFromSchool.value,
                    const Color(0xFF9333EA),
                    'absent_from_school',
                  ),
                  const SizedBox(width: 6),
                  _buildFilterStatPill(
                    AppHelper.translate("absent"),
                    controller.totalAbsent.value,
                    _dangerSoft,
                    'absent',
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildSessionTogglePill({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? _primarySoft : _cardBg,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: active ? _primarySoft : _borderColor),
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

  Widget _buildFilterStatPill(
    String label,
    int value,
    Color color,
    String filterKey,
  ) {
    final bool isSelected = controller.activeFilters.contains(filterKey);

    return InkWell(
      onTap: () => controller.toggleFilter(filterKey),
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.10) : _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color.withOpacity(0.5) : _borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              "$label ($value)",
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? color : _textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // STUDENT LIST (COMPACT / BY CLASS / ANALITIK RAJIN & BOLOS)
  // ===========================================================================
  Widget _buildStudentList(bool isMobile) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: 8,
      ),
      sliver: Obx(() {
        if (controller.isLoading.value) {
          return const SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(40.0),
                child: LoadingAnimationWidget(),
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
                      Remix.folder_user_line,
                      size: 36,
                      color: _textSecondary.withOpacity(0.35),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppHelper.translate("no_students_found_2"),
                      style: TextStyle(color: _textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // MODE 3: LAPORAN ANALITIK SISWA RAJIN & RAWAN BOLOS KEGIATAN
        if (controller.smartViewMode.value == 'insights') {
          return SliverToBoxAdapter(
            child: _buildDiligentAndTruantInsightsView(isMobile),
          );
        }

        // MODE 2: SMART VIEW GROUPING PER KELAS (+ RATA-RATA KELAS)
        if (controller.smartViewMode.value == 'by_class') {
          final grouped = controller.groupedByClass;
          final classKeys = grouped.keys.toList();

          return SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final cls = classKeys[index];
                final items = grouped[cls]!;
                return _buildClassGroupAccordion(cls, items, isMobile);
              },
              childCount: classKeys.length,
            ),
          );
        }

        // MODE 1: DAFTAR RINGKAS
        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final entry = controller.filteredStudentDetails[index];
              return _EventStudentCompactCard(
                student: entry.key,
                stats: entry.value,
                controller: controller,
                borderColor: _borderColor,
                primaryColor: _primarySoft,
                lateEarlyColor: _lateEarlySoft,
              );
            },
            childCount: controller.filteredStudentDetails.length,
          ),
        );
      }),
    );
  }

  Widget _buildDiligentAndTruantInsightsView(bool isMobile) {
    final diligent = controller.diligentStudentsList;
    final truant = controller.truantStudentsList;

    if (!isMobile) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _buildInsightSectionCard(
              title: AppHelper.translate("diligent_exemplary_students_title"),
              subtitle: "${AppHelper.translate("zero_activity_absent_and_85_subtitle")} (${diligent.length} ${AppHelper.translate("students")})",
              accentColor: _successSoft,
              icon: Remix.medal_line,
              entries: diligent,
              isTruantCard: false,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _buildInsightSectionCard(
              title: AppHelper.translate("truant_at_risk_students_title"),
              subtitle: "${AppHelper.translate("has_activity_absent_or_late_subtitle")} (${truant.length} ${AppHelper.translate("students")})",
              accentColor: _dangerSoft,
              icon: Remix.error_warning_line,
              entries: truant,
              isTruantCard: true,
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        _buildInsightSectionCard(
          title: AppHelper.translate("diligent_exemplary_students_title"),
          subtitle: "${AppHelper.translate("zero_activity_absent_and_85_subtitle")} (${diligent.length} ${AppHelper.translate("students")})",
          accentColor: _successSoft,
          icon: Remix.medal_line,
          entries: diligent,
          isTruantCard: false,
        ),
        const SizedBox(height: 14),
        _buildInsightSectionCard(
          title: AppHelper.translate("truant_at_risk_students_title"),
          subtitle: "${AppHelper.translate("has_activity_absent_or_late_subtitle")} (${truant.length} ${AppHelper.translate("students")})",
          accentColor: _dangerSoft,
          icon: Remix.error_warning_line,
          entries: truant,
          isTruantCard: true,
        ),
      ],
    );
  }

  Widget _buildInsightSectionCard({
    required String title,
    required String subtitle,
    required Color accentColor,
    required IconData icon,
    required List<MapEntry<StudentAdmissionModel, StudentEventStats>> entries,
    required bool isTruantCard,
  }) {
    final displayList = entries.take(25).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 10.5, color: _textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(height: 1, color: _borderColor),
          if (displayList.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  isTruantCard ? AppHelper.translate("no_truant_students_in_activity") : AppHelper.translate("no_exemplary_students_in_period"),
                  style: TextStyle(fontSize: 11, color: _textSecondary),
                ),
              ),
            )
          else
            ...List.generate(displayList.length, (idx) {
              final st = displayList[idx].key;
              final s = displayList[idx].value;
              final String tagText = isTruantCard
                  ? (s.absent >= 3 ? AppHelper.translate("bk_call_tag") : (s.absent >= 1 ? AppHelper.translate("homeroom_teacher_tag") : AppHelper.translate("monitoring_tag")))
                  : ((s.totalLateCombined == 0 && s.percent == 100) ? AppHelper.translate("exemplary_100_tag") : AppHelper.translate("predicate_very_diligent"));

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text(
                        "${idx + 1}",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  st.name ?? '-',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: _textPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                "• ${st.className ?? '-'}",
                                style: TextStyle(
                                  fontSize: 10,
                                  color: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isTruantCard
                                ? "${AppHelper.translate("absent")}: ${s.absent}x (${AppHelper.translate("filter_skipping_activity")}: ${s.skippingActivity}x) • ${AppHelper.translate("late_short")}: ${s.totalLateCombined}x"
                                : "${AppHelper.translate("on_time_present")}: ${s.present}x • ${AppHelper.translate("session")}: ${s.totalSessions}x • ${AppHelper.translate("score_label")}: ${s.diligenceScore.toStringAsFixed(0)}",
                            style: TextStyle(
                              fontSize: 9.5,
                              color: isTruantCard ? _dangerSoft.withOpacity(0.85) : _textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(0.09),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        tagText,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildClassGroupAccordion(
    String className,
    List<MapEntry<StudentAdmissionModel, StudentEventStats>> entries,
    bool isMobile,
  ) {
    return Obx(() {
      final bool isExpanded = controller.expandedClassGroups.contains(
        className,
      );
      final summary = controller.computeClassSummary(className, entries);
      final double avgRate = summary.avgPercent;

      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          children: [
            InkWell(
              onTap: () => controller.toggleClassGroup(className),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Text(
                            className,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "${summary.studentCount} ${AppHelper.translate("students")}",
                          style: TextStyle(fontSize: 11, color: _textSecondary),
                        ),
                        const Spacer(),
                        Text(
                          "${AppHelper.translate("average_short")} ${avgRate.toStringAsFixed(1)}%",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: avgRate >= 80 ? _successSoft : (avgRate >= 60 ? _warningSoft : _dangerSoft),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line,
                          size: 16,
                          color: _textSecondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: (avgRate / 100.0).clamp(0.0, 1.0),
                        minHeight: 4,
                        backgroundColor: _scaffoldBg,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          avgRate >= 80 ? _successSoft : (avgRate >= 60 ? _warningSoft : _dangerSoft),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isExpanded) ...[
              Divider(height: 1, color: _borderColor),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Column(
                  children: entries
                      .map(
                        (e) => _EventStudentCompactCard(
                          student: e.key,
                          stats: e.value,
                          controller: controller,
                          borderColor: _borderColor,
                          primaryColor: _primarySoft,
                          lateEarlyColor: _lateEarlySoft,
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }
}

// ============================================================================
// MINIMALIST STUDENT ROW & HISTORY + OFFICER OVERRIDE BOTTOM SHEET
// ============================================================================
class _EventStudentCompactCard extends StatelessWidget {
  final StudentAdmissionModel student;
  final StudentEventStats stats;
  final CustomAttendanceReportController controller;
  final Color borderColor;
  final Color primaryColor;
  final Color lateEarlyColor;

  const _EventStudentCompactCard({
    required this.student,
    required this.stats,
    required this.controller,
    required this.borderColor,
    required this.primaryColor,
    required this.lateEarlyColor,
  });

  void _showHistoryBottomSheet(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary = theme.colorScheme.onSurface.withOpacity(0.52);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 14),
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scaffoldBg,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        student.name?.isNotEmpty == true ? student.name![0].toUpperCase() : '?',
                        style: TextStyle(
                          color: textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? 'Unknown',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            "${AppHelper.translate("class_label")} ${student.className ?? '-'} • ${AppHelper.translate("activity_attendance_rate_short")} ${stats.percent.toStringAsFixed(0)}%",
                            style: TextStyle(
                              fontSize: 11,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(ctx),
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
                          color: textSecondary,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: borderColor),
              Flexible(
                child: stats.history.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            AppHelper.translate("no_attendance_history"),
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.all(20),
                        itemCount: stats.history.length,
                        itemBuilder: (context, index) => _buildHistoryRow(
                          ctx,
                          stats.history[index],
                          scaffoldBg,
                          textPrimary,
                          textSecondary,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryRow(
    BuildContext sheetContext,
    EventSessionAttendanceDetail detail,
    Color scaffoldBg,
    Color textPrimary,
    Color textSecondary,
  ) {
    Color statusColor = const Color(0xFFF43F5E);
    String statusText = AppHelper.translate("absent");
    if (detail.finalStatus == 'skipping_activity') {
      statusColor = const Color(0xFFF97316);
      statusText = AppHelper.translate("filter_skipping_activity");
    } else if (detail.finalStatus == 'absent_from_school') {
      statusColor = const Color(0xFF9333EA);
      statusText = AppHelper.translate("filter_absent_from_school");
    }

    if (detail.finalStatus == 'present') {
      statusColor = const Color(0xFF10B981);
      statusText = AppHelper.translate("present");
    } else if (detail.finalStatus == 'late') {
      statusColor = const Color(0xFFF59E0B);
      statusText = AppHelper.translate("late_short");
    } else if (detail.finalStatus == 'early') {
      statusColor = const Color(0xFF3B82F6);
      statusText = AppHelper.translate("early_leave");
    } else if (detail.finalStatus == 'late_and_early') {
      statusColor = lateEarlyColor;
      statusText = AppHelper.translate("late_and_early_short");
    } else if (detail.finalStatus == 'permission') {
      statusColor = primaryColor;
      statusText = AppHelper.translate("permission");
    } else if (detail.finalStatus == 'sick') {
      statusColor = Colors.amber;
      statusText = AppHelper.translate("sick");
    }

    final dateStr = DateFormat('dd MMM yyyy').format(detail.date);
    final inStr = detail.inTime != null ? DateFormat('HH:mm').format(detail.inTime!) : '--:--';
    final outStr = detail.outTime != null ? DateFormat('HH:mm').format(detail.outTime!) : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: scaffoldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 12.5,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      outStr != null ? "$dateStr • ${AppHelper.translate("check_in_short")} $inStr • ${AppHelper.translate("check_out_short")} $outStr" : "$dateStr • ${AppHelper.translate("check_in_short")} $inStr",
                      style: TextStyle(fontSize: 10.5, color: textSecondary),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(sheetContext).cardColor,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 5.5,
                      height: 5.5,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Opsi Ubah Status untuk Admin / Principal / Petugas Rekap
          if (controller.canManageRecords.value) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildQuickStatusBtn(
                  sheetContext,
                  detail,
                  'present',
                  AppHelper.translate('on_time_present'),
                  const Color(0xFF10B981),
                ),
                _buildQuickStatusBtn(
                  sheetContext,
                  detail,
                  'late',
                  AppHelper.translate('late_short'),
                  const Color(0xFFF59E0B),
                ),
                _buildQuickStatusBtn(
                  sheetContext,
                  detail,
                  'permission',
                  AppHelper.translate('permission'),
                  primaryColor,
                ),
                _buildQuickStatusBtn(
                  sheetContext,
                  detail,
                  'sick',
                  AppHelper.translate('sick'),
                  Colors.amber.shade700,
                ),
                _buildQuickStatusBtn(
                  sheetContext,
                  detail,
                  'absent',
                  AppHelper.translate('absent'),
                  const Color(0xFFF43F5E),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickStatusBtn(
    BuildContext sheetContext,
    EventSessionAttendanceDetail detail,
    String statusKey,
    String label,
    Color color,
  ) {
    final bool isCurrent = detail.finalStatus == statusKey;
    return InkWell(
      onTap: isCurrent
          ? null
          : () async {
              Navigator.pop(sheetContext);
              await controller.updateStudentSessionStatus(
                student: student,
                detail: detail,
                newStatus: statusKey,
              );
            },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isCurrent ? color.withOpacity(0.14) : Theme.of(sheetContext).cardColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isCurrent ? color.withOpacity(0.45) : borderColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w500,
            color: isCurrent ? color : Theme.of(sheetContext).colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final textPrimary = theme.colorScheme.onSurface;
    final textSecondary = theme.colorScheme.onSurface.withOpacity(0.52);

    final double displayPercent = stats.percent;
    final Color rateColor = displayPercent >= 80 ? const Color(0xFF10B981) : (displayPercent >= 50 ? const Color(0xFFF59E0B) : const Color(0xFFF43F5E));

    return InkWell(
      onTap: () => _showHistoryBottomSheet(context),
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: borderColor)),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scaffoldBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor),
              ),
              child: Text(
                student.name?.isNotEmpty == true ? student.name![0].toUpperCase() : '?',
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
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
                      Flexible(
                        child: Text(
                          student.name ?? 'Unknown',
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 12.5,
                            color: textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "• ${student.className ?? '-'}",
                        style: TextStyle(
                          fontSize: 10.5,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _buildInlineMetric(
                        "H",
                        stats.present,
                        const Color(0xFF10B981),
                        textSecondary,
                      ),
                      if (stats.late > 0)
                        _buildInlineMetric(
                          "T",
                          stats.late,
                          const Color(0xFFF59E0B),
                          textSecondary,
                        ),
                      if (stats.early > 0)
                        _buildInlineMetric(
                          "C",
                          stats.early,
                          const Color(0xFF3B82F6),
                          textSecondary,
                        ),
                      if (stats.lateAndEarly > 0)
                        _buildInlineMetric(
                          "T&C",
                          stats.lateAndEarly,
                          lateEarlyColor,
                          textSecondary,
                        ),
                      if (stats.permit > 0)
                        _buildInlineMetric(
                          "I",
                          stats.permit,
                          primaryColor,
                          textSecondary,
                        ),
                      if (stats.sick > 0)
                        _buildInlineMetric(
                          "S",
                          stats.sick,
                          Colors.amber,
                          textSecondary,
                        ),
                      if (stats.absent > 0)
                        _buildInlineMetric(
                          "A",
                          stats.absent,
                          const Color(0xFFF43F5E),
                          textSecondary,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: scaffoldBg,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: rateColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    "${displayPercent.toStringAsFixed(0)}%",
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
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

  Widget _buildInlineMetric(
    String label,
    int count,
    Color dotColor,
    Color textColor,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 4.5,
          height: 4.5,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3.5),
        Text(
          "$label: $count",
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w400,
            color: textColor,
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// CUSTOM PAINTERS: DONUT RING & SESSION TREND BARS
// =============================================================================
class _EventReportDonutRingPainter extends CustomPainter {
  final int present;
  final int permit;
  final int sick;
  final int absent;
  final bool isDark;

  _EventReportDonutRingPainter({
    required this.present,
    required this.permit,
    required this.sick,
    required this.absent,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeW = 5.5;
    final Rect rect = const Offset(strokeW / 2, strokeW / 2) & Size(size.width - strokeW, size.height - strokeW);

    final Paint trackPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;

    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    final int total = present + permit + sick + absent;
    if (total <= 0) return;

    final segments = [
      (present, const Color(0xFF10B981)),
      (permit, const Color(0xFF3B82F6)),
      (sick, const Color(0xFFF59E0B)),
      (absent, const Color(0xFFF43F5E)),
    ];

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.$1 <= 0) continue;
      final sweep = (seg.$1 / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..color = seg.$2
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.butt,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _EventReportDonutRingPainter oldDelegate) => true;
}

class _EventSessionTrendBarPainter extends CustomPainter {
  final List<
    ({
      String label,
      double presentRatio,
      double permitSickRatio,
    })
  >
  bars;
  final Color presentColor;
  final Color permitColor;
  final Color textColor;
  final bool isDark;

  _EventSessionTrendBarPainter({
    required this.bars,
    required this.presentColor,
    required this.permitColor,
    required this.textColor,
    required this.isDark,
  });

  Path _buildSmoothSpline(List<Offset> pts) {
    final path = Path();
    if (pts.isEmpty) return path;
    path.moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 1) {
      path.lineTo(pts.first.dx + 1, pts.first.dy);
      return path;
    }
    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;

    const double topPad = 14.0;
    const double labelH = 15.0;
    final double chartH = math.max(24.0, size.height - topPad - labelH);
    final int n = bars.length;

    final gridPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06)
      ..strokeWidth = 1.0;

    for (final r in [0.0, 0.5, 1.0]) {
      final y = topPad + chartH * (1.0 - r);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final List<Offset> presentPts = [];
    final List<Offset> permitPts = [];

    if (n == 1) {
      final b = bars.first;
      final pRatio = b.presentRatio.clamp(0.0, 1.0);
      final psRatio = b.permitSickRatio.clamp(0.0, 1.0);
      final py = topPad + chartH * (1.0 - pRatio);
      final psy = topPad + chartH * (1.0 - psRatio);
      presentPts.addAll([
        Offset(8, py + 2),
        Offset(size.width * 0.5, py),
        Offset(size.width - 8, py + 2),
      ]);
      permitPts.addAll([
        Offset(8, psy + 1),
        Offset(size.width * 0.5, psy),
        Offset(size.width - 8, psy + 1),
      ]);
    } else {
      final double padX = math.min(18.0, size.width * 0.06);
      final double usableW = math.max(10.0, size.width - padX * 2);
      for (int i = 0; i < n; i++) {
        final b = bars[i];
        final pRatio = b.presentRatio.clamp(0.0, 1.0);
        final psRatio = b.permitSickRatio.clamp(0.0, 1.0);
        final cx = padX + (i / (n - 1)) * usableW;
        presentPts.add(Offset(cx, topPad + chartH * (1.0 - pRatio)));
        permitPts.add(Offset(cx, topPad + chartH * (1.0 - psRatio)));
      }
    }

    final baselineY = topPad + chartH;

    // 1. Secondary Spline (Permit + Sick)
    final permitSpline = _buildSmoothSpline(permitPts);
    final permitArea = Path.from(permitSpline)
      ..lineTo(permitPts.last.dx, baselineY)
      ..lineTo(permitPts.first.dx, baselineY)
      ..close();
    canvas.drawPath(
      permitArea,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, topPad),
          Offset(0, baselineY),
          [permitColor.withOpacity(0.16), permitColor.withOpacity(0.0)],
        ),
    );
    canvas.drawPath(
      permitSpline,
      Paint()
        ..color = permitColor.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round,
    );

    // 2. Primary Spline (Present)
    final presentSpline = _buildSmoothSpline(presentPts);
    final presentArea = Path.from(presentSpline)
      ..lineTo(presentPts.last.dx, baselineY)
      ..lineTo(presentPts.first.dx, baselineY)
      ..close();
    canvas.drawPath(
      presentArea,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, topPad),
          Offset(0, baselineY),
          [presentColor.withOpacity(0.28), presentColor.withOpacity(0.02)],
        ),
    );
    canvas.drawPath(
      presentSpline,
      Paint()
        ..color = presentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // 3. Data Nodes, Value Callouts & X-Axis Labels
    final int step = n > 8 ? ((n / 6).ceil()) : 1;
    for (int i = 0; i < n; i++) {
      final b = bars[i];
      final pRatio = b.presentRatio.clamp(0.0, 1.0);
      final pt = n == 1 ? presentPts[1] : presentPts[i];

      canvas.drawCircle(pt, 4.0, Paint()..color = presentColor);
      canvas.drawCircle(
        pt,
        2.0,
        Paint()..color = isDark ? const Color(0xFF1E293B) : Colors.white,
      );

      if (i % step == 0 || i == n - 1) {
        final pctText = "${(pRatio * 100).round()}%";
        final vTp = TextPainter(
          text: TextSpan(
            text: pctText,
            style: TextStyle(
              fontSize: 8.2,
              fontWeight: FontWeight.w600,
              color: presentColor,
            ),
          ),
          textDirection: ui.TextDirection.ltr,
        )..layout();
        final vx = (pt.dx - vTp.width / 2).clamp(0.0, size.width - vTp.width);
        vTp.paint(canvas, Offset(vx, math.max(0.0, pt.dy - 12)));

        final lTp = TextPainter(
          text: TextSpan(
            text: b.label,
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
          textDirection: ui.TextDirection.ltr,
        )..layout();
        final lx = (pt.dx - lTp.width / 2).clamp(0.0, size.width - lTp.width);
        lTp.paint(canvas, Offset(lx, baselineY + 3));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EventSessionTrendBarPainter oldDelegate) => true;
}

class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyHeaderDelegate({
    required this.child,
    this.height = 92.0,
  });

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}
