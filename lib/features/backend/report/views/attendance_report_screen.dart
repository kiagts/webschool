// attendance_report_screen.dart

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/attendance_report_controller.dart';

class AttendanceReportScreen extends StatefulWidget {
  const AttendanceReportScreen({super.key});

  @override
  State<AttendanceReportScreen> createState() => _AttendanceReportScreenState();
}

class _AttendanceReportScreenState extends State<AttendanceReportScreen> {
  late final AttendanceReportController controller;
  final TextEditingController _searchTextController = TextEditingController();
  final ScrollController _mainScrollController = ScrollController();

  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _infoSoft = const Color(0xFF8B5CF6);
  final Color _neutralSoft = const Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    controller = Get.put(AttendanceReportController());
  }

  @override
  void dispose() {
    _searchTextController.dispose();
    _mainScrollController.dispose();
    Get.delete<AttendanceReportController>();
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
            child: ResponsiveBuilder(
              mobileBuilder: (context, constraints) => _buildSmartScrollBody(
                context,
                isMobile: true,
                isTablet: false,
                isDesktop: false,
              ),
              tabletBuilder: (context, constraints) => _buildSmartScrollBody(
                context,
                isMobile: false,
                isTablet: true,
                isDesktop: false,
              ),
              desktopBuilder: (context, constraints) => _buildSmartScrollBody(
                context,
                isMobile: false,
                isTablet: false,
                isDesktop: true,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- SMART VIEW: MENGGUNAKAN CUSTOMSCROLLVIEW + SLIVERLIST BUILDER AGAR TIDAK LAG ---
  Widget _buildSmartScrollBody(
    BuildContext context, {
    required bool isMobile,
    required bool isTablet,
    required bool isDesktop,
  }) {
    final double pagePadding = isDesktop ? 24 : (isTablet ? 20 : 16);
    final theme = Theme.of(context);

    return Obx(() {
      final bool loading = controller.isLoading.value;
      final List<PersonAttendanceSummary> fullFiltered = controller.filteredSummaries;
      final List<PersonAttendanceSummary> visibleRows = controller.visiblePageSummaries;
      final bool isTeacher = controller.targetRole.value == 'teacher';
      final bool isSubjectMode = controller.reportCategory.value == 1;
      final bool showAll = controller.showAllRows.value;

      return CustomScrollView(
        controller: _mainScrollController,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        cacheExtent: 600,
        slivers: [
          // 1. Header & Filter Bar (Selalu tampil di atas)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(pagePadding, pagePadding, pagePadding, 0),
            sliver: SliverToBoxAdapter(
              child: _buildTopHeaderAndFilters(context, isMobile: isMobile),
            ),
          ),

          // 2. State Loading Full Height (Menjaga tinggi kartu tetap penuh saat baru login / muat data)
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
                        AppHelper.translate('att_rep_loading'),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: theme.disabledColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            // 3. KPI Cards + Charts + Top 5 Rankings
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pagePadding, 18, pagePadding, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RepaintBoundary(
                      child: _buildKpiSummaryGrid(context, crossAxisCount: isMobile ? 2 : 4),
                    ),
                    const SizedBox(height: 18),
                    RepaintBoundary(
                      child: _buildChartsSection(
                        context,
                        isMobile: isMobile,
                        isDesktop: isDesktop,
                      ),
                    ),
                    const SizedBox(height: 18),
                    RepaintBoundary(
                      child: _buildHighlightRankingsSection(context, isMobile: isMobile),
                    ),
                    const SizedBox(height: 18),
                    // Header Tabel Rekapitulasi (Bagian Atas Kartu Tabel)
                    _buildTableTopCardSection(
                      context,
                      isMobile: isMobile,
                      isTeacher: isTeacher,
                      isSubjectMode: isSubjectMode,
                      totalFilteredCount: fullFiltered.length,
                    ),
                  ],
                ),
              ),
            ),

            // 4. Smart Virtualized Rows (Hanya me-render baris yang terlihat di layar viewport!)
            if (visibleRows.isEmpty)
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: pagePadding),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      border: Border.symmetric(
                        vertical: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        AppHelper.translate('att_rep_no_matching_data'),
                        style: TextStyle(fontSize: 11.5, color: theme.disabledColor),
                      ),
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
                      final person = visibleRows[index];
                      return Container(
                        padding: EdgeInsets.fromLTRB(
                          isMobile ? 14 : 16,
                          0,
                          isMobile ? 14 : 16,
                          8,
                        ),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          border: Border.symmetric(
                            vertical: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
                          ),
                        ),
                        child: RepaintBoundary(
                          child: _buildPersonRowItem(
                            context,
                            person,
                            isMobile: isMobile,
                          ),
                        ),
                      );
                    },
                    childCount: visibleRows.length,
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                  ),
                ),
              ),

            // 5. Smart Footer & Pagination Controls (Bagian Bawah Kartu Tabel)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pagePadding, 0, pagePadding, pagePadding + 16),
              sliver: SliverToBoxAdapter(
                child: _buildTableBottomPaginationCard(
                  context,
                  isMobile: isMobile,
                  totalCount: fullFiltered.length,
                  visibleCount: visibleRows.length,
                  showAll: showAll,
                ),
              ),
            ),
          ],
        ],
      );
    });
  }

  // --- 1. HEADER & COMPACT HORIZONTAL SCROLLABLE FILTER BAR ---
  Widget _buildTopHeaderAndFilters(BuildContext context, {required bool isMobile}) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                          AppHelper.translate('att_rep_title'),
                          style: TextStyle(
                            fontSize: isMobile ? 16 : 18,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.5,
                            color: theme.colorScheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _primarySoft.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          controller.runningYear,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _primarySoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppHelper.translate('att_rep_subtitle'),
                    style: TextStyle(
                      fontSize: isMobile ? 11 : 12,
                      color: theme.disabledColor,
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
                Obx(
                  () => Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: (controller.isExportingPdf.value || controller.isExporting.value) ? null : () => controller.exportToPdf(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 36,
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 12),
                        decoration: BoxDecoration(
                          color: _dangerSoft.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _dangerSoft.withOpacity(0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Remix.ri_file_pdf_2_line,
                              size: 15,
                              color: _dangerSoft,
                            ),
                            if (!isMobile) ...[
                              const SizedBox(width: 6),
                              Text(
                                controller.isExportingPdf.value ? "PDF..." : AppHelper.translate('print_pdf'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _dangerSoft,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Obx(
                  () => Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: (controller.isExporting.value || controller.isExportingPdf.value) ? null : () => controller.exportToExcel(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 36,
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 12),
                        decoration: BoxDecoration(
                          color: _successSoft.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _successSoft.withOpacity(0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Remix.file_text_line,
                              size: 15,
                              color: _successSoft,
                            ),
                            if (!isMobile) ...[
                              const SizedBox(width: 6),
                              Text(
                                controller.isExporting.value ? '${AppHelper.translate("exporting")}...' : AppHelper.translate('export_excel'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _successSoft,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => controller.fetchInitialMasterAndReport(),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 36,
                      width: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
                      ),
                      child: Icon(
                        Remix.refresh_line,
                        size: 16,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Baris Filter Compact & Horizontally Scrollable
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: _cardDecoration(context),
          child: Obx(() {
            final int catIdx = controller.reportCategory.value;
            final String role = controller.targetRole.value;
            final int activePreset = controller.selectedPresetDays.value;
            final range = controller.selectedDateRange.value;

            final String rangeLabel = range != null ? (isMobile ? "${DateFormat('dd MMM').format(range.start)} - ${DateFormat('dd MMM').format(range.end)}" : "${DateFormat('dd MMM yyyy').format(range.start)} - ${DateFormat('dd MMM yyyy').format(range.end)}") : "Pilih Tanggal";

            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildSegmentedPill(
                    context,
                    selectedIndex: catIdx,
                    labels: isMobile ? [AppHelper.translate('att_rep_institution_short'), AppHelper.translate('att_rep_subject_short')] : [AppHelper.translate('att_rep_institution_full'), AppHelper.translate('att_rep_subject_full')],
                    icons: const [Remix.building_4_line, Remix.book_open_line],
                    onSelected: controller.setReportCategory,
                  ),
                  const SizedBox(width: 8),
                  _buildSegmentedPill(
                    context,
                    selectedIndex: role == 'student' ? 0 : 1,
                    labels: [AppHelper.translate('students'), AppHelper.translate('teachers')],
                    icons: const [Remix.user_3_line, Remix.presentation_line],
                    onSelected: (idx) => controller.setTargetRole(idx == 0 ? 'student' : 'teacher'),
                  ),
                  Container(
                    height: 20,
                    width: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: theme.dividerColor.withOpacity(0.12),
                  ),
                  _buildReactivePresetChip(
                    context,
                    label: '7 ${AppHelper.translate("days")}',
                    isSelected: activePreset == 7,
                    onTap: () => controller.setQuickDatePreset(7),
                  ),
                  const SizedBox(width: 6),
                  _buildReactivePresetChip(
                    context,
                    label: '14 ${AppHelper.translate("days")}',
                    isSelected: activePreset == 14,
                    onTap: () => controller.setQuickDatePreset(14),
                  ),
                  const SizedBox(width: 6),
                  _buildReactivePresetChip(
                    context,
                    label: '30 ${AppHelper.translate("days")}',
                    isSelected: activePreset == 30,
                    onTap: () => controller.setQuickDatePreset(30),
                  ),
                  const SizedBox(width: 8),
                  _buildActionFilterChip(
                    context,
                    label: rangeLabel,
                    icon: Remix.calendar_2_line,
                    isActive: activePreset == 0,
                    hideChevron: true,
                    onTap: () => _showCompactDateRangeDialog(context),
                  ),
                  const SizedBox(width: 8),
                  _buildActionFilterChip(
                    context,
                    label: controller.selectedClassroomLabel,
                    icon: Remix.building_4_line,
                    isActive: controller.selectedClassroomId.value != 'all',
                    onTap: () => _showClassroomBottomSheet(context),
                  ),
                  if (catIdx == 1) ...[
                    const SizedBox(width: 8),
                    _buildActionFilterChip(
                      context,
                      label: controller.selectedSubjectLabel,
                      icon: Remix.book_read_line,
                      isActive: controller.selectedSubjectId.value != 'all',
                      onTap: () => _showSubjectBottomSheet(context),
                    ),
                  ],
                ],
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildSegmentedPill(
    BuildContext context, {
    required int selectedIndex,
    required List<String> labels,
    required List<IconData> icons,
    required ValueChanged<int> onSelected,
  }) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(labels.length, (i) {
          final isSelected = selectedIndex == i;
          return GestureDetector(
            onTap: () => onSelected(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected ? theme.cardColor : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: theme.shadowColor.withOpacity(0.04),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icons[i],
                    size: 13,
                    color: isSelected ? _primarySoft : theme.disabledColor,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                      color: isSelected ? theme.colorScheme.onSurface : theme.disabledColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildReactivePresetChip(
    BuildContext context, {
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? _primarySoft : theme.dividerColor.withOpacity(0.08),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: _primarySoft.withOpacity(0.22),
                    blurRadius: 5,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? Colors.white : theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionFilterChip(
    BuildContext context, {
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
    bool hideChevron = false,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isActive ? _primarySoft.withOpacity(0.1) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isActive ? _primarySoft.withOpacity(0.3) : theme.dividerColor.withOpacity(0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isActive ? _primarySoft : theme.disabledColor,
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: isActive ? _primarySoft : theme.colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (!hideChevron) ...[
              const SizedBox(width: 4),
              Icon(
                Remix.arrow_down_s_line,
                size: 13,
                color: isActive ? _primarySoft : theme.disabledColor,
              ),
            ],
          ],
        ),
      ),
    );
  }

  // --- BOTTOM SHEET SELECTOR: KELAS & MATA PELAJARAN ---
  void _showClassroomBottomSheet(BuildContext context) {
    final searchCtrl = TextEditingController();
    final rxQuery = ''.obs;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.7,
          ),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(top: 14, bottom: 16),
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate('att_rep_select_class_filter'),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        child: Icon(
                          Remix.close_circle_fill,
                          color: theme.disabledColor,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
                if (controller.classrooms.length > 6)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: searchCtrl,
                        onChanged: (val) => rxQuery.value = val,
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                        decoration: InputDecoration(
                          hintText: AppHelper.translate('att_rep_search_class'),
                          hintStyle: TextStyle(fontSize: 11, color: theme.disabledColor),
                          prefixIcon: Icon(Icons.search, size: 16, color: theme.disabledColor),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          filled: true,
                          fillColor: theme.scaffoldBackgroundColor.withOpacity(0.6),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Flexible(
                  child: Obx(() {
                    final q = rxQuery.value.toLowerCase().trim();
                    final filtered = controller.classrooms.where((c) {
                      if (c.id == null) return false;
                      if (q.isEmpty) return true;
                      return (c.name ?? '').toLowerCase().contains(q);
                    }).toList();

                    final selectedId = controller.selectedClassroomId.value;

                    return ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 16),
                      children: [
                        if (q.isEmpty)
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                            title: Text(
                              AppHelper.translate('all_classrooms'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: selectedId == 'all' ? FontWeight.w700 : FontWeight.w500,
                                color: selectedId == 'all' ? _primarySoft : theme.colorScheme.onSurface,
                              ),
                            ),
                            trailing: selectedId == 'all' ? Icon(Remix.check_line, color: _primarySoft, size: 18) : null,
                            onTap: () {
                              controller.setClassroomFilter('all');
                              Navigator.pop(ctx);
                            },
                          ),
                        ...filtered.map((c) {
                          final isSelected = selectedId == c.id;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                            title: Text(
                              c.name ?? 'Kelas',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? _primarySoft : theme.colorScheme.onSurface,
                              ),
                            ),
                            trailing: isSelected ? Icon(Remix.check_line, color: _primarySoft, size: 18) : null,
                            onTap: () {
                              controller.setClassroomFilter(c.id!);
                              Navigator.pop(ctx);
                            },
                          );
                        }),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSubjectBottomSheet(BuildContext context) {
    final searchCtrl = TextEditingController();
    final rxQuery = ''.obs;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.7,
          ),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(top: 14, bottom: 16),
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate('att_rep_select_subject_filter'),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        child: Icon(
                          Remix.close_circle_fill,
                          color: theme.disabledColor,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
                if (controller.subjects.length > 6)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: searchCtrl,
                        onChanged: (val) => rxQuery.value = val,
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                        decoration: InputDecoration(
                          hintText: AppHelper.translate('att_rep_search_subject'),
                          hintStyle: TextStyle(fontSize: 11, color: theme.disabledColor),
                          prefixIcon: Icon(Icons.search, size: 16, color: theme.disabledColor),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          filled: true,
                          fillColor: theme.scaffoldBackgroundColor.withOpacity(0.6),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Flexible(
                  child: Obx(() {
                    final q = rxQuery.value.toLowerCase().trim();
                    final filtered = controller.subjects.where((s) {
                      if (s.id == null) return false;
                      if (q.isEmpty) return true;
                      return (s.name ?? '').toLowerCase().contains(q);
                    }).toList();

                    final selectedId = controller.selectedSubjectId.value;

                    return ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 16),
                      children: [
                        if (q.isEmpty)
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                            title: Text(
                              AppHelper.translate('all_subjects'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: selectedId == 'all' ? FontWeight.w700 : FontWeight.w500,
                                color: selectedId == 'all' ? _primarySoft : theme.colorScheme.onSurface,
                              ),
                            ),
                            trailing: selectedId == 'all' ? Icon(Remix.check_line, color: _primarySoft, size: 18) : null,
                            onTap: () {
                              controller.setSubjectFilter('all');
                              Navigator.pop(ctx);
                            },
                          ),
                        ...filtered.map((s) {
                          final isSelected = selectedId == s.id;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                            title: Text(
                              s.name ?? 'Mata Pelajaran',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? _primarySoft : theme.colorScheme.onSurface,
                              ),
                            ),
                            trailing: isSelected ? Icon(Remix.check_line, color: _primarySoft, size: 18) : null,
                            onTap: () {
                              controller.setSubjectFilter(s.id!);
                              Navigator.pop(ctx);
                            },
                          );
                        }),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- COMPACT DATE RANGE PICKER DIALOG ---
  Future<void> _showCompactDateRangeDialog(BuildContext context) async {
    final current = controller.selectedDateRange.value;
    final now = DateTime.now();

    final drp.DateRange? picked = await showDialog<drp.DateRange>(
      context: context,
      builder: (ctx) => _CompactDateRangeDialog(
        initialStart: current?.start ?? now.subtract(const Duration(days: 13)),
        initialEnd: current?.end ?? now,
        primaryColor: _primarySoft,
      ),
    );

    if (picked != null) {
      controller.setDateRange(picked, presetDays: 0);
    }
  }

  // --- 2. KPI SUMMARY GRID ---
  Widget _buildKpiSummaryGrid(BuildContext context, {required int crossAxisCount}) {
    final bool isTeacher = controller.targetRole.value == 'teacher';
    final bool isSubjectMode = controller.reportCategory.value == 1;

    final double rate = controller.kpiOverallRate.value;
    final int present = controller.kpiTotalPresent.value;
    final int lateCount = controller.kpiTotalLate.value;
    final int sickPermit = controller.kpiTotalSickPermit.value;
    final int absent = controller.kpiTotalAbsent.value;
    final int skipSlots = controller.kpiTotalSkipSlots.value;
    final int notSet = controller.kpiTotalNotSet.value;
    final int sessions = controller.kpiTotalSessionsCount.value;

    final cards = [
      _KpiItem(
        title: isTeacher ? (isSubjectMode ? AppHelper.translate('att_rep_kpi_teacher_subject_compliance') : AppHelper.translate('att_rep_kpi_teacher_inst_rate')) : AppHelper.translate('att_rep_kpi_avg_attendance'),
        value: "${rate.toStringAsFixed(1)}%",
        subtitle: '$sessions ${AppHelper.translate("att_rep_total_slots_sessions")}',
        icon: Remix.pie_chart_line,
        color: _primarySoft,
      ),
      _KpiItem(
        title: isTeacher ? (isSubjectMode ? AppHelper.translate('att_rep_kpi_teacher_marked') : AppHelper.translate('att_rep_kpi_present_by_admin')) : AppHelper.translate('att_rep_kpi_total_present'),
        value: present.toString(),
        subtitle: lateCount > 0 ? '+$lateCount ${AppHelper.translate("late")}' : AppHelper.translate('att_rep_recorded_present'),
        icon: Icons.check_circle_outline,
        color: _successSoft,
      ),
      if (isTeacher && !isSubjectMode)
        _KpiItem(
          title: AppHelper.translate('att_rep_not_set_by_admin'),
          value: notSet.toString(),
          subtitle: sickPermit > 0 ? '+$sickPermit ${AppHelper.translate("att_rep_sick_permit_short")}' : AppHelper.translate('att_rep_not_set_yet'),
          icon: Remix.time_line,
          color: _neutralSoft,
        )
      else
        _KpiItem(
          title: isTeacher ? AppHelper.translate('att_rep_total_scheduled_teachers') : AppHelper.translate('att_rep_sick_and_permit'),
          value: isTeacher ? controller.allSummaries.length.toString() : sickPermit.toString(),
          subtitle: isTeacher ? "Aktif Mengajar" : "Dengan Keterangan Resmi",
          icon: Remix.clipboard_line,
          color: _warningSoft,
        ),
      _KpiItem(
        title: isTeacher ? (isSubjectMode ? AppHelper.translate('att_rep_kpi_teacher_unmarked') : AppHelper.translate('att_rep_kpi_absent_by_admin')) : AppHelper.translate('att_rep_kpi_absent_truant'),
        value: absent.toString(),
        subtitle: !isTeacher && skipSlots > 0 ? '$skipSlots ${AppHelper.translate("att_rep_skipped_slots")}' : (isTeacher && isSubjectMode ? AppHelper.translate('att_rep_empty_subject_slot') : AppHelper.translate('att_rep_unexcused')),
        icon: Icons.warning_amber_rounded,
        color: _dangerSoft,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = ResponsiveBuilder.isMobile(context);
        final double spacing = isMobile ? 10 : 16;
        final double totalSpacing = spacing * (crossAxisCount - 1);
        final double width = (constraints.maxWidth - totalSpacing) / crossAxisCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards.map((c) {
            return Container(
              width: width,
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              decoration: _cardDecoration(context),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: isMobile ? 34 : 42,
                    height: isMobile ? 34 : 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.color.withOpacity(0.12),
                    ),
                    child: Icon(c.icon, color: c.color, size: isMobile ? 16 : 18),
                  ),
                  SizedBox(width: isMobile ? 10 : 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          c.title,
                          style: TextStyle(
                            color: Theme.of(context).disabledColor,
                            fontSize: isMobile ? 9.5 : 11,
                            fontWeight: FontWeight.w400,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          c.value,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: isMobile ? 16 : 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          c.subtitle,
                          style: TextStyle(
                            color: c.color.withOpacity(0.85),
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // --- 3. CHARTS SECTION (TREN & DISTRIBUSI) ---
  Widget _buildChartsSection(
    BuildContext context, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    if (isMobile) {
      return Column(
        children: [
          SizedBox(height: 270, child: _buildBarAnalyticsCard(context, isMobile: true)),
          const SizedBox(height: 14),
          SizedBox(height: 220, child: _buildDonutDistributionCard(context, isMobile: true)),
        ],
      );
    }

    return SizedBox(
      height: isDesktop ? 320 : 300,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 6, child: _buildBarAnalyticsCard(context, isMobile: false)),
          const SizedBox(width: 16),
          Expanded(flex: 4, child: _buildDonutDistributionCard(context, isMobile: false)),
        ],
      ),
    );
  }

  Widget _buildBarAnalyticsCard(BuildContext context, {required bool isMobile}) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 16),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final mode = controller.chartViewMode.value;
        final isSubjectMode = controller.reportCategory.value == 1;
        final points = mode == 0 ? controller.dailyTrendChartPoints : controller.groupComparisonChartPoints;

        double maxY = 10;
        for (var p in points) {
          if (p.total > maxY) maxY = p.total.toDouble();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    mode == 0 ? AppHelper.translate('att_rep_daily_trend_title') : (isSubjectMode ? AppHelper.translate('att_rep_compare_by_subject') : AppHelper.translate('att_rep_compare_by_class')),
                    style: TextStyle(
                      fontSize: isMobile ? 12 : 13,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                _buildSegmentedPill(
                  context,
                  selectedIndex: mode,
                  labels: [
                    AppHelper.translate('daily_trend'),
                    isSubjectMode ? AppHelper.translate('att_rep_subject_short') : AppHelper.translate('att_rep_class_short'),
                  ],
                  icons: const [Remix.calendar_event_line, Remix.grid_line],
                  onSelected: controller.setChartViewMode,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: points.isEmpty
                  ? Center(
                      child: Text(
                        AppHelper.translate("no_data"),
                        style: TextStyle(fontSize: 11, color: theme.disabledColor),
                      ),
                    )
                  : BarChart(
                      BarChartData(
                        alignment: BarChartAlignment.spaceAround,
                        maxY: maxY * 1.2,
                        barTouchData: BarTouchData(
                          enabled: true,
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipColor: (group) => theme.colorScheme.onSurface,
                            getTooltipItem: (group, groupIndex, rod, rodIndex) {
                              final idx = group.x.toInt();
                              if (idx < 0 || idx >= points.length) return null;
                              final pt = points[idx];
                              final notSetLine = pt.notSet > 0 ? '\nNot Set by Admin: ${pt.notSet}' : '';
                              return BarTooltipItem(
                                '${pt.fullLabel} (${pt.presentPercentage.toStringAsFixed(0)}%)\n'
                                'Hadir: ${pt.present} • Telat: ${pt.lateCount}\n'
                                'Izin/Sakit: ${pt.sickAndPermit} • Alpa: ${pt.absent}$notSetLine',
                                TextStyle(
                                  color: theme.colorScheme.surface,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  height: 1.4,
                                ),
                              );
                            },
                          ),
                        ),
                        titlesData: FlTitlesData(
                          show: true,
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 24,
                              getTitlesWidget: (value, meta) {
                                final int idx = value.toInt();
                                if (idx < 0 || idx >= points.length) return const SizedBox();
                                final int step = isMobile ? 3 : 2;
                                if (points.length > 10 && idx != 0 && idx != points.length - 1 && idx % step != 0) {
                                  return const SizedBox();
                                }
                                return SideTitleWidget(
                                  meta: meta,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 5),
                                    child: Text(
                                      points[idx].label,
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        color: theme.disabledColor,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 26,
                              getTitlesWidget: (v, meta) => SideTitleWidget(
                                meta: meta,
                                child: Text(
                                  v.toInt().toString(),
                                  style: TextStyle(fontSize: 8.5, color: theme.disabledColor),
                                ),
                              ),
                            ),
                          ),
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        ),
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (value) => FlLine(
                            color: theme.dividerColor.withOpacity(0.08),
                            strokeWidth: 0.5,
                            dashArray: [4, 4],
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        barGroups: points.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final pt = entry.value;
                          double curY = 0;
                          final List<BarChartRodStackItem> stacks = [];

                          if (pt.present > 0) {
                            stacks.add(
                              BarChartRodStackItem(
                                curY,
                                curY + pt.present,
                                _successSoft,
                              ),
                            );
                            curY += pt.present;
                          }
                          if (pt.lateCount > 0) {
                            stacks.add(
                              BarChartRodStackItem(
                                curY,
                                curY + pt.lateCount,
                                _warningSoft,
                              ),
                            );
                            curY += pt.lateCount;
                          }
                          if (pt.sickAndPermit > 0) {
                            stacks.add(
                              BarChartRodStackItem(
                                curY,
                                curY + pt.sickAndPermit,
                                _infoSoft,
                              ),
                            );
                            curY += pt.sickAndPermit;
                          }
                          if (pt.absent > 0) {
                            stacks.add(
                              BarChartRodStackItem(
                                curY,
                                curY + pt.absent,
                                _dangerSoft,
                              ),
                            );
                            curY += pt.absent;
                          }
                          if (pt.notSet > 0) {
                            stacks.add(
                              BarChartRodStackItem(
                                curY,
                                curY + pt.notSet,
                                _neutralSoft.withOpacity(0.45),
                              ),
                            );
                            curY += pt.notSet;
                          }

                          return BarChartGroupData(
                            x: idx,
                            barRods: [
                              BarChartRodData(
                                toY: curY,
                                width: points.length > 16 ? (isMobile ? 6 : 8) : (isMobile ? 9 : 13),
                                borderRadius: BorderRadius.circular(3),
                                rodStackItems: stacks,
                                color: Colors.transparent,
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildDonutDistributionCard(BuildContext context, {required bool isMobile}) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 16),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final bool isTeacher = controller.targetRole.value == 'teacher';
        final bool isSubjectMode = controller.reportCategory.value == 1;
        final int present = controller.kpiTotalPresent.value;
        final int lateCount = controller.kpiTotalLate.value;
        final int sickPermit = (isTeacher && isSubjectMode) ? 0 : controller.kpiTotalSickPermit.value;
        final int absent = controller.kpiTotalAbsent.value;
        final int notSet = (isTeacher && !isSubjectMode) ? controller.kpiTotalNotSet.value : 0;
        final int total = present + lateCount + sickPermit + absent + notSet;

        final items = [
          _LegendMetric(
            isTeacher ? (isSubjectMode ? AppHelper.translate('att_rep_kpi_teacher_marked') : AppHelper.translate('att_rep_kpi_present_by_admin')) : AppHelper.translate('att_rep_present_on_time'),
            present,
            _successSoft,
          ),
          if (!isTeacher)
            _LegendMetric(
              AppHelper.translate('late'),
              lateCount,
              _warningSoft,
            ),
          if (!isTeacher || !isSubjectMode)
            _LegendMetric(
              AppHelper.translate('att_rep_sick_and_permit'),
              sickPermit,
              _infoSoft,
            ),
          _LegendMetric(
            isTeacher ? (isSubjectMode ? AppHelper.translate('att_rep_kpi_teacher_unmarked') : AppHelper.translate('att_rep_kpi_absent_by_admin')) : AppHelper.translate('att_rep_absent_unexcused'),
            absent,
            _dangerSoft,
          ),
          if (isTeacher && !isSubjectMode)
            _LegendMetric(
              "Not Set by Admin",
              notSet,
              _neutralSoft,
            ),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('att_rep_status_proportion'),
              style: TextStyle(
                fontSize: isMobile ? 12 : 13,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: total <= 0
                  ? Center(
                      child: Text(
                        AppHelper.translate("no_data"),
                        style: TextStyle(fontSize: 11, color: theme.disabledColor),
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              PieChart(
                                PieChartData(
                                  sectionsSpace: 3,
                                  centerSpaceRadius: isMobile ? 32 : 38,
                                  sections: items
                                      .where((e) => e.count > 0)
                                      .map(
                                        (e) => PieChartSectionData(
                                          color: e.color,
                                          value: e.count.toDouble(),
                                          radius: isMobile ? 18 : 20,
                                          showTitle: false,
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    "${controller.kpiOverallRate.value.toStringAsFixed(0)}%",
                                    style: TextStyle(
                                      fontSize: isMobile ? 15 : 17,
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  Text(
                                    AppHelper.translate('present'),
                                    style: TextStyle(fontSize: 9.5, color: theme.disabledColor),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 6,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: items.map((item) {
                              final double pct = total > 0 ? (item.count / total) * 100 : 0.0;
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 3.5),
                                child: Row(
                                  children: [
                                    Icon(Icons.circle, size: 8, color: item.color),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        item.label,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: theme.disabledColor,
                                          fontWeight: FontWeight.w400,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      "${item.count} (${pct.toStringAsFixed(0)}%)",
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      }),
    );
  }

  // --- 4. HIGHLIGHT RANKINGS: SIAPA YANG RAJIN vs SIAPA YANG BOLOS/ALPA ---
  Widget _buildHighlightRankingsSection(BuildContext context, {required bool isMobile}) {
    final bool isTeacher = controller.targetRole.value == 'teacher';
    final bool isSubjectMode = controller.reportCategory.value == 1;

    final diligentCard = _buildRankingCard(
      context,
      title: isTeacher ? AppHelper.translate('att_rep_top_diligent_teachers') : AppHelper.translate('att_rep_top_diligent_students'),
      subtitle: AppHelper.translate('att_rep_top_diligent_sub'),
      icon: Remix.medal_line,
      accentColor: _successSoft,
      items: controller.topDiligentList,
      isTruantCard: false,
    );

    final truantCard = _buildRankingCard(
      context,
      title: isTeacher ? (isSubjectMode ? AppHelper.translate('att_rep_top_unmarked_teachers') : AppHelper.translate('att_rep_top_absent_teachers')) : AppHelper.translate('att_rep_top_truant_students'),
      subtitle: isTeacher ? (isSubjectMode ? AppHelper.translate('att_rep_top_unmarked_sub') : AppHelper.translate('att_rep_top_absent_admin_sub')) : AppHelper.translate('att_rep_top_truant_sub'),
      icon: Icons.warning_amber_rounded,
      accentColor: _dangerSoft,
      items: controller.topTruantList,
      isTruantCard: true,
    );

    if (isMobile) {
      return Column(
        children: [
          diligentCard,
          const SizedBox(height: 14),
          truantCard,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: diligentCard),
        const SizedBox(width: 16),
        Expanded(child: truantCard),
      ],
    );
  }

  Widget _buildRankingCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required List<PersonAttendanceSummary> items,
    required bool isTruantCard,
  }) {
    final theme = Theme.of(context);
    final bool isSubjectMode = controller.reportCategory.value == 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: accentColor),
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
                        color: theme.colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 10, color: theme.disabledColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  isTruantCard ? AppHelper.translate('att_rep_no_truant_found') : AppHelper.translate('att_rep_no_attendance_period'),
                  style: TextStyle(fontSize: 11, color: theme.disabledColor),
                ),
              ),
            )
          else
            ...items.asMap().entries.map((entry) {
              final rank = entry.key + 1;
              final person = entry.value;

              String badgeDetail;
              if (isTruantCard) {
                final List<String> flags = [];
                if (person.absentCount > 0) {
                  flags.add(
                    person.isTeacher && isSubjectMode ? "${person.absentCount} Slot Tidak Absen" : "${person.absentCount} Alpa",
                  );
                }
                if (person.skippedSlotCount > 0 && !person.isTeacher) {
                  flags.add("${person.skippedSlotCount} Bolos Mapel");
                }
                if (person.lateCount > 0) {
                  flags.add("${person.lateCount} Telat");
                }
                badgeDetail = flags.isNotEmpty ? flags.join(' • ') : "${person.attendancePercentage.toStringAsFixed(0)}%";
              } else {
                badgeDetail = "${person.attendancePercentage.toStringAsFixed(0)}% (${person.totalAttended}/${person.totalSessions})";
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () => _showPersonDetailSheet(context, person),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor.withOpacity(0.45),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: accentColor.withOpacity(0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            "$rank",
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                person.name,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                person.subtitle,
                                style: TextStyle(fontSize: 10, color: theme.disabledColor),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: accentColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badgeDetail,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Remix.arrow_right_s_line,
                          size: 16,
                          color: theme.disabledColor,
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

  // --- 5. SMART TABLE HEADER & VIRTUALIZED LIST FOOTER ---
  Widget _buildTableTopCardSection(
    BuildContext context, {
    required bool isMobile,
    required bool isTeacher,
    required bool isSubjectMode,
    required int totalFilteredCount,
  }) {
    final theme = Theme.of(context);
    final int currentSize = controller.pageSize.value;
    final bool isShowAll = controller.showAllRows.value;

    return Container(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 14 : 16,
        isMobile ? 14 : 16,
        isMobile ? 14 : 16,
        14,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border(
          top: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
          left: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
          right: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isTeacher ? '${AppHelper.translate("att_rep_teacher_recap_list")} ($totalFilteredCount)' : '${AppHelper.translate("att_rep_student_recap_list")} ($totalFilteredCount)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppHelper.translate('att_rep_smart_view_hint'),
                    style: TextStyle(fontSize: 10.5, color: theme.disabledColor),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Pemilih jumlah baris per halaman (Smart View Selector)
                  if (!isMobile) ...[
                    Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${AppHelper.translate("att_rep_rows_label")}:',
                            style: TextStyle(fontSize: 10.5, color: theme.disabledColor),
                          ),
                          const SizedBox(width: 4),
                          ...[15, 25, 50].map((sz) {
                            final bool active = !isShowAll && currentSize == sz;
                            return Padding(
                              padding: const EdgeInsets.only(left: 2),
                              child: InkWell(
                                onTap: () => controller.setPageSize(sz),
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: active ? _primarySoft.withOpacity(0.15) : Colors.transparent,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    "$sz",
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                      color: active ? _primarySoft : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  SizedBox(
                    width: isMobile ? MediaQuery.of(context).size.width - (isMobile ? 60 : 80) : 250,
                    height: 36,
                    child: TextField(
                      controller: _searchTextController,
                      onChanged: (val) => controller.searchQuery.value = val,
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                      decoration: InputDecoration(
                        hintText: isTeacher ? AppHelper.translate('att_rep_search_teacher_hint') : AppHelper.translate('att_rep_search_student_hint'),
                        hintStyle: TextStyle(fontSize: 11, color: theme.disabledColor),
                        prefixIcon: Icon(Icons.search, size: 15, color: theme.disabledColor),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                        filled: true,
                        fillColor: theme.scaffoldBackgroundColor.withOpacity(0.6),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: theme.dividerColor.withOpacity(0.08)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: theme.dividerColor.withOpacity(0.08)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Filter Chips Cepat
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildFilterChip(context, 'all', '${AppHelper.translate("all")} (${controller.allSummaries.length})'),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context,
                  'diligent',
                  AppHelper.translate('att_rep_filter_diligent'),
                  activeColor: _successSoft,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context,
                  'truant',
                  isTeacher ? (isSubjectMode ? AppHelper.translate('att_rep_kpi_teacher_unmarked') : AppHelper.translate('att_rep_filter_ever_absent')) : AppHelper.translate('att_rep_filter_absent_truant'),
                  activeColor: _dangerSoft,
                ),
                if (isTeacher && !isSubjectMode) ...[
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    context,
                    'not_set',
                    "Not Set by Admin",
                    activeColor: _neutralSoft,
                  ),
                ],
                if (!isTeacher) ...[
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    context,
                    'late',
                    AppHelper.translate('att_rep_filter_late'),
                    activeColor: _warningSoft,
                  ),
                ],
                if (!isTeacher || !isSubjectMode) ...[
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    context,
                    'sick_permit',
                    AppHelper.translate('att_rep_sick_permit_short'),
                    activeColor: _infoSoft,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableBottomPaginationCard(
    BuildContext context, {
    required bool isMobile,
    required int totalCount,
    required int visibleCount,
    required bool showAll,
  }) {
    final theme = Theme.of(context);
    final int curPage = controller.currentPage.value;
    final int totalPages = controller.totalPages;
    final int size = controller.pageSize.value;

    final int startItem = totalCount == 0 ? 0 : (showAll ? 1 : (curPage * size) + 1);
    final int endItem = totalCount == 0 ? 0 : (showAll ? totalCount : ((curPage * size) + visibleCount).clamp(0, totalCount));

    return Container(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 14 : 16,
        8,
        isMobile ? 14 : 16,
        isMobile ? 14 : 16,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
        border: Border(
          bottom: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
          left: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
          right: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
        ),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.015),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: totalCount <= 0
          ? const SizedBox(height: 4)
          : Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  "Menampilkan $startItem–$endItem dari $totalCount data",
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.disabledColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!showAll && totalPages > 1) ...[
                      InkWell(
                        onTap: curPage > 0 ? controller.prevPage : null,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          height: 30,
                          width: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
                          ),
                          child: Icon(
                            Remix.arrow_left_s_line,
                            size: 16,
                            color: curPage > 0 ? theme.colorScheme.onSurface : theme.disabledColor.withOpacity(0.4),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          "Hal ${curPage + 1} / $totalPages",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: curPage < totalPages - 1 ? controller.nextPage : null,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          height: 30,
                          width: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
                          ),
                          child: Icon(
                            Remix.arrow_right_s_line,
                            size: 16,
                            color: curPage < totalPages - 1 ? theme.colorScheme.onSurface : theme.disabledColor.withOpacity(0.4),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    if (totalCount > size)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        ),
                        onPressed: controller.toggleShowAllSmart,
                        icon: Icon(
                          showAll ? Remix.file_reduce_line : Remix.list_check_2,
                          size: 14,
                          color: _primarySoft,
                        ),
                        label: Text(
                          showAll ? '${AppHelper.translate("paginate_view")} ($size)' : '${AppHelper.translate("show_all")} ($totalCount)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _primarySoft,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildFilterChip(
    BuildContext context,
    String key,
    String label, {
    Color activeColor = const Color(0xFF5B8DEF),
  }) {
    final theme = Theme.of(context);
    final isSelected = controller.statusFilter.value == key;

    return GestureDetector(
      onTap: () => controller.setStatusFilter(key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withOpacity(0.12) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? activeColor.withOpacity(0.35) : theme.dividerColor.withOpacity(0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? activeColor : theme.disabledColor,
          ),
        ),
      ),
    );
  }

  Widget _buildPersonRowItem(
    BuildContext context,
    PersonAttendanceSummary person, {
    required bool isMobile,
  }) {
    final theme = Theme.of(context);
    final pct = person.attendancePercentage;
    final bool allNotSet = person.isTeacher && person.totalSessions > 0 && person.notSetCount == person.totalSessions;
    final Color pctColor = allNotSet ? _neutralSoft : (pct >= 85 ? _successSoft : (pct >= 70 ? _warningSoft : _dangerSoft));

    return InkWell(
      onTap: () => _showPersonDetailSheet(context, person),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: pctColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                allNotSet ? "N/A" : "${pct.toStringAsFixed(0)}%",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: pctColor,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "${person.subtitle} • ${person.totalSessions} ${person.isTeacher ? 'Slot' : 'Sesi'}",
                    style: TextStyle(fontSize: 10.5, color: theme.disabledColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (isMobile) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: _buildPersonStatBadges(person),
                    ),
                  ],
                ],
              ),
            ),
            if (!isMobile) ...[
              const SizedBox(width: 12),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: _buildPersonStatBadges(person),
              ),
            ],
            const SizedBox(width: 8),
            Icon(Remix.arrow_right_s_line, size: 18, color: theme.disabledColor),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildPersonStatBadges(PersonAttendanceSummary person) {
    final bool isSubjectMode = controller.reportCategory.value == 1;
    final List<Widget> badges = [
      _buildSmallBadge(
        "Hadir: ${person.presentCount + person.earlyCount}",
        _successSoft,
      ),
    ];

    if (person.lateCount > 0) {
      badges.add(
        _buildSmallBadge(
          "Telat: ${person.lateCount}",
          _warningSoft,
        ),
      );
    }

    if ((person.sickCount + person.permissionCount) > 0) {
      badges.add(
        _buildSmallBadge(
          "S/I: ${person.sickCount + person.permissionCount}",
          _infoSoft,
        ),
      );
    }

    if (person.absentCount > 0) {
      badges.add(
        _buildSmallBadge(
          person.isTeacher && isSubjectMode ? "Tidak Absen: ${person.absentCount}" : "Alpa: ${person.absentCount}",
          _dangerSoft,
        ),
      );
    }

    if (person.isTeacher && !isSubjectMode && person.notSetCount > 0) {
      badges.add(
        _buildSmallBadge(
          "Not Set by Admin: ${person.notSetCount}",
          _neutralSoft,
        ),
      );
    }

    if (!person.isTeacher && person.skippedSlotCount > 0) {
      badges.add(
        _buildSmallBadge(
          "Bolos Mapel: ${person.skippedSlotCount}",
          const Color(0xFFE53935),
        ),
      );
    }

    return badges;
  }

  Widget _buildSmallBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  // --- 6. DRILL-DOWN MODAL DETAIL RIWAYAT INDIVIDU ---
  void _showPersonDetailSheet(BuildContext context, PersonAttendanceSummary person) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _PersonAttendanceDetailSheet(
        person: person,
        isSubjectMode: controller.reportCategory.value == 1,
      ),
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    final theme = Theme.of(context);
    return BoxDecoration(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: theme.dividerColor.withOpacity(0.1), width: 1.0),
      boxShadow: [
        BoxShadow(
          color: theme.shadowColor.withOpacity(0.015),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}

// --- HELPER UI CLASSES ---

class _KpiItem {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  _KpiItem({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

class _LegendMetric {
  final String label;
  final int count;
  final Color color;

  _LegendMetric(this.label, this.count, this.color);
}

// --- COMPACT CUSTOM DATE RANGE PICKER DIALOG ---
class _CompactDateRangeDialog extends StatefulWidget {
  final DateTime initialStart;
  final DateTime initialEnd;
  final Color primaryColor;

  const _CompactDateRangeDialog({
    required this.initialStart,
    required this.initialEnd,
    required this.primaryColor,
  });

  @override
  State<_CompactDateRangeDialog> createState() => _CompactDateRangeDialogState();
}

class _CompactDateRangeDialogState extends State<_CompactDateRangeDialog> {
  late DateTime _focusedMonth;
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _startDate = DateTime(
      widget.initialStart.year,
      widget.initialStart.month,
      widget.initialStart.day,
    );
    _endDate = DateTime(
      widget.initialEnd.year,
      widget.initialEnd.month,
      widget.initialEnd.day,
    );
    _focusedMonth = DateTime(_endDate!.year, _endDate!.month, 1);
  }

  void _onDayTapped(DateTime day) {
    setState(() {
      if (_startDate == null || (_startDate != null && _endDate != null)) {
        _startDate = day;
        _endDate = null;
      } else {
        if (day.isBefore(_startDate!)) {
          _endDate = _startDate;
          _startDate = day;
        } else {
          _endDate = day;
        }
      }
    });
  }

  bool _isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isInRange(DateTime day) {
    if (_startDate == null || _endDate == null) return false;
    return day.isAfter(_startDate!) && day.isBefore(_endDate!);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final firstWeekday = DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday % 7;
    final totalCells = daysInMonth + firstWeekday;

    final startStr = _startDate != null ? DateFormat('dd MMM yyyy').format(_startDate!) : '-';
    final endStr = _endDate != null ? DateFormat('dd MMM yyyy').format(_endDate!) : (_startDate != null ? startStr : '-');

    return Dialog(
      backgroundColor: theme.cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppHelper.translate('custom_date_range'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Remix.close_circle_fill, size: 20, color: theme.disabledColor),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: widget.primaryColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: widget.primaryColor.withOpacity(0.2)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Remix.calendar_2_line, size: 14, color: widget.primaryColor),
                    const SizedBox(width: 8),
                    Text(
                      "$startStr  —  $endStr",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: widget.primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      setState(() {
                        _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
                      });
                    },
                    icon: const Icon(Remix.arrow_left_s_line, size: 18),
                  ),
                  Text(
                    DateFormat('MMMM yyyy').format(_focusedMonth),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      setState(() {
                        _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
                      });
                    },
                    icon: const Icon(Remix.arrow_right_s_line, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              Row(
                children: const ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab']
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 6),

              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1.15,
                ),
                itemCount: totalCells,
                itemBuilder: (context, index) {
                  if (index < firstWeekday) return const SizedBox.shrink();
                  final dayNum = index - firstWeekday + 1;
                  final date = DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);

                  final isStart = _startDate != null && _isSameDay(date, _startDate!);
                  final isEnd = _endDate != null && _isSameDay(date, _endDate!);
                  final isSelected = isStart || isEnd;
                  final inRange = _isInRange(date);

                  return InkWell(
                    onTap: () => _onDayTapped(date),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected ? widget.primaryColor : (inRange ? widget.primaryColor.withOpacity(0.14) : Colors.transparent),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        "$dayNum",
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: isSelected || inRange ? FontWeight.w600 : FontWeight.w400,
                          color: isSelected ? Colors.white : (inRange ? widget.primaryColor : theme.colorScheme.onSurface),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      AppHelper.translate('cancel'),
                      style: TextStyle(fontSize: 12, color: theme.disabledColor),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                    onPressed: _startDate == null
                        ? null
                        : () {
                            final start = _startDate!;
                            final end = _endDate ?? _startDate!;
                            Navigator.pop(context, drp.DateRange(start, end));
                          },
                    child: Text(
                      AppHelper.translate('apply'),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
}

// --- MODAL BOTTOM SHEET DETAIL RIWAYAT PER SISWA / GURU ---
class _PersonAttendanceDetailSheet extends StatefulWidget {
  final PersonAttendanceSummary person;
  final bool isSubjectMode;

  const _PersonAttendanceDetailSheet({
    required this.person,
    required this.isSubjectMode,
  });

  @override
  State<_PersonAttendanceDetailSheet> createState() => _PersonAttendanceDetailSheetState();
}

class _PersonAttendanceDetailSheetState extends State<_PersonAttendanceDetailSheet> {
  String _historyFilter = 'all'; // 'all', 'absent', 'not_set', 'late', 'present'

  String _formatStatusLabel(String status) {
    final s = status.toLowerCase();
    if (s == 'not_set') return 'NOT SET BY ADMIN';
    return status.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final person = widget.person;

    final filteredHistory = person.history.where((h) {
      if (_historyFilter == 'absent') {
        final hasAbsentSlot = h.slotDetails.any((s) => s.status == 'absent');
        return h.status == 'absent' || hasAbsentSlot;
      } else if (_historyFilter == 'not_set') {
        final hasNotSetSlot = h.slotDetails.any((s) => s.status == 'not_set');
        return h.status == 'not_set' || hasNotSetSlot;
      } else if (_historyFilter == 'late') {
        return h.status == 'late' || h.status == 'late_and_early' || h.status == 'sick' || h.status == 'permission' || h.slotDetails.any((s) => s.status == 'sick' || s.status == 'permission');
      } else if (_historyFilter == 'present') {
        return h.status == 'present' || h.status == 'early' || h.slotDetails.any((s) => s.status == 'present');
      }
      return true;
    }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      "${person.subtitle} • Kehadiran ${person.attendancePercentage.toStringAsFixed(1)}% (${person.totalAttended}/${person.totalSessions} ${person.isTeacher ? 'Slot' : 'Sesi'})",
                      style: TextStyle(fontSize: 11.5, color: theme.disabledColor),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close, color: theme.disabledColor),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Filter Riwayat di dalam Modal
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildSheetFilterChip(context, 'all', '${AppHelper.translate("att_rep_all_history")} (${person.history.length})'),
                const SizedBox(width: 8),
                _buildSheetFilterChip(
                  context,
                  'absent',
                  person.isTeacher ? (widget.isSubjectMode ? "Tidak Absen (${person.absentCount})" : "Alpa (${person.absentCount})") : "Alpa / Bolos Slot (${person.absentCount + person.skippedSlotCount})",
                ),
                if (person.isTeacher && !widget.isSubjectMode) ...[
                  const SizedBox(width: 8),
                  _buildSheetFilterChip(
                    context,
                    'not_set',
                    "Not Set by Admin (${person.notSetCount})",
                  ),
                ],
                const SizedBox(width: 8),
                _buildSheetFilterChip(
                  context,
                  'late',
                  person.isTeacher ? "Sakit / Izin (${person.sickCount + person.permissionCount})" : "Telat / S / I (${person.lateCount + person.sickCount + person.permissionCount})",
                ),
                const SizedBox(width: 8),
                _buildSheetFilterChip(
                  context,
                  'present',
                  "Hadir (${person.presentCount + person.earlyCount})",
                ),
              ],
            ),
          ),
          const Divider(height: 24, thickness: 0.5),

          Expanded(
            child: filteredHistory.isEmpty
                ? Center(
                    child: Text(
                      AppHelper.translate('att_rep_no_history'),
                      style: TextStyle(fontSize: 12, color: theme.disabledColor),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    cacheExtent: 400,
                    itemCount: filteredHistory.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = filteredHistory[index];
                      final color = _statusColor(item.status);

                      return RepaintBoundary(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor.withOpacity(0.45),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      "${DateFormat('EEEE, dd MMM yyyy').format(item.date)} • ${item.title}",
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: color.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _formatStatusLabel(item.status),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.subtitle,
                                      style: TextStyle(fontSize: 11, color: theme.disabledColor),
                                    ),
                                  ),
                                  Text(
                                    item.badgeText,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: theme.colorScheme.onSurface.withOpacity(0.8),
                                    ),
                                  ),
                                ],
                              ),
                              if (item.note != null && item.note!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  "Catatan: ${item.note}",
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontStyle: FontStyle.italic,
                                    color: theme.disabledColor,
                                  ),
                                ),
                              ],
                              if (item.slotDetails.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: item.slotDetails.map((slot) {
                                    final sColor = _statusColor(slot.status);
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: sColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: sColor.withOpacity(0.25)),
                                      ),
                                      child: Text(
                                        "Slot ${slot.slotNumber}: ${slot.subjectName} (${_formatStatusLabel(slot.status)})",
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w600,
                                          color: sColor,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSheetFilterChip(BuildContext context, String key, String label) {
    final theme = Theme.of(context);
    final isSelected = _historyFilter == key;
    const softAccent = Color(0xFF5B8DEF);

    return GestureDetector(
      onTap: () => setState(() => _historyFilter = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? softAccent.withOpacity(0.12) : theme.scaffoldBackgroundColor.withOpacity(0.6),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? softAccent.withOpacity(0.35) : theme.dividerColor.withOpacity(0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? softAccent : theme.disabledColor,
          ),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'present':
      case 'early':
        return const Color(0xFF23C16B);
      case 'late':
      case 'late_and_early':
      case 'sick':
        return const Color(0xFFF6C23E);
      case 'permission':
        return const Color(0xFF8B5CF6);
      case 'not_set':
        return const Color(0xFF94A3B8);
      case 'absent':
      default:
        return const Color(0xFFE56A63);
    }
  }
}
