import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/classroom/classroom_journal_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/classroom_journal_report_controller.dart';

class ClassroomJournalReportScreen extends StatefulWidget {
  const ClassroomJournalReportScreen({super.key});

  @override
  State<ClassroomJournalReportScreen> createState() => _ClassroomJournalReportScreenState();
}

class _ClassroomJournalReportScreenState extends State<ClassroomJournalReportScreen> {
  late final ClassroomJournalReportController controller;
  final TextEditingController _searchTextController = TextEditingController();
  final ScrollController _mainScrollController = ScrollController();

  static const Color _blueAccent = Color(0xFF5B8DEF);
  static const Color _emeraldAccent = Color(0xFF23C16B);
  static const Color _amberAccent = Color(0xFFF6C23E);
  static const Color _roseAccent = Color(0xFFE56A63);
  static const Color _violetAccent = Color(0xFF8B5CF6);
  static const Color _slateAccent = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassroomJournalReportController());
  }

  @override
  void dispose() {
    _searchTextController.dispose();
    _mainScrollController.dispose();
    Get.delete<ClassroomJournalReportController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SizedBox.expand(
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: isDesktop ? Border.all(color: theme.dividerColor.withOpacity(0.04), width: 1.0) : null,
            boxShadow: !isDesktop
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Obx(() {
              if (!controller.canAccessReport) {
                return _buildRestrictedAccessView(context);
              }
              return ResponsiveBuilder(
                mobileBuilder: (context, constraints) => _buildReportBody(
                  context,
                  isMobile: true,
                  isTablet: false,
                  isDesktop: false,
                ),
                tabletBuilder: (context, constraints) => _buildReportBody(
                  context,
                  isMobile: false,
                  isTablet: true,
                  isDesktop: false,
                ),
                desktopBuilder: (context, constraints) => _buildReportBody(
                  context,
                  isMobile: false,
                  isTablet: false,
                  isDesktop: true,
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildRestrictedAccessView(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.subtleBg(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _roseAccent.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Remix.shield_keyhole_line, size: 28, color: _roseAccent),
              ),
              const SizedBox(height: 14),
              Text(
                AppHelper.translate('report_access_restricted_title'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textMain(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                AppHelper.translate('report_access_restricted_desc'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSub(context),
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportBody(
    BuildContext context, {
    required bool isMobile,
    required bool isTablet,
    required bool isDesktop,
  }) {
    final double pagePadding = isDesktop ? 24 : (isTablet ? 20 : 14);

    return Obx(() {
      final bool loading = controller.isLoading.value;
      final List<ClassroomJournalModel> fullFiltered = controller.filteredJournals;
      final List<ClassroomJournalModel> visibleRows = controller.visiblePageJournals;

      return RefreshIndicator(
        color: AppTheme.primary(context),
        onRefresh: () => controller.loadInitialReport(forceRefresh: true),
        child: CustomScrollView(
          controller: _mainScrollController,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          cacheExtent: 600,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pagePadding, pagePadding, pagePadding, 0),
              sliver: SliverToBoxAdapter(
                child: _buildHeaderAndFilters(context, isMobile: isMobile, isDesktop: isDesktop),
              ),
            ),
            if (loading)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const LoadingAnimationWidget(),
                        const SizedBox(height: 12),
                        Text(
                          AppHelper.translate('loading_classroom_journal_report'),
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSub(context),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else ...[
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pagePadding, 16, pagePadding, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RepaintBoundary(
                        child: _buildKpiGrid(context, isMobile: isMobile),
                      ),
                      const SizedBox(height: 16),
                      RepaintBoundary(
                        child: _buildChartsAndTeacherBreakdown(
                          context,
                          isMobile: isMobile,
                          isDesktop: isDesktop,
                        ),
                      ),
                      if (controller.teacherSummaries.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        RepaintBoundary(
                          child: _buildTeacherHighlightsSection(
                            context,
                            isDesktop: isDesktop,
                          ),
                        ),
                      ],
                      if (controller.studentSummaries.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        RepaintBoundary(
                          child: _buildStudentHighlightsSection(
                            context,
                            isDesktop: isDesktop,
                          ),
                        ),
                      ],
                      if (controller.classSummaries.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        RepaintBoundary(
                          child: _buildClassroomSummaryStrip(context),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _buildTableHeaderCard(
                        context,
                        isMobile: isMobile,
                        totalFiltered: fullFiltered.length,
                      ),
                    ],
                  ),
                ),
              ),
              if (visibleRows.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: pagePadding),
                  sliver: SliverToBoxAdapter(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
                      decoration: BoxDecoration(
                        color: AppTheme.cardBg(context),
                        border: Border.symmetric(
                          vertical: BorderSide(color: AppTheme.borderColor(context), width: 0.9),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Remix.book_2_line, size: 34, color: AppTheme.textSub(context).withOpacity(0.45)),
                          const SizedBox(height: 8),
                          Text(
                            AppHelper.translate('no_journal_report_data'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: AppTheme.textSub(context)),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: pagePadding),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final journal = visibleRows[index];
                        return Container(
                          padding: EdgeInsets.fromLTRB(isMobile ? 12 : 16, 0, isMobile ? 12 : 16, 8),
                          decoration: BoxDecoration(
                            color: AppTheme.cardBg(context),
                            border: Border.symmetric(
                              vertical: BorderSide(color: AppTheme.borderColor(context), width: 0.9),
                            ),
                          ),
                          child: RepaintBoundary(
                            child: _buildJournalRowCard(context, journal, isMobile: isMobile),
                          ),
                        );
                      },
                      childCount: visibleRows.length,
                      addAutomaticKeepAlives: false,
                      addRepaintBoundaries: true,
                    ),
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pagePadding, 0, pagePadding, 32),
                sliver: SliverToBoxAdapter(
                  child: _buildTableFooterPagination(context, totalFiltered: fullFiltered.length),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  // ===========================================================================
  // 1. HEADER (TANPA LEADING ICON) & FILTERS + EXPORT PDF / EXCEL
  // ===========================================================================
  Widget _buildHeaderAndFilters(
    BuildContext context, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    final primary = AppTheme.primary(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          AppHelper.translate('classroom_journal_report'),
                          style: TextStyle(
                            fontSize: isMobile ? 16 : 18,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.5,
                            color: AppTheme.textMain(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _blueAccent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          controller.runningYear,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _blueAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${AppHelper.translate('classroom_journal_report_subtitle')} • ${controller.dateRangeLabel}',
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12,
                      color: AppTheme.textSub(context),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Export PDF Button (Vector Charts PDF)
                Obx(() {
                  final busyPdf = controller.isExportingPdf.value;
                  final busyExcel = controller.isExporting.value;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: (busyPdf || busyExcel) ? null : () => controller.exportToPdf(context),
                      child: Container(
                        height: 36,
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 12),
                        decoration: BoxDecoration(
                          color: _roseAccent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _roseAccent.withOpacity(0.25)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (busyPdf)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: _roseAccent),
                              )
                            else
                              const Icon(Remix.ri_file_pdf_2_line, size: 15, color: _roseAccent),
                            if (!isMobile) ...[
                              const SizedBox(width: 6),
                              Text(
                                busyPdf ? 'PDF...' : AppHelper.translate('print_pdf'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _roseAccent,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(width: 8),
                // Export Excel Button
                Obx(() {
                  final exporting = controller.isExporting.value;
                  final busyPdf = controller.isExportingPdf.value;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: (exporting || busyPdf) ? null : () => controller.exportToExcel(context),
                      child: Container(
                        height: 36,
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 12),
                        decoration: BoxDecoration(
                          color: _emeraldAccent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _emeraldAccent.withOpacity(0.25)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (exporting)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: _emeraldAccent),
                              )
                            else
                              const Icon(Remix.file_text_line, size: 15, color: _emeraldAccent),
                            if (!isMobile) ...[
                              const SizedBox(width: 6),
                              Text(
                                exporting ? '${AppHelper.translate("exporting")}...' : AppHelper.translate('export_excel'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _emeraldAccent,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(width: 8),
                // Refresh Button
                Tooltip(
                  message: AppHelper.translate('refresh'),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => controller.loadInitialReport(forceRefresh: true),
                      child: Container(
                        height: 36,
                        width: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppTheme.subtleBg(context),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
                        ),
                        child: Icon(Remix.refresh_line, size: 16, color: AppTheme.textMain(context)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Filter Bar Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.subtleBg(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildPresetChip(context, label: AppHelper.translate('today'), days: 1),
              _buildPresetChip(context, label: '7 ${AppHelper.translate("days")}', days: 7),
              _buildPresetChip(context, label: '14 ${AppHelper.translate("days")}', days: 14),
              _buildPresetChip(context, label: '30 ${AppHelper.translate("days")}', days: 30),
              InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => _pickCustomDateRange(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: controller.selectedPresetDays.value == 0 ? primary.withOpacity(0.12) : AppTheme.cardBg(context),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: controller.selectedPresetDays.value == 0 ? primary.withOpacity(0.45) : AppTheme.borderColor(context),
                      width: 0.9,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.calendar_2_line,
                        size: 14,
                        color: controller.selectedPresetDays.value == 0 ? primary : AppTheme.textSub(context),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        controller.selectedPresetDays.value == 0 ? controller.dateRangeLabel : AppHelper.translate('custom_date_range'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: controller.selectedPresetDays.value == 0 ? primary : AppTheme.textMain(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _buildClassroomDropdown(context),
              _buildSubjectDropdown(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPresetChip(BuildContext context, {required String label, required int days}) {
    final bool selected = controller.selectedPresetDays.value == days;
    final primary = AppTheme.primary(context);
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => controller.applyDatePreset(days),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? primary : AppTheme.cardBg(context),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? primary : AppTheme.borderColor(context),
            width: 0.9,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.textMain(context),
          ),
        ),
      ),
    );
  }

  Widget _buildClassroomDropdown(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: controller.selectedClassroomId.value,
          isDense: true,
          icon: Icon(Remix.arrow_down_s_line, size: 16, color: AppTheme.textSub(context)),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
          dropdownColor: AppTheme.cardBg(context),
          items: [
            DropdownMenuItem(
              value: 'all',
              child: Text(AppHelper.translate('all_classrooms')),
            ),
            ...controller.classrooms
                .where((c) => c.id != null)
                .map(
                  (c) => DropdownMenuItem(
                    value: c.id!,
                    child: Text(c.name ?? '-'),
                  ),
                ),
          ],
          onChanged: (val) {
            if (val != null) controller.setClassroomFilter(val);
          },
        ),
      ),
    );
  }

  Widget _buildSubjectDropdown(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: controller.selectedSubjectId.value,
          isDense: true,
          icon: Icon(Remix.arrow_down_s_line, size: 16, color: AppTheme.textSub(context)),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
          dropdownColor: AppTheme.cardBg(context),
          items: [
            DropdownMenuItem(
              value: 'all',
              child: Text(AppHelper.translate('all_subjects')),
            ),
            ...controller.subjects
                .where((s) => s.id != null)
                .map(
                  (s) => DropdownMenuItem(
                    value: s.id!,
                    child: Text(s.name ?? '-'),
                  ),
                ),
          ],
          onChanged: (val) {
            if (val != null) controller.setSubjectFilter(val);
          },
        ),
      ),
    );
  }

  Future<void> _pickCustomDateRange(BuildContext context) async {
    final now = DateTime.now();
    final current = controller.selectedDateRange.value;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 7)),
      initialDateRange: current != null ? DateTimeRange(start: current.start, end: current.end) : DateTimeRange(start: now, end: now),
    );
    if (picked != null) {
      controller.applyCustomDateRange(drp.DateRange(picked.start, picked.end));
    }
  }

  // ===========================================================================
  // 2. PROPORTIONAL KPI CARDS (2x2 MOBILE / 4-COL DESKTOP)
  // ===========================================================================
  Widget _buildKpiGrid(BuildContext context, {required bool isMobile}) {
    final cards = [
      _buildKpiCard(
        context,
        title: AppHelper.translate('total_journals_recorded'),
        value: '${controller.kpiTotalJournals.value}',
        subtitle: '${controller.kpiActiveClassesCount.value}/${controller.kpiTotalClassesCount.value} ${AppHelper.translate("active_classes")}',
        icon: Remix.book_open_line,
        accent: _blueAccent,
      ),
      _buildKpiCard(
        context,
        title: AppHelper.translate('teacher_presence_rate'),
        value: '${controller.kpiTeacherPresenceRate.value.toStringAsFixed(1)}%',
        subtitle: 'H:${controller.kpiTeacherPresentCount.value} • T:${controller.kpiTeacherLateCount.value} • P:${controller.kpiTeacherSubstituteCount.value}',
        icon: Remix.user_star_line,
        accent: _violetAccent,
      ),
      _buildKpiCard(
        context,
        title: AppHelper.translate('student_attendance_rate'),
        value: '${controller.kpiStudentAttendanceRate.value.toStringAsFixed(1)}%',
        subtitle: 'H:${controller.kpiStudentPresent.value} • S:${controller.kpiStudentSick.value} • I:${controller.kpiStudentPermission.value} • A:${controller.kpiStudentAbsent.value}',
        icon: Remix.group_line,
        accent: _emeraldAccent,
      ),
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showAuditOverviewBottomSheet(context),
        child: _buildKpiCard(
          context,
          title: AppHelper.translate('attention_and_audit'),
          value: '${controller.kpiSuspiciousCount.value + controller.kpiTeacherAbsentCount.value}',
          subtitle: '${controller.kpiSuspiciousCount.value} Audit • ${controller.kpiTeacherAbsentCount.value} ${AppHelper.translate("teacher_absent_short")}',
          icon: Remix.shield_flash_line,
          accent: (controller.kpiSuspiciousCount.value + controller.kpiTeacherAbsentCount.value) > 0 ? _roseAccent : _slateAccent,
        ),
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 10),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 10),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        for (int i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }

  Widget _buildKpiCard(
    BuildContext context, {
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.11),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSub(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.textMain(context),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.textSub(context),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. CHARTS (URUT NAMA KELAS ASCENDING) & TEACHER PRESENCE BREAKDOWN
  // ===========================================================================
  Widget _buildChartsAndTeacherBreakdown(
    BuildContext context, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    final chartCard = _buildMainChartCard(context);
    final teacherCard = _buildTeacherBreakdownCard(context);

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: chartCard),
          const SizedBox(width: 14),
          Expanded(flex: 2, child: teacherCard),
        ],
      );
    }

    return Column(
      children: [
        chartCard,
        const SizedBox(height: 12),
        teacherCard,
      ],
    );
  }

  Widget _buildMainChartCard(BuildContext context) {
    final bool isDailyMode = controller.chartViewMode.value == 1;
    final points = isDailyMode ? controller.dailyTrendChartPoints : controller.classChartPoints;
    final primary = AppTheme.primary(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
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
                    Text(
                      isDailyMode ? AppHelper.translate('daily_journal_trend') : AppHelper.translate('journal_by_classroom'),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isDailyMode ? AppHelper.translate('student_attendance_pct_per_group') : '${AppHelper.translate('student_attendance_pct_per_group')} (A - Z)',
                      style: TextStyle(fontSize: 11, color: AppTheme.textSub(context)),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppTheme.subtleBg(context),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppTheme.borderColor(context), width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildMiniSegment(
                      context,
                      label: AppHelper.translate('by_class'),
                      selected: !isDailyMode,
                      onTap: () => controller.chartViewMode.value = 0,
                    ),
                    _buildMiniSegment(
                      context,
                      label: AppHelper.translate('daily_trend'),
                      selected: isDailyMode,
                      onTap: () => controller.chartViewMode.value = 1,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (points.isEmpty)
            SizedBox(
              height: 170,
              child: Center(
                child: Text(
                  AppHelper.translate('no_journal_report_data'),
                  style: TextStyle(fontSize: 12, color: AppTheme.textSub(context)),
                ),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.only(top: 16, right: 12),
                child: SizedBox(
                  width: (points.length * 56.0).clamp(380.0, 2400.0),
                  height: 215,
                  child: BarChart(
                    BarChartData(
                      maxY: 100,
                      minY: 0,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: 25,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: AppTheme.borderColor(context),
                          strokeWidth: 0.7,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 32,
                            interval: 25,
                            getTitlesWidget: (val, _) => Text(
                              '${val.toInt()}%',
                              style: TextStyle(fontSize: 10, color: AppTheme.textSub(context)),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (val, _) {
                              final idx = val.toInt();
                              if (idx < 0 || idx >= points.length) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  points[idx].label,
                                  style: TextStyle(fontSize: 10, color: AppTheme.textSub(context)),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          tooltipMargin: 6,
                          tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final p = points[group.x.toInt()];
                            return BarTooltipItem(
                              '${p.fullLabel}\n${p.journalCount} Jurnal • Hadir ${p.studentAttendancePercentage.toStringAsFixed(1)}%',
                              const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                            );
                          },
                        ),
                      ),
                      barGroups: List.generate(points.length, (i) {
                        final pct = points[i].studentAttendancePercentage;
                        final barColor = pct >= 90 ? _emeraldAccent : (pct >= 75 ? primary : _amberAccent);
                        return BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: pct,
                              width: 20,
                              color: barColor,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                              backDrawRodData: BackgroundBarChartRodData(
                                show: true,
                                toY: 100,
                                color: AppTheme.subtleBg(context),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMiniSegment(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppTheme.cardBg(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppTheme.textMain(context) : AppTheme.textSub(context),
          ),
        ),
      ),
    );
  }

  Widget _buildTeacherBreakdownCard(BuildContext context) {
    final total = controller.kpiTotalJournals.value;
    final items = [
      (label: AppHelper.translate('teacher_present_in_class'), count: controller.kpiTeacherPresentCount.value, color: _emeraldAccent),
      (label: AppHelper.translate('teacher_late_in_class'), count: controller.kpiTeacherLateCount.value, color: _amberAccent),
      (label: AppHelper.translate('substitute_teacher'), count: controller.kpiTeacherSubstituteCount.value, color: _blueAccent),
      (label: AppHelper.translate('teacher_assignment_only'), count: controller.kpiTeacherAssignmentCount.value, color: _violetAccent),
      (label: AppHelper.translate('teacher_absent_no_info'), count: controller.kpiTeacherAbsentCount.value, color: _roseAccent),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('teacher_presence_breakdown'),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textMain(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$total ${AppHelper.translate("journal_entries_analyzed")}',
            style: TextStyle(fontSize: 11, color: AppTheme.textSub(context)),
          ),
          const SizedBox(height: 14),
          for (final item in items) ...[
            _buildHorizontalStatBar(
              context,
              label: item.label,
              count: item.count,
              total: total,
              color: item.color,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildHorizontalStatBar(
    BuildContext context, {
    required String label,
    required int count,
    required int total,
    required Color color,
  }) {
    final double ratio = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
    final String pct = total > 0 ? '${(ratio * 100).toStringAsFixed(0)}%' : '0%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppTheme.textMain(context)),
              ),
            ),
            Text(
              '$count ($pct)',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.textMain(context)),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: AppTheme.subtleBg(context),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 4. SOROTAN KINERJA GURU (RAJIN HADIR, ALPA TERBANYAK, IZIN/PENGGANTI/TELAT)
  // ===========================================================================
  Widget _buildTeacherHighlightsSection(BuildContext context, {required bool isDesktop}) {
    final diligentCard = _buildTeacherRankingCard(
      context,
      title: AppHelper.translate('top_diligent_teachers'),
      subtitle: AppHelper.translate('top_diligent_teachers_sub'),
      accent: _emeraldAccent,
      icon: Remix.award_line,
      items: controller.topDiligentTeachers,
      emptyText: AppHelper.translate('no_diligent_teachers_yet'),
      badgeBuilder: (t) => '${t.presentSlots}/${t.totalSlots} JP (${t.onTimeRate.toStringAsFixed(0)}%)',
    );

    final absentCard = _buildTeacherRankingCard(
      context,
      title: AppHelper.translate('top_absent_teachers'),
      subtitle: AppHelper.translate('top_absent_teachers_sub'),
      accent: _roseAccent,
      icon: Remix.user_unfollow_line,
      items: controller.topAbsentTeachers,
      emptyText: AppHelper.translate('no_absent_teachers_good'),
      badgeBuilder: (t) => '${t.absentSlots} JP Alpa',
    );

    final leaveCard = _buildTeacherRankingCard(
      context,
      title: AppHelper.translate('top_leave_substitute_teachers'),
      subtitle: AppHelper.translate('top_leave_substitute_teachers_sub'),
      accent: _amberAccent,
      icon: Remix.exchange_line,
      items: controller.topLeaveOrSubstituteTeachers,
      emptyText: AppHelper.translate('no_leave_substitute_teachers'),
      badgeBuilder: (t) {
        final parts = <String>[];
        if (t.substituteSlots > 0) parts.add('${t.substituteSlots} JP Pengganti');
        if (t.assignmentOnlySlots > 0) parts.add('${t.assignmentOnlySlots} JP Tugas');
        if (t.lateSlots > 0) parts.add('${t.lateSlots} JP Telat');
        return parts.join(' • ');
      },
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: diligentCard),
          const SizedBox(width: 12),
          Expanded(child: absentCard),
          const SizedBox(width: 12),
          Expanded(child: leaveCard),
        ],
      );
    }

    return Column(
      children: [
        diligentCard,
        const SizedBox(height: 10),
        absentCard,
        const SizedBox(height: 10),
        leaveCard,
      ],
    );
  }

  Widget _buildTeacherRankingCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Color accent,
    required IconData icon,
    required List<TeacherJournalSummaryItem> items,
    required String emptyText,
    required String Function(TeacherJournalSummaryItem) badgeBuilder,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.11),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  emptyText,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(context)),
                ),
              ),
            )
          else
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0) Divider(height: 12, color: AppTheme.borderColor(context)),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _showTeacherDetailBottomSheet(context, items[i]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: accent),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              items[i].teacherName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textMain(context),
                              ),
                            ),
                            Text(
                              items[i].subjectsLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      _buildTinyPill(badgeBuilder(items[i]), accent),
                      const SizedBox(width: 3),
                      Icon(Remix.arrow_right_s_line, size: 14, color: AppTheme.textSub(context)),
                    ],
                  ),
                ),
              ),
            ],
        ],
      ),
    );
  }

  // ===========================================================================
  // 4B. SOROTAN KEHADIRAN SISWA (RAJIN HADIR, ALPA TERBANYAK, SAKIT/IZIN)
  // ===========================================================================
  Widget _buildStudentHighlightsSection(BuildContext context, {required bool isDesktop}) {
    final diligentCard = _buildStudentRankingCard(
      context,
      title: AppHelper.translate('top_diligent_students_journal'),
      subtitle: AppHelper.translate('top_diligent_students_journal_sub'),
      accent: _emeraldAccent,
      icon: Remix.medal_line,
      items: controller.topDiligentStudents,
      emptyText: AppHelper.translate('no_student_journal_data'),
      badgeBuilder: (s) => '${s.presentCount}/${s.totalSessions} (${s.attendanceRate.toStringAsFixed(0)}%)',
    );

    final absentCard = _buildStudentRankingCard(
      context,
      title: AppHelper.translate('top_absent_students_journal'),
      subtitle: AppHelper.translate('top_absent_students_journal_sub'),
      accent: _roseAccent,
      icon: Remix.user_unfollow_line,
      items: controller.topAbsentStudents,
      emptyText: AppHelper.translate('no_absent_students_good'),
      badgeBuilder: (s) => '${s.absentCount}x Alpa',
    );

    final sickPermCard = _buildStudentRankingCard(
      context,
      title: AppHelper.translate('top_sick_permit_students_journal'),
      subtitle: AppHelper.translate('top_sick_permit_students_journal_sub'),
      accent: _blueAccent,
      icon: Remix.first_aid_kit_line,
      items: controller.topSickPermitStudents,
      emptyText: AppHelper.translate('no_sick_permit_students'),
      badgeBuilder: (s) {
        final parts = <String>[];
        if (s.sickCount > 0) parts.add('${s.sickCount}x Sakit');
        if (s.permissionCount > 0) parts.add('${s.permissionCount}x Izin');
        return parts.join(' • ');
      },
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: diligentCard),
          const SizedBox(width: 12),
          Expanded(child: absentCard),
          const SizedBox(width: 12),
          Expanded(child: sickPermCard),
        ],
      );
    }

    return Column(
      children: [
        diligentCard,
        const SizedBox(height: 10),
        absentCard,
        const SizedBox(height: 10),
        sickPermCard,
      ],
    );
  }

  Widget _buildStudentRankingCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Color accent,
    required IconData icon,
    required List<StudentJournalSummaryItem> items,
    required String emptyText,
    required String Function(StudentJournalSummaryItem) badgeBuilder,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.11),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMain(context),
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  emptyText,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(context)),
                ),
              ),
            )
          else
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0) Divider(height: 12, color: AppTheme.borderColor(context)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: accent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: accent),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            items[i].studentName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textMain(context),
                            ),
                          ),
                          Text(
                            items[i].classroomName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    _buildTinyPill(badgeBuilder(items[i]), accent),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }

  // ===========================================================================
  // 5. HORIZONTAL CLASSROOM SUMMARY STRIP (SORTED A-Z)
  // ===========================================================================
  Widget _buildClassroomSummaryStrip(BuildContext context) {
    final summaries = controller.classSummaries;
    final selectedClass = controller.selectedClassroomId.value;
    final primary = AppTheme.primary(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '${AppHelper.translate('classroom_recap_strip')} (A - Z)',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textMain(context),
              ),
            ),
            const Spacer(),
            if (selectedClass != 'all')
              InkWell(
                onTap: () => controller.setClassroomFilter('all'),
                child: Text(
                  AppHelper.translate('show_all_classrooms'),
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: primary),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: summaries.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final c = summaries[idx];
              final isSelected = selectedClass == c.classroomId;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => controller.setClassroomFilter(isSelected ? 'all' : c.classroomId),
                child: Container(
                  width: 185,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isSelected ? primary.withOpacity(0.08) : AppTheme.cardBg(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? primary.withOpacity(0.5) : AppTheme.borderColor(context),
                      width: isSelected ? 1.2 : 0.9,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.classroomName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textMain(context),
                              ),
                            ),
                          ),
                          if (c.suspiciousCount > 0) const Icon(Remix.alert_line, size: 14, color: _roseAccent),
                        ],
                      ),
                      Text(
                        '${c.journalCount} Jurnal • ${c.totalSlots} Jam',
                        style: TextStyle(fontSize: 11, color: AppTheme.textSub(context)),
                      ),
                      Row(
                        children: [
                          _buildTinyPill('Siswa ${c.studentAttendanceRate.toStringAsFixed(0)}%', _emeraldAccent),
                          const SizedBox(width: 6),
                          _buildTinyPill('Guru ${c.teacherPresenceRate.toStringAsFixed(0)}%', _blueAccent),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTinyPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  // ===========================================================================
  // 6. TABLE HEADER, VIRTUALIZED ROWS, & PAGINATION FOOTER
  // ===========================================================================
  Widget _buildTableHeaderCard(
    BuildContext context, {
    required bool isMobile,
    required int totalFiltered,
  }) {
    final filters = [
      (key: 'all', label: AppHelper.translate('all')),
      (key: 'teacher_present', label: AppHelper.translate('teacher_present_short')),
      (key: 'teacher_issue', label: AppHelper.translate('teacher_issue_filter')),
      (key: 'has_absent', label: AppHelper.translate('has_absent_students')),
      (key: 'suspicious', label: AppHelper.translate('suspicious_audit_filter')),
    ];

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${AppHelper.translate("journal_entries_list")} ($totalFiltered)',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMain(context),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: isMobile ? 160 : 250,
                height: 36,
                child: TextField(
                  controller: _searchTextController,
                  onChanged: controller.setSearchQuery,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(context)),
                  decoration: InputDecoration(
                    hintText: AppHelper.translate('search_journal_hint'),
                    hintStyle: TextStyle(fontSize: 11.5, color: AppTheme.textSub(context)),
                    prefixIcon: Icon(Remix.search_line, size: 15, color: AppTheme.textSub(context)),
                    suffixIcon: controller.searchQuery.value.isNotEmpty
                        ? IconButton(
                            padding: EdgeInsets.zero,
                            icon: Icon(Remix.close_line, size: 15, color: AppTheme.textSub(context)),
                            onPressed: () {
                              _searchTextController.clear();
                              controller.setSearchQuery('');
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                    filled: true,
                    fillColor: AppTheme.subtleBg(context),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: BorderSide(color: AppTheme.borderColor(context), width: 0.8),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: BorderSide(color: AppTheme.borderColor(context), width: 0.8),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: filters.map((f) {
              final selected = controller.statusFilter.value == f.key;
              final primary = AppTheme.primary(context);
              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => controller.setStatusFilter(f.key),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected ? primary.withOpacity(0.12) : AppTheme.subtleBg(context),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: selected ? primary.withOpacity(0.45) : AppTheme.borderColor(context),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    f.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? primary : AppTheme.textSub(context),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildJournalRowCard(
    BuildContext context,
    ClassroomJournalModel j, {
    required bool isMobile,
  }) {
    final sortedSlots = j.slotNumbers.toSet().toList()..sort();
    final Color tColor = _teacherStatusColor(j.teacherPresenceStatus);
    final String tLabel = controller.teacherPresenceLabel(j.teacherPresenceStatus);
    final int totalStudents = j.presentCount + j.sickCount + j.permissionCount + j.absentCount;
    final double pct = totalStudents > 0 ? ((j.presentCount / totalStudents) * 100) : 0.0;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showJournalDetailDialog(context, j),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: AppTheme.subtleBg(context).withOpacity(0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: j.hasSuspiciousAudit ? _roseAccent.withOpacity(0.35) : AppTheme.borderColor(context),
            width: 0.85,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primary(context).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    'Jam ${sortedSlots.join(", ")}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primary(context),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${j.classroomName} • ${j.subjectName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textMain(context),
                              ),
                            ),
                          ),
                          if (j.hasSuspiciousAudit) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: _roseAccent.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: const Text(
                                'Audit',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _roseAccent),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${j.dateStr} • ${j.teacherName.isNotEmpty ? j.teacherName : "-"}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(context)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: tColor.withOpacity(0.11),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    tLabel,
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: tColor),
                  ),
                ),
              ],
            ),
            if (j.lessonTopic.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                j.lessonTopic.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: AppTheme.textMain(context).withOpacity(0.88)),
              ),
            ],
            const SizedBox(height: 9),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _buildTinyPill('H: ${j.presentCount}', _emeraldAccent),
                _buildTinyPill('S: ${j.sickCount}', _amberAccent),
                _buildTinyPill('I: ${j.permissionCount}', _blueAccent),
                _buildTinyPill('A: ${j.absentCount}', _roseAccent),
                _buildTinyPill('${pct.toStringAsFixed(0)}%', _slateAccent),
                if (j.createdByName.isNotEmpty)
                  Text(
                    '• ${j.createdByName}',
                    style: TextStyle(fontSize: 11, color: AppTheme.textSub(context)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTableFooterPagination(BuildContext context, {required int totalFiltered}) {
    final int current = controller.currentPage.value;
    final int totalPages = controller.totalPages;
    final bool showAll = controller.showAllRows.value;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.9),
      ),
      child: Row(
        children: [
          Text(
            showAll ? '${AppHelper.translate("showing_all")} $totalFiltered' : '${AppHelper.translate("page")} ${current + 1} / $totalPages ($totalFiltered)',
            style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(context)),
          ),
          const Spacer(),
          TextButton(
            onPressed: controller.toggleShowAllRows,
            child: Text(
              showAll ? AppHelper.translate('paginate_view') : AppHelper.translate('show_all'),
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.primary(context)),
            ),
          ),
          if (!showAll && totalPages > 1) ...[
            IconButton(
              icon: const Icon(Remix.arrow_left_s_line, size: 18),
              onPressed: current > 0 ? () => controller.setPage(current - 1) : null,
            ),
            IconButton(
              icon: const Icon(Remix.arrow_right_s_line, size: 18),
              onPressed: current < totalPages - 1 ? () => controller.setPage(current + 1) : null,
            ),
          ],
        ],
      ),
    );
  }

  Color _teacherStatusColor(String status) {
    switch (status.trim().toLowerCase()) {
      case 'present':
        return _emeraldAccent;
      case 'late':
        return _amberAccent;
      case 'substitute':
        return _blueAccent;
      case 'assignment_only':
        return _violetAccent;
      default:
        return _roseAccent;
    }
  }

  // ===========================================================================
  // 7. DETAIL MODAL (MATERI, ABSENSI SISWA, & AUDIT LOG)
  // ===========================================================================
  /// Drill-down detail guru: alasan peringkat (JP unik), rincian kelas/mapel, & langsung buka detail + audit log!
  void _showTeacherDetailBottomSheet(BuildContext context, TeacherJournalSummaryItem teacher) {
    final filterVN = ValueNotifier<String>('all'); // 'all' | 'issue' | 'audit'

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.86),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(ctx),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10, bottom: 10),
                  decoration: BoxDecoration(color: AppTheme.borderColor(ctx), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            teacher.teacherName,
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppTheme.textMain(ctx)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${teacher.subjectsLabel}  •  ${teacher.classroomsLabel}',
                            style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(ctx)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(Remix.close_line, size: 19, color: AppTheme.textSub(ctx)),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _emeraldAccent.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _emeraldAccent.withOpacity(0.28)),
                  ),
                  child: Text(
                    'Hadir tepat waktu ${teacher.presentSlots}/${teacher.totalSlots} JP (${teacher.onTimeRate.toStringAsFixed(0)}%) di ${teacher.classrooms.length} kelas • Dihitung per Jam Pelajaran unik (bukan dari jumlah edit/input ulang siswa).',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textMain(ctx)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildTinyPill('Hadir: ${teacher.presentSlots} JP', _emeraldAccent),
                    if (teacher.lateSlots > 0) _buildTinyPill('Telat: ${teacher.lateSlots} JP', _amberAccent),
                    if (teacher.substituteSlots > 0) _buildTinyPill('Pengganti: ${teacher.substituteSlots} JP', _blueAccent),
                    if (teacher.assignmentOnlySlots > 0) _buildTinyPill('Tugas: ${teacher.assignmentOnlySlots} JP', _violetAccent),
                    if (teacher.absentSlots > 0) _buildTinyPill('Alpa: ${teacher.absentSlots} JP', _roseAccent),
                    if (teacher.suspiciousCount > 0) _buildTinyPill('Audit: ${teacher.suspiciousCount}', _roseAccent),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ValueListenableBuilder<String>(
                  valueListenable: filterVN,
                  builder: (_, sel, __) => Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final opt in [
                        (k: 'all', lbl: 'Semua (${teacher.journals.length})'),
                        (k: 'issue', lbl: 'Bermasalah'),
                        (k: 'audit', lbl: 'Perlu Audit (${teacher.journals.where((j) => j.hasSuspiciousAudit).length})'),
                      ])
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => filterVN.value = opt.k,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: sel == opt.k ? _blueAccent.withOpacity(0.12) : AppTheme.subtleBg(ctx),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: sel == opt.k ? _blueAccent.withOpacity(0.5) : AppTheme.borderColor(ctx),
                                width: 0.85,
                              ),
                            ),
                            child: Text(
                              opt.lbl,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: sel == opt.k ? FontWeight.w500 : FontWeight.w400,
                                color: sel == opt.k ? _blueAccent : AppTheme.textSub(ctx),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: AppTheme.borderColor(ctx)),
              Flexible(
                child: ValueListenableBuilder<String>(
                  valueListenable: filterVN,
                  builder: (_, sel, __) {
                    final rows = teacher.journals.where((j) {
                      if (sel == 'issue') return j.teacherPresenceStatus.trim().toLowerCase() != 'present';
                      if (sel == 'audit') return j.hasSuspiciousAudit;
                      return true;
                    }).toList();

                    if (rows.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            AppHelper.translate('no_data_found'),
                            style: TextStyle(fontSize: 12, color: AppTheme.textSub(ctx)),
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.all(14),
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (c, idx) {
                        final j = rows[idx];
                        final sortedSlots = j.slotNumbers.toSet().toList()..sort();
                        final tCol = _teacherStatusColor(j.teacherPresenceStatus);
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _showJournalDetailDialog(ctx, j),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.subtleBg(ctx),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: j.hasSuspiciousAudit ? _roseAccent.withOpacity(0.45) : AppTheme.borderColor(ctx),
                                width: 0.85,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    _buildTinyPill('${j.classroomName} • Jam ${sortedSlots.join(",")}', _blueAccent),
                                    const SizedBox(width: 5),
                                    _buildTinyPill(controller.teacherPresenceLabel(j.teacherPresenceStatus), tCol),
                                    if (j.hasSuspiciousAudit) ...[
                                      const SizedBox(width: 5),
                                      _buildTinyPill('Audit', _roseAccent),
                                    ] else if (j.auditLogs.isNotEmpty) ...[
                                      const SizedBox(width: 5),
                                      _buildTinyPill('${j.auditLogs.length} Log', _slateAccent),
                                    ],
                                    const Spacer(),
                                    Icon(Remix.arrow_right_s_line, size: 15, color: AppTheme.textSub(ctx)),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '${j.subjectName}  •  ${j.dateStr} (${sortedSlots.isEmpty ? 1 : sortedSlots.length} JP)',
                                  style: TextStyle(fontSize: 11.8, fontWeight: FontWeight.w500, color: AppTheme.textMain(ctx)),
                                ),
                                if (j.lessonTopic.trim().isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    j.lessonTopic.trim(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11, color: AppTheme.textSub(ctx)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Drill-down langsung daftar Jurnal yang BENAR-BENAR janggal (terverifikasi beda data / Guru Alpa — nol laporan palsu!)
  void _showAuditOverviewBottomSheet(BuildContext context) {
    final futureRows = controller.loadVerifiedAuditJournals();
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.82),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(ctx),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: FutureBuilder<List<ClassroomJournalModel>>(
            future: futureRows,
            builder: (fCtx, snap) {
              final isWaiting = snap.connectionState == ConnectionState.waiting;
              final rows = snap.data ?? const <ClassroomJournalModel>[];
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(top: 10, bottom: 10),
                      decoration: BoxDecoration(color: AppTheme.borderColor(ctx), borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            isWaiting ? AppHelper.translate("attention_and_audit") : '${AppHelper.translate("attention_and_audit")} (${rows.length})',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: AppTheme.textMain(ctx)),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(Remix.close_line, size: 19, color: AppTheme.textSub(ctx)),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: AppTheme.borderColor(ctx)),
                  Flexible(
                    child: isWaiting
                        ? Padding(
                            padding: const EdgeInsets.all(28),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                                const SizedBox(width: 10),
                                Text(
                                  'Memverifikasi kejanggalan data...',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: AppTheme.textSub(ctx)),
                                ),
                              ],
                            ),
                          )
                        : rows.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(28),
                            child: Center(
                              child: Text(
                                'Tidak ada data yang janggal pada periode ini.',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: AppTheme.textSub(ctx)),
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.all(14),
                            itemCount: rows.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (c, idx) {
                              final j = rows[idx];
                              final sortedSlots = j.slotNumbers.toSet().toList()..sort();
                              final reason = controller.quickAuditReasonForJournal(j);
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => _showJournalDetailDialog(ctx, j),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppTheme.subtleBg(ctx),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: _roseAccent.withOpacity(0.35)),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 5,
                                              runSpacing: 4,
                                              children: [
                                                _buildTinyPill('${j.classroomName} • Jam ${sortedSlots.join(",")}', _blueAccent),
                                                if (j.teacherPresenceStatus.trim().toLowerCase() == 'absent') _buildTinyPill('Guru Alpa', _roseAccent) else _buildTinyPill('Data Berbeda', _roseAccent),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${j.teacherName} • ${j.subjectName} (${j.dateStr})',
                                              style: TextStyle(fontSize: 11.8, fontWeight: FontWeight.w500, color: AppTheme.textMain(ctx)),
                                            ),
                                            if (reason.isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                reason,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 10.8, fontWeight: FontWeight.w400, color: _roseAccent),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      Icon(Remix.arrow_right_s_line, size: 16, color: AppTheme.textSub(ctx)),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _showJournalDetailDialog(BuildContext context, ClassroomJournalModel j) {
    final sortedSlots = j.slotNumbers.toSet().toList()..sort();
    final Color tColor = _teacherStatusColor(j.teacherPresenceStatus);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 660),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${j.classroomName} • ${j.subjectName}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textMain(ctx),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${j.dateStr} • Jam ${sortedSlots.join(", ")} • ${j.teacherName.isNotEmpty ? j.teacherName : "-"}',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: AppTheme.textSub(ctx)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(Remix.close_line, size: 19, color: AppTheme.textSub(ctx)),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppTheme.borderColor(ctx)),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildTinyPill(controller.teacherPresenceLabel(j.teacherPresenceStatus), tColor),
                          if (j.teacherArrivalTime.isNotEmpty) _buildTinyPill('Tiba ${j.teacherArrivalTime}', _slateAccent),
                          if (j.substituteTeacherName.isNotEmpty) _buildTinyPill('Pengganti: ${j.substituteTeacherName}', _blueAccent),
                          _buildTinyPill('H: ${j.presentCount}', _emeraldAccent),
                          _buildTinyPill('S: ${j.sickCount}', _amberAccent),
                          _buildTinyPill('I: ${j.permissionCount}', _blueAccent),
                          _buildTinyPill('A: ${j.absentCount}', _roseAccent),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // --- RINGKASAN AUDIT RINGKAS & JELAS (NON-BOLD) ---
                      FutureBuilder<JournalAuditComparisonResult>(
                        future: controller.loadAuditComparisonForJournal(j),
                        builder: (fCtx, snap) {
                          if (snap.connectionState == ConnectionState.waiting) {
                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppTheme.subtleBg(ctx),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppTheme.borderColor(ctx)),
                              ),
                              child: Row(
                                children: [
                                  const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.8)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Memeriksa kecocokan absensi guru mapel, petugas kelas, dan gerbang siswa...',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: AppTheme.textSub(ctx)),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }
                          final comp = snap.data;
                          if (comp == null) return const SizedBox.shrink();
                          final Color boxColor = comp.hasAnyAnomaly ? _roseAccent : _emeraldAccent;
                          final reasons = comp.shortReasons;

                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: boxColor.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: boxColor.withOpacity(0.26), width: 0.85),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      comp.hasAnyAnomaly ? Remix.error_warning_line : Remix.checkbox_circle_line,
                                      size: 14.5,
                                      color: boxColor,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        comp.hasAnyAnomaly ? 'Kenapa ditandai audit?' : 'Semua data cocok',
                                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: boxColor),
                                      ),
                                    ),
                                  ],
                                ),
                                if (reasons.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  for (int i = 0; i < reasons.length; i++)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Text(
                                        '${i + 1}. ${reasons[i]}',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: AppTheme.textMain(ctx)),
                                      ),
                                    ),
                                ],
                                const SizedBox(height: 7),
                                Divider(height: 1, color: boxColor.withOpacity(0.18)),
                                const SizedBox(height: 7),
                                _buildAuditInfoRow(
                                  ctx,
                                  label: 'Petugas kelas',
                                  value: controller.teacherPresenceLabel(j.teacherPresenceStatus),
                                ),
                                _buildAuditInfoRow(
                                  ctx,
                                  label: 'Absensi guru mapel',
                                  value: comp.hasTeacherAttendanceDoc ? 'Sudah diinput' : 'Belum diinput',
                                ),
                                if (comp.studentDiscrepancies.isNotEmpty) ...[
                                  const SizedBox(height: 7),
                                  Text(
                                    'Rincian siswa berbeda (${comp.studentDiscrepancies.length}):',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _roseAccent),
                                  ),
                                  const SizedBox(height: 4),
                                  for (final d in comp.studentDiscrepancies)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '• ${d.studentName}',
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textMain(ctx)),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.only(left: 10, top: 1),
                                            child: Text(
                                              d.hasTeacherVsJournalMismatch
                                                  ? 'Guru: ${controller.formatShortStatusLabel(d.teacherStatus)}  •  Petugas: ${controller.formatShortStatusLabel(d.journalStatus)}'
                                                  : 'Gerbang: ${controller.formatShortStatusLabel(d.gateStatus)}  •  Petugas: ${controller.formatShortStatusLabel(d.journalStatus)}',
                                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w400, color: _roseAccent),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppHelper.translate('lesson_topic'),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textSub(ctx)),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        j.lessonTopic.isNotEmpty ? j.lessonTopic : '-',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: AppTheme.textMain(ctx)),
                      ),
                      if (j.teacherJournalNote.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          AppHelper.translate('journal_notes'),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textSub(ctx)),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          j.teacherJournalNote.trim(),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: AppTheme.textMain(ctx)),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        '${AppHelper.translate("recorded_by")}: ${j.createdByName.isNotEmpty ? j.createdByName : "-"} (${j.createdByClassRole})',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: AppTheme.textSub(ctx)),
                      ),
                      if (j.auditLogs.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          '${AppHelper.translate("audit_logs")} (${j.auditLogs.length})',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppTheme.textMain(ctx)),
                        ),
                        const SizedBox(height: 6),
                        for (final log in j.auditLogs.reversed)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 7),
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: log.hasSuspiciousActivity ? _roseAccent.withOpacity(0.05) : AppTheme.subtleBg(ctx),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: log.hasSuspiciousActivity ? _roseAccent.withOpacity(0.28) : AppTheme.borderColor(ctx),
                                width: 0.8,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${log.actorName} (${log.actorClassRole})',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: AppTheme.textMain(ctx),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      log.timestampMs > 0
                                          ? DateFormat('dd MMM HH:mm').format(
                                              DateTime.fromMillisecondsSinceEpoch(log.timestampMs),
                                            )
                                          : '-',
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w400, color: AppTheme.textSub(ctx)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  log.summary,
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: AppTheme.textSub(ctx)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAuditInfoRow(BuildContext context, {required String label, required String value, Color? highlightColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: TextStyle(fontSize: 10.8, fontWeight: FontWeight.w400, color: AppTheme.textSub(context)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 10.8,
                fontWeight: FontWeight.w400,
                color: highlightColor ?? AppTheme.textMain(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
