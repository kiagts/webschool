// user_subscription_report_screen.dart

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_subscription_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/user_subscription_report_controller.dart';

class UserSubscriptionReportScreen extends StatefulWidget {
  const UserSubscriptionReportScreen({super.key});

  @override
  State<UserSubscriptionReportScreen> createState() => _UserSubscriptionReportScreenState();
}

class _UserSubscriptionReportScreenState extends State<UserSubscriptionReportScreen> {
  late final UserSubscriptionReportController controller;
  final TextEditingController _searchTextController = TextEditingController();
  final ScrollController _mainScrollController = ScrollController();

  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _orangeSoft = const Color(0xFFF59E0B);
  final Color _roseSoft = const Color(0xFFE56A63);
  final Color _purpleSoft = const Color(0xFF8B5CF6);
  final Color _cyanSoft = const Color(0xFF06B6D4);
  final Color _neutralSoft = const Color(0xFF94A3B8);

  final NumberFormat _currencyFmt = NumberFormat.currency(
    locale: 'id',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  bool _isPrincipalRole(String? role) {
    if (role == null) return false;
    final r = role.toLowerCase();
    return r == 'principal' || r == 'headmaster' || r == 'kepala_sekolah';
  }

  bool _isAdmin(String? role) {
    if (role == null) return false;
    final r = role.toLowerCase();
    return r == 'admin';
  }

  @override
  void initState() {
    super.initState();
    controller = Get.put(UserSubscriptionReportController());
  }

  @override
  void dispose() {
    _searchTextController.dispose();
    _mainScrollController.dispose();
    Get.delete<UserSubscriptionReportController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);
    final role = Get.find<UserController>().userData.value?.role;

    // Proteksi Hak Akses: Hanya Kepala Sekolah (Principal) yang berhak melihat halaman ini, bukan Admin
    if (!_isPrincipalRole(role) && !_isAdmin(role)) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: SizedBox.expand(
          child: Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: isDesktop ? Border.all(color: theme.dividerColor.withOpacity(0.04), width: 1.0) : null,
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: _roseSoft.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Remix.shield_keyhole_line, size: 42, color: _roseSoft),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "Akses Khusus Kepala Sekolah",
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Laporan transparansi langganan dan alokasi bagi hasil sekolah ini hanya dapat diakses oleh Kepala Sekolah.",
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: theme.disabledColor),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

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
      final List<SchoolUserSubscriptionRecord> fullFiltered = controller.filteredRecords;
      final List<SchoolUserSubscriptionRecord> visibleRows = controller.visiblePageRecords;
      final bool showAll = controller.showAllRows.value;

      return CustomScrollView(
        controller: _mainScrollController,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        cacheExtent: 600,
        slivers: [
          // 1. Header & Compact Horizontal Scrollable Monthly Filter Bar
          SliverPadding(
            padding: EdgeInsets.fromLTRB(pagePadding, pagePadding, pagePadding, 0),
            sliver: SliverToBoxAdapter(
              child: _buildTopHeaderAndMonthlyFilters(context, isMobile: isMobile),
            ),
          ),

          // 2. Full-Height Loading State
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
                        "Memuat data langganan & rincian bagi hasil sekolah...",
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
            // 3. Banner Transparansi 30% Sekolah vs 70% Infrastruktur AI & Server + Catatan Dinamis MoU + KPI + Grafik
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pagePadding, 18, pagePadding, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RepaintBoundary(
                      child: _buildFairnessAndTransparencySection(context, isMobile: isMobile),
                    ),
                    const SizedBox(height: 16),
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
                    _buildTableTopCardSection(
                      context,
                      isMobile: isMobile,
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
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.vip_crown_line,
                            size: 32,
                            color: theme.disabledColor.withOpacity(0.35),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "Belum ada data langganan untuk filter pada bulan ini.",
                            style: TextStyle(fontSize: 11.5, color: theme.disabledColor),
                          ),
                        ],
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
                      final rec = visibleRows[index];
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
                          child: _buildSubscriptionRowItem(
                            context,
                            rec,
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

  // --- 1. HEADER & COMPACT HORIZONTAL SCROLLABLE MONTHLY FILTER BAR ---
  Widget _buildTopHeaderAndMonthlyFilters(BuildContext context, {required bool isMobile}) {
    final theme = Theme.of(context);
    final now = DateTime.now();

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
                          "Laporan User Subscription & Bagi Hasil Sekolah",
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
                          color: _emeraldSoft.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          "Khusus Kepala Sekolah",
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: _emeraldSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Transparansi alokasi dana pengembangan sekolah & rincian biaya infrastruktur AI/Server per bulan",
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
                      onTap: controller.isExporting.value ? null : () => controller.exportMonthlyFeeReportToExcel(context),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 36,
                        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 12),
                        decoration: BoxDecoration(
                          color: _emeraldSoft.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _emeraldSoft.withOpacity(0.25)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Remix.file_text_line, size: 15, color: _emeraldSoft),
                            if (!isMobile) ...[
                              const SizedBox(width: 6),
                              Text(
                                controller.isExporting.value ? "Exporting..." : "Export Excel",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _emeraldSoft,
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
                    onTap: () => controller.fetchInitialMasterAndMonthlyReport(),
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

        // Baris Filter Bulanan, Role, & Skema Bagi Hasil Dinamis (Compact Horizontally Scrollable)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: _cardDecoration(context),
          child: Obx(() {
            final DateTime focusedMonth = controller.selectedMonth.value;
            final String monthLabel = DateFormat('MMMM yyyy').format(focusedMonth);
            final String activeRole = controller.roleFilter.value;
            final String schemeLabel = controller.activeSchemeSummaryLabel;

            final bool isThisMonth = focusedMonth.year == now.year && focusedMonth.month == now.month;
            final DateTime prevMonthDate = DateTime(now.year, now.month - 1, 1);
            final bool isLastMonth = focusedMonth.year == prevMonthDate.year && focusedMonth.month == prevMonthDate.month;

            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Navigasi Bulan (< Bulan Tahun >)
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: _primarySoft.withOpacity(0.28)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => controller.changeMonth(-1),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            child: Icon(Remix.arrow_left_s_line, size: 15, color: _primarySoft),
                          ),
                        ),
                        InkWell(
                          onTap: () => _showMonthPickerBottomSheet(context),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Remix.calendar_event_line, size: 13, color: _primarySoft),
                                const SizedBox(width: 6),
                                Text(
                                  monthLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _primarySoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () => controller.changeMonth(1),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            child: Icon(Remix.arrow_right_s_line, size: 15, color: _primarySoft),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildCompactPresetChip(
                    context,
                    label: "Bulan Ini",
                    isSelected: isThisMonth,
                    onTap: () => controller.selectSpecificMonth(DateTime(now.year, now.month, 1)),
                  ),
                  const SizedBox(width: 6),
                  _buildCompactPresetChip(
                    context,
                    label: "Bulan Lalu",
                    isSelected: isLastMonth,
                    onTap: () => controller.selectSpecificMonth(prevMonthDate),
                  ),
                  Container(
                    height: 20,
                    width: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: theme.dividerColor.withOpacity(0.12),
                  ),
                  // Filter Role User
                  _buildSegmentedPill(
                    context,
                    selectedIndex: activeRole == 'all' ? 0 : (activeRole == 'student' ? 1 : (activeRole == 'teacher' ? 2 : 3)),
                    labels: const ["Semua Role", "Siswa", "Guru", "Orang Tua"],
                    icons: const [
                      Remix.team_line,
                      Remix.user_3_line,
                      Remix.presentation_line,
                      Remix.parent_line,
                    ],
                    onSelected: (idx) {
                      const roles = ['all', 'student', 'teacher', 'parent'];
                      controller.setRoleFilter(roles[idx]);
                    },
                  ),
                  const SizedBox(width: 8),
                  // Pengatur Simulasi Skema Bagi Hasil (Persentase 30% atau Fixed Rp 10.000/siswa)
                  _buildActionFilterChip(
                    context,
                    label: schemeLabel,
                    icon: Remix.scales_3_line,
                    isActive: true,
                    onTap: () => _showDynamicSchemeBottomSheet(context),
                  ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }

  // --- 2. SECTION TRANSPARANSI ADIL (30% SEKOLAH vs 70% INFRASTRUKTUR SERVER, AI, & MAINTENANCE + CATATAN MOU DINAMIS) ---
  Widget _buildFairnessAndTransparencySection(BuildContext context, {required bool isMobile}) {
    final theme = Theme.of(context);
    final monthStr = DateFormat('MMMM yyyy').format(controller.selectedMonth.value);
    final gross = controller.kpiMonthlyGrossRevenue.value;
    final schoolShare = controller.kpiMonthlyPrincipalFee.value;
    final platformTotal = controller.kpiMonthlyPlatformShare.value;

    final serverCost = controller.kpiPlatformServerCloudCost.value;
    final aiCost = controller.kpiPlatformAiEngineCost.value;
    final maintCost = controller.kpiPlatformMaintenanceGatewayCost.value;

    final bool isFixedMode = controller.schemeMode.value == FeeSharingSchemeMode.fixedPerSubscriber;
    final double schoolPct = controller.feeSharePercentage.value;
    final double platformPct = (100.0 - schoolPct).clamp(0.0, 100.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A. Kartu Utama Perbandingan 2 Kolom: 30% Dana Otonomi Sekolah vs 70% Biaya Infrastruktur Server & AI
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(isMobile ? 16 : 20),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _primarySoft.withOpacity(0.2)),
            boxShadow: [
              BoxShadow(
                color: theme.shadowColor.withOpacity(0.02),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Penjelasan Transparansi Kemitraan
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _emeraldSoft.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Remix.scales_3_line, color: _emeraldSoft, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              "Transparansi Alokasi Pendapatan Langganan • $monthStr",
                              style: TextStyle(
                                fontSize: isMobile ? 13 : 14,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: _orangeSoft.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: _orangeSoft.withOpacity(0.35)),
                              ),
                              child: Text(
                                "Skema Awal & Fleksibel Sesuai Perjanjian",
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: _orangeSoft,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          "Pembagian disusun secara adil: Sekolah menerima dana bersih tanpa beban biaya teknis, sedangkan porsi platform digunakan untuk menanggung biaya Cloud Server, pemrosesan AI, serta pemeliharaan sistem.",
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.disabledColor,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Visual Progress Bar Proporsi Pembagian (Default 30% Hijau : 70% Biru/Ungu)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 10,
                  child: Row(
                    children: [
                      Expanded(
                        flex: isFixedMode ? (gross > 0 ? ((schoolShare / gross) * 100).round().clamp(5, 95) : 30) : schoolPct.round().clamp(5, 95),
                        child: Container(color: _emeraldSoft),
                      ),
                      Expanded(
                        flex: isFixedMode ? (gross > 0 ? (((gross - schoolShare) / gross) * 100).round().clamp(5, 95) : 70) : platformPct.round().clamp(5, 95),
                        child: Row(
                          children: [
                            Expanded(flex: 40, child: Container(color: _primarySoft)),
                            Expanded(flex: 35, child: Container(color: _purpleSoft)),
                            Expanded(flex: 25, child: Container(color: _cyanSoft)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2 Panel Utama: [Kiri: 30% Hak Bersih Sekolah] vs [Kanan: 70% Operasional Server, AI, & Maintenance]
              if (isMobile)
                Column(
                  children: [
                    _buildSchoolAutonomousShareBox(
                      context,
                      schoolShare: schoolShare,
                      isFixedMode: isFixedMode,
                      schoolPct: schoolPct,
                    ),
                    const SizedBox(height: 12),
                    _buildPlatformOperationalBreakdownBox(
                      context,
                      platformTotal: platformTotal,
                      serverCost: serverCost,
                      aiCost: aiCost,
                      maintCost: maintCost,
                      isFixedMode: isFixedMode,
                      platformPct: platformPct,
                    ),
                  ],
                )
              else
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 5,
                        child: _buildSchoolAutonomousShareBox(
                          context,
                          schoolShare: schoolShare,
                          isFixedMode: isFixedMode,
                          schoolPct: schoolPct,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        flex: 6,
                        child: _buildPlatformOperationalBreakdownBox(
                          context,
                          platformTotal: platformTotal,
                          serverCost: serverCost,
                          aiCost: aiCost,
                          maintCost: maintCost,
                          isFixedMode: isFixedMode,
                          platformPct: platformPct,
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 14),

              // Catatan Resmi Skema Awal & Fleksibilitas MoU (Termasuk contoh Fixed Rp 10.000/siswa)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: _orangeSoft.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _orangeSoft.withOpacity(0.25)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Remix.information_fill, size: 16, color: _orangeSoft),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Catatan Penting Mengenai Skema Pembagian Hasil (Dinamis Sesuai Kesepakatan):",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            "Skema 30% ke Sekolah : 70% Operasional Sistem merupakan skema awal standar dan bersifat dinamis (dapat disesuaikan berdasarkan kesepakatan/MoU masing-masing sekolah). Misalnya, apabila sekolah menghendaki skema nominal tetap (Fixed Fee) seperti Rp 10.000 per siswa berlangganan, Anda dapat mensimulasikannya langsung melalui tombol Skema di atas.",
                            style: TextStyle(
                              fontSize: 10.5,
                              color: theme.colorScheme.onSurface.withOpacity(0.75),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => _showDynamicSchemeBottomSheet(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _orangeSoft.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          "Ubah Skema",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _orangeSoft,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Panel Kiri: 30% Dana Bersih untuk Sekolah (Penggunaan Bebas oleh Sekolah)
  Widget _buildSchoolAutonomousShareBox(
    BuildContext context, {
    required double schoolShare,
    required bool isFixedMode,
    required double schoolPct,
  }) {
    final theme = Theme.of(context);
    final String badgeTitle = isFixedMode ? "Skema Fixed (${_currencyFmt.format(controller.fixedFeePerSubscriber.value)}/Siswa)" : "${schoolPct.toStringAsFixed(0)}% Dana Bersih Sekolah";

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _emeraldSoft.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _emeraldSoft.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _emeraldSoft.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badgeTitle,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _emeraldSoft,
                      ),
                    ),
                  ),
                  Icon(Remix.bank_line, size: 17, color: _emeraldSoft),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _currencyFmt.format(schoolShare),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _emeraldSoft,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Hak Bagi Hasil Bersih untuk Sekolah (Net)",
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.cardColor.withOpacity(0.85),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _emeraldSoft.withOpacity(0.18)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Remix.checkbox_circle_fill, size: 14, color: _emeraldSoft),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "Otonomi Penuh Sekolah: Dana 30% ini diterima bersih tanpa potongan biaya server/AI, dan penggunaannya sepenuhnya bebas diatur oleh kebijakan Sekolah / Kepala Sekolah (kas sekolah, insentif, operasional, maupun program siswa).",
                    style: TextStyle(
                      fontSize: 10,
                      color: theme.colorScheme.onSurface.withOpacity(0.75),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Panel Kanan: 70% Alokasi Biaya Operasional Platform (Server, AI, & Maintenance)
  Widget _buildPlatformOperationalBreakdownBox(
    BuildContext context, {
    required double platformTotal,
    required double serverCost,
    required double aiCost,
    required double maintCost,
    required bool isFixedMode,
    required double platformPct,
  }) {
    final theme = Theme.of(context);
    final String badgeTitle = isFixedMode ? "Alokasi Infrastruktur & Operasional" : "${platformPct.toStringAsFixed(0)}% Operasional Server, AI, & Maintenance";

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _primarySoft.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _primarySoft.withOpacity(0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badgeTitle,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _primarySoft,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              Text(
                _currencyFmt.format(platformTotal),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            "Mengapa porsi sistem 70%? Seluruh beban biaya operasional teknologi ditanggung dari porsi ini:",
            style: TextStyle(fontSize: 10.5, color: theme.disabledColor),
          ),
          const SizedBox(height: 10),
          _buildCostAllocationRow(
            context,
            icon: Remix.server_line,
            color: _primarySoft,
            title: "Cloud Server, Database Realtime, & Storage",
            subtitle: "Menjamin layanan cepat 24/7 & penyimpanan data akademik",
            amount: _currencyFmt.format(serverCost),
          ),
          const SizedBox(height: 7),
          _buildCostAllocationRow(
            context,
            icon: Remix.sparkling_2_line,
            color: _purpleSoft,
            title: "Biaya Pemrosesan AI & Analitik Pintar",
            subtitle: "Kuota token AI pembelajaran, pembuatan soal, & asisten pintar",
            amount: _currencyFmt.format(aiCost),
          ),
          const SizedBox(height: 7),
          _buildCostAllocationRow(
            context,
            icon: Remix.shield_check_line,
            color: _cyanSoft,
            title: "Maintenance, Keamanan, & Payment Gateway",
            subtitle: "Pembaruan fitur rutin, backup keamanan, & biaya transaksi bank",
            amount: _currencyFmt.format(maintCost),
          ),
        ],
      ),
    );
  }

  Widget _buildCostAllocationRow(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String amount,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: theme.cardColor.withOpacity(0.85),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, size: 13, color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 9.5, color: theme.disabledColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amount,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // --- 3. KPI SUMMARY GRID ---
  Widget _buildKpiSummaryGrid(BuildContext context, {required int crossAxisCount}) {
    final gross = controller.kpiMonthlyGrossRevenue.value;
    final schoolShare = controller.kpiMonthlyPrincipalFee.value;
    final activePrem = controller.kpiActivePremiumUsersCount.value;
    final paidTx = controller.kpiMonthlyPaidTransactionsCount.value;
    final totalUsers = controller.kpiTotalSchoolUsersCount.value;
    final bool isFixed = controller.schemeMode.value == FeeSharingSchemeMode.fixedPerSubscriber;

    final cards = [
      _KpiItem(
        title: "Total Pembayaran Masuk (Gross)",
        value: _currencyFmt.format(gross),
        subtitle: "$paidTx Transaksi Bulan Ini",
        icon: Remix.wallet_3_line,
        color: _primarySoft,
      ),
      _KpiItem(
        title: isFixed ? "Hak Sekolah (Fixed/Siswa)" : "Hak Bersih Sekolah (${controller.feeSharePercentage.value.toStringAsFixed(0)}%)",
        value: _currencyFmt.format(schoolShare),
        subtitle: "Bebas Dikelola oleh Sekolah",
        icon: Remix.hand_coin_line,
        color: _emeraldSoft,
      ),
      _KpiItem(
        title: "Pelanggan Premium Aktif",
        value: "$activePrem User",
        subtitle: "Dari $totalUsers Warga Sekolah",
        icon: Remix.vip_crown_line,
        color: _orangeSoft,
      ),
      _KpiItem(
        title: "Alokasi Server, AI, & Sistem",
        value: _currencyFmt.format(controller.kpiMonthlyPlatformShare.value),
        subtitle: "Cloud, Token AI, & Maintenance",
        icon: Remix.cpu_line,
        color: _purpleSoft,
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
                            fontSize: isMobile ? 14.5 : 17.5,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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

  // --- 4. CHARTS SECTION ---
  Widget _buildChartsSection(
    BuildContext context, {
    required bool isMobile,
    required bool isDesktop,
  }) {
    if (isMobile) {
      return Column(
        children: [
          SizedBox(height: 270, child: _buildRevenueBarChartCard(context, isMobile: true)),
          const SizedBox(height: 14),
          SizedBox(height: 220, child: _buildPackageDistributionDonutCard(context, isMobile: true)),
        ],
      );
    }

    return SizedBox(
      height: isDesktop ? 310 : 290,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 6, child: _buildRevenueBarChartCard(context, isMobile: false)),
          const SizedBox(width: 16),
          Expanded(flex: 4, child: _buildPackageDistributionDonutCard(context, isMobile: false)),
        ],
      ),
    );
  }

  Widget _buildRevenueBarChartCard(BuildContext context, {required bool isMobile}) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 16),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final mode = controller.chartViewMode.value;
        final points = mode == 0 ? controller.timelineChartPoints : controller.packageChartPoints;

        double maxY = 100000;
        for (var p in points) {
          if (p.grossRevenue > maxY) maxY = p.grossRevenue;
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    mode == 0 ? "Tren Pembayaran Gross vs Hak Sekolah (Bulan Ini)" : "Kontribusi Pendapatan & Hak Sekolah per Paket",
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
                  labels: const ["Per Tanggal", "Per Paket"],
                  icons: const [Remix.calendar_line, Remix.vip_crown_line],
                  onSelected: controller.setChartViewMode,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: points.isEmpty
                  ? Center(
                      child: Text(
                        "Belum ada transaksi berbayar pada periode bulan ini.",
                        style: TextStyle(fontSize: 11, color: theme.disabledColor),
                      ),
                    )
                  : BarChart(
                      BarChartData(
                        alignment: BarChartAlignment.spaceAround,
                        maxY: maxY * 1.25,
                        barTouchData: BarTouchData(
                          enabled: true,
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipColor: (group) => theme.colorScheme.onSurface,
                            getTooltipItem: (group, groupIndex, rod, rodIndex) {
                              final idx = group.x.toInt();
                              if (idx < 0 || idx >= points.length) return null;
                              final pt = points[idx];
                              return BarTooltipItem(
                                '${pt.fullLabel} (${pt.subscriberCount} User)\n'
                                'Gross: ${_currencyFmt.format(pt.grossRevenue)}\n'
                                'Hak Sekolah: ${_currencyFmt.format(pt.schoolShare)}',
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
                              reservedSize: 44,
                              getTitlesWidget: (v, meta) {
                                if (v == 0) return const SizedBox();
                                final String compact = NumberFormat.compactCurrency(
                                  locale: 'id',
                                  symbol: '',
                                  decimalDigits: 0,
                                ).format(v);
                                return SideTitleWidget(
                                  meta: meta,
                                  child: Text(
                                    compact,
                                    style: TextStyle(fontSize: 8.5, color: theme.disabledColor),
                                  ),
                                );
                              },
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
                          return BarChartGroupData(
                            x: idx,
                            barsSpace: 4,
                            barRods: [
                              BarChartRodData(
                                toY: pt.grossRevenue,
                                width: isMobile ? 8 : 12,
                                color: _primarySoft,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                              ),
                              BarChartRodData(
                                toY: pt.schoolShare,
                                width: isMobile ? 8 : 12,
                                color: _emeraldSoft,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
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

  Widget _buildPackageDistributionDonutCard(BuildContext context, {required bool isMobile}) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 16),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final int activePrem = controller.kpiActivePremiumUsersCount.value;
        final int totalUsers = controller.kpiTotalSchoolUsersCount.value;
        final int freeOrExpired = (totalUsers - activePrem).clamp(0, 999999);
        final int paidThisMonth = controller.allRecords.where((r) => r.hasPaidInSelectedMonth).length;
        final int activePriorMonth = (activePrem - paidThisMonth).clamp(0, 999999);

        final items = [
          _LegendMetric("Bayar Bulan Ini", paidThisMonth, _emeraldSoft),
          _LegendMetric("Premium Aktif (Bulan Sblmnya)", activePriorMonth, _primarySoft),
          _LegendMetric("Free Plan / Berakhir", freeOrExpired, _neutralSoft),
        ];

        final int total = paidThisMonth + activePriorMonth + freeOrExpired;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Komposisi Status Langganan Sekolah",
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
                                    "$activePrem",
                                    style: TextStyle(
                                      fontSize: isMobile ? 15 : 17,
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  Text(
                                    "Premium",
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

  // --- 5. SMART TABLE HEADER & VIRTUALIZED LIST FOOTER ---
  Widget _buildTableTopCardSection(
    BuildContext context, {
    required bool isMobile,
    required int totalFilteredCount,
  }) {
    final theme = Theme.of(context);
    final int currentSize = controller.pageSize.value;
    final bool isShowAll = controller.showAllRows.value;

    final int paidMonthCount = controller.allRecords.where((r) => r.hasPaidInSelectedMonth).length;
    final int activePremCount = controller.allRecords.where((r) => r.isPremium).length;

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
                    "Daftar Pelanggan & Rincian Bagi Hasil per User ($totalFilteredCount)",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "Klik baris pengguna untuk memeriksa bukti transaksi, masa aktif, & rincian alokasi dana",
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
                        hintText: "Cari nama / email / nama paket...",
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
                _buildStatusFilterChip(
                  context,
                  'paid_month',
                  "Berbayar Bulan Ini ($paidMonthCount)",
                  activeColor: _emeraldSoft,
                ),
                const SizedBox(width: 8),
                _buildStatusFilterChip(
                  context,
                  'active_premium',
                  "Semua Premium Aktif ($activePremCount)",
                  activeColor: _primarySoft,
                ),
                const SizedBox(width: 8),
                _buildStatusFilterChip(
                  context,
                  'all',
                  "Semua Pengguna (${controller.allRecords.length})",
                  activeColor: _purpleSoft,
                ),
                const SizedBox(width: 8),
                _buildStatusFilterChip(
                  context,
                  'expired_free',
                  "Free Plan / Expired",
                  activeColor: _neutralSoft,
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
                  "Menampilkan $startItem–$endItem dari $totalCount pengguna",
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

  Widget _buildSubscriptionRowItem(
    BuildContext context,
    SchoolUserSubscriptionRecord rec, {
    required bool isMobile,
  }) {
    final theme = Theme.of(context);
    final double schoolShareVal = controller.calculateUserPrincipalFee(rec);
    final bool hasPaidMonth = rec.hasPaidInSelectedMonth;
    final Color accent = hasPaidMonth ? _emeraldSoft : (rec.isPremium ? _primarySoft : _neutralSoft);

    final String periodLabel = (rec.periodStart != null && rec.periodEnd != null) ? "${DateFormat('dd MMM yy').format(rec.periodStart!)} – ${DateFormat('dd MMM yy').format(rec.periodEnd!)}" : "Lifetime / Free";

    return InkWell(
      onTap: () => _showUserSubscriptionDetailSheet(context, rec),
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
                color: accent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                rec.isPremium ? Remix.vip_crown_fill : Remix.shield_user_line,
                size: 18,
                color: accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          rec.userName,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _buildSmallBadge(rec.userRole.toUpperCase(), _primarySoft),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "${rec.packageName} • Masa Aktif: $periodLabel",
                    style: TextStyle(fontSize: 10.5, color: theme.disabledColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (isMobile) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _buildSmallBadge(
                          "Gross: ${_currencyFmt.format(rec.effectiveMonthlyRevenue)}",
                          hasPaidMonth ? _primarySoft : _neutralSoft,
                        ),
                        _buildSmallBadge(
                          "Hak Sekolah: ${_currencyFmt.format(schoolShareVal)}",
                          hasPaidMonth ? _emeraldSoft : _neutralSoft,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (!isMobile) ...[
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildSmallBadge(
                        "Gross: ${_currencyFmt.format(rec.effectiveMonthlyRevenue)}",
                        hasPaidMonth ? _primarySoft : _neutralSoft,
                      ),
                      const SizedBox(width: 6),
                      _buildSmallBadge(
                        "Hak Sekolah: ${_currencyFmt.format(schoolShareVal)}",
                        hasPaidMonth ? _emeraldSoft : _neutralSoft,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    rec.subscriptionStatus.name.toUpperCase(),
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(width: 8),
            Icon(Remix.arrow_right_s_line, size: 18, color: theme.disabledColor),
          ],
        ),
      ),
    );
  }

  // --- HELPER CHIPS & BOTTOM SHEETS ---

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

  Widget _buildCompactPresetChip(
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
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isActive ? _emeraldSoft.withOpacity(0.1) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isActive ? _emeraldSoft.withOpacity(0.3) : theme.dividerColor.withOpacity(0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: isActive ? _emeraldSoft : theme.disabledColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isActive ? _emeraldSoft : theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Remix.settings_4_line, size: 12, color: _emeraldSoft),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusFilterChip(
    BuildContext context,
    String key,
    String label, {
    required Color activeColor,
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

  // --- PEMILIH BULAN (BOTTOM SHEET) ---
  void _showMonthPickerBottomSheet(BuildContext context) {
    final now = DateTime.now();
    final List<DateTime> recentMonths = List.generate(
      12,
      (i) => DateTime(now.year, now.month - i, 1),
    );

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Container(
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
                        "Pilih Periode Bulan Rekonsiliasi",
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
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: recentMonths.length,
                    itemBuilder: (context, index) {
                      final m = recentMonths[index];
                      final isSelected = controller.selectedMonth.value.year == m.year && controller.selectedMonth.value.month == m.month;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                        title: Text(
                          DateFormat('MMMM yyyy').format(m),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? _primarySoft : theme.colorScheme.onSurface,
                          ),
                        ),
                        trailing: isSelected ? Icon(Remix.check_line, color: _primarySoft, size: 18) : null,
                        onTap: () {
                          controller.selectSpecificMonth(m);
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- PENGATUR SKEMA BAGI HASIL DINAMIS (PERSENTASE 30% ATAU FIXED RP 10.000/SISWA) ---
  void _showDynamicSchemeBottomSheet(BuildContext context) {
    final pctPresets = [20.0, 25.0, 30.0, 35.0, 40.0];
    final fixedPresets = [5000.0, 10000.0, 15000.0, 20000.0, 25000.0];
    final customFixedCtrl = TextEditingController(
      text: controller.fixedFeePerSubscriber.value.toInt().toString(),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              child: Obx(() {
                final isFixed = controller.schemeMode.value == FeeSharingSchemeMode.fixedPerSubscriber;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: theme.dividerColor.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            "Pengaturan & Simulasi Skema Bagi Hasil Sekolah",
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: theme.colorScheme.onSurface,
                            ),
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
                    const SizedBox(height: 4),
                    Text(
                      "Skema standar awal adalah 30% untuk Sekolah (dan 70% untuk Cloud Server, Token AI, & Maintenance). Namun skema ini bersifat dinamis dan dapat disesuaikan dengan kesepakatan MoU sekolah (misal: Fixed Rp 10.000 per siswa):",
                      style: TextStyle(fontSize: 11.5, color: theme.disabledColor, height: 1.4),
                    ),
                    const SizedBox(height: 16),

                    // Opsi 1: Skema Persentase (Default 30%)
                    Text(
                      "1. Skema Persentase Bagi Hasil (Rekomendasi Awal: 30% Sekolah)",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: pctPresets.map((pct) {
                        final active = !isFixed && controller.feeSharePercentage.value == pct;
                        return InkWell(
                          onTap: () {
                            controller.setPercentageScheme(pct);
                            Navigator.pop(ctx);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: active ? _emeraldSoft : theme.scaffoldBackgroundColor.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active ? _emeraldSoft : theme.dividerColor.withOpacity(0.1),
                              ),
                            ),
                            child: Text(
                              pct == 30.0 ? "30% Sekolah (Default)" : "${pct.toStringAsFixed(0)}% Sekolah",
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 18),
                    // Opsi 2: Skema Fixed Nominal per Siswa (Misal Rp 10.000 / siswa)
                    Text(
                      "2. Skema Nominal Tetap / Fixed per Siswa (Contoh: Rp 10.000 / Siswa)",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: fixedPresets.map((amt) {
                        final active = isFixed && controller.fixedFeePerSubscriber.value == amt;
                        return InkWell(
                          onTap: () {
                            controller.setFixedPerSubscriberScheme(amt);
                            Navigator.pop(ctx);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: active ? _primarySoft : theme.scaffoldBackgroundColor.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: active ? _primarySoft : theme.dividerColor.withOpacity(0.1),
                              ),
                            ),
                            child: Text(
                              "${_currencyFmt.format(amt)} / Siswa",
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 38,
                            child: TextField(
                              controller: customFixedCtrl,
                              keyboardType: TextInputType.number,
                              style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                              decoration: InputDecoration(
                                hintText: "Nominal kustom per siswa (misal: 10000)",
                                prefixText: "Rp ",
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
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primarySoft,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                          onPressed: () {
                            final val =
                                double.tryParse(
                                  customFixedCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                                ) ??
                                10000.0;
                            controller.setFixedPerSubscriberScheme(val);
                            Navigator.pop(ctx);
                          },
                          child: const Text(
                            "Terapkan Fixed",
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }),
            ),
          ),
        );
      },
    );
  }

  // --- MODAL DETAIL RIWAYAT TRANSAKSI & LANGGANAN PER USER ---
  void _showUserSubscriptionDetailSheet(
    BuildContext context,
    SchoolUserSubscriptionRecord rec,
  ) {
    final theme = Theme.of(context);
    final double schoolShareVal = controller.calculateUserPrincipalFee(rec);
    final double platformOperationalVal = (rec.effectiveMonthlyRevenue - schoolShareVal).clamp(0.0, double.infinity);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.78,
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
                          rec.userName,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          "${rec.userEmail} • Role: ${rec.userRole.toUpperCase()}",
                          style: TextStyle(fontSize: 11.5, color: theme.disabledColor),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: Icon(Icons.close, color: theme.disabledColor),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _emeraldSoft.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _emeraldSoft.withOpacity(0.25)),
                ),
                child: Wrap(
                  spacing: 18,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Paket & Status",
                          style: TextStyle(fontSize: 10, color: theme.disabledColor),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "${rec.packageName} (${rec.subscriptionStatus.name.toUpperCase()})",
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Pembayaran (Gross)",
                          style: TextStyle(fontSize: 10, color: theme.disabledColor),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _currencyFmt.format(rec.effectiveMonthlyRevenue),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _primarySoft,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Hak Bersih Sekolah",
                          style: TextStyle(fontSize: 10, color: theme.disabledColor),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _currencyFmt.format(schoolShareVal),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: _emeraldSoft,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Server, AI, & Maintenance",
                          style: TextStyle(fontSize: 10, color: theme.disabledColor),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _currencyFmt.format(platformOperationalVal),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _purpleSoft,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "Riwayat Transaksi Bulan ${DateFormat('MMMM yyyy').format(controller.selectedMonth.value)}",
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const Divider(height: 20, thickness: 0.5),
              Expanded(
                child: rec.transactions.isEmpty
                    ? Center(
                        child: Text(
                          rec.hasPaidInSelectedMonth ? "Tercatat aktif berlangganan pada bulan ini melalui aktivasi paket (${rec.grantedBy})." : "Tidak ada transaksi pembayaran pada bulan ini.",
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, color: theme.disabledColor),
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: rec.transactions.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final tx = rec.transactions[index];
                          final isOk = tx.status == 'succeeded';
                          final c = isOk ? _emeraldSoft : _orangeSoft;
                          return Container(
                            padding: const EdgeInsets.all(12),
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
                                        tx.packageName,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        DateFormat('dd MMM yyyy, HH:mm').format(tx.createdAt),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: theme.disabledColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      _currencyFmt.format(tx.grossAmount),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isOk ? "Hak Sekolah: ${_currencyFmt.format(tx.schoolShareAmount)}" : tx.status.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: c,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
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

// --- HELPER CLASSES ---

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
