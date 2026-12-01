// learning_activity_report_screen.dart

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/learning_activity_report_controller.dart';

class LearningActivityReportScreen extends StatefulWidget {
  const LearningActivityReportScreen({super.key});

  @override
  State<LearningActivityReportScreen> createState() => _LearningActivityReportScreenState();
}

class _LearningActivityReportScreenState extends State<LearningActivityReportScreen> {
  late final LearningActivityReportController controller;
  final TextEditingController _searchTextController = TextEditingController();
  final ScrollController _mainScrollController = ScrollController();

  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _infoSoft = const Color(0xFF8B5CF6);
  final Color _cyanSoft = const Color(0xFF06B6D4);

  @override
  void initState() {
    super.initState();
    controller = Get.put(LearningActivityReportController());
  }

  @override
  void dispose() {
    _searchTextController.dispose();
    _mainScrollController.dispose();
    Get.delete<LearningActivityReportController>();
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

  // --- SMART VIEW: CUSTOMSCROLLVIEW + SLIVERLIST VIRTUALIZATION ---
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
      final List<LearningActivityPersonSummary> fullFiltered = controller.filteredSummaries;
      final List<LearningActivityPersonSummary> visibleRows = controller.visiblePageSummaries;
      final bool isTeacher = controller.targetRole.value == 'teacher';
      final bool showAll = controller.showAllRows.value;

      return CustomScrollView(
        controller: _mainScrollController,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        cacheExtent: 600,
        slivers: [
          // 1. Header & Compact Horizontal Scrollable Filter Bar
          SliverPadding(
            padding: EdgeInsets.fromLTRB(pagePadding, pagePadding, pagePadding, 0),
            sliver: SliverToBoxAdapter(
              child: _buildTopHeaderAndFilters(context, isMobile: isMobile),
            ),
          ),

          // 2. Loading State Full-Height (Agar kartu utama selalu penuh)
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
                        "Mengagregasi keaktifan pembelajaran lintas kelas...",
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
            // 3. KPI Cards + Charts + Top Rankings + Table Header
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
                    _buildTableTopCardSection(
                      context,
                      isMobile: isMobile,
                      isTeacher: isTeacher,
                      totalFilteredCount: fullFiltered.length,
                    ),
                  ],
                ),
              ),
            ),

            // 4. Smart Virtualized Rows (SliverChildBuilderDelegate)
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
                        "Tidak ada data keaktifan yang sesuai dengan filter pencarian.",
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

            // 5. Smart Footer & Pagination Controls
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
                          "Laporan Keaktifan Pembelajaran",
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
                    "Analitik komprehensif keaktifan mengajar guru & partisipasi belajar siswa lintas kelas",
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
                      onTap: controller.isExporting.value ? null : () => controller.exportToExcel(context),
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
                                controller.isExporting.value ? "Exporting..." : "Export Excel",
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
                    onTap: () => controller.fetchInitialMasterAndActivityData(),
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
                    selectedIndex: role == 'teacher' ? 0 : 1,
                    labels: isMobile ? const ["Guru", "Siswa"] : const ["Keaktifan Guru", "Keaktifan Siswa"],
                    icons: const [Remix.presentation_line, Remix.user_3_line],
                    onSelected: (idx) => controller.setTargetRole(idx == 0 ? 'teacher' : 'student'),
                  ),
                  Container(
                    height: 20,
                    width: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: theme.dividerColor.withOpacity(0.12),
                  ),
                  _buildReactivePresetChip(
                    context,
                    label: "7 Hari",
                    isSelected: activePreset == 7,
                    onTap: () => controller.setQuickDatePreset(7),
                  ),
                  const SizedBox(width: 6),
                  _buildReactivePresetChip(
                    context,
                    label: "14 Hari",
                    isSelected: activePreset == 14,
                    onTap: () => controller.setQuickDatePreset(14),
                  ),
                  const SizedBox(width: 6),
                  _buildReactivePresetChip(
                    context,
                    label: "30 Hari",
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
                  const SizedBox(width: 8),
                  _buildActionFilterChip(
                    context,
                    label: controller.selectedSubjectLabel,
                    icon: Remix.book_read_line,
                    isActive: controller.selectedSubjectId.value != 'all',
                    onTap: () => _showSubjectBottomSheet(context),
                  ),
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
                        "Pilih Filter Kelas",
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
                          hintText: "Cari kelas...",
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
                              "Semua Kelas",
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
                        "Pilih Filter Mata Pelajaran",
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
                          hintText: "Cari mata pelajaran...",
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
                              "Semua Mata Pelajaran",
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

  Future<void> _showCompactDateRangeDialog(BuildContext context) async {
    final current = controller.selectedDateRange.value;
    final now = DateTime.now();

    final drp.DateRange? picked = await showDialog<drp.DateRange>(
      context: context,
      builder: (ctx) => _CompactDateRangeDialog(
        initialStart: current?.start ?? now.subtract(const Duration(days: 29)),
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

    final cards = [
      _KpiItem(
        title: isTeacher ? "Indeks Keaktifan Guru" : "Indeks Keaktifan Siswa",
        value: "${controller.kpiOverallEngagement.value.toStringAsFixed(1)}%",
        subtitle: "${controller.allSummaries.length} ${isTeacher ? 'Guru' : 'Siswa'} Dievaluasi",
        icon: Remix.pulse_line,
        color: _primarySoft,
      ),
      _KpiItem(
        title: isTeacher ? "Kepatuhan Mengajar Slot" : "Rata-rata Absen Mapel",
        value: "${controller.kpiMetric1Value.value.toStringAsFixed(1)}%",
        subtitle: controller.kpiMetric1Sub.value,
        icon: Remix.calendar_check_line,
        color: _successSoft,
      ),
      _KpiItem(
        title: isTeacher ? "Responsivitas Nilai Tugas" : "Tingkat Kumpul Tugas",
        value: "${controller.kpiMetric2Value.value.toStringAsFixed(1)}%",
        subtitle: controller.kpiMetric2Sub.value,
        icon: Remix.task_line,
        color: _infoSoft,
      ),
      _KpiItem(
        title: isTeacher ? "Total Modul & Evaluasi" : "Capaian Kuis & Modul",
        value: isTeacher ? controller.kpiMetric3Value.value.toInt().toString() : "${controller.kpiMetric3Value.value.toStringAsFixed(1)}%",
        subtitle: controller.kpiMetric3Sub.value,
        icon: Remix.book_open_line,
        color: _warningSoft,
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

  // --- 3. CHARTS SECTION (PERBANDINGAN ANTAR KELAS/MAPEL & DISTRIBUSI KEAKTIFAN) ---
  Widget _buildChartsSection(
    BuildContext context, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    if (isMobile) {
      return Column(
        children: [
          SizedBox(height: 270, child: _buildComparisonBarChartCard(context, isMobile: true)),
          const SizedBox(height: 14),
          SizedBox(height: 220, child: _buildEngagementTierDonutCard(context, isMobile: true)),
        ],
      );
    }

    return SizedBox(
      height: isDesktop ? 320 : 300,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 6, child: _buildComparisonBarChartCard(context, isMobile: false)),
          const SizedBox(width: 16),
          Expanded(flex: 4, child: _buildEngagementTierDonutCard(context, isMobile: false)),
        ],
      ),
    );
  }

  Widget _buildComparisonBarChartCard(BuildContext context, {required bool isMobile}) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 16),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final int groupMode = controller.chartGroupBy.value;
        final bool isTeacher = controller.targetRole.value == 'teacher';
        final points = groupMode == 0 ? controller.classComparisonChartPoints : controller.subjectComparisonChartPoints;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    groupMode == 0 ? "Perbandingan Keaktifan Antar Kelas" : "Perbandingan Keaktifan Antar Mapel",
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
                  selectedIndex: groupMode,
                  labels: const ["Per Kelas", "Per Mapel"],
                  icons: const [Remix.building_4_line, Remix.book_open_line],
                  onSelected: controller.setChartGroupBy,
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
                        maxY: 100,
                        barTouchData: BarTouchData(
                          enabled: true,
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipColor: (group) => theme.colorScheme.onSurface,
                            getTooltipItem: (group, groupIndex, rod, rodIndex) {
                              final idx = group.x.toInt();
                              if (idx < 0 || idx >= points.length) return null;
                              final pt = points[idx];
                              final detailLine = isTeacher ? 'Mengajar: ${pt.attendanceAvg.toStringAsFixed(0)}% • Nilai Tugas: ${pt.taskAvg.toStringAsFixed(0)}%' : 'Absen: ${pt.attendanceAvg.toStringAsFixed(0)}% • Tugas: ${pt.taskAvg.toStringAsFixed(0)}% • Kuis: ${pt.quizAvg.toStringAsFixed(0)}%';
                              return BarTooltipItem(
                                '${pt.fullLabel} (${pt.overallScore.toStringAsFixed(1)}%)\n$detailLine',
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
                                return SideTitleWidget(
                                  meta: meta,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 5),
                                    child: Text(
                                      points[idx].shortLabel,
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
                              reservedSize: 28,
                              interval: 25,
                              getTitlesWidget: (v, meta) => SideTitleWidget(
                                meta: meta,
                                child: Text(
                                  '${v.toInt()}%',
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
                          horizontalInterval: 25,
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
                          final barColor = _scoreColor(pt.overallScore);
                          return BarChartGroupData(
                            x: idx,
                            barRods: [
                              BarChartRodData(
                                toY: pt.overallScore.clamp(0.0, 100.0),
                                width: points.length > 10 ? (isMobile ? 8 : 12) : (isMobile ? 12 : 18),
                                color: barColor,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                backDrawRodData: BackgroundBarChartRodData(
                                  show: true,
                                  toY: 100,
                                  color: theme.dividerColor.withOpacity(0.05),
                                ),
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

  Widget _buildEngagementTierDonutCard(BuildContext context, {required bool isMobile}) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 16),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final int vActive = controller.tierVeryActiveCount.value;
        final int active = controller.tierActiveCount.value;
        final int mod = controller.tierModerateCount.value;
        final int passive = controller.tierPassiveCount.value;
        final int total = vActive + active + mod + passive;

        final items = [
          _LegendMetric("Sangat Aktif (≥80%)", vActive, _successSoft),
          _LegendMetric("Aktif (65–79%)", active, _primarySoft),
          _LegendMetric("Cukup Aktif (45–64%)", mod, _warningSoft),
          _LegendMetric("Pasif / Perlu Pantauan (<45%)", passive, _dangerSoft),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Distribusi Kategori Keaktifan",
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
                                    "${controller.kpiOverallEngagement.value.toStringAsFixed(0)}%",
                                    style: TextStyle(
                                      fontSize: isMobile ? 15 : 17,
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  Text(
                                    "Skor",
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

  // --- 4. HIGHLIGHT RANKINGS: PALING AKTIF vs PERLU PENDAMPINGAN ---
  Widget _buildHighlightRankingsSection(BuildContext context, {required bool isMobile}) {
    final bool isTeacher = controller.targetRole.value == 'teacher';

    final topCard = _buildRankingCard(
      context,
      title: isTeacher ? "Guru Paling Aktif & Produktif" : "Siswa Paling Aktif Belajar",
      subtitle: isTeacher ? "Berdasarkan kepatuhan mengajar, pembuatan modul/tugas, & respons penilaian" : "Berdasarkan kehadiran mapel, pengumpulan tugas, kuis, & penyelesaian modul",
      icon: Remix.medal_line,
      accentColor: _successSoft,
      items: controller.topActiveList,
      isLowCard: false,
    );

    final lowCard = _buildRankingCard(
      context,
      title: isTeacher ? "Guru Perlu Tindak Lanjut Keaktifan" : "Siswa Kurang Aktif (Perlu Pendampingan)",
      subtitle: isTeacher ? "Memiliki slot mengajar kosong atau tugas siswa yang belum dinilai" : "Memiliki tugas belum dikumpul, kuis kosong, atau progres modul rendah",
      icon: Icons.warning_amber_rounded,
      accentColor: _dangerSoft,
      items: controller.lowActiveList,
      isLowCard: true,
    );

    if (isMobile) {
      return Column(
        children: [
          topCard,
          const SizedBox(height: 14),
          lowCard,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: topCard),
        const SizedBox(width: 16),
        Expanded(child: lowCard),
      ],
    );
  }

  Widget _buildRankingCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required List<LearningActivityPersonSummary> items,
    required bool isLowCard,
  }) {
    final theme = Theme.of(context);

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
                  isLowCard ? "Semua berada pada tingkat keaktifan yang baik." : "Belum ada data aktivitas pada periode ini.",
                  style: TextStyle(fontSize: 11, color: theme.disabledColor),
                ),
              ),
            )
          else
            ...items.asMap().entries.map((entry) {
              final rank = entry.key + 1;
              final person = entry.value;
              final String badgeText = person.isTeacher ? "Skor ${person.overallEngagementScore.toStringAsFixed(0)}% • ${person.totalModulesCreated} Modul" : "Skor ${person.overallEngagementScore.toStringAsFixed(0)}% • Tugas ${person.studentSubmittedTasks}/${person.studentAssignedTasks}";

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
                                "${person.subtitle} • ${person.classroomName}",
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
                            badgeText,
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
                    isTeacher ? "Daftar Keaktifan Pembelajaran Guru ($totalFilteredCount)" : "Daftar Keaktifan Pembelajaran Siswa ($totalFilteredCount)",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "Smart View aktif • Klik baris untuk rincian tugas, kuis, modul, & nilai",
                    style: TextStyle(fontSize: 10.5, color: theme.disabledColor),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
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
                            "Baris:",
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
                    width: isMobile ? MediaQuery.of(context).size.width - 60 : 250,
                    height: 36,
                    child: TextField(
                      controller: _searchTextController,
                      onChanged: (val) => controller.searchQuery.value = val,
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                      decoration: InputDecoration(
                        hintText: isTeacher ? "Cari guru / mapel / kelas..." : "Cari siswa / kelas...",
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
                _buildFilterChip(context, 'all', "Semua (${controller.allSummaries.length})"),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context,
                  'very_active',
                  "Sangat Aktif (≥75%)",
                  activeColor: _successSoft,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context,
                  'passive',
                  "Kurang Aktif (<55%)",
                  activeColor: _dangerSoft,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context,
                  'pending_action',
                  isTeacher ? "Ada Tugas Belum Dinilai" : "Ada Tugas Belum Dikumpul",
                  activeColor: _warningSoft,
                ),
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
                          showAll ? "Mode Halaman ($size/Hal)" : "Lazy Scroll Semua ($totalCount)",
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
    LearningActivityPersonSummary person, {
    required bool isMobile,
  }) {
    final theme = Theme.of(context);
    final double score = person.overallEngagementScore;
    final Color scoreColor = _scoreColor(score);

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
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scoreColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                "${score.toStringAsFixed(0)}%",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: scoreColor,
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
                    person.isTeacher ? "${person.subtitle} • Kelas: ${person.classroomName}" : "Kelas ${person.classroomName}",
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

  List<Widget> _buildPersonStatBadges(LearningActivityPersonSummary person) {
    if (person.isTeacher) {
      return [
        _buildSmallBadge(
          "Mengajar: ${person.conductedSlotsCount}/${person.scheduledSlotsCount} Slot (${person.teachingAttendanceRate.toStringAsFixed(0)}%)",
          _successSoft,
        ),
        _buildSmallBadge(
          "Modul/Tugas: ${person.totalModulesCreated}",
          _primarySoft,
        ),
        _buildSmallBadge(
          "Nilai Tugas: ${person.gradedSubmissionsCount}/${person.totalIncomingSubmissions}",
          person.totalIncomingSubmissions > person.gradedSubmissionsCount ? _warningSoft : _infoSoft,
        ),
        if (person.manualMarksSessionsCount > 0)
          _buildSmallBadge(
            "Nilai Manual: ${person.manualMarksSessionsCount}",
            _cyanSoft,
          ),
      ];
    } else {
      return [
        _buildSmallBadge(
          "Absen Mapel: ${person.subjectAttendanceRate.toStringAsFixed(0)}%",
          _primarySoft,
        ),
        _buildSmallBadge(
          "Tugas: ${person.studentSubmittedTasks}/${person.studentAssignedTasks} (${person.avgTaskScore.toStringAsFixed(0)}%)",
          _infoSoft,
        ),
        _buildSmallBadge(
          "Kuis: ${person.studentTakenQuizzes}/${person.studentAssignedQuizzes} (${person.avgQuizScore.toStringAsFixed(0)}%)",
          _warningSoft,
        ),
        _buildSmallBadge(
          "Modul: ${person.moduleProgressRate.toStringAsFixed(0)}%",
          _successSoft,
        ),
      ];
    }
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

  Color _scoreColor(double score) {
    if (score >= 80) return _successSoft;
    if (score >= 65) return _primarySoft;
    if (score >= 45) return _warningSoft;
    return _dangerSoft;
  }

  // --- 6. DRILL-DOWN MODAL DETAIL KEAKTIFAN INDIVIDU ---
  void _showPersonDetailSheet(BuildContext context, LearningActivityPersonSummary person) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _LearningActivityDetailSheet(person: person),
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
                    "Pilih Rentang Tanggal",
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
                      "Batal",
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
                    child: const Text(
                      "Terapkan",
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

// --- MODAL BOTTOM SHEET DETAIL RIWAYAT KEAKTIFAN INDIVIDU (GURU / SISWA) ---
class _LearningActivityDetailSheet extends StatefulWidget {
  final LearningActivityPersonSummary person;

  const _LearningActivityDetailSheet({required this.person});

  @override
  State<_LearningActivityDetailSheet> createState() => _LearningActivityDetailSheetState();
}

class _LearningActivityDetailSheetState extends State<_LearningActivityDetailSheet> {
  int _activeTab = 0; // 0 = Tugas, 1 = Kuis, 2 = Nilai Manual, 3 = Kehadiran Mapel

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = widget.person;

    final List<LearningDetailRecord> activeList;
    if (_activeTab == 0) {
      activeList = p.taskRecords;
    } else if (_activeTab == 1) {
      activeList = p.quizRecords;
    } else if (_activeTab == 2) {
      activeList = p.markRecords;
    } else {
      activeList = p.attendanceRecords;
    }

    return Container(
      height: MediaQuery.of(context).size.height * 0.84,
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
                      p.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      "${p.subtitle} • Kelas: ${p.classroomName} • Skor Keaktifan ${p.overallEngagementScore.toStringAsFixed(1)}%",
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

          // Ringkasan Metrik Individu di Atas Modal
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: p.isTeacher
                  ? [
                      _buildSummaryPill(
                        context,
                        "Mengajar",
                        "${p.teachingAttendanceRate.toStringAsFixed(0)}% (${p.conductedSlotsCount}/${p.scheduledSlotsCount})",
                        const Color(0xFF23C16B),
                      ),
                      const SizedBox(width: 8),
                      _buildSummaryPill(
                        context,
                        "Modul Dibuat",
                        "${p.totalModulesCreated} Item",
                        const Color(0xFF5B8DEF),
                      ),
                      const SizedBox(width: 8),
                      _buildSummaryPill(
                        context,
                        "Tugas Dinilai",
                        "${p.gradedSubmissionsCount}/${p.totalIncomingSubmissions}",
                        const Color(0xFF8B5CF6),
                      ),
                      const SizedBox(width: 8),
                      _buildSummaryPill(
                        context,
                        "Input Nilai",
                        "${p.manualMarksSessionsCount} Sesi",
                        const Color(0xFFF6C23E),
                      ),
                    ]
                  : [
                      _buildSummaryPill(
                        context,
                        "Absen Mapel",
                        "${p.subjectAttendanceRate.toStringAsFixed(0)}%",
                        const Color(0xFF5B8DEF),
                      ),
                      const SizedBox(width: 8),
                      _buildSummaryPill(
                        context,
                        "Tugas",
                        "${p.studentSubmittedTasks}/${p.studentAssignedTasks} (Rata2 ${p.avgTaskScore.toStringAsFixed(0)}%)",
                        const Color(0xFF8B5CF6),
                      ),
                      const SizedBox(width: 8),
                      _buildSummaryPill(
                        context,
                        "Kuis",
                        "${p.studentTakenQuizzes}/${p.studentAssignedQuizzes} (Rata2 ${p.avgQuizScore.toStringAsFixed(0)}%)",
                        const Color(0xFFF6C23E),
                      ),
                      const SizedBox(width: 8),
                      _buildSummaryPill(
                        context,
                        "Progres Modul",
                        "${p.moduleProgressRate.toStringAsFixed(0)}% (${p.studentLearnedActivities}/${p.studentTotalActivities})",
                        const Color(0xFF23C16B),
                      ),
                    ],
            ),
          ),
          const SizedBox(height: 12),

          // Tab Selector Rincian
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildTabChip(context, 0, "Tugas (${p.taskRecords.length})"),
                const SizedBox(width: 8),
                _buildTabChip(context, 1, "Kuis (${p.quizRecords.length})"),
                const SizedBox(width: 8),
                _buildTabChip(context, 2, "Nilai Evaluasi (${p.markRecords.length})"),
                const SizedBox(width: 8),
                _buildTabChip(context, 3, "Kehadiran Mapel (${p.attendanceRecords.length})"),
              ],
            ),
          ),
          const Divider(height: 22, thickness: 0.5),

          Expanded(
            child: activeList.isEmpty
                ? Center(
                    child: Text(
                      "Tidak ada rincian aktivitas pada kategori ini.",
                      style: TextStyle(fontSize: 12, color: theme.disabledColor),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    cacheExtent: 400,
                    itemCount: activeList.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final rec = activeList[index];
                      final color = _statusBadgeColor(rec.status);

                      return RepaintBoundary(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor.withOpacity(0.45),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      rec.title,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      rec.subtitle,
                                      style: TextStyle(fontSize: 10.5, color: theme.disabledColor),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: color.withOpacity(0.3)),
                                ),
                                child: Text(
                                  rec.badgeText,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: color,
                                  ),
                                ),
                              ),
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

  Widget _buildSummaryPill(BuildContext context, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "$label: ",
            style: TextStyle(
              fontSize: 10,
              color: Theme.of(context).disabledColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _buildTabChip(BuildContext context, int idx, String label) {
    final theme = Theme.of(context);
    final isSelected = _activeTab == idx;
    const accent = Color(0xFF5B8DEF);

    return GestureDetector(
      onTap: () => setState(() => _activeTab = idx),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? accent.withOpacity(0.12) : theme.scaffoldBackgroundColor.withOpacity(0.6),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? accent.withOpacity(0.35) : theme.dividerColor.withOpacity(0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? accent : theme.disabledColor,
          ),
        ),
      ),
    );
  }

  Color _statusBadgeColor(String status) {
    switch (status) {
      case 'active':
      case 'graded':
        return const Color(0xFF23C16B);
      case 'submitted':
      case 'pending':
        return const Color(0xFFF6C23E);
      case 'missing':
        return const Color(0xFFE56A63);
      default:
        return const Color(0xFF5B8DEF);
    }
  }
}
